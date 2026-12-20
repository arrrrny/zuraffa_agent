/// Progressive backoff for rate-limited and transient provider responses.
///
/// pi owns the provider transport and does not retry: a non-200 response is
/// folded into a refused assistant message. This seam wraps pi's
/// [LoopStreamFn] so one turn may be retried with an exponential, capped
/// delay before that refusal reaches the agent loop (issue #314).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:pi/pi.dart';

import 'llm_resilience.dart';

/// How many attempts one provider turn gets and how long it waits between
/// them.
final class ProviderBackoffPolicy {
  /// Creates a policy.
  ///
  /// [maxAttempts] counts the first attempt. [multiplier] must be at least 1
  /// and [jitter] a fraction in `0..1`.
  const ProviderBackoffPolicy({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 500),
    this.multiplier = 2,
    this.maxDelay = const Duration(seconds: 8),
    this.jitter = 0,
  }) : assert(maxAttempts >= 1, 'maxAttempts must allow one attempt'),
       assert(multiplier >= 1, 'multiplier must not shrink the delay'),
       assert(jitter >= 0 && jitter <= 1, 'jitter is a fraction in 0..1');

  /// No retry: exactly pi's behavior.
  static const ProviderBackoffPolicy none = ProviderBackoffPolicy(
    maxAttempts: 1,
  );

  /// Total attempts, the first included.
  final int maxAttempts;

  /// The wait after the first failed attempt.
  final Duration initialDelay;

  /// Growth factor per further failure.
  final double multiplier;

  /// The delay ceiling.
  final Duration maxDelay;

  /// How much of each delay may be spread, as a fraction in `0..1`.
  ///
  /// The spread is derived from the attempt number, never from `Random()`, so
  /// the schedule is reproducible.
  final double jitter;

  /// The wait after the [attempt]-th (1-based) failed attempt.
  Duration delayFor(int attempt) {
    if (attempt < 1 || initialDelay <= Duration.zero) return Duration.zero;
    final ceiling = math.max(0, maxDelay.inMicroseconds).toDouble();
    final grown =
        initialDelay.inMicroseconds * math.pow(multiplier, attempt - 1);
    // A large exponent makes pow overflow to infinity (and 0 * infinity is
    // NaN); both collapse onto the ceiling instead of crashing on round().
    final capped = grown.isFinite
        ? math.min<double>(grown.toDouble(), ceiling)
        : ceiling;
    if (jitter == 0) return Duration(microseconds: capped.round());
    final spread = capped * jitter;
    final fraction = ((attempt * 2654435761) % 1000) / 1000;
    final jittered = math.min<double>(capped + spread * fraction, ceiling);
    return Duration(microseconds: jittered.round());
  }
}

/// pi folds an HTTP refusal as `LLM error: <status> - <body>`; anchored on
/// that token so a 4xx body that merely contains the digits is not retried.
final RegExp _llmErrorStatus = RegExp(r'llm error:\s*(429|5\d\d)\b');

/// Whether a refused assistant message is a transient provider failure.
///
/// Matches the shapes pi folds into the message: an `LLM error: <status>`
/// text with a 429/5xx status, or a transport marker (timeout, reset, socket).
/// A 401/400 or an ordinary refusal is not retryable.
bool isTransientProviderFailure(AssistantMessage message) {
  if (message.stopReason != StopReason.refused) return false;
  final text = message.text.toLowerCase();
  if (!text.contains('llm error')) return false;
  if (_llmErrorStatus.hasMatch(text)) return true;
  const markers = [
    'rate limit',
    'too many requests',
    'timeout',
    'timed out',
    'connection reset',
    'connection closed',
    'broken pipe',
    'socket',
    'temporarily unavailable',
    'overloaded',
  ];
  return markers.any(text.contains);
}

