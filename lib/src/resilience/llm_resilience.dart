/// LLM/provider resilience: failure normalization + guarded failover.
///
/// pi owns the provider transport, so the wrapper contributes the two seams a
/// host composes around it (issue #279):
///
/// - [classifyLlmFailure] (backed by [llmFailureChain]) normalizes what a
///   provider throws into the kernel's typed vocabulary: HTTP `429` is a
///   [RateLimitFailure] carrying the server's `retryAfter`, a DNS/TLS/socket/
///   SSE disconnect is a [NetworkFailure] with its [NetworkFailureReason] and
///   vendor code, a context-window overflow is a policy denial, and malformed
///   tool-call JSON is a [BoundaryViolationFailure].
/// - [ResilientProviderDispatcher] runs one call across an ordered provider
///   list under a per-provider [CircuitBreakerMiddleware] + [BulkheadMiddleware],
///   failing over to the next provider when one is degraded or saturated.
library;

import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';

/// A provider error that carries an HTTP status.
///
/// A host adapter that already models its provider responses implements this
/// (or raises [LlmProviderError]), so the classifier can read the status
/// without depending on that adapter's error type.
abstract interface class LlmHttpStatusError {
  /// The HTTP status the provider answered.
  int get statusCode;

  /// The provider's message (already safe to log).
  String get message;

  /// The raw `Retry-After` header, when the provider sent one.
  String? get retryAfterHeader;

  /// The provider's own error code (`context_length_exceeded`, …).
  String? get vendorCode;

  /// The response body, when the adapter kept it.
  String? get body;
}

/// The wrapper's own provider error, the shape a host adapter can raise.
final class LlmProviderError implements Exception, LlmHttpStatusError {
  /// Creates a provider error.
  const LlmProviderError({
    required this.statusCode,
    required this.message,
    this.retryAfterHeader,
    this.vendorCode,
    this.body,
  });

  @override
  final int statusCode;
  @override
  final String message;
  @override
  final String? retryAfterHeader;
  @override
  final String? vendorCode;
  @override
  final String? body;

  @override
  String toString() =>
      'LlmProviderError($statusCode${vendorCode == null ? '' : ', $vendorCode'}): '
      '$message';
}

/// The module-level classifier chain for LLM/provider errors.
///
/// A host passes it to [AppFailure.from] (its third argument) or reads it
/// through [classifyLlmFailure]; the chain answers `null` for an error it does
/// not recognize, leaving the kernel's default normalization untouched.
final ZfaChainedFailureClassifier<AppFailure> llmFailureChain =
    ZfaChainedFailureClassifier<AppFailure>([
      ZfaCallbackFailureClassifier<AppFailure>(_classifyHttp),
      ZfaCallbackFailureClassifier<AppFailure>(_classifyTransport),
      ZfaCallbackFailureClassifier<AppFailure>(_classifyToolCallJson),
    ]);

/// Normalizes one LLM/provider error, or answers `null` when unrecognized.
AppFailure? classifyLlmFailure(Object error, [StackTrace? stackTrace]) =>
    llmFailureChain.classify(error, stackTrace);

// ---------------------------------------------------------------------------
// HTTP status classification
// ---------------------------------------------------------------------------

AppFailure? _classifyHttp(Object error, StackTrace? stackTrace) {
  if (error is! LlmHttpStatusError) return null;
  final status = error.statusCode;
  if (status == 429) {
    return AppFailure.rateLimit(
      message: error.message,
      scope: 'llm',
      code: error.vendorCode,
      retryAfter: _retryAfter(error.retryAfterHeader),
    );
  }
  if (_isContextWindow(error)) {
    return AppFailure.policyDenied(
      message: error.message,
      code: error.vendorCode ?? 'context_window_exceeded',
    );
  }
  if (status == 401) {
    return AppFailure.unauthenticated(
      message: error.message,
      code: error.vendorCode,
    );
  }
  if (status == 403) {
    return AppFailure.policyDenied(
      message: error.message,
      code: error.vendorCode,
    );
  }
  if (status == 408) {
    // The kernel has no `timeout` network reason; `connect` is documented as
    // "timed out before a response", which is exactly a 408.
    return AppFailure.network(
      message: error.message,
      statusCode: status,
      reason: NetworkFailureReason.connect,
      vendorCode: error.vendorCode,
    );
  }
  if (status >= 500) {
    return AppFailure.network(
      message: error.message,
      statusCode: status,
      reason: NetworkFailureReason.unknown,
      vendorCode: error.vendorCode,
    );
  }
  return null;
}

/// The longest `Retry-After` wait honored.
///
/// A hint beyond this is a server mistake (or clock skew) that would stall the
/// caller for no benefit, and an unbounded value could sleep for days.
const Duration _maxRetryAfter = Duration(hours: 1);

