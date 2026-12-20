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
  ///
  /// The wait is bounded: a peer whose queue has not drained by the deadline
  /// is evicted (its own write timeout bounds each write, but a slow-but-alive
  /// peer could otherwise keep a growing queue forever), and this acknowledge
  /// must never freeze the worker (and every healthy client) behind it.
  void _acknowledge(List<_DaemonClient> targets) {
    final commands = _commands;
    if (commands == null) return;
    // Snapshot each queue tail now: the credit covers the frames just sent,
    // not whatever is appended while this wait runs.
    final tails = <(_DaemonClient, Future<void>)>[
      for (final client in targets) (client, client.tail),
    ];
    unawaited(() async {
      final deadline = writeTimeout * 2;
      await Future.wait([
        for (final (client, tail) in tails)
          tail
              .timeout(deadline)
              .then(
                (_) {},
                onError: (Object error) {
                  if (error is TimeoutException) {
                    client._evict(
                      'write queue did not drain within '
                      '${deadline.inMilliseconds}ms',
                    );
                  }
                },
              ),
      ]);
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
