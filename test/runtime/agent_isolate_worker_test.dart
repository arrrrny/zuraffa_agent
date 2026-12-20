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

Future<_Rig> _startWorker(Agent agent, {int patchWindow = 32}) async {
  final uiStore = _store();
  final workerStore = _store();
  final context = ZfaContext.root();
  final frames = <void Function()>[];
  final worker = AgentIsolateWorker(
    agent: agent,
    store: workerStore,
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
    store: uiStore,
    context: context,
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
    uiStore: uiStore,
    workerStore: workerStore,
    context: context,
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
}
