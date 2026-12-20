// Leak regressions for the isolate host and the pi context bridge (issue
// #278).
//
// Each test pins one release path: a failed spawn, a worker that dies before
// the handshake, a close() the worker never answers, a dropped controller, and
// a shared parent context that outlives the short-lived hosts registered on
// it. A leaked ReceivePort keeps its owning isolate alive forever, so the
// helper-isolate tests prove release by requiring that isolate to terminate.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_controller.zfa.dart';
import 'package:zuraffa_agent/src/presentation/agent/agent_ui_state.zfa.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

const _sessionId = 's1';

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

/// The verdict of one collection pass.
typedef _Collection = ({bool gcRan, bool targetCleared});

/// Real collection pressure (the zuraffa_core leak-detector pattern):
/// allocate and yield until both a freshly allocated probe AND [target] are
/// cleared, or the round budget is spent.
///
/// The probe distinguishes "the VM did not collect" (inconclusive) from "the
/// VM collected but [target] survived" (a real retention), so a GC hiccup is
/// never reported as a leak.
Future<_Collection> _collect(WeakReference<Object> target) async {
  final probe = WeakReference<Object>(Object());
  for (
    var round = 0;
    round < 400 && (probe.target != null || target.target != null);
    round++
  ) {
    final sink = <Object>[];
    for (var i = 0; i < 4000; i++) {
      sink.add(Object());
    }
    sink.length;
    await Future<void>.delayed(Duration.zero);
  }
  return (gcRan: probe.target == null, targetCleared: target.target == null);
}

void _noopEntry(AgentIsolateBootstrap bootstrap) {}

void _exitImmediately(Object? message) {}

/// Scenario: the spawner throws. The host is never returned, so only
/// [_connect]'s own cleanup can release the ports it opened.
Future<void> _spawnErrorScenario(SendPort done) async {
  try {
    await AgentIsolateHost.spawn(
      store: _store(),
      context: ZfaContext.root(),
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'model',
      providerId: 'provider',
      entryPoint: _noopEntry,
      spawner: (_, _) async => throw StateError('spawn failed'),
    );
    done.send('spawn returned');
  } on StateError {
    done.send('done');
  }
}

/// Scenario: the worker isolate exits before answering the handshake.
Future<void> _preHandshakeDeathScenario(SendPort done) async {
  try {
    await AgentIsolateHost.spawn(
      store: _store(),
      context: ZfaContext.root(),
      sessionId: _sessionId,
      workingDirectory: '/work',
      modelId: 'model',
      providerId: 'provider',
      entryPoint: _noopEntry,
      spawner: (_, _) => Isolate.spawn(_exitImmediately, null, paused: true),
    ).timeout(const Duration(seconds: 10));
    done.send('spawn returned');
  } on AppFailure {
    done.send('done');
  } on TimeoutException {
    done.send('timeout');
  }
}

/// Runs [entry] in a helper isolate and requires that isolate to terminate
/// after the scenario reports on [done].
///
/// A leaked ReceivePort is exactly what keeps the isolate's event loop alive,
/// so an exit that never arrives fails the test instead of being invisible.
Future<void> _expectHelperExits(void Function(SendPort) entry) async {
  final exit = ReceivePort();
  final done = ReceivePort();
  final exited = Completer<void>();
  final finished = Completer<void>();
  exit.listen((_) {
    if (!exited.isCompleted) exited.complete();
  });
  done.listen((_) {
    if (!finished.isCompleted) finished.complete();
  });
  final isolate = await Isolate.spawn(entry, done.sendPort);
  isolate.addOnExitListener(exit.sendPort);
  try {
    await finished.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => fail('scenario never finished'),
    );
    await exited.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => fail('leaked ports: the helper isolate never exited'),
    );
  } finally {
    exit.close();
    done.close();
    isolate.kill(priority: Isolate.immediate);
  }
}

AgentIsolateSpawner _inProcessSpawner() => (entryPoint, bootstrap) async {
  entryPoint(bootstrap);
  return null;
};

