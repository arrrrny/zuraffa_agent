// The daemon's connection side: one attached client, its handshake and its
// command dispatch.
part of 'agent_daemon_server.dart';

/// One attached client on the daemon.
final class _DaemonClient {
  _DaemonClient(
    this.socket,
    this.id, {
    required this.writeTimeout,
    required this.onEvicted,
  });

  final Socket socket;

  /// How long one write may take before this client is evicted.
  final Duration writeTimeout;

  /// Called once when a stalled/failed write evicts this client.
  final void Function(_DaemonClient client, String reason) onEvicted;

  String id;
  AgentDaemonEntity entity = AgentDaemonEntity.session;
  bool authenticated = false;
  bool closed = false;
  Timer? handshakeTimer;
  StreamSubscription<String>? subscription;
  Future<void> tail = Future<void>.value();

  /// Queues one JSON frame, preserving send order.
  ///
  /// A peer that stops reading fills its socket buffers and stalls
  /// [Socket.flush]; the write is bounded by [writeTimeout] and the client is
  /// evicted instead of holding this queue (and every acknowledge) forever.
  void send(Map<String, Object?> frame) {
    if (closed) return;
    final line = '${jsonEncode(frame)}\n';
    tail = tail
        .then((_) async {
          if (closed) return;
          try {
            socket.add(utf8.encode(line));
            await socket.flush().timeout(writeTimeout);
          } on TimeoutException {
            _evict('write stalled for ${writeTimeout.inMilliseconds}ms');
          } on Object {
            _evict('write failed');
          }
        })
        .catchError((Object _) {
          // Eviction is reported through [onEvicted]; the queue always drains.
        });
  }

  /// Drops this client: stops reading, releases the queue and destroys the
  /// socket. Never awaits [tail] (it may be the task calling this).
  void _evict(String reason) {
    if (closed) return;
    closed = true;
    handshakeTimer?.cancel();
    handshakeTimer = null;
    onEvicted(this, reason);
    unawaited(subscription?.cancel());
    subscription = null;
    socket.destroy();
  }

  Future<void> close() async {
    if (!closed) {
      closed = true;
      handshakeTimer?.cancel();
      handshakeTimer = null;
      await _bounded(subscription?.cancel());
      subscription = null;
      try {
        await socket.flush().timeout(writeTimeout);
      } on Object {
        // The peer is already gone.
      }
      socket.destroy();
    }
    // A stalled peer must never hold close() (and therefore stop()) open.
    await _bounded(tail);
  }

  Future<void> _bounded(Future<void>? future) async {
    if (future == null) return;
    try {
      await future.timeout(writeTimeout);
    } on Object {
      // Bounded by design: give up on a stuck peer, never hang on it.
    }
  }
}

/// A frame-level protocol error raised by [_BoundedLineSplitter].
final class _DaemonFrameException implements Exception {
  const _DaemonFrameException(this.code, this.detail);

  final String code;
  final String detail;

  @override
  String toString() => '_DaemonFrameException($code): $detail';
}

