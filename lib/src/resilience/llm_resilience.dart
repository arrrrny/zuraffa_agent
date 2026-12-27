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

part 'llm_resilience/http_classification.dart';
part 'llm_resilience/transport_classification.dart';
part 'llm_resilience/tool_call_json.dart';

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
