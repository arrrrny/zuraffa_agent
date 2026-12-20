// Agent isolate split proofs (ZAG-011, issue #215).
//
// pi's agent loop runs in a dedicated worker isolate; the main isolate keeps
// the read/projection ZfaStore. The two halves exchange commands and
// lifecycle events over a control port pair and stream ZorphyPatches for
// AgentSessionDocument and ToolExecutionRecord over two IsolateZfaLinks.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const _sessionId = 's1';

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

AssistantMessage _assistant(List<dynamic> content) =>
    AssistantMessage(content: content);

AgentSessionDocument? _session(ZfaStore store) =>
    store.read(AgentSessionDocument.descriptor, _sessionId);

Map<String, Object?> _toolKey(String toolCallId) => <String, Object?>{
  'sessionId': _sessionId,
  'toolCallId': toolCallId,
};

/// One wired host/worker pair running in the test isolate.
final class _Rig {
  _Rig({
    required this.host,
    required this.worker,
    required this.uiStore,
    required this.workerStore,
    required this.context,
    required this.frames,
  });

  final AgentIsolateHost host;
  final AgentIsolateWorker worker;
  final ZfaStore uiStore;
  final ZfaStore workerStore;
  final ZfaContext context;
  final List<void Function()> frames;

  /// Runs every coalesced frame the projector recorded.
  void runFrames() {
    final pending = List<void Function()>.of(frames);
    frames.clear();
    for (final frame in pending) {
      frame();
    }
  }
}

/// Runs both halves in one isolate: the spawner calls the entry point instead
/// of starting a new isolate, so ports still cross the same message boundary.
Future<Isolate?> _inProcessSpawner(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) async {
  entryPoint(bootstrap);
  return null;
}

Future<_Rig> _startWorker(
  Agent agent, {
  int patchWindow = 32,
  ZfaContext? context,
  ZfaStore? uiStore,
  ZfaStore? workerStore,
}) async {
  final resolvedUiStore = uiStore ?? _store();
  final resolvedWorkerStore = workerStore ?? _store();
  final resolvedContext = context ?? ZfaContext.root();
  final frames = <void Function()>[];
  final worker = AgentIsolateWorker(
    agent: agent,
    store: resolvedWorkerStore,
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
    patchWindow: patchWindow,
    scheduler: (delay, onFrame) {
      frames.add(onFrame);
      return () => frames.remove(onFrame);
    },
  );
  final host = await AgentIsolateHost.spawn(
    store: resolvedUiStore,
    context: resolvedContext,
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
    entryPoint: worker.start,
    spawner: _inProcessSpawner,
  );
  return _Rig(
    host: host,
    worker: worker,
    uiStore: resolvedUiStore,
    workerStore: resolvedWorkerStore,
    context: resolvedContext,
    frames: frames,
  );
}

/// Polls [condition] until it holds: the in-process halves hand off through
/// ports, so state transitions land on the event queue, not synchronously.
Future<void> _waitFor(
  bool Function() condition, {
  required String reason,
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 10)) fail(reason);
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// A [SendPort] whose writes always fail: the transport failure shape that
/// used to leave the worker's patch tail permanently rejected.
final class _ThrowingSendPort implements SendPort {
  @override
  void send(Object? message) => throw StateError('patch send failed');

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}

/// An agent whose command surface throws synchronously, the shape a disposed
/// or misconfigured pi agent produces.
final class _ThrowingCommandsAgent extends Agent {
  _ThrowingCommandsAgent()
    : super(streamFn: (context, config) => const Stream<AgentEvent>.empty());

  int aborts = 0;

  @override
  void steer(AgentMessage message) => throw StateError('steer failed');

  @override
  void followUp(AgentMessage message) => throw StateError('follow-up failed');

  @override
  void abort() {
    aborts++;
    if (aborts == 1) throw StateError('abort failed');
    super.abort();
  }
}

// --- real-isolate death scenario -------------------------------------------
/// A pi stream that starts a tool call and then hangs, so the isolate is
/// "executing a tool" when it dies.
Stream<AgentEvent> _hangingToolStream(
  AgentContext context,
  AgentLoopConfig config,
) async* {
  yield const TurnStart();
  yield const ToolExecutionStart(
    toolCallId: 't1',
    toolName: 'search',
    args: <String, dynamic>{},
  );
  await Completer<void>().future;
}