/// Splits newline-delimited frames, refusing one longer than [maxBytes].
///
/// [LineSplitter] buffers until a newline arrives, so a peer that streams
/// forever without one grows the buffer without bound. This splitter counts
/// the pending line's bytes as they arrive and fails the moment the limit is
/// crossed, then stops reading. Complete lines are decoded strictly: invalid
/// UTF-8 is a protocol error too, never replacement text.
final class _BoundedLineSplitter
    extends StreamTransformerBase<List<int>, String> {
  const _BoundedLineSplitter(this.maxBytes);

  final int maxBytes;

  @override
  Stream<String> bind(Stream<List<int>> stream) {
    late StreamController<String> controller;
    StreamSubscription<List<int>>? subscription;
    final pending = BytesBuilder();
    var pendingLength = 0;
    var failed = false;

    void fail(String code, String detail) {
      if (failed) return;
      failed = true;
      pending.clear();
      controller.addError(_DaemonFrameException(code, detail));
      unawaited(subscription?.cancel());
      unawaited(controller.close());
    }

    void addLine(List<int> bytes) {
      String line;
      try {
        line = utf8.decode(bytes);
      } on FormatException {
        fail('invalid_utf8', 'frame is not valid UTF-8');
        return;
      }
      controller.add(line);
    }

    void onData(List<int> chunk) {
      if (failed) return;
      var start = 0;
      for (var i = 0; i < chunk.length; i++) {
        if (chunk[i] != 0x0A) continue;
        final segment = chunk.sublist(start, i);
        if (pendingLength + segment.length > maxBytes) {
          fail('frame_too_large', 'frame exceeds $maxBytes bytes');
          return;
        }
        pending.add(segment);
        addLine(pending.takeBytes());
        pendingLength = 0;
        if (failed) return;
        start = i + 1;
      }
      if (start >= chunk.length) return;
      final rest = chunk.sublist(start);
      if (pendingLength + rest.length > maxBytes) {
        fail('frame_too_large', 'frame exceeds $maxBytes bytes');
        return;
      }
      pending.add(rest);
      pendingLength += rest.length;
    }

    controller = StreamController<String>(
      onListen: () {
        subscription = stream.listen(
          onData,
          onError: controller.addError,
          onDone: () {
            if (failed) return;
            if (pendingLength > 0) addLine(pending.takeBytes());
            if (!failed) unawaited(controller.close());
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }
}

extension _DaemonConnections on AgentDaemonServer {
  void _onAccept(Socket socket) {
    if (_stopping) {
      socket.destroy();
      return;
    }
    // The attach cap is checked again after the handshake, but a connection
    // that never authenticates still holds a socket, a timer and a client
    // entry for the whole handshake timeout: bound those too.
    final pending = _clients
        .where((client) => !client.authenticated && !client.closed)
        .length;
    if (pending >= maxClients) {
      _log(
        'rejecting connection: $pending handshakes pending (max $maxClients)',
      );
      socket.destroy();
      return;
    }
    final client = _DaemonClient(
      socket,
      AgentDaemonServer._randomId(),
      writeTimeout: writeTimeout,
      onEvicted: _onClientEvicted,
    );
    _clients.add(client);
    client.handshakeTimer = Timer(handshakeTimeout, () {
      if (!client.authenticated) {
        _log('client ${_shortId(client.id)} handshake timed out');
        _reject(client, 'handshake_timeout');
      }
    });
    client.subscription = socket
        .cast<List<int>>()
        .transform(_BoundedLineSplitter(maxFrameBytes))
        .listen(
          (line) => _onLine(client, line),
          onDone: () => _onClientDone(client),
          onError: (Object error) {
            if (error is _DaemonFrameException) {
              _reject(client, error.code, detail: error.detail);
            } else {
              _onClientDone(client);
            }
          },
          cancelOnError: true,
        );
  }

  void _onClientEvicted(_DaemonClient client, String reason) {
    _log('client ${_shortId(client.id)} evicted: $reason');
    _clients.remove(client);
  }

  void _onLine(_DaemonClient client, String line) {
    if (client.closed) return;
    Map<String, Object?> frame;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map) {
        throw const FormatException('frame is not an object');
      }
      frame = decoded.cast<String, Object?>();
    } on Object {
      _reject(client, 'invalid_frame');
      return;
    }
    if (!client.authenticated) {
      _onHello(client, frame);
      return;
    }
    _onCommand(client, frame);
  }

  void _onHello(_DaemonClient client, Map<String, Object?> frame) {
    if (frame['type'] != 'hello') {
      _reject(client, 'invalid_hello', detail: 'expected a hello frame');
      return;
    }
    final protocol = frame['protocol'];
    if (protocol != agentDaemonProtocolVersion) {
      _reject(
        client,
        'protocol_mismatch',
        detail: 'client=$protocol server=$agentDaemonProtocolVersion',
        extra: <String, Object?>{
          'serverProtocol': agentDaemonProtocolVersion,
          'clientProtocol': protocol,
        },
      );
      return;
    }
    final token = frame['token'];
    if (token is! String || !_constantTimeEquals(token, authToken)) {
      _reject(client, 'unauthorized');
      return;
    }
    final requestedId = frame['clientId'];
    final id = requestedId is String && requestedId.isNotEmpty
        ? requestedId
        : AgentDaemonServer._randomId();
    final role = frame['role'];
    final entity = switch (role) {
      null || 'session' => AgentDaemonEntity.session,
      'tool' => AgentDaemonEntity.tool,
      'control' => AgentDaemonEntity.control,
      _ => null,
    };
    if (entity == null) {
      _reject(client, 'invalid_hello', detail: 'unknown role "$role"');
      return;
    }

    // A reconnecting client reuses its id: the newer connection wins so a
    // crashed client never blocks its own reconnect. Ownership is per role:
    // an id held by another role is not a reconnect, it is a takeover
    // attempt, and the holder keeps its link.
    final duplicate = _clients
        .where((other) => other != client && other.id == id && !other.closed)
        .toList();
    for (final old in duplicate) {
      if (old.entity != entity) {
        _reject(
          client,
          'client_id_in_use',
          detail: 'clientId "$id" is held by a ${old.entity.name} client',
        );
        return;
      }
      _log('client ${_shortId(id)} reconnected; closing the old link');
      unawaited(old.close());
      _clients.remove(old);
    }
    if (clientCount >= maxClients) {
      _reject(client, 'too_many_clients');
      return;
    }

    client
      ..id = id
      ..entity = entity
      ..authenticated = true;
    client.handshakeTimer?.cancel();
    client.handshakeTimer = null;
    _log('client ${_shortId(id)} attached role=${entity.name}');
    client.send(<String, Object?>{
      'type': 'welcome',
      'protocol': agentDaemonProtocolVersion,
      'sessionId': sessionId,
      'serverId': _serverId,
      'clientId': id,
      'role': entity.name,
    });
    _sendSnapshot(client);
  }

  /// Commands that mutate the agent or the daemon: control role only.
  static const Set<String> _controlOnlyFrames = <String>{
    'prompt',
    'steer',
    'follow_up',
    'abort',
    'shutdown',
  };

  void _onCommand(_DaemonClient client, Map<String, Object?> frame) {
    final type = frame['type'];
    if (_controlOnlyFrames.contains(type) &&
        client.entity != AgentDaemonEntity.control) {
      client.send(<String, Object?>{
        'type': 'error',
        'code': 'forbidden',
        'detail': '$type requires the control role',
      });
      return;
    }
    try {
      _dispatch(client, frame);
    } on AgentDaemonException catch (error) {
      client.send(<String, Object?>{
        'type': 'error',
        'code': error.code,
        'detail': ?error.message,
      });
    }
  }

  void _dispatch(_DaemonClient client, Map<String, Object?> frame) {
    switch (frame['type']) {
      case 'ping':
        client.send(<String, Object?>{'type': 'pong', 'id': frame['id']});
      case 'prompt':
        final input = frame['input'];
        if (input == null) {
          client.send(<String, Object?>{
            'type': 'error',
            'code': 'invalid_command',
            'detail': 'prompt requires input',
          });
          return;
        }
        unawaited(
          prompt(input).catchError((Object error) {
            _log('prompt failed: ${_scrub(error)}');
          }),
        );
      case 'steer':
        final text = frame['text'];
        if (text is String) steer(text);
      case 'follow_up':
        final text = frame['text'];
        if (text is String) followUp(text);
      case 'abort':
        abort(frame['reason']);
      case 'shutdown':
        unawaited(stop());
      default:
        client.send(<String, Object?>{
          'type': 'error',
          'code': 'unknown_command',
          'detail': 'unknown frame type "${frame['type']}"',
        });
    }
  }

  void _reject(
    _DaemonClient client,
    String code, {
    String? detail,
    Map<String, Object?> extra = const <String, Object?>{},
  }) {
    _log('client ${_shortId(client.id)} rejected: $code');
    client.send(<String, Object?>{
      'type': 'error',
      'code': code,
      'detail': ?detail,
      ...extra,
    });
    unawaited(client.tail.whenComplete(client.close));
  }

  void _onClientDone(_DaemonClient client) {
    client.closed = true;
    client.handshakeTimer?.cancel();
    _clients.remove(client);
  }

  void _sendSnapshot(_DaemonClient client) {
    final store = _store;
    if (store == null) return;
    switch (client.entity) {
      case AgentDaemonEntity.session:
        final current = store.read(AgentSessionDocument.descriptor, sessionId);
        if (current != null) {
          final snapshot = AgentSessionDocumentPatch.diff(
            _seedDocument(),
            current,
          );
          if (snapshot.isNotEmpty) client.send(snapshot.toWire());
        }
      case AgentDaemonEntity.tool:
        for (final record in store.readAll(ToolExecutionRecord.descriptor)) {
          if (record.sessionId != sessionId) continue;
          final snapshot = ToolExecutionRecordPatch.diff(
            _emptyTool(record.toolCallId),
            record,
          );
          if (snapshot.isNotEmpty) {
            client.send(
              snapshot
                  .compose(
                    ToolExecutionRecordPatch()
                        .withSessionId(sessionId)
                        .withToolCallId(record.toolCallId),
                  )
                  .toWire(),
            );
          }
        }
      case AgentDaemonEntity.control:
        break;
    }
  }
}
