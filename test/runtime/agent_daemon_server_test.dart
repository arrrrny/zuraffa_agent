// Hardening proofs for the daemon control socket (issue #338): bounded
// frames, role enforcement, clientId ownership, slow-client eviction and a
// retryable startup.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// An agent that never reaches a provider: the daemon's socket and
/// authorization paths run without a network.
Agent _offlineAgent() => Agent(
  model: const Model(
    provider: 'test',
    modelId: 'test-model',
    contextWindow: 4096,
  ),
);

/// One raw daemon peer: newline-delimited JSON in, decoded frames out.
final class _Peer {
  _Peer._(this.socket) {
    // A destroyed peer errors `done`; the stream's onError already reports it.
    socket.done.ignore();
    _subscription = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          _onLine,
          onError: (Object error) => _finish(error),
          onDone: _finish,
        );
  }

  static Future<_Peer> connect(AgentDaemonServer server) async {
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      server.boundPort,
    );
    return _Peer._(socket);
  }

  final Socket socket;
  late final StreamSubscription<String> _subscription;
  final List<Map<String, Object?>> _frames = <Map<String, Object?>>[];
  final List<Completer<Map<String, Object?>>> _waiters =
      <Completer<Map<String, Object?>>>[];
  bool _done = false;
  Object? _closedWith;

  void _onLine(String line) {
    final frame = (jsonDecode(line) as Map).cast<String, Object?>();
    if (_waiters.isNotEmpty) {
      _waiters.removeAt(0).complete(frame);
    } else {
      _frames.add(frame);
    }
  }

  void _finish([Object? error]) {
    if (_done) return;
    _done = true;
    _closedWith = error ?? StateError('socket closed');
    for (final waiter in _waiters) {
      waiter.completeError(_closedWith!);
    }
    _waiters.clear();
  }

  Future<Map<String, Object?>> next({
    Duration timeout = const Duration(seconds: 10),
  }) {
    if (_frames.isNotEmpty) return Future.value(_frames.removeAt(0));
    if (_done) return Future.error(_closedWith!);
    final waiter = Completer<Map<String, Object?>>();
    _waiters.add(waiter);
    return waiter.future.timeout(timeout);
  }

  void send(Map<String, Object?> frame) =>
      sendRaw(utf8.encode('${jsonEncode(frame)}\n'));

  void sendRaw(List<int> bytes) => socket.add(bytes);

  Future<void> hello({
    String? role,
    String? clientId,
    String token = 'token',
  }) async {
    send(<String, Object?>{
      'type': 'hello',
      'protocol': agentDaemonProtocolVersion,
      'token': token,
      'role': ?role,
      'clientId': ?clientId,
    });
    final welcome = await next();
    expect(welcome['type'], 'welcome');
  }

  /// Stops reading from the kernel while keeping the socket open: the peer
  /// becomes the stalled consumer the daemon must survive.
  void pauseReading() => _subscription.pause();

  Future<void> close() async {
    await _subscription.cancel();
    socket.destroy();
  }
}

/// Builds a ping frame whose encoded line is exactly [targetBytes] bytes.
String _pingLineOfLength(int targetBytes) {
  const prefix = '{"type":"ping","id":"';
  const suffix = '"}';
  final fill = targetBytes - prefix.length - suffix.length;
  return '$prefix${'x' * fill}$suffix';
}

