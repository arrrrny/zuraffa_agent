/// REQ-17 — Daemon Server/Client & Session Lock (`runtime` 2/2)
/// (EXAMPLE_PLAN.md §4, `runtime` part 2: 10 symbols).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req17Title = 'Daemon Server/Client & Session Lock';

const _daemonModel = Model(
  provider: 'test',
  modelId: 'test-model',
  contextWindow: 4096,
);

Agent _offlineAgent() => Agent(model: _daemonModel);

/// A scripted agent so a prompt through the daemon produces broadcastable
/// session patches without any network.
Agent _scriptedAgent(MockPiProvider provider) => Agent(
  model: _daemonModel,
  streamFn: (context, config) =>
      turnLoop(context, config, streamFn: provider.call),
);

Future<void> runReq17() async {
  _exitCodesAndProtocolTypes();
  await _lineSplitter();
  await _sessionLock();
  await _daemonRoundTrip();
}

void _exitCodesAndProtocolTypes() {
  checkEquals(0, ZfaAgentExitCodes.success, 'success');
  checkEquals(1, ZfaAgentExitCodes.failure, 'failure');
  checkEquals(2, ZfaAgentExitCodes.usage, 'usage');
  checkEquals(3, ZfaAgentExitCodes.drift, 'drift');
  checkEquals(4, ZfaAgentExitCodes.sessionLock, 'sessionLock');
  checkEquals(130, ZfaAgentExitCodes.cancelled, 'cancelled');
  checkEquals(1, agentDaemonProtocolVersion, 'protocol version');
  checkEquals(
    const ['session', 'tool', 'control'],
    AgentDaemonEntity.values.map((entity) => entity.name).toList(),
    'entity kinds',
  );
  const error = AgentDaemonException('auth_failed', 'bad token');
  checkEquals('auth_failed', error.code, 'exception code');
  checkEquals('bad token', error.message, 'exception message');
  check('$error'.contains('auth_failed'), 'exception text carries the code');
  const frame = AgentDaemonFrameException('frame_too_large', 'too big');
  checkEquals('frame_too_large', frame.code, 'frame code');
  checkEquals('too big', frame.detail, 'frame detail');
  check('$frame'.contains('too big'), 'frame text carries the detail');
}

Future<void> _lineSplitter() async {
  // Fragmented UTF-8 with a multi-byte character split across chunks.
  final line = 'héllo wörld\n';
  final bytes = utf8.encode(line);
  final chunks = <List<int>>[
    bytes.sublist(0, 2),
    bytes.sublist(2, 4),
    bytes.sublist(4),
    utf8.encode('second\n'),
  ];
  final lines = await Stream<List<int>>.fromIterable(chunks)
      .transform(const AgentDaemonLineSplitter(1024))
      .toList();
  checkEquals(const ['héllo wörld', 'second'], lines, 'frames reassembled');

  // A trailing frame without a newline is delivered at stream end.
  final tail = await Stream<List<int>>.fromIterable([utf8.encode('a\nb')])
      .transform(const AgentDaemonLineSplitter(1024))
      .toList();
  checkEquals(const ['a', 'b'], tail, 'unterminated tail flushed');

  // Oversized frames are refused with a typed error.
  final tooLarge = await _splitterError(8, utf8.encode('${'x' * 20}\n'));
  checkEquals('frame_too_large', tooLarge.code, 'oversized code');

  // Invalid UTF-8 is refused with a typed error.
  final tooLarge2 = await _splitterError(1024, [0xff, 0xfe, 0x0a]);
  checkEquals('invalid_utf8', tooLarge2.code, 'invalid utf8 code');

  // Exactly at the limit is accepted.
  final atLimit = await Stream<List<int>>.fromIterable([
    ...utf8.encode('abcd\n').map((b) => [b]),
  ]).transform(const AgentDaemonLineSplitter(4)).toList();
  checkEquals(const ['abcd'], atLimit, 'limit bytes accepted');
}

Future<AgentDaemonFrameException> _splitterError(
  int maxBytes,
  List<int> bytes,
) async {
  Object? thrown;
  try {
    await Stream<List<int>>.fromIterable([bytes])
        .transform(AgentDaemonLineSplitter(maxBytes))
        .toList();
  } on Object catch (error) {
    thrown = error;
  }
  check(
    thrown is AgentDaemonFrameException,
    'expected an AgentDaemonFrameException, got $thrown',
  );
  return thrown as AgentDaemonFrameException;
}

Future<void> _sessionLock() async {
  await withTempDir('za_lock_', (dir) async {
    final lock = await AgentSessionLock.acquire(
      'session/with:unsafe chars',
      directory: dir.path,
    );
    // A second owner is refused with the holder recorded.
    final conflict = await expectThrows<AgentSessionLockException>(
      () => AgentSessionLock.acquire(
        'session/with:unsafe chars',
        directory: dir.path,
      ),
      because: 'a second owner',
    );
    // A same-process conflict is caught by the in-process guard, so no
    // holder is attached; holders are read from the lock file only when the
    // OS lock itself fails (a cross-process owner).
    check(conflict.holder == null, 'no holder for a same-process conflict');
    check(
      '$conflict'.contains('session/with:unsafe chars'),
      'names the session',
    );
    // A different session locks independently.
    final other = await AgentSessionLock.acquire('other', directory: dir.path);
    await other.release();
    await other.release();
    // Release frees the lock for the next owner; release is idempotent.
    await lock.release();
    await lock.release();
    final again = await AgentSessionLock.acquire(
      'session/with:unsafe chars',
      directory: dir.path,
    );
    await again.release();
    // Only lock files remain, named by the sanitised id.
    final files = dir.listSync().whereType<File>().toList();
    check(files.isNotEmpty, 'lock files live in the directory');
    check(
      files.every((file) => file.path.endsWith('.lock')),
      'lock files carry the .lock suffix',
    );
  });
}