/// Wraps [inner] with progressive backoff.
///
/// A failed attempt is retried only when it emitted no content at all
/// ([MessageStart] or [MessageUpdate]): once text or tool-call deltas were
/// streamed, a retry would duplicate them, so the failure passes through.
/// A transient exception thrown before any content is retried the same way.
/// [sleep] is injectable for tests; [onRetry] observes each scheduled
/// message-level retry (a retryable refused message) and is not called for an
/// exception-driven retry.
/// [retryAfterOf] may extract the provider's own retry hint (for example from
/// the error body); when it answers a duration it replaces the policy delay,
/// clamped to `[Duration.zero, policy.maxDelay]`. An abort during the backoff
/// surfaces the last failure instead of dropping it.
LoopStreamFn retryingLoopStreamFn({
  required LoopStreamFn inner,
  ProviderBackoffPolicy policy = const ProviderBackoffPolicy(),
  Future<void> Function(Duration delay) sleep = _sleep,
  bool Function(AssistantMessage message) isRetryable =
      isTransientProviderFailure,
  Duration? Function(AssistantMessage failure)? retryAfterOf,
  void Function(int attempt, Duration delay, AssistantMessage failure)? onRetry,
}) {
  return ({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) async* {
    for (var attempt = 1; ; attempt++) {
      var sawContent = false;
      AssistantMessage? failure;
      Object? thrown;
      StackTrace? thrownStack;
      try {
        await for (final event in inner(
          context: context,
          config: config,
          apiKey: apiKey,
          abortSignal: abortSignal,
        )) {
          if (event is MessageStart || event is MessageUpdate) {
            sawContent = true;
          } else if (event is MessageEnd && event.message is AssistantMessage) {
            final message = event.message as AssistantMessage;
            if (!sawContent &&
                attempt < policy.maxAttempts &&
                isRetryable(message)) {
              failure = message;
              // Abandon the failed attempt: nothing the inner stream emits
              // after the retryable end may reach the agent loop.
              break;
            }
          }
          yield event;
        }
      } on Object catch (error, stackTrace) {
        if (sawContent ||
            attempt >= policy.maxAttempts ||
            !_isRetryableThrown(error)) {
          rethrow;
        }
        thrown = error;
        thrownStack = stackTrace;
      }
      if (failure == null && thrown == null) return;
      if (abortSignal?.isCompleted ?? false) {
        for (final event in _terminalFailure(failure, thrown, thrownStack)) {
          yield event;
        }
        return;
      }
      final hinted = failure == null
          ? policy.delayFor(attempt)
          : (retryAfterOf?.call(failure) ?? policy.delayFor(attempt));
      final delay = _clampDelay(hinted, policy.maxDelay);
      if (failure != null) onRetry?.call(attempt, delay, failure);
      await _sleepUnlessAborted(delay, abortSignal, sleep);
      if (abortSignal?.isCompleted ?? false) {
        for (final event in _terminalFailure(failure, thrown, thrownStack)) {
          yield event;
        }
        return;
      }
    }
  };
}

/// The last failure of an aborted attempt: a retryable end is re-surfaced as
/// its [MessageEnd], a thrown error rethrown with its original stack.
Iterable<AgentEvent> _terminalFailure(
  AssistantMessage? failure,
  Object? thrown,
  StackTrace? thrownStack,
) {
  if (failure != null) return [MessageEnd(message: failure)];
  Error.throwWithStackTrace(thrown!, thrownStack!);
}

/// Whether a thrown error is a transient provider failure worth a retry.
bool _isRetryableThrown(Object error) =>
    error is TimeoutException ||
    (classifyLlmFailure(error)?.isRetryable ?? false);

Duration _clampDelay(Duration delay, Duration maxDelay) {
  final ceiling = maxDelay.isNegative ? Duration.zero : maxDelay;
  if (delay.isNegative) return Duration.zero;
  return delay > ceiling ? ceiling : delay;
}

Future<void> _sleep(Duration delay) => Future<void>.delayed(delay);

Future<void> _sleepUnlessAborted(
  Duration delay,
  Completer<void>? abortSignal,
  Future<void> Function(Duration) sleep,
) async {
  if (abortSignal == null) return sleep(delay);
  if (abortSignal.isCompleted) return;
  // An injected sleep owns its timer; only the default one can be cancelled.
  if (sleep != _sleep) {
    await Future.any<void>([sleep(delay), abortSignal.future]);
    return;
  }
  final done = Completer<void>();
  final timer = Timer(delay, () {
    if (!done.isCompleted) done.complete();
  });
  unawaited(
    abortSignal.future.then((_) {
      timer.cancel();
      if (!done.isCompleted) done.complete();
    }),
  );
  await done.future;
}
