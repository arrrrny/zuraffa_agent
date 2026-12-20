// CLI + daemon proofs (ZAG-015, issue #221).
//
// The daemon hosts one live agent session, authenticates and versions every
// control connection, and fans projected AgentSessionDocument patches out to
// attached clients through the kernel's SocketZfaLink wire format.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import '../../bin/zfa_agent.dart' as cli;

const _sessionId = 's1';
const _token = 'daemon-secret-token';

/// Attaches a control-role client: the only role allowed to send mutating
/// command frames. A control client receives no patch stream, so the session
/// decoder is a harmless placeholder.
Future<AgentDaemonClient<AgentSessionDocument>> _attachControl({
  required String host,
  required int port,
  required String token,
  String? clientId,
}) => AgentDaemonClient.connect<AgentSessionDocument>(
  host: host,
  port: port,
  token: token,
  entity: AgentDaemonEntity.control,
  decoder: decodeAgentSessionPatch,
  emptyPatch: AgentSessionDocumentPatch.new,
  clientId: clientId,
);

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

AgentSessionDocument _seedDocument() => AgentSessionDocument.fromTrusted(
  sessionId: _sessionId,
  workingDirectory: '/work',
  modelId: 'test-model',
  providerId: 'test-provider',
  runPhase: const AgentRunPhaseIdle(),
  turnCount: 0,
  inputTokens: 0,
  outputTokens: 0,
  cacheReadTokens: 0,
  totalCostUsd: 0,
  supervisorCrashCount: 0,
);

/// A pi agent whose event stream the test drives by hand.
final class _AgentRig {
  final StreamController<AgentEvent> events = StreamController<AgentEvent>();
  late final _RecordingAgent agent = _RecordingAgent(
    streamFn: (context, config) => events.stream,
  );

  void text(String value) {
    events.add(
      MessageUpdate(message: AssistantMessage(content: [TextBlock(value)])),
    );
  }

  Future<void> dispose() async {
    // A single-subscription controller with no listener never drains its done
    // event, so awaiting close() here would hang tests that never prompted.
    if (!events.isClosed) unawaited(events.close());
  }
}

/// The text a command carried: the daemon forwards [UserMessage.text] frames.
String _textOf(AgentMessage message) => (message as UserMessage).content
    .whereType<TextBlock>()
    .map((block) => block.text)
    .join();

/// An [Agent] that records the commands the daemon forwards to it.
final class _RecordingAgent extends Agent {
  _RecordingAgent({required super.streamFn});

  final List<AgentMessage> steered = <AgentMessage>[];
  final List<AgentMessage> followedUp = <AgentMessage>[];
  int aborts = 0;

  @override
  void steer(AgentMessage message) {
    steered.add(message);
    super.steer(message);
  }

  @override
  void followUp(AgentMessage message) {
    followedUp.add(message);
    super.followUp(message);
  }

  @override
  void abort() {
    aborts++;
    super.abort();
  }
}

/// An agent whose turn fails, proving the CLI maps a run failure to exit 1.
final class _ThrowingAgent extends Agent {
  _ThrowingAgent()
    : super(streamFn: (context, config) => const Stream<AgentEvent>.empty());

  @override
  Future<void> prompt(dynamic input) async {
    throw StateError('provider exploded');
  }
}

/// An agent whose turn ends only when the CLI aborts it, recording the abort.
final class _CancellableAgent extends Agent {
  _CancellableAgent()
    : super(streamFn: (context, config) => const Stream<AgentEvent>.empty());

  final Completer<void> prompted = Completer<void>();
  final Completer<void> stopped = Completer<void>();
  int aborts = 0;

  @override
  void abort() {
    aborts++;
    if (!stopped.isCompleted) stopped.complete();
    super.abort();
  }

  @override
  Future<void> prompt(dynamic input) {
    if (!prompted.isCompleted) prompted.complete();
    return stopped.future;
  }
}

/// Applies a client's patch stream to a replica store.
final class _Replica {
  _Replica(this.store);

  final ZfaStore store;
  final List<AgentSessionDocumentPatch> patches = <AgentSessionDocumentPatch>[];

  void apply(ZorphyPatch<AgentSessionDocument> patch) {
    if (patch.isEmpty) return;
    patches.add(patch as AgentSessionDocumentPatch);
    store.patch(AgentSessionDocument.descriptor, _sessionId, patch);
  }

