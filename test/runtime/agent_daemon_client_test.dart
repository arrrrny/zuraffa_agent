// Client-side hardening proofs for the daemon control socket (issue #339):
// bounded frames, typed control-frame errors, post-welcome error surfacing
// and guarded writes.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// A raw daemon peer: a loopback listener the client under test attaches to,
/// with the accepted socket exposed for writing arbitrary bytes.
///
/// The accepted socket drains whatever the client sends (its hello), so the
/// client's writes never back up while a test feeds it malformed frames.
final class _FakeDaemon {
  _FakeDaemon._(this._server);

  final ServerSocket _server;
  final Completer<Socket> _accepted = Completer<Socket>();
  StreamSubscription<Socket>? _subscription;

  static Future<_FakeDaemon> start() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final daemon = _FakeDaemon._(server);
    daemon._subscription = server.listen((socket) {
      socket.done.ignore();
      socket.listen((_) {}, onError: (Object _) {}, onDone: () {});
      if (!daemon._accepted.isCompleted) daemon._accepted.complete(socket);
    });
    return daemon;
  }

  int get port => _server.port;

  Future<Socket> get peer => _accepted.future;

  Future<void> close() async {
    await _subscription?.cancel();
    await _server.close();
  }
}

Future<AgentDaemonClient<AgentSessionDocument>> _connect(_FakeDaemon daemon) =>
    AgentDaemonClient.attachSession(
      host: InternetAddress.loopbackIPv4.address,
      port: daemon.port,
      token: 'token',
    );

void _writeFrame(Socket socket, Map<String, Object?> frame) =>
    socket.add(utf8.encode('${jsonEncode(frame)}\n'));

const _welcome = <String, Object?>{
  'type': 'welcome',
  'protocol': agentDaemonProtocolVersion,
  'serverId': 'srv-1',
};

/// The handshake failure a client reports, bounded so a client that never
/// reports one fails fast instead of hanging on the suite timeout.
Future<AgentDaemonException> _readyFailure(
  AgentDaemonClient<AgentSessionDocument> client,
) async {
  try {
    await client.ready.timeout(const Duration(seconds: 5));
  } on AgentDaemonException catch (error) {
    return error;
  }
  fail('ready completed without an AgentDaemonException');
}

void main() {
  test('a valid welcome completes the handshake', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    addTearDown(client.close);
    _writeFrame(await daemon.peer, _welcome);

    await client.ready;
    expect(client.protocol, agentDaemonProtocolVersion);
    expect(client.serverId, 'srv-1');
    expect(client.error, isNull);
  });

  group('malformed control frames', () {
    for (final (name, frame) in <(String, Map<String, Object?>)>[
      (
        'a non-int welcome protocol',
        <String, Object?>{
          'type': 'welcome',
          'protocol': 'one',
          'serverId': 'srv-1',
        },
      ),
      (
        'a non-string welcome serverId',
        <String, Object?>{
          'type': 'welcome',
          'protocol': agentDaemonProtocolVersion,
          'serverId': 42,
        },
      ),
      (
        'a non-string error code',
        <String, Object?>{'type': 'error', 'code': 42},
      ),
      (
        'a non-string error detail',
        <String, Object?>{'type': 'error', 'code': 'boom', 'detail': 7},
      ),
    ]) {
      test('$name surfaces as a typed AgentDaemonException', () async {
        final daemon = await _FakeDaemon.start();
        addTearDown(daemon.close);
        final client = await _connect(daemon);
        addTearDown(client.close);
        _writeFrame(await daemon.peer, frame);

        final failure = await _readyFailure(client);
        expect(failure.code, 'malformed_frame');
        expect(client.protocol, isNull);
        expect(client.serverId, isNull);
      });
    }
  });

  test('a post-welcome error frame is surfaced to the patch stream', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    addTearDown(client.close);
    final peer = await daemon.peer;
    _writeFrame(peer, _welcome);
    await client.ready;

    final seen = Completer<Object>();
    final subscription = client.patches.listen(
      (_) {},
      onError: (Object error) {
        if (!seen.isCompleted) seen.complete(error);
      },
    );
    addTearDown(subscription.cancel);
    _writeFrame(peer, <String, Object?>{
      'type': 'error',
      'code': 'runtime_boom',
      'detail': 'bad command',
    });

    final error = await seen.future.timeout(const Duration(seconds: 5));
    expect(
      error,
      isA<AgentDaemonException>()
          .having((error) => error.code, 'code', 'runtime_boom')
          .having((error) => error.message, 'message', 'bad command'),
    );
    expect(client.error?.code, 'runtime_boom');
  });

  test('an oversized line fails the attach with frame_too_large', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    addTearDown(client.close);
    // One byte past the 1 MiB frame limit, with no newline: an unbounded
    // splitter would keep buffering instead of refusing it.
    (await daemon.peer).add(List<int>.filled((1 << 20) + 1, 0x78));

    final failure = await _readyFailure(client);
    expect(failure.code, 'frame_too_large');
  });

  test('invalid UTF-8 fails the attach with invalid_utf8', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    addTearDown(client.close);
    (await daemon.peer).add(<int>[0xFF, 0xFE, 0xFD, 0x0A]);

    final failure = await _readyFailure(client);
    expect(failure.code, 'invalid_utf8');
  });

  test('the frame bound is configurable per attach', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await AgentDaemonClient.attachSession(
      host: InternetAddress.loopbackIPv4.address,
      port: daemon.port,
      token: 'token',
      maxFrameBytes: 64,
    );
    addTearDown(client.close);
    (await daemon.peer).add(List<int>.filled(65, 0x78));

    final failure = await _readyFailure(client);
    expect(failure.code, 'frame_too_large');
  });

  test('an oversized frame after welcome errors the patch stream', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    addTearDown(client.close);
    final peer = await daemon.peer;
    _writeFrame(peer, _welcome);
    await client.ready;

    final errors = <Object>[];
    final done = Completer<void>();
    final subscription = client.patches.listen(
      (_) {},
      onError: errors.add,
      onDone: done.complete,
    );
    addTearDown(subscription.cancel);

    peer.add(List<int>.filled((1 << 20) + 1, 0x78));

    await done.future.timeout(const Duration(seconds: 5));
    expect(errors, hasLength(1));
    expect(
      errors.single,
      isA<AgentDaemonException>().having(
        (error) => error.code,
        'code',
        'frame_too_large',
      ),
    );
  });

  test('commands after close() are guarded and report a typed error', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    final peer = await daemon.peer;
    _writeFrame(peer, _welcome);
    await client.ready;
    await client.close();

    expect(() => client.prompt('late'), returnsNormally);
    expect(() => client.steer('late'), returnsNormally);
    expect(() => client.followUp('late'), returnsNormally);
    expect(() => client.abort(), returnsNormally);
    expect(client.error?.code, 'connection_closed');
  });

  test('commands after the peer disconnects do not crash', () async {
    final daemon = await _FakeDaemon.start();
    addTearDown(daemon.close);
    final client = await _connect(daemon);
    final peer = await daemon.peer;
    _writeFrame(peer, _welcome);
    await client.ready;

    peer.destroy();
    await client.patches.drain<void>();

    expect(() => client.prompt('late'), returnsNormally);
    expect(client.error?.code, 'connection_closed');
  });
}
