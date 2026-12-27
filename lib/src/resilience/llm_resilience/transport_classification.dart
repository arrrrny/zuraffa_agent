// The transport-classification seam: TLS/socket/http/timeout recognition by
// runtime type name (no dart:io, per the purity gate), the SSE-disconnect
// heuristic, and the socket-reason mapping.
part of '../llm_resilience.dart';

// ---------------------------------------------------------------------------
// Transport classification
// ---------------------------------------------------------------------------

AppFailure? _classifyTransport(Object error, StackTrace? stackTrace) {
  final message = error.toString();
  final lower = message.toLowerCase();
  final transport = _transportKind(error);

  if (transport == _TransportKind.tls) {
    return AppFailure.network(
      message: message,
      reason: NetworkFailureReason.tls,
      vendorCode: error.runtimeType.toString(),
    );
  }
  if (_isSseDisconnect(lower, error)) {
    return AppFailure.network(
      message: message,
      reason: NetworkFailureReason.reset,
      vendorCode: 'sse_disconnect',
    );
  }
  if (transport == _TransportKind.socket) {
    return AppFailure.network(
      message: message,
      reason: _socketReason(lower),
      vendorCode: 'socket',
    );
  }
  if (transport == _TransportKind.http) {
    return AppFailure.network(
      message: message,
      reason: lower.contains('closed') || lower.contains('reset')
          ? NetworkFailureReason.reset
          : NetworkFailureReason.protocol,
      vendorCode: 'http',
    );
  }
  if (error is TimeoutException) {
    return AppFailure.network(
      message: message,
      reason: NetworkFailureReason.connect,
      vendorCode: 'timeout',
    );
  }
  return null;
}

/// The transport family of a provider error.
///
/// `dart:io` cannot be imported here: the engine stays platform-independent
/// and the runtime purity gate (`.github/workflows/pipeline.yml`) confines
/// `dart:io` to the allowlisted I/O adapters (Constitution VII). The families
/// are recognized by runtime type name instead, the same way
/// [_isSseDisconnect] already reads stream error names.
_TransportKind _transportKind(Object error) {
  switch (error.runtimeType.toString()) {
    case 'HandshakeException':
    case 'TlsException':
      return _TransportKind.tls;
    case 'SocketException':
      return _TransportKind.socket;
    case 'HttpException':
    // dart:io throws its private subclass; the runtime type carries it.
    case '_HttpException':
    // package:http wraps every client-side transport error in this one.
    case 'ClientException':
      return _TransportKind.http;
    default:
      return _TransportKind.none;
  }
}

enum _TransportKind { tls, socket, http, none }

bool _isSseDisconnect(String lower, Object error) {
  final name = error.runtimeType.toString().toLowerCase();
  final streamish =
      lower.contains('sse') ||
      lower.contains('event-stream') ||
      lower.contains('stream') ||
      name.contains('stream');
  final disconnected =
      lower.contains('connection closed') ||
      lower.contains('closed while') ||
      lower.contains('disconnect') ||
      lower.contains('reset by peer') ||
      lower.contains('broken pipe') ||
      lower.contains('premature');
  return streamish && disconnected;
}

NetworkFailureReason _socketReason(String lower) {
  if (lower.contains('failed host lookup') ||
      lower.contains('name or service')) {
    return NetworkFailureReason.dns;
  }
  if (lower.contains('handshake') || lower.contains('certificate')) {
    return NetworkFailureReason.tls;
  }
  if (lower.contains('reset') || lower.contains('broken pipe')) {
    return NetworkFailureReason.reset;
  }
  if (lower.contains('network is unreachable') ||
      lower.contains('no route') ||
      lower.contains('offline')) {
    return NetworkFailureReason.offline;
  }
  return NetworkFailureReason.connect;
}
