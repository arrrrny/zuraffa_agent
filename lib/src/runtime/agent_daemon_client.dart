// The daemon's client half: a versioned hello handshake and a patch stream
// (ZAG-015, issue #221).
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

/// A client-side attach handle that reads patch frames through a socket.
///
/// The daemon writes raw patch wire frames; the decoder supplied to
/// [connect] is the same `<Entity>Patch.fromWire` decoder the isolate split
/// uses. The `welcome`/`error` control frames share the socket, so they are
/// handled here and never surface as patches.
///
/// A peer that closes the connection is reported through [ready] (when the
/// handshake has not completed yet) and ends [patches], so neither a caller
/// attaching nor one streaming can wait forever on a dead daemon.
final class AgentDaemonClient<T> {
  AgentDaemonClient._(
    this._socket,
    this._decoder, {
    required this.entity,
    required this.emptyPatch,
  }) {
    _subscription = _socket
        .cast<List<int>>()
        .transform(const AgentDaemonLineSplitter(_maxFrameBytes))
        .listen(_onLine, onError: _onSocketError, onDone: _onSocketDone);
    // A caller may never await [ready]: mark the handshake future as handled
    // so a socket that dies before the welcome frame is not reported as an
    // unhandled async error. Awaiting it later still receives the error.
    _welcome.future.ignore();
    // A reset also errors the sink's `done` future. The connection loss is
    // already reported through [ready] and [patches], so the duplicate must
    // not escape the zone as an uncaught SocketException.
    _socket.done.ignore();
  }

  /// Connects to a daemon, performs the versioned hello and starts reading the
  /// [entity] patch stream over the socket.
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
      socket,
      decoder,
      entity: entity,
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
  final ZfaPatchDecoder<T> _decoder;

  /// The largest daemon frame this client decodes, matching the server's
  /// default `maxFrameBytes`: a peer that streams past it without a newline is
  /// refused instead of growing this client's read buffer without bound.
  static const int _maxFrameBytes = 1 << 20;

  /// Builds an empty patch for control frames the link must not surface.
  final ZorphyPatch<T> Function() emptyPatch;
  final Completer<void> _welcome = Completer<void>();
  final StreamController<ZorphyPatch<T>> _patches =
      StreamController<ZorphyPatch<T>>();
  late final StreamSubscription<String> _subscription;
  AgentDaemonException? _error;
  int? _protocol;
  String? _serverId;

  /// What this client subscribed to.
  final AgentDaemonEntity entity;

  /// Completes once the daemon's welcome frame arrives, and fails when the
  /// daemon refuses the client or the connection dies before the welcome.
  Future<void> get ready => _welcome.future;

  /// The negotiated protocol version (after [ready]).
  int? get protocol => _protocol;

  /// The daemon instance id (after [ready]).
  String? get serverId => _serverId;

  /// The error the daemon reported, when it refused the client.
  AgentDaemonException? get error => _error;

  /// The decoded non-empty patch stream.
  Stream<ZorphyPatch<T>> get patches => _patches.stream;