/// A worker that never hands over the ready handshake and stays alive: the
/// shape a handshake timeout must abandon and kill.
void _neverReadyEntry(AgentIsolateBootstrap bootstrap) {
  final keepAlive = ReceivePort();
  keepAlive.listen((_) {});
}

/// A worker that hands over the ready handshake and then exits, so the host
/// observes a gone worker while its command port is still set.
void _readyThenExitEntry(AgentIsolateBootstrap bootstrap) {
  final commands = ReceivePort();
  final session = ReceivePort();
  final tool = ReceivePort();
  bootstrap.control.send(
    AgentIsolateReady(
      commands: commands.sendPort,
      sessionPatches: session.sendPort,
      toolPatches: tool.sendPort,
    ),
  );
  // Open ports keep the isolate alive; closing them lets the entry return
  // and the isolate exit, which is what the host observes as a gone worker.
  commands.close();
  session.close();
  tool.close();
}

/// A worker that hands over the ready handshake, then never listens for the
/// shutdown command: the stuck-worker shape close() must not hang on.
void _readyThenIgnore(AgentIsolateBootstrap bootstrap) {
  final commands = ReceivePort();
  final session = ReceivePort();
  final tool = ReceivePort();
  bootstrap.control.send(
    AgentIsolateReady(
      commands: commands.sendPort,
      sessionPatches: session.sendPort,
      toolPatches: tool.sendPort,
    ),
  );
}

