// The daemon's client half: a versioned hello handshake and a
// SocketZfaLink patch stream (ZAG-015, issue #221).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/tool_execution_record/tool_execution_record.dart';
import 'agent_daemon_protocol.dart';
import 'agent_isolate_worker.dart';

final class AgentDaemonClient<T> {
  AgentDaemonClient._({
    required Socket socket,
    required this.entity,
    required ZfaPatchDecoder<T> decoder,
    required this.emptyPatch,
  }) : _socket = socket {
    _link = SocketZfaLink<T>(
      socket: socket,
      decoder: (wire) {
        final type = wire['type'];
        if (type == 'welcome') {
          _protocol = wire['protocol'] as int?;
          _serverId = wire['serverId'] as String?;
          if (!_welcome.isCompleted) _welcome.complete();
          return emptyPatch();
        }
        if (type == 'error') {
          final error = AgentDaemonException(
            wire['code'] as String? ?? 'error',
            wire['detail'] as String?,
          );
          _error = error;
          if (!_welcome.isCompleted) _welcome.completeError(error);
          return emptyPatch();
        }
        if (type == 'bye') {
          // The daemon is stopping: end the patch stream so an attached
          // consumer sees done instead of a silently dead socket.
          unawaited(_patches.close());
          return emptyPatch();
        }
        return decoder(wire);
      },
    );
    _subscription = _link.patches.listen(
      (patch) {
        if (patch.isEmpty) return;
        _patches.add(patch);
      },
      onError: (Object error, StackTrace stackTrace) {
        _patches.addError(error, stackTrace);
      },
    );
  }

  /// Connects to a daemon, performs the versioned hello and starts reading the
  /// [entity] patch stream over [SocketZfaLink].
  ///
  /// [clientId] lets a client reconnect as itself; [protocol] is overridable
  /// only so a test can prove the daemon refuses a mismatch.
  static Future<AgentDaemonClient<T>> connect<T>({
    required String host,
    required int port,
    required String token,
    required AgentDaemonEntity entity,
    required ZfaPatchDecoder<T> decoder,
    required ZorphyPatch<T> Function() emptyPatch,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final socket = await Socket.connect(host, port, timeout: timeout);
    final client = AgentDaemonClient<T>._(
      socket: socket,
      entity: entity,
      decoder: decoder,
      emptyPatch: emptyPatch,
    );
    client._send(<String, Object?>{
      'type': 'hello',
      'protocol': protocol,
      'token': token,
      'clientId': ?clientId,
      'role': entity.name,
    });
    return client;
  }

  /// Convenience attach for the session patch stream.
  static Future<AgentDaemonClient<AgentSessionDocument>> attachSession({
    required String host,
    required int port,
    required String token,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) => connect<AgentSessionDocument>(
    host: host,
    port: port,
    token: token,
    entity: AgentDaemonEntity.session,
    decoder: decodeAgentSessionPatch,
    emptyPatch: AgentSessionDocumentPatch.new,
    clientId: clientId,
    protocol: protocol,
    timeout: timeout,
  );

  /// Convenience attach for the tool patch stream.
  static Future<AgentDaemonClient<ToolExecutionRecord>> attachTool({
    required String host,
    required int port,
    required String token,
    String? clientId,
    int protocol = agentDaemonProtocolVersion,
    Duration timeout = const Duration(seconds: 10),
  }) => connect<ToolExecutionRecord>(
    host: host,
    port: port,
    token: token,
    entity: AgentDaemonEntity.tool,
    decoder: decodeToolExecutionPatch,
    emptyPatch: ToolExecutionRecordPatch.new,
    clientId: clientId,
    protocol: protocol,
    timeout: timeout,
  );

  final Socket _socket;

  /// Builds an empty patch for control frames the link must not surface.
  final ZorphyPatch<T> Function() emptyPatch;
  final Completer<void> _welcome = Completer<void>();
  final StreamController<ZorphyPatch<T>> _patches =
      StreamController<ZorphyPatch<T>>();
  late final SocketZfaLink<T> _link;
  late final StreamSubscription<ZorphyPatch<T>> _subscription;
  AgentDaemonException? _error;
  int? _protocol;
  String? _serverId;

  /// What this client subscribed to.
  final AgentDaemonEntity entity;

  /// Completes once the daemon's welcome frame arrives.
  Future<void> get ready => _welcome.future;

  /// The negotiated protocol version (after [ready]).
  int? get protocol => _protocol;

  /// The daemon instance id (after [ready]).
  String? get serverId => _serverId;

  /// The error the daemon reported, when it refused the client.
  AgentDaemonException? get error => _error;

  /// The decoded non-empty patch stream.
  Stream<ZorphyPatch<T>> get patches => _patches.stream;

  /// Sends one control frame to the daemon.
  void _send(Map<String, Object?> frame) {
    _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
  }

  /// Sends a prompt to the hosted agent.
  void prompt(Object input) =>
      _send(<String, Object?>{'type': 'prompt', 'input': input});

  /// Queues a steering message.
  void steer(String text) =>
      _send(<String, Object?>{'type': 'steer', 'text': text});

  /// Queues a follow-up message.
  void followUp(String text) =>
      _send(<String, Object?>{'type': 'follow_up', 'text': text});

  /// Aborts the running turn.
  void abort([Object? reason]) =>
      _send(<String, Object?>{'type': 'abort', 'reason': reason});

  /// Closes the link and the socket. Idempotent.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _link.close();
    await _subscription.cancel();
    _socket.destroy();
    // A single-subscription controller with no listener never drains its done
    // event, so awaiting this would hang a client that never read patches.
    unawaited(_patches.close());
  }

  bool _closed = false;
}