  /// Handles one newline-delimited frame from the daemon.
  void _onLine(String line) {
    if (line.trim().isEmpty) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException catch (error, stackTrace) {
      _emitError(error, stackTrace);
      return;
    }
    if (decoded is! Map) {
      _emitError(
        AgentDaemonException(
          'malformed_frame',
          'A frame must be a JSON object.',
        ),
        StackTrace.current,
      );
      return;
    }
    final wire = decoded.cast<String, Object?>();
    final type = wire['type'];
    if (type == 'welcome') {
      final protocol = wire['protocol'];
      final serverId = wire['serverId'];
      if (protocol is! int || serverId is! String) {
        _reportControlError(
          AgentDaemonException(
            'malformed_frame',
            'A welcome frame must carry an int protocol and a String serverId '
                '(got protocol: ${protocol.runtimeType}, '
                'serverId: ${serverId.runtimeType}).',
          ),
        );
        return;
      }
      _protocol = protocol;
      _serverId = serverId;
      if (!_welcome.isCompleted) _welcome.complete();
      return;
    }
    if (type == 'error') {
      final code = wire['code'];
      final detail = wire['detail'];
      if (code is! String || (detail != null && detail is! String)) {
        _reportControlError(
          AgentDaemonException(
            'malformed_frame',
            'An error frame must carry a String code and an optional String '
                'detail (got code: ${code.runtimeType}, '
                'detail: ${detail.runtimeType}).',
          ),
        );
        return;
      }
      _reportControlError(AgentDaemonException(code, detail as String?));
      return;
    }
    if (type == 'bye') {
      // The daemon is stopping: end the patch stream so an attached
      // consumer sees done instead of a silently dead socket.
      unawaited(_patches.close());
      return;
    }
    try {
      final patch = _decoder(wire);
      if (patch.isNotEmpty) _emit(patch);
    } on Object catch (error, stackTrace) {
      _emitError(error, stackTrace);
    }
  }

  /// The connection died: fail an unfinished handshake and end the stream.
  ///
  /// A reset arrives as an error and an orderly close as done, but which one
  /// the OS reports for the same peer death is a race. Both are normalized
  /// here so a caller always sees the same typed [AgentDaemonException] on
  /// [ready] and a plain end of [patches] — never a raw `SocketException`.
  void _onSocketDone() => _connectionLost();

  void _onSocketError(Object error, StackTrace stackTrace) {
    if (error is AgentDaemonFrameException) {
      _reportControlError(AgentDaemonException(error.code, error.detail));
      return;
    }
    _connectionLost(error);
  }

  void _connectionLost([Object? cause]) {
    _fail(
      AgentDaemonException(
        'connection_closed',
        cause == null
            ? 'The daemon closed the connection.'
            : 'The daemon connection failed: $cause',
      ),
    );
    unawaited(_patches.close());
  }

  void _fail(AgentDaemonException error) {
    if (_welcome.isCompleted) return;
    _error = error;
    _welcome.completeError(error);
  }

  /// Surfaces a control-frame or write failure.
  ///
  /// Before the handshake it fails [ready]; afterwards it is emitted on
  /// [patches] so a streaming caller sees it instead of losing it, and the
  /// last one stays readable through [error].
  void _reportControlError(AgentDaemonException error) {
    _error = error;
    if (!_welcome.isCompleted) {
      _welcome.completeError(error);
    } else {
      _emitError(error, StackTrace.current);
    }
  }

  void _emit(ZorphyPatch<T> patch) {
    if (!_patches.isClosed) _patches.add(patch);
  }

  void _emitError(Object error, StackTrace stackTrace) {
    if (!_patches.isClosed) _patches.addError(error, stackTrace);
  }

  /// Sends one control frame to the daemon.
  ///
  /// A write on a closed or dead socket is reported as a typed
  /// [AgentDaemonException] through [_reportControlError] instead of throwing
  /// a raw [StateError]/[SocketException] at the caller.
  void _send(Map<String, Object?> frame) {
    if (_closed) {
      _reportControlError(
        const AgentDaemonException(
          'connection_closed',
          'The client is closed.',
        ),
      );
      return;
    }
    try {
      _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
    } on StateError catch (error) {
      _reportControlError(
        AgentDaemonException(
          'connection_closed',
          'The daemon connection is closed: $error',
        ),
      );
    } on SocketException catch (error) {
      _reportControlError(
        AgentDaemonException(
          'connection_closed',
          'The daemon connection failed: $error',
        ),
      );
    }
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

  /// Closes the connection and the patch stream. Idempotent.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription.cancel();
    _socket.destroy();
    // A single-subscription controller with no listener never drains its done
    // event, so awaiting this would hang a client that never read patches.
    unawaited(_patches.close());
  }

  bool _closed = false;
}