/// Parses `Retry-After` as seconds or as an HTTP date, or answers `null`.
///
/// The result is clamped to `[Duration.zero, _maxRetryAfter]`: a negative
/// header waits zero and an absurd one waits at most the ceiling.
Duration? _retryAfter(String? header) {
  if (header == null) return null;
  final trimmed = header.trim();
  final seconds = int.tryParse(trimmed);
  if (seconds != null) {
    // Clamp before scaling: seconds * 1e6 can overflow the microsecond int.
    return Duration(seconds: seconds.clamp(0, _maxRetryAfter.inSeconds));
  }
  final at = _parseHttpDate(trimmed);
  if (at == null) return null;
  return _clampRetryAfter(at.difference(DateTime.now()));
}

Duration _clampRetryAfter(Duration wait) {
  if (wait.isNegative) return Duration.zero;
  return wait > _maxRetryAfter ? _maxRetryAfter : wait;
}

/// Parses an HTTP-date (`Retry-After` allows one), or answers `null`.
///
/// IMF-fixdate (`Sun, 06 Nov 1994 08:49:37 GMT`) is the format RFC 9110
/// requires senders to use; the obsolete RFC 850 and asctime forms are not
/// worth carrying for a retry hint, and an unreadable header degrades to
/// "no wait" exactly like a malformed one does.
DateTime? _parseHttpDate(String value) {
  final match = _httpDatePattern.firstMatch(value);
  if (match == null) return null;
  final month = _httpMonths[match.group(2)!.toLowerCase()];
  if (month == null) return null;
  final day = int.parse(match.group(1)!);
  final year = int.parse(match.group(3)!);
  final hour = int.parse(match.group(4)!);
  final minute = int.parse(match.group(5)!);
  final second = int.parse(match.group(6)!);
  if (day < 1 || day > 31 || hour > 23 || minute > 59 || second > 60) {
    return null;
  }
  final at = DateTime.utc(year, month, day, hour, minute, second);
  // DateTime normalizes overflow (31 Feb becomes 3 Mar); reject it instead.
  if (at.day != day || at.month != month) return null;
  return at;
}

final RegExp _httpDatePattern = RegExp(
  r'^[A-Za-z]{3}, (\d{2}) ([A-Za-z]{3}) (\d{4}) '
  r'(\d{2}):(\d{2}):(\d{2}) GMT$',
);

const Map<String, int> _httpMonths = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

/// Whether the provider named a context-window overflow.
bool _isContextWindow(LlmHttpStatusError error) {
  final text = '${error.vendorCode ?? ''} ${error.message} ${error.body ?? ''}'
      .toLowerCase();
  return _contextWindowMarkers.any(text.contains);
}

const List<String> _contextWindowMarkers = [
  'context_length_exceeded',
  'context length',
  'context window',
  'maximum context',
  'too many tokens',
  'prompt is too long',
  'input is too long',
  'exceeds the maximum',
];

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

// ---------------------------------------------------------------------------
// Tool-call JSON classification
// ---------------------------------------------------------------------------

AppFailure? _classifyToolCallJson(Object error, StackTrace? stackTrace) {
  if (error is! FormatException) return null;
  final text = '${error.message} ${error.source ?? ''}'.toLowerCase();
  if (!text.contains('json')) return null;
  final toolish =
      text.contains('tool') ||
      text.contains('arguments') ||
      text.contains('function call');
  if (!toolish) return null;
  return AppFailure.boundaryViolation(
    message: 'Malformed tool-call JSON: ${error.message}',
    violations: [
      FieldViolation(
        path: '/toolCall/arguments',
        expected: 'valid JSON',
        actual: '${error.source ?? error.message}',
      ),
    ],
    code: 'tool_call_json',
  );
}

// ---------------------------------------------------------------------------
// Guarded provider dispatch
// ---------------------------------------------------------------------------

/// Runs one call across an ordered provider list with per-provider
/// circuit-breaking and concurrency bounds (issue #279).
///
/// Each provider name owns one [CircuitBreakerMiddleware] and one
/// [BulkheadMiddleware] for the dispatcher's lifetime, so a degraded provider
/// keeps its open breaker across calls while a healthy sibling keeps serving.
/// A call tries the providers in order and moves to the next one on failure,
/// except when the failure is a cancellation (the caller aborted the whole
/// dispatch) or the context is done.
///
/// Failures a provider raises are normalized through [classifyLlmFailure]
/// before the breaker sees them, so a raw `SocketException` counts as a
/// retryable network failure exactly like a typed one. Every failed attempt is
/// recorded on [flightRecorder] when one is supplied.
final class ResilientProviderDispatcher {
  /// Creates a dispatcher reading time from [clock].
  ///
  /// [failureThreshold] / [resetTimeout] configure each provider's breaker,
  /// [maxConcurrent] / [maxWaiting] its bulkhead. [flightRecorder] receives one
  /// failure record per failed attempt.
  ResilientProviderDispatcher({
    this.clock = const ZfaSystemClock(),
    this.failureThreshold = 3,
    this.resetTimeout = const Duration(seconds: 30),
    this.maxConcurrent = 4,
    this.maxWaiting = 0,
    this.flightRecorder,
  });