void main() {
  late Directory tempDir;
  var sessionCounter = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('zfa-daemon-test-');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<AgentDaemonServer> start({
    int maxFrameBytes = 1 << 20,
    Duration writeTimeout = const Duration(seconds: 5),
    String? sessionId,
    int port = 0,
  }) async {
    final server = AgentDaemonServer(
      agent: _offlineAgent(),
      sessionId: sessionId ?? 'daemon-test-${sessionCounter++}',
      authToken: 'token',
      workingDirectory: tempDir.path,
      lockDirectory: tempDir.path,
      maxFrameBytes: maxFrameBytes,
      writeTimeout: writeTimeout,
      port: port,
    );
    await server.start();
    addTearDown(server.stop);
    return server;
  }

  Future<_Peer> attach(AgentDaemonServer server, {String? role}) async {
    final peer = await _Peer.connect(server);
    addTearDown(peer.close);
    await peer.hello(role: role);
    return peer;
  }

  group('bounded frames', () {
    test('an oversized frame is rejected before authentication', () async {
      final server = await start(maxFrameBytes: 128);
      final peer = await _Peer.connect(server);
      addTearDown(peer.close);

      peer.sendRaw(<int>[...utf8.encode('x' * 4096), 0x0A]);

      final error = await peer.next();
      expect(error['type'], 'error');
      expect(error['code'], 'frame_too_large');
      await expectLater(peer.next(), throwsA(anything));

      // The daemon survived: a fresh client still attaches.
      await attach(server);
    });

    test('the limit is exact: a frame at the limit passes, one byte more '
        'is rejected', () async {
      const limit = 128;
      final server = await start(maxFrameBytes: limit);
      final peer = await attach(server);

      peer.sendRaw(<int>[...utf8.encode(_pingLineOfLength(limit)), 0x0A]);
      expect((await peer.next())['type'], 'pong');

      peer.sendRaw(<int>[...utf8.encode(_pingLineOfLength(limit + 1)), 0x0A]);
      final error = await peer.next();
      expect(error['code'], 'frame_too_large');
    });

    test(
      'malformed UTF-8 is rejected cleanly and the daemon survives',
      () async {
        final server = await start();
        final peer = await _Peer.connect(server);
        addTearDown(peer.close);

        peer.sendRaw(<int>[0xFF, 0xFE, 0xFD, 0x0A]);

        final error = await peer.next();
        expect(error['type'], 'error');
        expect(error['code'], 'invalid_utf8');
        await expectLater(peer.next(), throwsA(anything));

        await attach(server);
      },
    );

    test('maxFrameBytes must be positive', () {
      expect(
        () => AgentDaemonServer(
          agent: _offlineAgent(),
          sessionId: 's',
          authToken: 'token',
          maxFrameBytes: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('role enforcement', () {
    for (final role in <String?>[null, 'tool']) {
      final name = role ?? 'session';
      test('$name observers cannot send mutating commands', () async {
        final server = await start();
        final peer = await attach(server, role: role);

        final frames = <Map<String, Object?>>[
          <String, Object?>{'type': 'prompt', 'input': 'hi'},
          <String, Object?>{'type': 'steer', 'text': 'go'},
          <String, Object?>{'type': 'follow_up', 'text': 'more'},
          <String, Object?>{'type': 'abort', 'reason': 'stop'},
          <String, Object?>{'type': 'shutdown'},
        ];
        for (final frame in frames) {
          peer.send(frame);
          final reply = await peer.next();
          expect(
            reply,
            containsPair('code', 'forbidden'),
            reason: '${frame['type']} must require the control role',
          );
        }

        // Read-only traffic still works, and the daemon is still running.
        peer.send(<String, Object?>{'type': 'ping', 'id': 1});
        expect((await peer.next())['type'], 'pong');
        var stopped = false;
        unawaited(server.done.whenComplete(() => stopped = true));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(stopped, isFalse);
      });
    }

    test('a control client may shut the daemon down', () async {
      final server = await start();
      final peer = await attach(server, role: 'control');
      peer.send(<String, Object?>{'type': 'shutdown'});
      await server.done.timeout(const Duration(seconds: 10));
    });
  });

  group('clientId ownership', () {
    test('a hello cannot evict a client of another role', () async {
      final server = await start();
      final first = await _Peer.connect(server);
      addTearDown(first.close);
      await first.hello(role: 'control', clientId: 'shared');

      // A same-role reconnect owns the id: the old link is replaced.
      final second = await _Peer.connect(server);
      addTearDown(second.close);
      await second.hello(role: 'control', clientId: 'shared');
      await expectLater(first.next(), throwsA(anything));

      // A different role may not take the id over.
      final third = await _Peer.connect(server);
      addTearDown(third.close);
      third.send(<String, Object?>{
        'type': 'hello',
        'protocol': agentDaemonProtocolVersion,
        'token': 'token',
        'role': 'session',
        'clientId': 'shared',
      });
      final refused = await third.next();
      expect(refused['type'], 'error');
      expect(refused['code'], 'client_id_in_use');

      // The surviving control client was NOT disconnected.
      second.send(<String, Object?>{'type': 'ping', 'id': 2});
      expect(await second.next(), containsPair('type', 'pong'));
    });
  });

  group('slow clients', () {
    test('a stalled peer is evicted and stop() still completes', () async {
      final server = await start(
        maxFrameBytes: 4 << 20,
        writeTimeout: const Duration(milliseconds: 500),
      );
      final peer = await attach(server);
      peer.pauseReading();

      // The peer stops draining: the daemon's sends to it back up. Each
      // pong echoes a ~1 MiB id, so a handful fills every kernel buffer.
      final big = 'x' * (1 << 20);
      for (var i = 0; i < 24; i++) {
        peer.send(<String, Object?>{'type': 'ping', 'id': '$i$big'});
      }

      final watch = Stopwatch()..start();
      await server.stop().timeout(const Duration(seconds: 20));
      expect(
        watch.elapsed,
        lessThan(const Duration(seconds: 15)),
        reason: 'stop() must not wait forever on a stalled peer',
      );
    });
  });

  group('startup', () {
    test('start() is retryable after a failure', () async {
      final sessionId = 'retry-${sessionCounter++}';
      final held = await AgentSessionLock.acquire(
        sessionId,
        directory: tempDir.path,
      );
      final server = AgentDaemonServer(
        agent: _offlineAgent(),
        sessionId: sessionId,
        authToken: 'token',
        workingDirectory: tempDir.path,
        lockDirectory: tempDir.path,
      );
      await expectLater(
        server.start(),
        throwsA(isA<AgentSessionLockException>()),
      );

      await held.release();
      await server.start();
      addTearDown(server.stop);
      final peer = await attach(server);
      expect(peer.socket.remotePort, server.boundPort);
    });

    test('a client connecting while start() is in flight never sees '
        'not_ready', () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = probe.port;
      await probe.close();
      final server = AgentDaemonServer(
        agent: _offlineAgent(),
        sessionId: 'ordering-${sessionCounter++}',
        authToken: 'token',
        workingDirectory: tempDir.path,
        lockDirectory: tempDir.path,
        port: port,
      );
      addTearDown(server.stop);

      final starting = server.start();
      late _Peer peer;
      // Connect as soon as the socket is bound: the daemon must not serve
      // commands before its worker and store exist.
      for (var attempt = 0; ; attempt++) {
        try {
          final socket = await Socket.connect(
            InternetAddress.loopbackIPv4,
            port,
            timeout: const Duration(milliseconds: 200),
          );
          peer = _Peer._(socket);
          break;
        } on SocketException {
          if (attempt > 100) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      addTearDown(peer.close);
      await peer.hello(role: 'control');
      peer.send(<String, Object?>{'type': 'steer', 'text': 'early'});
      peer.send(<String, Object?>{'type': 'ping', 'id': 'early'});
      expect((await peer.next())['type'], 'pong');
      await starting;
    });
  });
}
