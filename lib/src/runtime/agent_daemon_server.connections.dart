// The daemon's connection side: one attached client, its handshake and its
// command dispatch.
part of 'agent_daemon_server.dart';

/// One attached client on the daemon.
final class _DaemonClient {
  _DaemonClient(this.socket, this.id);

  final Socket socket;
  String id;
  AgentDaemonEntity entity = AgentDaemonEntity.session;
  bool authenticated = false;
  bool closed = false;
  Timer? handshakeTimer;
  StreamSubscription<String>? subscription;
  Future<void> tail = Future<void>.value();

  /// Queues one JSON frame, preserving send order.
  void send(Map<String, Object?> frame) {
    if (closed) return;
    final line = '${jsonEncode(frame)}\n';
    tail = tail
        .then((_) async {
          if (closed) return;
          socket.add(utf8.encode(line));
          await socket.flush();
        })
        .catchError((Object _) {
          // A dead peer is handled by the socket's done event.
        });
  }

  Future<void> close() async {
    if (closed) return;
    closed = true;
    handshakeTimer?.cancel();
    handshakeTimer = null;
    await subscription?.cancel();
    subscription = null;
    try {
      await socket.flush();
    } on Object {
      // The peer is already gone.
    }
    socket.destroy();
    await tail;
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
    final client = _DaemonClient(socket, AgentDaemonServer._randomId());
    _clients.add(client);
    client.handshakeTimer = Timer(handshakeTimeout, () {
      if (!client.authenticated) {
        _log('client ${_shortId(client.id)} handshake timed out');
        _reject(client, 'handshake_timeout');
      }
    });
    client.subscription = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) => _onLine(client, line),
          onDone: () => _onClientDone(client),
          onError: (Object _) => _onClientDone(client),
          cancelOnError: true,
        );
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
    // crashed client never blocks its own reconnect.
    final duplicate = _clients
        .where((other) => other != client && other.id == id)
        .toList();
    for (final old in duplicate) {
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

  void _onCommand(_DaemonClient client, Map<String, Object?> frame) {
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
        // Shutdown is a daemon lifecycle action: only a control-role client
        // may ask for it.
        if (client.entity == AgentDaemonEntity.control) {
          unawaited(stop());
        } else {
          client.send(<String, Object?>{
            'type': 'error',
            'code': 'forbidden',
            'detail': 'shutdown requires the control role',
          });
        }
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