  /// The time source every breaker transition is decided on.
  final ZfaClock clock;

  /// Consecutive retryable failures that open a provider's breaker.
  final int failureThreshold;

  /// How long a breaker stays open before a probe.
  final Duration resetTimeout;

  /// Calls one provider's bulkhead runs at once.
  final int maxConcurrent;

  /// Calls one provider's bulkhead queues beyond [maxConcurrent].
  final int maxWaiting;

  /// Optional incident timeline receiving every failed attempt.
  final ZfaFlightRecorder? flightRecorder;

  final Map<String, _ProviderGuard> _guards = <String, _ProviderGuard>{};

  /// The breaker guarding [provider] right now.
  CircuitBreakerMiddleware<Object?, Object?> breakerFor(String provider) =>
      _guardFor(provider).breaker;

  /// The bulkhead bounding [provider] right now.
  BulkheadMiddleware<Object?, Object?> bulkheadFor(String provider) =>
      _guardFor(provider).bulkhead;

  /// Calls [call] on the first provider that answers `Ok`.
  ///
  /// [providers] is the ordered failover list. [context] is the ambient scope
  /// (a fresh root on [clock] when omitted). [operation] labels the flight
  /// records.
  Future<Result<T, AppFailure>> dispatch<T>({
    required List<String> providers,
    required Future<T> Function(String provider) call,
    ZfaContext? context,
    String operation = 'llm.dispatch',
  }) async {
    if (providers.isEmpty) {
      return Result<T, AppFailure>.err(
        AppFailure.boundaryViolation(
          message: 'No provider to dispatch to.',
          violations: const [
            FieldViolation(
              path: '/providers',
              expected: 'at least one provider',
              actual: '[]',
            ),
          ],
        ),
      );
    }
    final ctx = context ?? ZfaContext.root(clock: clock);
    AppFailure? last;
    for (final provider in providers) {
      final result = await _attempt(provider, call, ctx);
      if (result.isOk) return result;
      final failure = result.errorOrNull!;
      last = failure;
      flightRecorder?.recordFailure(
        failure,
        traceId: ctx.traceId,
        spanId: ctx.spanId,
        name: '$operation/$provider',
      );
      if (failure is CancelledFailure || ctx.isDone) return result;
    }
    return Result<T, AppFailure>.err(last!);
  }

  Future<Result<T, AppFailure>> _attempt<T>(
    String provider,
    Future<T> Function(String provider) call,
    ZfaContext context,
  ) async {
    final guard = _guardFor(provider);
    final result = await guard.pipeline.run(
      0,
      context,
      handler: (_, ctx) async {
        try {
          return Result<Object?, AppFailure>.ok(await call(provider));
        } on Object catch (error, stackTrace) {
          return Result<Object?, AppFailure>.err(
            classifyLlmFailure(error, stackTrace) ??
                AppFailure.from(error, stackTrace),
          );
        }
      },
    );
    return result.fold(
      (value) => Result<T, AppFailure>.ok(value as T),
      (failure) => Result<T, AppFailure>.err(failure),
    );
  }

  _ProviderGuard _guardFor(String provider) => _guards.putIfAbsent(
    provider,
    () => _ProviderGuard(
      clock: clock,
      failureThreshold: failureThreshold,
      resetTimeout: resetTimeout,
      maxConcurrent: maxConcurrent,
      maxWaiting: maxWaiting,
      channel: provider,
    ),
  );
}

/// One provider's long-lived breaker + bulkhead onion.
final class _ProviderGuard {
  _ProviderGuard({
    required ZfaClock clock,
    required int failureThreshold,
    required Duration resetTimeout,
    required int maxConcurrent,
    required int maxWaiting,
    required String channel,
  }) : breaker = CircuitBreakerMiddleware<Object?, Object?>(
         clock: clock,
         failureThreshold: failureThreshold,
         resetTimeout: resetTimeout,
         channel: channel,
       ),
       bulkhead = BulkheadMiddleware<Object?, Object?>(
         maxConcurrent: maxConcurrent,
         maxWaiting: maxWaiting,
         channel: channel,
       ) {
    // Bulkhead outermost: the kernel runs the list outermost-first, so a
    // saturated bulkhead's rejection never reaches the breaker and cannot
    // count as provider degradation.
    pipeline = ZfaPipeline<Object?, Object?>(middlewares: [bulkhead, breaker]);
  }

  final CircuitBreakerMiddleware<Object?, Object?> breaker;
  final BulkheadMiddleware<Object?, Object?> bulkhead;
  late final ZfaPipeline<Object?, Object?> pipeline;
}
