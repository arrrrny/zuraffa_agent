// Real-provider e2e: the package's runtime services around a live pi agent.
//
// Covers the isolate host/worker split, the supervised WAL turn, the daemon's
// authenticated attach + patch fan-out, and the CLI, with the SUBQ endpoint
// behind the turns. Offline-only paths (auth refusals, usage errors, the
// session lock) run without credentials.
//
// Needs SUBQ credentials for the live turns; runs only in the integration
// lane: dart test -P integration test/e2e
@Tags(['integration'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../bin/zfa_agent.dart' as cli;
import 'support/subq_e2e.dart';

/// Attaches a control-role client: the only role allowed to send mutating
/// command frames. A control client receives no patch stream, so the session
/// decoder is a harmless placeholder.
Future<AgentDaemonClient<AgentSessionDocument>> _attachControl({
  required String host,
  required int port,
  required String token,
}) => AgentDaemonClient.connect<AgentSessionDocument>(
  host: host,
  port: port,
  token: token,
  entity: AgentDaemonEntity.control,
  decoder: decodeAgentSessionPatch,
  emptyPatch: AgentSessionDocumentPatch.new,
);

void main() {
  final subq = resolveSubqE2eConfig();
  final skip = subq == null
      ? 'SUBQ credentials are not available (SUBQ_API_KEY or '
            '~/.kimi-code/config.toml)'
      : null;

  group('isolate host/worker split', () {
    test(
      'a real turn runs through the split and projects to the host',
      () async {
        final uiStore = _store();
        final workerStore = _store();
        final worker = AgentIsolateWorker(
          agent: subq!.newAgent(),
          store: workerStore,
          sessionId: 'iso-s1',
          workingDirectory: '/work',
          modelId: subq.modelId,
          providerId: 'SUBQ',
        );
        final host = await AgentIsolateHost.spawn(
          store: uiStore,
          context: ZfaContext.root(),
          sessionId: 'iso-s1',
          workingDirectory: '/work',
          modelId: subq.modelId,
          providerId: 'SUBQ',
          entryPoint: worker.start,
          spawner: _inProcessSpawner,
        );

        await host.prompt('Reply with exactly: ISOLATE');

        final document = uiStore.read(
          AgentSessionDocument.descriptor,
          'iso-s1',
        );
        expect(document, isNotNull);
        expect(document!.turnCount, greaterThanOrEqualTo(1));
        expect(document.inputTokens, greaterThan(0));
        expect(document.outputTokens, greaterThan(0));

        await host.close();
      },
      skip: skip,
    );
  });

  group('supervised WAL turn', () {
    test(
      'a crash is journaled, recovered, and the next turn commits',
      () async {
        final store = _store();
        const sessionId = 'sup-s1';
        store.upsert(
          AgentSessionDocument.descriptor,
          _seedDocument(sessionId, subq!.modelId),
        );
        final agent = subq.newAgent();
        final worker = AgentIsolateWorker(
          agent: agent,
          store: store,
          sessionId: sessionId,
          workingDirectory: '/work',
          modelId: subq.modelId,
          providerId: 'SUBQ',
        );
        var crash = true;
        final runner = AgentSupervisorRunner(
          worker: worker,
          store: store,
          sessionId: sessionId,
          runTurn: (input) async {
            if (crash) {
              crash = false;
              throw StateError('injected crash before the turn');
            }
            await agent.prompt('$input');
          },
        );

        await expectLater(
          runner.run('Reply with exactly: SUPERVISOR'),
          throwsA(anything),
        );
        expect(runner.crashCount, 1);
        expect(
          store
              .read(AgentSessionDocument.descriptor, sessionId)
              ?.supervisorCrashCount,
          1,
        );

        await runner.run('Reply with exactly: SUPERVISOR');
        expect(runner.crashCount, 0);
        expect(
          store
              .read(AgentSessionDocument.descriptor, sessionId)
              ?.supervisorCrashCount,
          0,
        );
        final records = await runner.journal.readAll();
        expect(
          records.where((record) => record.status == ZfaWalStatus.committed),
          isNotEmpty,
          reason: 'the successful turn was never committed to the WAL',
        );
        expect(
          agent.state.messages.whereType<AssistantMessage>().last.text,
          contains('SUPERVISOR'),
        );
      },
      skip: skip,
    );
  });

  group('daemon', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('zfa-e2e-daemon-');
    });
    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('a real turn is served to an attached client', () async {
      final server = AgentDaemonServer(
        agent: subq!.newAgent(),
        sessionId: 'daemon-e2e',
        authToken: 'e2e-token',
        workingDirectory: tempDir.path,
        modelId: subq.modelId,
        providerId: 'SUBQ',
        lockDirectory: tempDir.path,
      );
      await server.start();
      addTearDown(server.stop);

      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: server.boundPort,
        token: 'e2e-token',
      );
      await client.ready;
      expect(client.protocol, agentDaemonProtocolVersion);
      // Starting a turn mutates the agent: control-role work, while the
      // session client above observes the projected patches.
      final control = await _attachControl(
        host: '127.0.0.1',
        port: server.boundPort,
        token: 'e2e-token',
      );
      await control.ready;
      addTearDown(control.close);

      final changedPaths = <String>{};
      final subscription = client.patches.listen(
        (patch) => changedPaths.addAll(patch.changedPaths),
      );
      control.prompt('Reply with exactly: DAEMON');
      await waitUntil(
        () => changedPaths.contains('/turnCount'),
        timeout: const Duration(seconds: 90),
        reason: 'the daemon never broadcast a turn projection',
      );
      await subscription.cancel();
      await client.close();
    }, skip: skip);

    test('a wrong token is refused', () async {
      final server = AgentDaemonServer(
        agent: _offlineAgent(),
        sessionId: 'daemon-auth',
        authToken: 'right-token',
        lockDirectory: tempDir.path,
      );
      await server.start();
      addTearDown(server.stop);

      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: server.boundPort,
        token: 'wrong-token',
      );
      await expectLater(client.ready, throwsA(isA<AgentDaemonException>()));
      await client.close();
    });

    test('a protocol mismatch is refused', () async {
      final server = AgentDaemonServer(
        agent: _offlineAgent(),
        sessionId: 'daemon-drift',
        authToken: 'token',
        lockDirectory: tempDir.path,
      );
      await server.start();
      addTearDown(server.stop);

      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: server.boundPort,
        token: 'token',
        protocol: 999,
      );
      // protocol is overridable only to prove the daemon refuses a mismatch.
      await expectLater(client.ready, throwsA(isA<AgentDaemonException>()));
      await client.close();
    });
  });

  group('CLI', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('zfa-e2e-cli-');
    });
    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('run drives a real turn through an injected agent', () async {
      final out = StringBuffer();
      final code = await cli.runZfaAgentCli(
        ['run', '--prompt', 'Reply with exactly: CLI', '--session', 'cli-e2e'],
        host: cli.ZfaAgentCliHost(
          agentFactory: (_) => subq!.newAgent(),
          out: out.write,
          err: out.write,
          lockDirectory: tempDir.path,
        ),
      );

      expect(code, 0);
      expect(out.toString(), contains('CLI'));
    }, skip: skip);

    test('a second run on a locked session exits 4', () async {
      final lock = await AgentSessionLock.acquire(
        'locked-session',
        directory: tempDir.path,
      );
      addTearDown(lock.release);
      final err = StringBuffer();
      final code = await cli.runZfaAgentCli(
        ['run', '--prompt', 'x', '--session', 'locked-session'],
        host: cli.ZfaAgentCliHost(
          agentFactory: (_) => throw StateError('must not build an agent'),
          err: err.write,
          lockDirectory: tempDir.path,
        ),
      );

      expect(code, 4);
      expect(err.toString(), contains('locked-session'));
    });

    test('usage errors exit 2', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final host = cli.ZfaAgentCliHost(out: out.write, err: err.write);

      expect(await cli.runZfaAgentCli(['run'], host: host), 2);
      expect(err.toString(), contains('run requires --prompt'));
      expect(await cli.runZfaAgentCli(['nope'], host: host), 2);
      expect(err.toString(), contains('unknown command'));
    });

    test('version and help exit 0', () async {
      final out = StringBuffer();
      final host = cli.ZfaAgentCliHost(out: out.write, err: out.write);

      expect(await cli.runZfaAgentCli(['version'], host: host), 0);
      expect(out.toString(), contains('zrf '));
      expect(await cli.runZfaAgentCli(['--help'], host: host), 0);
      expect(out.toString(), contains('Usage: zrf'));
    });
  });
}

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

AgentSessionDocument _seedDocument(String sessionId, String modelId) =>
    AgentSessionDocument.fromTrusted(
      sessionId: sessionId,
      workingDirectory: '/work',
      modelId: modelId,
      providerId: 'SUBQ',
      runPhase: const AgentRunPhaseIdle(),
      turnCount: 0,
      inputTokens: 0,
      outputTokens: 0,
      cacheReadTokens: 0,
      totalCostUsd: 0,
      supervisorCrashCount: 0,
    );

/// An agent that never reaches a provider (auth/usage paths only).
Agent _offlineAgent() => Agent(
  model: const Model(
    provider: 'test',
    modelId: 'test-model',
    contextWindow: 4096,
  ),
);

Future<Isolate?> _inProcessSpawner(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) async {
  entryPoint(bootstrap);
  return null;
}
