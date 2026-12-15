// The daemon's frame fan-out: projecting worker patches to attached clients
// and crediting the worker once their write queues drain.
part of 'agent_daemon_server.dart';

extension _DaemonFrames on AgentDaemonServer {
  void _onSessionFrame(Object? message) {
    if (message is! Map) return;
    final wire = message.cast<String, Object?>();
    final targets = _clients
        .where(
          (client) =>
              client.authenticated &&
              !client.closed &&
              client.entity == AgentDaemonEntity.session,
        )
        .toList();
    for (final client in targets) {
      client.send(wire);
    }
    _acknowledge(targets);
  }

  void _onToolFrame(Object? message) {
    if (message is! Map) return;
    final wire = message.cast<String, Object?>();
    final targets = _clients
        .where(
          (client) =>
              client.authenticated &&
              !client.closed &&
              client.entity == AgentDaemonEntity.tool,
        )
        .toList();
    for (final client in targets) {
      client.send(wire);
    }
    _acknowledge(targets);
  }

  /// Credits the worker once the attached clients' write queues have drained,
  /// so a slow client holds the producer back instead of growing a queue.
  void _acknowledge(List<_DaemonClient> targets) {
    final commands = _commands;
    if (commands == null) return;
    final tails = targets.map((client) => client.tail).toList();
    unawaited(() async {
      try {
        await Future.wait(tails);
      } on Object {
        // A dead client must not stop the credit from flowing.
      }
      if (!_stopping) commands.send(const AgentPatchAck());
    }());
  }
}

/// Truncates an id for a log line without assuming a minimum length.
String _shortId(String id) => id.length <= 8 ? id : id.substring(0, 8);

/// Compares two strings without leaking their common prefix length.
bool _constantTimeEquals(String a, String b) {
  final left = utf8.encode(a);
  final right = utf8.encode(b);
  var diff = left.length ^ right.length;
  final length = left.length < right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    diff |= left[i] ^ right[i];
  }
  return diff == 0;
}

/// A client-side attach handle that reads patch frames through
/// [SocketZfaLink].
///
/// The daemon writes raw patch wire frames; [SocketZfaLink] decodes them with
/// the same `<Entity>Patch.fromWire` decoder the isolate split uses. The
/// `welcome`/`error` control frames share the socket, so the decoder wrapper
/// records them and yields an empty patch instead of failing the link.