/// Worker entry point for the isolate-death test: it wires the worker, then
/// throws while the tool call is still in flight.
void _dyingEntryPoint(AgentIsolateBootstrap bootstrap) {
  final worker = AgentIsolateWorker(
    agent: Agent(streamFn: _hangingToolStream),
    store: _store(),
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
  );
  worker.start(bootstrap);
  Timer(const Duration(milliseconds: 400), () {
    throw StateError('isolate died during tool execution');
  });
}

void main() {
  test(
    'streams session and tool patches from the worker to the UI store',
    () async {
      final controller = StreamController<AgentEvent>();
      final agent = Agent(streamFn: (context, config) => controller.stream);
      final rig = await _startWorker(agent);
      final run = rig.host.prompt('go');

      controller.add(MessageStart(message: _assistant([TextBlock('Hel')])));
      await pumpEventQueue();
      rig.runFrames();
      await pumpEventQueue();
      expect(
        _session(rig.uiStore)!.runPhase,
        isA<AgentRunPhaseStreaming>().having(
          (phase) => phase.streamingText,
          'streamingText',
          'Hel',
        ),
      );

      controller.add(MessageUpdate(message: _assistant([TextBlock('Hello')])));
      await pumpEventQueue();
      rig.runFrames();
      await pumpEventQueue();
      expect(
        _session(rig.uiStore)!.runPhase,
        isA<AgentRunPhaseStreaming>().having(
          (phase) => phase.streamingText,
          'streamingText',
          'Hello',
        ),
      );

      controller.add(
        const ToolExecutionStart(
          toolCallId: 't1',
          toolName: 'search',
          args: <String, dynamic>{'q': 'x'},
        ),
      );
      await pumpEventQueue();
      rig.runFrames();
      await pumpEventQueue();
      final tool = rig.uiStore.read(
        ToolExecutionRecord.descriptor,
        _toolKey('t1'),
      );
      expect(tool, isNotNull);
      expect(tool!.toolName, 'search');
      expect(tool.arguments, <String, Object?>{'q': 'x'});

      controller.add(
        const ToolExecutionEnd(
          toolCallId: 't1',
          toolName: 'search',
          args: <String, dynamic>{},
          result: 'done',
          isError: false,
        ),
      );
      await pumpEventQueue();
      await controller.close();
      await run;
      await pumpEventQueue();

      expect(_session(rig.uiStore)!.runPhase, isA<AgentRunPhaseIdle>());
      expect(
        rig.uiStore
            .read(ToolExecutionRecord.descriptor, _toolKey('t1'))!
            .output,
        'done',
      );
      await rig.host.close();
    },
  );

  test('applies every patch in order: the UI replica converges', () async {
    final controller = StreamController<AgentEvent>();
    final agent = Agent(streamFn: (context, config) => controller.stream);
    final rig = await _startWorker(agent);
    final observed = <String>[];
    rig.uiStore.onChange(() {
      final phase = _session(rig.uiStore)?.runPhase;
      if (phase is AgentRunPhaseStreaming) observed.add(phase.streamingText);
    });

    final run = rig.host.prompt('go');
    for (var i = 1; i <= 40; i++) {
      controller.add(MessageUpdate(message: _assistant([TextBlock('x' * i)])));
      await pumpEventQueue();
      if (i % 3 == 0) {
        rig.runFrames();
        await pumpEventQueue();
      }
    }
    controller.add(
      const ToolExecutionStart(
        toolCallId: 't1',
        toolName: 'search',
        args: <String, dynamic>{'q': 'x'},
      ),
    );
    controller.add(
      const ToolExecutionEnd(
        toolCallId: 't1',
        toolName: 'search',
        args: <String, dynamic>{},
        result: 'done',
        isError: false,
      ),
    );
    await pumpEventQueue();
    rig.runFrames();
    await controller.close();
    await run;

    // The terminal event drains the patch queues first, so convergence is the
    // contract of `await run` itself: pumping the event queue here would mask
    // a terminal event that overtakes the final frames.
    final ui = _session(rig.uiStore)!;
    final worker = _session(rig.workerStore)!;
    expect(ui.toWire(), equals(worker.toWire()));
    expect(
      rig.uiStore
          .readAll(ToolExecutionRecord.descriptor)
          .map((record) => record.toWire())
          .toList(),
      equals(
        rig.workerStore
            .readAll(ToolExecutionRecord.descriptor)
            .map((record) => record.toWire())
            .toList(),
      ),
    );
    // Ordering: every observed streaming text is a prefix of the next one, so
    // no patch was applied out of order or dropped.
    for (var i = 1; i < observed.length; i++) {
      expect(
        observed[i].startsWith(observed[i - 1]),
        isTrue,
        reason: '${observed[i - 1]} is not a prefix of ${observed[i]}',
      );
    }
    expect(observed, isNotEmpty);
    await rig.host.close();
  });

  test('cancelling the ZfaContext aborts the worker pi run', () async {
    final agent = Agent(
      streamFn: (context, config) async* {
        for (var i = 0; i < 400; i++) {
          yield MessageUpdate(message: _assistant([TextBlock('t' * i)]));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      },
    );
    final rig = await _startWorker(agent);
    final run = rig.host.prompt('go');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    rig.context.cancellation.cancel('operator stop');

    await expectLater(run, throwsA(isA<AppFailure>()));
    expect(agent.isRunning, isFalse);
    expect(rig.context.cancellation.isCancelled, isTrue);
    await rig.host.close();
  });

  test('abort() settles the run as cancelled', () async {
    final agent = Agent(
      streamFn: (context, config) async* {
        for (var i = 0; i < 400; i++) {
          yield MessageUpdate(message: _assistant([TextBlock('t' * i)]));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      },
    );
    final rig = await _startWorker(agent);
    final run = rig.host.prompt('go');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    rig.host.abort(reason: 'stop button');

    await expectLater(run, throwsA(isA<AppFailure>()));
    expect(agent.isRunning, isFalse);
    await rig.host.close();
  });

  test('close() settles a queued prompt instead of hanging', () async {
    final agent = Agent(
      streamFn: (context, config) async* {
        for (var i = 0; i < 400; i++) {
          yield MessageUpdate(message: _assistant([TextBlock('t' * i)]));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      },
    );
    final rig = await _startWorker(agent);
    final first = rig.host.prompt('go');
    final second = rig.host.prompt('again');
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final closing = rig.host.close();

    await expectLater(second, throwsA(isA<AppFailure>()));
    await expectLater(first, throwsA(isA<AppFailure>()));
    await closing;
  });

  test('bounds unacknowledged patch frames (backpressure)', () async {
    final controller = StreamController<AgentEvent>();
    final agent = Agent(streamFn: (context, config) => controller.stream);
    final workerStore = _store();
    final control = ReceivePort();
    final sessionIn = ReceivePort();
    final toolIn = ReceivePort();
    final frames = <void Function()>[];
    final received = <Object?>[];
    sessionIn.listen(received.add);
    SendPort? commands;
    control.listen((event) {
      if (event is AgentIsolateReady) commands = event.commands;
    });
    final worker = AgentIsolateWorker(
      agent: agent,
      store: workerStore,
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'test-model',
      providerId: 'test-provider',
      patchWindow: 2,
      scheduler: (delay, onFrame) {
        frames.add(onFrame);
        return () => frames.remove(onFrame);
      },
    );
    worker.start(
      AgentIsolateBootstrap(
        control: control.sendPort,
        sessionPatches: sessionIn.sendPort,
        toolPatches: toolIn.sendPort,
      ),
    );
    await pumpEventQueue();

    final run = agent.prompt('go');
    for (var i = 1; i <= 6; i++) {
      controller.add(MessageUpdate(message: _assistant([TextBlock('x' * i)])));
      await pumpEventQueue();
      final pending = List<void Function()>.of(frames);
      frames.clear();
      for (final frame in pending) {
        frame();
      }
      await pumpEventQueue(times: 50);
    }
    // Two frames in flight, the rest held for credit.
    expect(received.length, 2);

    commands!.send(const AgentPatchAck());
    commands!.send(const AgentPatchAck());
    await pumpEventQueue(times: 50);
    expect(received.length, 4);

    for (var i = 0; i < 20; i++) {
      commands!.send(const AgentPatchAck());
    }
    await controller.close();
    await run;
    await pumpEventQueue(times: 50);
    await worker.stop();
    control.close();
    sessionIn.close();
    toolIn.close();
  });

  test('an isolate that dies during tool execution fails the run', () async {
    final store = _store();
    final context = ZfaContext.root();
    final host = await AgentIsolateHost.spawn(
      store: store,
      context: context,
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'test-model',
      providerId: 'test-provider',
      entryPoint: _dyingEntryPoint,
    );

    await expectLater(host.prompt('go'), throwsA(isA<AppFailure>()));
    await host.close();
  });

  test('suspend settles the active run, holds queued prompts, resume releases them', () async {
    final agent = Agent(
      streamFn: (context, config) async* {
        for (var i = 0; i < 400; i++) {
          yield MessageUpdate(message: _assistant([TextBlock('t' * i)]));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      },
    );
    final rig = await _startWorker(agent);

    final active = rig.host.prompt('go');
    final settled = Completer<void>();
    unawaited(
      active.then<void>(
        (_) => settled.complete(),
        onError: (Object _) => settled.complete(),
      ),
    );
    await _waitFor(() => agent.isRunning, reason: 'the run never started');

    await rig.host.suspendForLifecycle().timeout(const Duration(seconds: 10));

    expect(rig.host.isSuspended, isTrue);
    expect(agent.isRunning, isFalse);
    // The run is settled by the time suspend returns; its error listeners
    // fire on the queue turn that follows.
    await pumpEventQueue();
    expect(
      settled.isCompleted,
      isTrue,
      reason: 'suspendForLifecycle must return after the active run settles',
    );
    await expectLater(active, throwsA(isA<AppFailure>()));

    // Queued work is refused while suspended, not left pending.
    await expectLater(rig.host.prompt('queued'), throwsA(isA<AppFailure>()));

    rig.host.resumeLifecycle();
    expect(rig.host.isSuspended, isFalse);

    // Resumed: the next prompt reaches the agent instead of being rejected.
    Object? error;
    final next = rig.host.prompt('after resume');
    unawaited(
      next.catchError((Object e) {
        error = e;
      }),
    );
    await _waitFor(
      () => agent.isRunning || error != null,
      reason: 'the resumed prompt was neither dispatched nor rejected',
    );
    expect(error, isNull, reason: 'a resumed host dispatches the prompt');

    rig.host.abort(reason: 'test done');
    await _waitFor(
      () => error != null,
      reason: 'the aborted run never settled',
    );
    expect(error, isA<AppFailure>());
    await rig.host.close();
  });

  test('a broadcast diffs only the tool rows that changed', () async {
    final controller = StreamController<AgentEvent>();
    final agent = Agent(streamFn: (context, config) => controller.stream);
    final rig = await _startWorker(agent);
    final run = rig.host.prompt('go');

    for (var i = 0; i < 12; i++) {
      controller.add(
        ToolExecutionStart(
          toolCallId: 't$i',
          toolName: 'search',
          args: const <String, dynamic>{'q': 'x'},
        ),
      );
      controller.add(
        ToolExecutionEnd(
          toolCallId: 't$i',
          toolName: 'search',
          args: const <String, dynamic>{},
          result: 'r$i',
          isError: false,
        ),
      );
      await pumpEventQueue();
      // The tool table now holds i + 1 historical rows, yet one broadcast
      // reads exactly the one row the projector touched.
      expect(
        rig.workerStore.readAll(ToolExecutionRecord.descriptor),
        hasLength(i + 1),
      );
      expect(rig.worker.lastBroadcastToolRowsRead, 1);
    }

    await controller.close();
    await run;
    await rig.host.close();
  });

  test(
    'start() resumes the diff baseline from the stored session row',
    () async {
      final controller = StreamController<AgentEvent>();
      final agent = Agent(streamFn: (context, config) => controller.stream);
      final uiStore = _store();
      final workerStore = _store();
      final resumed = AgentSessionDocument.fromTrusted(
        sessionId: _sessionId,
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        runPhase: AgentRunPhaseStreaming.fromTrusted(
          turnIndex: 2,
          streamingText: 'stale',
        ),
        turnCount: 2,
        inputTokens: 10,
        outputTokens: 5,
        cacheReadTokens: 3,
        totalCostUsd: 0.5,
        supervisorCrashCount: 1,
      );
      uiStore.upsert(AgentSessionDocument.descriptor, resumed);
      workerStore.upsert(AgentSessionDocument.descriptor, resumed);
      final rig = await _startWorker(
        agent,
        uiStore: uiStore,
        workerStore: workerStore,
      );

      final run = rig.host.prompt('go');
      await controller.close();
      await run;
      await pumpEventQueue();

      // The worker must diff from the resumed row, not from a zeroed seed:
      // with the seed baseline the idle phase never reaches the UI replica
      // and it keeps the stale streaming phase forever.
      expect(_session(rig.uiStore)!.runPhase, isA<AgentRunPhaseIdle>());
      expect(
        _session(rig.uiStore)!.toWire(),
        equals(_session(rig.workerStore)!.toWire()),
        reason: 'the UI replica must converge on the worker row',
      );
      await rig.host.close();
    },
  );

  test(
    'start() seeds the dirty set so a stored tool row reaches the replica',
    () async {
      final controller = StreamController<AgentEvent>();
      final agent = Agent(streamFn: (context, config) => controller.stream);
      final uiStore = _store();
      final workerStore = _store();
      // A resumed worker already holds the row: the last-sent map starts
      // empty, so only the seeding at start() makes the first broadcast
      // diff it. Without the seed the host replica never receives it.
      workerStore.upsert(
        ToolExecutionRecord.descriptor,
        ToolExecutionRecord.fromTrusted(
          sessionId: _sessionId,
          toolCallId: 't-existing',
          toolName: 'search',
          arguments: const <String, Object?>{'q': 'x'},
          output: 'already there',
          isError: false,
          turnIndex: 1,
        ),
      );
      final rig = await _startWorker(
        agent,
        uiStore: uiStore,
        workerStore: workerStore,
      );

      final run = rig.host.prompt('go');
      await controller.close();
      await run;
      await pumpEventQueue();

      final replica = uiStore.read(
        ToolExecutionRecord.descriptor,
        _toolKey('t-existing'),
      );
      expect(replica, isNotNull);
      expect(replica!.output, 'already there');
      await rig.host.close();
    },
  );

  test(
    'a failed patch send does not poison the tail and stop() reports stopped',
    () async {
      final controller = StreamController<AgentEvent>();
      final agent = Agent(streamFn: (context, config) => controller.stream);
      final control = ReceivePort();
      final events = <AgentIsolateEvent>[];
      control.listen((event) {
        if (event is AgentIsolateEvent) events.add(event);
      });
      final sessionIn = ReceivePort();
      final toolIn = ReceivePort();
      final frames = <void Function()>[];
      final worker = AgentIsolateWorker(
        agent: agent,
        store: _store(),
        sessionId: _sessionId,
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        scheduler: (delay, onFrame) {
          frames.add(onFrame);
          return () => frames.remove(onFrame);
        },
      );
      worker.start(
        AgentIsolateBootstrap(
          control: control.sendPort,
          // Every session frame fails at the transport.
          sessionPatches: _ThrowingSendPort(),
          toolPatches: toolIn.sendPort,
        ),
      );
      await pumpEventQueue();

      final run = worker.prompt('go');
      controller.add(MessageUpdate(message: _assistant([TextBlock('x')])));
      await pumpEventQueue();
      final pending = List<void Function()>.of(frames);
      frames.clear();
      for (final frame in pending) {
        frame();
      }
      await pumpEventQueue();
      await controller.close();
      await run;
      await pumpEventQueue();

      // The rejected send used to leave _sessionTail rejected forever, so
      // stop() threw while awaiting it and never sent AgentWorkerStopped.
      await worker.stop().timeout(const Duration(seconds: 5));
      await pumpEventQueue();
      expect(events.whereType<AgentWorkerStopped>(), isNotEmpty);
      control.close();
      sessionIn.close();
      toolIn.close();
    },
  );

  test(
    'a synchronous throw in a command handler is reported, not crashed',
    () async {
      final agent = _ThrowingCommandsAgent();
      final control = ReceivePort();
      final events = <AgentIsolateEvent>[];
      SendPort? commands;
      control.listen((event) {
        if (event is AgentIsolateEvent) events.add(event);
        if (event is AgentIsolateReady) commands = event.commands;
      });
      final sessionIn = ReceivePort();
      final toolIn = ReceivePort();
      final worker = AgentIsolateWorker(
        agent: agent,
        store: _store(),
        sessionId: _sessionId,
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
      );
      worker.start(
        AgentIsolateBootstrap(
          control: control.sendPort,
          sessionPatches: sessionIn.sendPort,
          toolPatches: toolIn.sendPort,
        ),
      );
      await pumpEventQueue();

      commands!.send(AgentSteerCommand(UserMessage.text('steer')));
      await pumpEventQueue();
      commands!.send(AgentFollowUpCommand(UserMessage.text('follow-up')));
      await pumpEventQueue();
      commands!.send(const AgentAbortCommand('abort'));
      await pumpEventQueue();

      final messages = events
          .whereType<AgentCommandFailed>()
          .map((event) => event.message)
          .toList();
      expect(messages, hasLength(3));
      expect(messages[0], contains('steer failed'));
      expect(messages[1], contains('follow-up failed'));
      expect(messages[2], contains('abort failed'));
      // A command error is not a run outcome: the host and the daemon treat
      // AgentRunFailed as terminal for the active run, so it must never be
      // sent for a steer/follow-up/abort throw while pi keeps executing.
      expect(events.whereType<AgentRunFailed>(), isEmpty);

      // The listener survived every throw: a later command still works.
      commands!.send(const AgentPatchAck());
      await pumpEventQueue();
      await worker.stop();
      control.close();
      sessionIn.close();
      toolIn.close();
    },
  );

  test(
    'a tail failure recorded between runs is not blamed on the next run',
    () async {
      final controller = StreamController<AgentEvent>.broadcast();
      final agent = Agent(streamFn: (context, config) => controller.stream);
      final control = ReceivePort();
      final events = <AgentIsolateEvent>[];
      control.listen((event) {
        if (event is AgentIsolateEvent) events.add(event);
      });
      final sessionIn = ReceivePort();
      final toolIn = ReceivePort();
      final frames = <void Function()>[];
      final worker = AgentIsolateWorker(
        agent: agent,
        store: _store(),
        sessionId: _sessionId,
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        scheduler: (delay, onFrame) {
          frames.add(onFrame);
          return () => frames.remove(onFrame);
        },
      );
      worker.start(
        AgentIsolateBootstrap(
          control: control.sendPort,
          // Every session frame fails at the transport.
          sessionPatches: _ThrowingSendPort(),
          toolPatches: toolIn.sendPort,
        ),
      );
      await pumpEventQueue();

      // Run 1 projects one session change into a coalesced frame, held back by
      // the scheduler; its AgentEnd broadcast sees the unchanged store, so the
      // run settles cleanly.
      final run1 = worker.prompt('one');
      await pumpEventQueue();
      controller.add(MessageUpdate(message: _assistant([TextBlock('x')])));
      await pumpEventQueue();
      await controller.close();
      await run1;
      await pumpEventQueue();
      expect(events.whereType<AgentRunCompleted>(), hasLength(1));

      // The held frame broadcasts after run 1 settled: its send failure is
      // recorded between runs.
      final pending = List<void Function()>.of(frames);
      frames.clear();
      for (final frame in pending) {
        frame();
      }
      await pumpEventQueue();

      // Run 2 must settle normally, not inherit run 1's late send failure.
      await worker.prompt('two');
      await pumpEventQueue();
      expect(events.whereType<AgentRunCompleted>(), hasLength(2));
      expect(events.whereType<AgentRunFailed>(), isEmpty);

      await worker.stop();
      control.close();
      sessionIn.close();
      toolIn.close();
    },
  );

  test(
    'prompt() rejects an already-cancelled context without dispatching',
    () async {
      var dispatched = false;
      final agent = Agent(
        streamFn: (context, config) async* {
          dispatched = true;
        },
      );
      final context = ZfaContext.root();
      context.cancellation.cancel('operator stop');
      final rig = await _startWorker(agent, context: context);

      await expectLater(
        rig.host.prompt('go'),
        throwsA(
          isA<AppFailure>().having(
            (failure) => failure.message,
            'message',
            contains('operator stop'),
          ),
        ),
      );
      expect(
        dispatched,
        isFalse,
        reason: 'a prompt on a cancelled context must never reach the worker',
      );
      await rig.host.close();
    },
  );

  test('prompt() rejects an elapsed deadline without dispatching', () async {
    var dispatched = false;
    final agent = Agent(
      streamFn: (context, config) async* {
        dispatched = true;
      },
    );
    final context = ZfaContext.root(
      deadline: DateTime.now().subtract(const Duration(seconds: 1)),
    );
    final rig = await _startWorker(agent, context: context);

    await expectLater(
      rig.host.prompt('go'),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.message,
          'message',
          contains('deadline'),
        ),
      ),
    );
    expect(
      dispatched,
      isFalse,
      reason: 'a prompt past its deadline must never reach the worker',
    );
    await rig.host.close();
  });
}