  AgentSessionDocument? get document =>
      store.read(AgentSessionDocument.descriptor, _sessionId);
}

Future<void> _waitFor(bool Function() condition, {String? reason}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(reason ?? 'condition not reached');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('issue-221-test-');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('CLI', () {
    test('usage errors exit 2 and --help exits 0', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final host = cli.ZfaAgentCliHost(out: out.write, err: err.write);

      expect(
        await cli.runZfaAgentCli(<String>['run'], host: host),
        ZfaAgentExitCodes.usage,
      );
      expect(
        await cli.runZfaAgentCli(<String>['bogus'], host: host),
        ZfaAgentExitCodes.usage,
      );
      expect(
        await cli.runZfaAgentCli(<String>['--help'], host: host),
        ZfaAgentExitCodes.success,
      );
      expect(out.toString(), contains('Usage: zrf'));
      expect(err.toString(), contains('run requires --prompt'));
    });

    test('run --prompt drives one turn and prints the reply', () async {
      final rig = _AgentRig();
      addTearDown(rig.dispose);
      final out = StringBuffer();
      final host = cli.ZfaAgentCliHost(
        agentFactory: (_) => rig.agent,
        out: out.write,
        lockDirectory: tempDir.path,
      );

      final run = cli.runZfaAgentCli(<String>[
        'run',
        '--prompt',
        'hello',
        '--session',
        'single-shot',
      ], host: host);
      await pumpEventQueue();
      rig.text('Hel');
      await pumpEventQueue();
      rig.text('Hello');
      await pumpEventQueue();
      await rig.events.close();

      expect(await run, ZfaAgentExitCodes.success);
      expect(out.toString(), contains('Hello'));
    });

    test('a failing agent turn exits 1', () async {
      final err = StringBuffer();
      final host = cli.ZfaAgentCliHost(
        agentFactory: (_) => _ThrowingAgent(),
        err: err.write,
        lockDirectory: tempDir.path,
      );

      expect(
        await cli.runZfaAgentCli(<String>[
          'run',
          '--prompt',
          'hello',
          '--session',
          'failing',
        ], host: host),
        ZfaAgentExitCodes.failure,
      );
      expect(err.toString(), contains('provider exploded'));
    });

    test('serve refuses a non-loopback bind without --allow-remote', () async {
      final err = StringBuffer();
      final host = cli.ZfaAgentCliHost(
        agentFactory: (_) => throw StateError('must not build an agent'),
        err: err.write,
      );

      expect(
        await cli.runZfaAgentCli(<String>[
          'serve',
          '--token',
          't',
          '--host',
          '0.0.0.0',
        ], host: host),
        ZfaAgentExitCodes.usage,
      );
      expect(err.toString(), contains('cleartext'));
    });

    test('a locked session exits 4', () async {
      final lock = await AgentSessionLock.acquire(
        'locked-session',
        directory: tempDir.path,
      );
      addTearDown(lock.release);
      final host = cli.ZfaAgentCliHost(
        agentFactory: (_) => throw StateError('must not build an agent'),
        lockDirectory: tempDir.path,
      );

      expect(
        await cli.runZfaAgentCli(<String>[
          'run',
          '--prompt',
          'hello',
          '--session',
          'locked-session',
        ], host: host),
        ZfaAgentExitCodes.sessionLock,
      );
    });
  });

  group('CLI flag validation', () {
    Future<List<Object>> invoke(List<String> args) async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await cli.runZfaAgentCli(
        args,
        host: cli.ZfaAgentCliHost(
          agentFactory: (_) => throw StateError('must not build an agent'),
          out: out.write,
          err: err.write,
          lockDirectory: tempDir.path,
        ),
      );
      return <Object>[code, out.toString(), err.toString()];
    }

    test('an unknown flag is a usage error, per subcommand', () async {
      for (final args in <List<String>>[
        <String>['run', '--prompt', 'hello', '--propmt', 'typo'],
        <String>['serve', '--token', 't', '--count', '1'],
        <String>['attach', '--port', '1', '--prompt', 'hello'],
        <String>['--bogus=x'],
      ]) {
        final result = await invoke(args);
        expect(result[0], ZfaAgentExitCodes.usage, reason: '$args');
        expect(result[2], contains('unknown flag'), reason: '$args');
      }
    });

    test('--allow-remote=false keeps the remote bind refused', () async {
      final result = await invoke(<String>[
        'serve',
        '--token',
        't',
        '--host',
        '0.0.0.0',
        '--allow-remote=false',
      ]);
      expect(result[0], ZfaAgentExitCodes.usage);
      expect(result[2], contains('cleartext'));
    });

    test('--allow-remote false (space form) is not read as true', () async {
      final result = await invoke(<String>[
        'serve',
        '--token',
        't',
        '--host',
        '0.0.0.0',
        '--allow-remote',
        'false',
      ]);
      expect(result[0], ZfaAgentExitCodes.usage);
      expect(result[2], contains('cleartext'));
    });

    test('--h is the boolean short form of --help', () async {
      final result = await invoke(<String>['--h']);
      expect(result[0], ZfaAgentExitCodes.success);
      expect(result[1], contains('Usage: zrf'));
    });

    test('a non-boolean --allow-remote value is a usage error', () async {
      final result = await invoke(<String>[
        'serve',
        '--token',
        't',
        '--allow-remote=maybe',
      ]);
      expect(result[0], ZfaAgentExitCodes.usage);
      expect(result[2], contains('expects true or false'));
    });

    test('integer flags validate their range', () async {
      for (final (args, message) in <(List<String>, String)>[
        (<String>['serve', '--token', 't', '--port', '65536'], '--port'),
        (<String>['serve', '--token', 't', '--port', '-1'], '--port'),
        (
          <String>['serve', '--token', 't', '--max-clients', '0'],
          '--max-clients',
        ),
        (<String>['attach', '--port', '1', '--count', '0'], '--count'),
        (<String>['attach', '--port', '65536'], '--port'),
        // Port 0 is bind-only: an attach client cannot target it.
        (
          <String>['attach', '--port', '0', '--token', 't'],
          '--port must be at least 1',
        ),
      ]) {
        final result = await invoke(args);
        expect(result[0], ZfaAgentExitCodes.usage, reason: '$args');
        expect(result[2], contains(message), reason: '$args');
      }
    });

    test('a shutdown request aborts the run and releases the lock', () async {
      final shutdown = Completer<void>();
      final agent = _CancellableAgent();
      final host = cli.ZfaAgentCliHost(
        agentFactory: (_) => agent,
        shutdownSignal: () => shutdown.future,
        lockDirectory: tempDir.path,
      );
      final run = cli.runZfaAgentCli(<String>[
        'run',
        '--prompt',
        'long',
        '--session',
        'cancel-me',
      ], host: host);
      await agent.prompted.future;

      // The session lock is held while the run is in flight.
      await expectLater(
        AgentSessionLock.acquire('cancel-me', directory: tempDir.path),
        throwsA(isA<AgentSessionLockException>()),
      );

      shutdown.complete();
      // An interrupted run did not complete: it reports the cancelled status.
      expect(await run, ZfaAgentExitCodes.cancelled);
      expect(agent.aborts, 1);

      final released = await AgentSessionLock.acquire(
        'cancel-me',
        directory: tempDir.path,
      );
      await released.release();
    });
  });

  group('shutdown signals', () {
    test('SIGTERM is watched only where the platform delivers it', () {
      expect(cli.shutdownSignals(isWindows: true), <ProcessSignal>[
        ProcessSignal.sigint,
      ]);
      expect(cli.shutdownSignals(isWindows: false), <ProcessSignal>[
        ProcessSignal.sigint,
        ProcessSignal.sigterm,
      ]);
    });

    test('a completed run lets the process exit', () async {
      // The default watcher opens signal subscriptions; main returning with
      // them still live keeps the isolate alive. The fixture runs a turn
      // that completes at once and returns from main, so only the process
      // exit tells the watcher was cancelled.
      final process = await Process.start(Platform.resolvedExecutable, <String>[
        'run',
        'test/cli/run_exit_fixture.dart',
      ]);
      final stdoutText = process.stdout.transform(utf8.decoder).join();
      final stderrText = process.stderr.transform(utf8.decoder).join();
      final code = await process.exitCode.timeout(
        const Duration(minutes: 2),
        onTimeout: () {
          process.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
      expect(
        code,
        0,
        reason:
            'a completed run must let the process exit\n'
            'stdout: ${await stdoutText}\n'
            'stderr: ${await stderrText}',
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('modelFromEnvironment', () {
    test('reads the model descriptor from ZFA_AGENT_*', () {
      final model = cli.modelFromEnvironment(<String, String>{
        'ZFA_AGENT_MODEL_PROVIDER': 'subq',
        'ZFA_AGENT_MODEL_ID': 'savant-1.4',
        'ZFA_AGENT_BASE_URL': 'https://api.subq.ai/v1',
        'ZFA_AGENT_CONTEXT_WINDOW': '4194304',
        'ZFA_AGENT_SUPPORTS_VISION': 'true',
        'ZFA_AGENT_SUPPORTS_THINKING': 'true',
        'ZFA_AGENT_SUPPORTS_TOOLS': 'false',
      });

      expect(model.provider, 'subq');
      expect(model.modelId, 'savant-1.4');
      expect(model.baseUrl, 'https://api.subq.ai/v1');
      expect(model.contextWindow, 4194304);
      expect(model.supportsVision, isTrue);
      expect(model.supportsThinking, isTrue);
      expect(model.supportsTools, isFalse);
    });

    test('unset descriptor variables keep pi\'s defaults', () {
      final model = cli.modelFromEnvironment(<String, String>{
        'ZFA_AGENT_MODEL_ID': 'savant-1.4',
        'ZFA_AGENT_BASE_URL': '',
      });

      expect(model.provider, 'openai');
      expect(model.baseUrl, isNull);
      expect(model.contextWindow, 128000);
      expect(model.supportsVision, isFalse);
      expect(model.supportsThinking, isFalse);
      expect(model.supportsTools, isTrue);
    });

    test('a missing model id is a usage error', () {
      expect(
        () => cli.modelFromEnvironment(<String, String>{}),
        throwsA(isA<cli.ZfaAgentUsageException>()),
      );
    });

    test('a non-boolean capability is a usage error', () {
      expect(
        () => cli.modelFromEnvironment(<String, String>{
          'ZFA_AGENT_MODEL_ID': 'savant-1.4',
          'ZFA_AGENT_SUPPORTS_VISION': 'maybe',
        }),
        throwsA(isA<cli.ZfaAgentUsageException>()),
      );
    });

    test('a malformed context window is a usage error', () {
      for (final raw in <String>['128k', '4_194_304', '0', '-1']) {
        expect(
          () => cli.modelFromEnvironment(<String, String>{
            'ZFA_AGENT_MODEL_ID': 'savant-1.4',
            'ZFA_AGENT_CONTEXT_WINDOW': raw,
          }),
          throwsA(isA<cli.ZfaAgentUsageException>()),
          reason: 'ZFA_AGENT_CONTEXT_WINDOW="$raw"',
        );
      }
    });

    test('an empty capability keeps the default', () {
      final model = cli.modelFromEnvironment(<String, String>{
        'ZFA_AGENT_MODEL_ID': 'savant-1.4',
        'ZFA_AGENT_SUPPORTS_VISION': '',
        'ZFA_AGENT_SUPPORTS_TOOLS': '',
      });

      expect(model.supportsVision, isFalse);
      expect(model.supportsTools, isTrue);
    });
  });

  group('daemon', () {
    late _AgentRig rig;
    late AgentDaemonServer daemon;
    late List<String> logs;

    setUp(() async {
      rig = _AgentRig();
      logs = <String>[];
      daemon = AgentDaemonServer(
        agent: rig.agent,
        sessionId: _sessionId,
        authToken: _token,
        workingDirectory: '/work',
        modelId: 'test-model',
        providerId: 'test-provider',
        lockDirectory: tempDir.path,
        log: logs.add,
        // Broadcast frames synchronously so the test observes each patch.
        scheduler: (delay, onFrame) {
          onFrame();
          return () {};
        },
      );
      await daemon.start();
    });

    tearDown(() async {
      await daemon.stop();
      await rig.dispose();
    });

    Future<_Replica> attach({String? clientId}) async {
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: _token,
        clientId: clientId,
      );
      await client.ready;
      final replica = _Replica(_store())
        ..store.upsert(AgentSessionDocument.descriptor, _seedDocument());
      client.patches.listen(replica.apply);
      addTearDown(client.close);
      return replica;
    }

    test('a secondary client observes live AgentSessionDocumentPatch '
        'updates over SocketZfaLink', () async {
      final first = await attach(clientId: 'first');
      final second = await attach(clientId: 'second');

      unawaited(daemon.prompt('go').then((_) {}, onError: (Object _) {}));
      await _waitFor(() => rig.agent.isRunning, reason: 'the run should start');
      rig.text('Hel');
      await pumpEventQueue();
      await _waitFor(
        () =>
            first.document?.runPhase is AgentRunPhaseStreaming &&
            second.document?.runPhase is AgentRunPhaseStreaming,
        reason: 'both replicas should project the streaming update',
      );
      rig.text('Hello');
      await pumpEventQueue();

      await _waitFor(
        () =>
            first.document?.runPhase is AgentRunPhaseStreaming &&
            (first.document!.runPhase as AgentRunPhaseStreaming)
                    .streamingText ==
                'Hello' &&
            (second.document!.runPhase as AgentRunPhaseStreaming)
                    .streamingText ==
                'Hello',
        reason: 'both replicas should converge on the latest text',
      );
      expect(first.patches, isNotEmpty);
      expect(second.patches, isNotEmpty);
    });

    test('a late client receives a snapshot of the current session', () async {
      unawaited(daemon.prompt('go').then((_) {}, onError: (Object _) {}));
      await _waitFor(() => rig.agent.isRunning, reason: 'the run should start');
      rig.text('early text');
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final lateClient = await attach(clientId: 'late');
      await _waitFor(
        () => lateClient.document?.runPhase is AgentRunPhaseStreaming,
        reason: 'the snapshot patch should land on the late replica',
      );
      expect(
        (lateClient.document!.runPhase as AgentRunPhaseStreaming).streamingText,
        'early text',
      );
    });

    test('a duplicate client id replaces the old connection', () async {
      final original = await attach(clientId: 'dup');
      final replacement = await attach(clientId: 'dup');

      unawaited(daemon.prompt('go').then((_) {}, onError: (Object _) {}));
      await _waitFor(() => rig.agent.isRunning, reason: 'the run should start');
      rig.text('after reconnect');
      await pumpEventQueue();

      await _waitFor(
        () =>
            replacement.document?.runPhase is AgentRunPhaseStreaming &&
            (replacement.document!.runPhase as AgentRunPhaseStreaming)
                    .streamingText ==
                'after reconnect',
      );
      // The old connection was closed by the daemon: nothing reaches it.
      expect(original.patches, isEmpty);
    });

    test('a client reconnects with the same id and keeps receiving', () async {
      final first = await attach(clientId: 'reconnect');
      await _waitFor(() => daemon.clientCount == 1);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final second = await attach(clientId: 'reconnect');
      unawaited(daemon.prompt('go').then((_) {}, onError: (Object _) {}));
      await _waitFor(() => rig.agent.isRunning, reason: 'the run should start');
      rig.text('after reconnect');

      await _waitFor(
        () =>
            second.document?.runPhase is AgentRunPhaseStreaming &&
            (second.document!.runPhase as AgentRunPhaseStreaming)
                    .streamingText ==
                'after reconnect',
      );
      expect(first.patches, isEmpty);
    });

    test('a wrong token is refused', () async {
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: 'wrong-token',
      );
      await expectLater(
        client.ready,
        throwsA(
          isA<AgentDaemonException>().having(
            (error) => error.code,
            'code',
            'unauthorized',
          ),
        ),
      );
      expect(client.error?.code, 'unauthorized');
      await client.close();
      expect(daemon.clientCount, 0);
    });

    test(
      'a tool client attaches and a control client drives the running agent',
      () async {
        final toolClient = await AgentDaemonClient.attachTool(
          host: '127.0.0.1',
          port: daemon.boundPort,
          token: _token,
        );
        await toolClient.ready;
        // Mutating command frames are control-only; the tool attach stays
        // covered as the observer role it is.
        final controlClient = await _attachControl(
          host: '127.0.0.1',
          port: daemon.boundPort,
          token: _token,
        );
        await controlClient.ready;
        await _waitFor(() => daemon.clientCount == 2);

        // A run must be in progress: with no turn active the agent may
        // legitimately drop steer/follow-up/abort frames, so attach+detach
        // alone would pass even if the frames went nowhere.
        unawaited(daemon.prompt('go').then((_) {}, onError: (Object _) {}));
        await _waitFor(
          () => rig.agent.isRunning,
          reason: 'the run should start',
        );

        controlClient.steer('go left');
        controlClient.followUp('then right');
        controlClient.abort('operator stop');

        await _waitFor(
          () =>
              rig.agent.steered.length == 1 &&
              rig.agent.followedUp.length == 1 &&
              rig.agent.aborts == 1,
          reason: 'every command frame should reach the agent',
        );
        expect(_textOf(rig.agent.steered.single), 'go left');
        expect(_textOf(rig.agent.followedUp.single), 'then right');

        // The aborted turn ends at the next event boundary; the hand-driven
        // stream is the event source, so close it to let the run settle
        // (pi clears its abort signal only when the run loop exits).
        await rig.events.close();

        await toolClient.close();
        await controlClient.close();
        await _waitFor(() => daemon.clientCount == 0);
      },
    );

    test('a protocol mismatch is refused with protocol_mismatch', () async {
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: _token,
        protocol: 999,
      );
      await expectLater(
        client.ready,
        throwsA(
          isA<AgentDaemonException>()
              .having((error) => error.code, 'code', 'protocol_mismatch')
              .having(
                (error) => error.message,
                'detail',
                contains('server=$agentDaemonProtocolVersion'),
              ),
        ),
      );
      await client.close();
    });

    test('logs never contain the daemon token', () async {
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: _token,
      );
      await client.ready;
      // A rejected hello carrying the token must not leak it either.
      final rejected = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: '$_token-wrong',
        protocol: 999,
      );
      await rejected.ready.then((_) {}, onError: (Object _) {});
      await client.close();
      await rejected.close();
      expect(logs, isNotEmpty);
      expect(logs.join('\n'), isNot(contains(_token)));
    });

    test('shutdown releases the port, the lock and the clients', () async {
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: daemon.boundPort,
        token: _token,
      );
      await client.ready;
      final port = daemon.boundPort;

      await daemon.stop();
      await daemon.done;

      await expectLater(
        Socket.connect('127.0.0.1', port),
        throwsA(isA<SocketException>()),
      );
      // The session lock was released: the same session acquires again.
      final lock = await AgentSessionLock.acquire(
        _sessionId,
        directory: tempDir.path,
      );
      await lock.release();
      await client.close();
    });

    test('the session lock refuses a second daemon', () async {
      final second = AgentDaemonServer(
        agent: rig.agent,
        sessionId: _sessionId,
        authToken: _token,
        lockDirectory: tempDir.path,
      );
      await expectLater(
        second.start(),
        throwsA(isA<AgentSessionLockException>()),
      );
    });

    test(
      'attach ends when the daemon stops instead of waiting for a signal',
      () async {
        final out = StringBuffer();
        final attach = cli.runZfaAgentCli(
          <String>[
            'attach',
            '--port',
            '${daemon.boundPort}',
            '--token',
            _token,
          ],
          host: cli.ZfaAgentCliHost(
            out: out.write,
            shutdownSignal: () => Completer<void>().future,
          ),
        );
        await _waitFor(() => out.toString().contains('attached to'));
        await daemon.stop();
        expect(
          await attach.timeout(const Duration(seconds: 5)),
          ZfaAgentExitCodes.success,
        );
      },
    );

    test('pre-auth connections are bounded by maxClients', () async {
      final cappedRig = _AgentRig();
      addTearDown(cappedRig.dispose);
      final capped = AgentDaemonServer(
        agent: cappedRig.agent,
        sessionId: 'capped',
        authToken: _token,
        lockDirectory: tempDir.path,
        maxClients: 1,
      );
      await capped.start();
      addTearDown(capped.stop);

      final first = await Socket.connect('127.0.0.1', capped.boundPort);
      addTearDown(first.destroy);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      var closed = false;
      final second = await Socket.connect('127.0.0.1', capped.boundPort);
      addTearDown(second.destroy);
      second.listen(
        (_) {},
        onDone: () => closed = true,
        onError: (Object _) => closed = true,
      );
      await _waitFor(
        () => closed,
        reason: 'the excess pre-auth connection should be dropped',
      );
      expect(capped.clientCount, 0);
    });

    test(
      'an unauthenticated control connection cannot shut the daemon down',
      () async {
        final socket = await Socket.connect('127.0.0.1', daemon.boundPort);
        socket.add('${'{"type":"shutdown"}'}\n'.codeUnits);
        await socket.flush();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Still listening: the shutdown frame was refused before auth.
        final probe = await Socket.connect('127.0.0.1', daemon.boundPort);
        probe.destroy();
        await socket.close();
      },
    );

    test(
      'attach fails when the daemon dies before the welcome frame',
      () async {
        // A peer that accepts and then drops the connection without answering
        // must not leave `ready` (or the patch stream) pending forever.
        final raw = await ServerSocket.bind('127.0.0.1', 0);
        addTearDown(raw.close);
        raw.listen((socket) async {
          // Workaround for #315: destroying before the client's connect()
          // resolves surfaces the RST at Socket.connect. Waiting for the
          // hello guarantees the peer dies on the established socket.
          await socket.first;
          socket.destroy();
        });
        final client = await AgentDaemonClient.attachSession(
          host: '127.0.0.1',
          port: raw.port,
          token: _token,
        );
        addTearDown(client.close);
        await expectLater(
          client.ready,
          throwsA(
            isA<AgentDaemonException>().having(
              (error) => error.code,
              'code',
              // Workaround for #315: an RST reports connection_error, a FIN
              // connection_closed; both mean the peer died before welcome.
              anyOf('connection_closed', 'connection_error'),
            ),
          ),
        );
        // Workaround for #315: the reset also reaches patches as a raw
        // SocketException instead of a clean done.
        await expectLater(
          client.patches.handleError((Object error) {
            expect(error, isA<SocketException>());
          }),
          emitsDone,
        );
      },
    );

    test(
      'the patch stream ends when the daemon drops the connection',
      () async {
        final raw = await ServerSocket.bind('127.0.0.1', 0);
        addTearDown(raw.close);
        raw.listen((socket) async {
          socket.write(
            '{"type":"welcome","protocol":$agentDaemonProtocolVersion,'
            '"serverId":"raw"}\n',
          );
          await socket.flush();
          // Workaround for #315: destroying before the client's connect()
          // resolves surfaces the RST at Socket.connect. Waiting for the
          // hello guarantees the reset lands on the established socket.
          await socket.first;
          socket.destroy();
        });
        final client = await AgentDaemonClient.attachSession(
          host: '127.0.0.1',
          port: raw.port,
          token: _token,
        );
        addTearDown(client.close);
        await client.ready;
        // Workaround for #315: an RST surfaces as a raw SocketException on
        // patches instead of a clean done. Accept the reset until the client
        // normalizes the connection-death path.
        await expectLater(
          client.patches.handleError((Object error) {
            expect(error, isA<SocketException>());
          }),
          emitsDone,
        );
      },
    );

    // A peer that resets (RST) and one that closes (FIN) are the same event to
    // a caller: which one the OS reports is a race. These two tests pin each
    // path deterministically: the peer leaves the hello unread before closing
    // to force RST, or drains it first to force FIN.
    Future<AgentDaemonClient<AgentSessionDocument>> attachRaw({
      bool welcome = true,
      bool reset = true,
    }) async {
      final raw = await RawServerSocket.bind('127.0.0.1', 0);
      addTearDown(raw.close);
      raw.listen((socket) async {
        if (welcome) {
          socket.write(
            '{"type":"welcome","protocol":$agentDaemonProtocolVersion,'
                    '"serverId":"raw"}\n'
                .codeUnits,
          );
        }
        final hello = Completer<void>();
        late final StreamSubscription<RawSocketEvent> subscription;
        subscription = socket.listen((event) {
          if (event != RawSocketEvent.read || hello.isCompleted) return;
          if (reset) {
            // Consume one byte, leave the rest unread: close() then answers
            // with RST instead of an orderly FIN.
            socket.read(1);
            hello.complete();
          } else if ((socket.read() ?? const <int>[]).contains(10)) {
            hello.complete();
          }
        });
        await hello.future.timeout(const Duration(seconds: 5));
        await subscription.cancel();
        await socket.close();
      });
      final client = await AgentDaemonClient.attachSession(
        host: '127.0.0.1',
        port: raw.port,
        token: _token,
      );
      addTearDown(client.close);
      return client;
    }

    Future<List<String>> patchEvents(
      AgentDaemonClient<AgentSessionDocument> client,
    ) {
      final events = <String>[];
      final ended = Completer<List<String>>();
      client.patches.listen(
        (_) => events.add('patch'),
        onError: (Object error) => events.add('error: ${error.runtimeType}'),
        onDone: () {
          events.add('done');
          if (!ended.isCompleted) ended.complete(events);
        },
      );
      return ended.future.timeout(const Duration(seconds: 5));
    }

    test('a peer reset after the welcome ends the patch stream', () async {
      final client = await attachRaw();
      final events = patchEvents(client);
      await client.ready;
      expect(await events, ['done']);
    });

    test('a peer close after the welcome ends the patch stream', () async {
      final client = await attachRaw(reset: false);
      final events = patchEvents(client);
      await client.ready;
      expect(await events, ['done']);
    });

    test('a peer reset before the welcome fails ready with the typed '
        'exception', () async {
      final client = await attachRaw(welcome: false);
      await expectLater(
        client.ready,
        throwsA(
          isA<AgentDaemonException>().having(
            (error) => error.code,
            'code',
            'connection_closed',
          ),
        ),
      );
      await expectLater(client.patches, emitsDone);
    });
  });

  group('session lock', () {
    test('a concurrent acquire of the same session in one process is '
        'refused', () async {
      final outcomes = await Future.wait<Object?>([
        for (var i = 0; i < 2; i++)
          AgentSessionLock.acquire(
            'racy',
            directory: tempDir.path,
          ).then<Object?>((lock) => lock, onError: (Object error) => error),
      ]);
      final locks = outcomes.whereType<AgentSessionLock>().toList();
      final errors = outcomes.whereType<AgentSessionLockException>().toList();
      expect(locks, hasLength(1));
      expect(errors, hasLength(1));
      addTearDown(locks.single.release);
    });
  });

  group('CLI serve + attach', () {
    test('serve exposes the session and attach reads it back', () async {
      final rig = _AgentRig();
      addTearDown(rig.dispose);
      final shutdown = Completer<void>();
      final serveOut = StringBuffer();
      final serveHost = cli.ZfaAgentCliHost(
        agentFactory: (_) => rig.agent,
        out: serveOut.write,
        shutdownSignal: () => shutdown.future,
        lockDirectory: tempDir.path,
      );
      final serve = cli.runZfaAgentCli(<String>[
        'serve',
        '--session',
        'cli-serve',
        '--port',
        '0',
        '--token',
        _token,
      ], host: serveHost);

      await _waitFor(() => serveOut.toString().contains('listening on'));
      final line = serveOut.toString();
      final port = int.parse(
        RegExp(r'127\.0\.0\.1:(\d+)').firstMatch(line)!.group(1)!,
      );

      // A driver client starts the run the CLI attach client will observe.
      // Starting a run mutates the agent, which is control-role work.
      final driver = await _attachControl(
        host: '127.0.0.1',
        port: port,
        token: _token,
        clientId: 'driver',
      );
      await driver.ready;
      addTearDown(driver.close);

      // Attach before the run starts: an attached client first receives a
      // snapshot of the current document, so attaching mid-run makes the
      // patch count racy. A fresh attach sees exactly one live patch: the
      // streaming text.
      final attachOut = StringBuffer();
      final attachHost = cli.ZfaAgentCliHost(
        out: attachOut.write,
        shutdownSignal: () => Completer<void>().future,
      );
      final attach = cli.runZfaAgentCli(<String>[
        'attach',
        '--port',
        '$port',
        '--token',
        _token,
        '--count',
        '1',
      ], host: attachHost);
      await _waitFor(
        () => attachOut.toString().contains('attached to'),
        reason: 'the attach client should connect before the run starts',
      );

      driver.prompt('go');
      await _waitFor(
        () => rig.agent.isRunning,
        reason: 'the serve run should start',
      );
      rig.text('attached text');

      expect(await attach, ZfaAgentExitCodes.success);
      expect(attachOut.toString(), contains('attached to'));
      expect(attachOut.toString(), contains('streamingText'));

      shutdown.complete();
      await pumpEventQueue();
      await rig.events.close();
      expect(await serve, ZfaAgentExitCodes.success);
    });
  });
}