Future<void> _daemonRoundTrip() async {
  await withTempDir('za_daemon_', (dir) async {
    final provider = MockPiProvider(
      turns: [
        MockTurn.text(
          'daemon reply',
          usage: const Usage(inputTokens: 3, outputTokens: 2),
        ),
      ],
    );
    final server = AgentDaemonServer(
      agent: _scriptedAgent(provider),
      sessionId: 'daemon-1',
      authToken: 'token',
      workingDirectory: dir.path,
      lockDirectory: dir.path,
      port: 0,
    );
    try {
      await server.start();
      final port = server.boundPort;
      check(port > 0, 'bound to an ephemeral port: $port');
      checkEquals(0, server.clientCount, 'no clients yet');

      // A session observer completes the handshake and receives a snapshot.
      final session = await AgentDaemonClient.attachSession(
        host: InternetAddress.loopbackIPv4.address,
        port: port,
        token: 'token',
        clientId: 'observer-1',
      );
      try {
        await session.ready.timeout(const Duration(seconds: 5));
        checkEquals(agentDaemonProtocolVersion, session.protocol, 'protocol');
        check(session.serverId != null, 'server id');
        check(session.error == null, 'no error');
        checkEquals(1, server.clientCount, 'one client');
        // Subscribe before prompting: patches are broadcast, not replayed.
        final firstPatch = session.patches.first;
        await server.prompt('hi').timeout(const Duration(seconds: 10));
        final first = await firstPatch.timeout(const Duration(seconds: 5));
        check(first.isNotEmpty, 'the observer received a session patch');
        checkEquals(
          1,
          provider.callCount,
          'one provider call through the daemon',
        );
      } finally {
        await session.close();
      }

      // A tool observer attaches on the same server.
      final tool = await AgentDaemonClient.attachTool(
        host: InternetAddress.loopbackIPv4.address,
        port: port,
        token: 'token',
      );
      try {
        await tool.ready.timeout(const Duration(seconds: 5));
        checkEquals(AgentDaemonEntity.tool, tool.entity, 'tool entity');
      } finally {
        await tool.close();
      }

      // A wrong token is refused with a typed handshake failure.
      final badToken = await AgentDaemonClient.attachSession(
        host: InternetAddress.loopbackIPv4.address,
        port: port,
        token: 'wrong',
      );
      final refused = await _handshakeFailure(badToken);
      check(
        refused.code != 'protocol_mismatch',
        'auth failure code: ${refused.code}',
      );

      // A protocol mismatch is refused with protocol_mismatch.
      final mismatch = await AgentDaemonClient.attachSession(
        host: InternetAddress.loopbackIPv4.address,
        port: port,
        token: 'token',
        protocol: agentDaemonProtocolVersion + 1,
      );
      final drift = await _handshakeFailure(mismatch);
      checkEquals('protocol_mismatch', drift.code, 'drift code');

      // An unreachable port fails fast with a typed exception.
      final unreachable = await _attachExpectingFailure(
        () => AgentDaemonClient.attachSession(
          host: InternetAddress.loopbackIPv4.address,
          port: 1,
          token: 'token',
          timeout: const Duration(seconds: 3),
        ),
      );
      check(
        unreachable is SocketException || unreachable is AgentDaemonException,
        'an unreachable port fails with a typed/socket error: $unreachable',
      );

      // Server-side argument validation.
      expectThrowsSync<ArgumentError>(
        () => AgentDaemonServer(
          agent: _offlineAgent(),
          sessionId: 's',
          authToken: '',
        ),
        textContains: 'authToken',
        because: 'empty token',
      );
      expectThrowsSync<ArgumentError>(
        () => AgentDaemonServer(
          agent: _offlineAgent(),
          sessionId: 's',
          authToken: 't',
          maxFrameBytes: 0,
        ),
        textContains: 'maxFrameBytes',
        because: 'non-positive frame size',
      );

      // Battle-test probe: stop() completes with no dangling sockets.
      await server.stop().timeout(const Duration(seconds: 5));
      await server.done.timeout(const Duration(seconds: 5));
      checkEquals(0, server.clientCount, 'clients released on stop');
      final refusedLate = await _attachExpectingFailure(
        () => AgentDaemonClient.attachSession(
          host: InternetAddress.loopbackIPv4.address,
          port: port,
          token: 'token',
          timeout: const Duration(seconds: 3),
        ),
      );
      check(
        refusedLate is SocketException || refusedLate is AgentDaemonException,
        'a stopped server refuses new attaches: $refusedLate',
      );
    } finally {
      await server.stop();
    }
  });
}

/// Attaches through [attach] and returns the failure: a typed
/// `AgentDaemonException` from the handshake, or the raw `SocketException`
/// when the TCP connect itself is refused.
Future<Object> _attachExpectingFailure(
  Future<AgentDaemonClient<AgentSessionDocument>> Function() attach,
) async {
  AgentDaemonClient<AgentSessionDocument>? client;
  try {
    client = await attach();
    await client.ready.timeout(const Duration(seconds: 8));
  } on Object catch (error) {
    await client?.close();
    return error;
  }
  await client.close();
  throw const CheckFailure('attach completed without a failure');
}

Future<AgentDaemonException> _handshakeFailure(
  AgentDaemonClient<AgentSessionDocument> client,
) async {
  try {
    await client.ready.timeout(const Duration(seconds: 8));
  } on AgentDaemonException catch (error) {
    await client.close();
    return error;
  }
  await client.close();
  throw const CheckFailure('ready completed without an AgentDaemonException');
}