void main() {
  group('AgentIsolateHost leak regressions', () {
    test('a throwing spawner releases every port', () async {
      await _expectHelperExits(_spawnErrorScenario);
    });

    test(
      'a worker that dies before the handshake releases every port',
      () async {
        await _expectHelperExits(_preHandshakeDeathScenario);
      },
    );

    test(
      'a handshake that never arrives times out and kills the spawned isolate',
      () async {
        final exit = ReceivePort();
        final exited = Completer<void>();
        exit.listen((_) {
          if (!exited.isCompleted) exited.complete();
        });
        Isolate? spawned;
        final spawn = AgentIsolateHost.spawn(
          store: _store(),
          context: ZfaContext.root(),
          sessionId: _sessionId,
          workingDirectory: '/work',
          modelId: 'model',
          providerId: 'provider',
          entryPoint: _neverReadyEntry,
          spawner: (entryPoint, bootstrap) async {
            final isolate = await Isolate.spawn(entryPoint, bootstrap);
            spawned = isolate;
            isolate.addOnExitListener(exit.sendPort);
            return isolate;
          },
          handshakeTimeout: const Duration(milliseconds: 200),
        );
        await expectLater(spawn, throwsA(isA<AppFailure>()));
        expect(spawned, isNotNull);
        await exited.future.timeout(
          const Duration(seconds: 10),
          onTimeout: () => fail('the spawned isolate was leaked'),
        );
        exit.close();
      },
    );

    test(
      'steer() and followUp() reject once the worker isolate is gone',
      () async {
        final host = await AgentIsolateHost.spawn(
          store: _store(),
          context: ZfaContext.root(),
          sessionId: _sessionId,
          workingDirectory: '/work',
          modelId: 'model',
          providerId: 'provider',
          entryPoint: _readyThenExitEntry,
        );
        final watch = Stopwatch()..start();
        while (true) {
          try {
            host.steer(UserMessage.text('probe'));
          } on AppFailure {
            break;
          }
          if (watch.elapsed > const Duration(seconds: 10)) {
            fail('the worker isolate never reported gone');
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(
          () => host.followUp(UserMessage.text('probe')),
          throwsA(isA<AppFailure>()),
        );
        await host.close();
      },
    );

    test('close() is bounded when the worker never answers', () async {
      final host = await AgentIsolateHost.spawn(
        store: _store(),
        context: ZfaContext.root(),
        sessionId: _sessionId,
        workingDirectory: '/work',
        modelId: 'model',
        providerId: 'provider',
        entryPoint: _readyThenIgnore,
        spawner: _inProcessSpawner(),
        shutdownTimeout: const Duration(milliseconds: 100),
      );
      final watch = Stopwatch()..start();
      await host.close().timeout(const Duration(seconds: 10));
      watch.stop();
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('an open host is not pinned by its shared context', () async {
      final context = ZfaContext.root();
      // The run is over (closed), so the only thing left that could pin the
      // host is its cancellation registration on the shared context.
      final weak = await _spawnCloseAndDropHost(context);
      final collection = await _collect(weak);
      if (!collection.gcRan) {
        markTestSkipped('GC did not run — inconclusive, not a leak');
      } else {
        expect(collection.targetCleared, isTrue);
      }
      context.cancellation.cancel('test done');
    });
  });

  group('pi context bridge leak regressions', () {
    test('a disposed adapter is not pinned by its shared context', () async {
      final context = ZfaContext.root();
      final weak = _disposeAndDropAdapter(context);
      final collection = await _collect(weak);
      if (!collection.gcRan) {
        markTestSkipped('GC did not run — inconclusive, not a leak');
      } else {
        expect(collection.targetCleared, isTrue);
      }
      context.cancellation.cancel('test done');
    });
  });

  group('AgentSessionDocumentController leak regressions', () {
    test('a disposed controller retains no signal island', () async {
      final store = ZfaStore(
        registry: ZfaTypeRegistry([
          AgentSessionDocument.descriptor,
          ToolExecutionRecord.descriptor,
        ]),
      );
      addTearDown(store.dispose);
      final weak = _buildDisposedController(store);
      final collection = await _collect(weak);
      if (!collection.gcRan) {
        markTestSkipped('GC did not run — inconclusive, not a leak');
      } else {
        expect(collection.targetCleared, isTrue);
      }
    });
  });
}

/// Spawns a host on [context], closes it and returns only a weak reference,
/// so no strong reference survives this frame.
Future<WeakReference<AgentIsolateHost>> _spawnCloseAndDropHost(
  ZfaContext context,
) async {
  final host = await AgentIsolateHost.spawn(
    store: _store(),
    context: context,
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'model',
    providerId: 'provider',
    entryPoint: _readyThenIgnore,
    spawner: _inProcessSpawner(),
    shutdownTimeout: const Duration(milliseconds: 100),
  );
  await host.close();
  return WeakReference<AgentIsolateHost>(host);
}

/// Builds an adapter on [context], disposes it and returns only a weak
/// reference, so no strong reference survives this frame.
WeakReference<PiContextAdapter> _disposeAndDropAdapter(ZfaContext context) {
  final adapter = PiContextAdapter(context: context);
  adapter.dispose();
  return WeakReference<PiContextAdapter>(adapter);
}

/// Builds a controller, disposes it and returns only a weak reference to its
/// state signal, so no strong reference survives this frame.
WeakReference<Object> _buildDisposedController(ZfaStore store) {
  final bridge = PiToolWireBridge(sessionId: _sessionId);
  final agent = Agent(
    model: const Model(
      provider: 'test-provider',
      modelId: 'test-model',
      contextWindow: 1000,
    ),
    loopStreamFn:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          yield MessageEnd(
            message: AssistantMessage(id: 'm1', content: [TextBlock('Hello')]),
          );
        },
  );
  final controller = AgentSessionDocumentController(
    AgentSessionDocumentUiState.fromTrusted(
      activeSlice: AsyncSlice<AgentSessionDocument>.idle(),
      approvalSlice: AsyncSlice<void>.idle(),
      submitSlice: AsyncSlice<void>.idle(),
    ),
    PromptAgentUseCase(store: store, agent: agent, workingDirectory: '/work'),
    ApproveToolUseCase(bridge: bridge),
    RejectToolUseCase(bridge: bridge),
  );
  final weak = WeakReference<Object>(controller.state);
  controller.dispose();
  return weak;
}
