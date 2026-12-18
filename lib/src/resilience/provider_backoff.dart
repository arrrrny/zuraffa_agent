/// Progressive backoff for transient provider responses on pi's live path
/// (issue #314).
///
/// pi owns the provider transport, and its OpenAI-compatible client has no
/// retry: a non-200 answer becomes one refused [MessageEnd] carrying
/// `LLM error: <status> - <body>`, and a thrown transport error becomes
/// `LLM error: <error>`. This module is the seam a host composes around pi's
/// client:
///
/// - [ProviderBackoffPolicy] is the value: max attempts, exponential
///   multiplier, delay cap, and optional deterministic jitter.
/// - [retryingLoopStreamFn] wraps pi's [LoopStreamFn] with it. It retries only
///   an attempt that produced no content (streamed text and tool calls are
///   never duplicated), honors a provider `Retry-After` hint when one can be
///   extracted, and stops the retry the moment the turn is aborted.
///
/// Only transient failures are retried: HTTP `429`, `5xx`, and timeouts. A
/// `401`/`400`, a context-window overflow, and an ordinary model refusal end
/// the turn exactly as they do without the wrapper.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:pi/pi.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'llm_resilience.dart';

/// How a retrying pi stream backs off between attempts (issue #314).
///
/// The delay before retry `n` (1-based) is
/// `min(initialDelay * multiplier^(n-1), maxDelay)`, scaled by the optional
/// deterministic jitter. Jitter is derived from [jitterSeed] and `n` with a
/// stable integer hash, so the same policy always produces the same schedule
/// (a test pins it exactly; a host still spreads retries across processes by
/// picking a seed).
final class ProviderBackoffPolicy {
  /// Creates a policy.
  ///
  /// [maxAttempts] counts the first call, so `1` disables retrying (see
  /// [none]). [jitter] is a fraction of the delay to vary by, in `[0, 1]`.
  const ProviderBackoffPolicy({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 500),
    this.multiplier = 2,
    this.maxDelay = const Duration(seconds: 30),
    this.jitter = 0,
    this.jitterSeed = 0,
  }) : assert(maxAttempts >= 1, 'maxAttempts counts the first call'),
       assert(multiplier >= 1, 'the delay must not shrink'),
       assert(jitter >= 0 && jitter <= 1, 'jitter is a fraction');

  /// One attempt, no retry: the wrapper is disabled.
  static const ProviderBackoffPolicy none = ProviderBackoffPolicy(
    maxAttempts: 1,
  );

  /// Reads a policy from `ZFA_AGENT_LLM_*` environment-style keys.
  ///
  /// Recognized keys: `ZFA_AGENT_LLM_MAX_ATTEMPTS` (default 3; `1` disables),
  /// `ZFA_AGENT_LLM_INITIAL_DELAY_MS` (500), `ZFA_AGENT_LLM_BACKOFF_MULTIPLIER`
  /// (2), `ZFA_AGENT_LLM_MAX_DELAY_MS` (30000) and
  /// `ZFA_AGENT_LLM_BACKOFF_JITTER` (0). An unparsable value falls back to its
  /// default, and out-of-range values are clamped, so a bad environment never
  /// throws at CLI start.
  factory ProviderBackoffPolicy.fromEnvironment(
    Map<String, String> environment,
  ) {
    int readInt(String key, int fallback) =>
        int.tryParse(environment[key] ?? '') ?? fallback;
    double readDouble(String key, double fallback) =>
        double.tryParse(environment[key] ?? '') ?? fallback;
    return ProviderBackoffPolicy(
      maxAttempts: math.max(1, readInt('ZFA_AGENT_LLM_MAX_ATTEMPTS', 3)),
      initialDelay: Duration(
        milliseconds: math.max(
          0,
          readInt('ZFA_AGENT_LLM_INITIAL_DELAY_MS', 500),
        ),
      ),
      multiplier: math.max(
        1,
        readDouble('ZFA_AGENT_LLM_BACKOFF_MULTIPLIER', 2),
      ),
      maxDelay: Duration(
        milliseconds: math.max(0, readInt('ZFA_AGENT_LLM_MAX_DELAY_MS', 30000)),
      ),
      jitter: math.max(
        0,
        math.min(1, readDouble('ZFA_AGENT_LLM_BACKOFF_JITTER', 0)),
      ),
    );
  }

  /// Total attempts one turn gets, the first call included.
  final int maxAttempts;

  /// The delay before the first retry.
  final Duration initialDelay;

  /// The growth factor of each subsequent delay.
  final double multiplier;

  /// The ceiling on the exponential delay, applied before jitter.
  final Duration maxDelay;

  /// The fraction of each delay to vary by, in `[0, 1]`; `0` is exact.
  final double jitter;

  /// Seed of the deterministic jitter sequence.
  final int jitterSeed;

  /// Whether this policy ever retries (`maxAttempts > 1`).
  bool get retries => maxAttempts > 1;

  /// The delay before retry number [retry] (1-based), after that many
  /// failed attempts.
  Duration delayFor(int retry) {
    assert(retry >= 1, 'retry numbers start at 1');
    final exponential =
        initialDelay.inMicroseconds * math.pow(multiplier, retry - 1);
    final cap = maxDelay.inMicroseconds;
    final capped = exponential > cap ? cap.toDouble() : exponential.toDouble();
    if (jitter == 0) return Duration(microseconds: capped.round());
    final factor = 1 - jitter + 2 * jitter * _unitHash(jitterSeed, retry);
    return Duration(microseconds: (capped * factor).round());
  }
}

/// A stable value in `[0, 1)` for ([seed], [attempt]).
///
/// A plain 31-bit LCG: no `Random`, no clock, identical on every run and
/// platform, so a jittered schedule is reproducible.
double _unitHash(int seed, int attempt) {
  var x = (seed * 1103515245 + 12345 + attempt * 2654435761) & 0x7fffffff;
  x = (x * 1103515245 + 12345) & 0x7fffffff;
  x = (x * 1103515245 + 12345) & 0x7fffffff;
  return x / 0x80000000;
}

/// Wraps pi's [LoopStreamFn] with [policy] backoff (issue #314).
///
/// [inner] is pi's streaming client ([streamLLM] on the live path). [delay]
/// awaits one backoff (defaults to `Future.delayed`; tests inject a recorder
/// that returns immediately). [retryAfter] extracts a provider hint from a
/// thrown error; by default a `Retry-After` header on an
/// [LlmHttpStatusError] is honored through [classifyLlmFailure].
///
/// A policy whose [ProviderBackoffPolicy.maxAttempts] is `1` returns [inner]
/// unchanged, so `none` disables the wrapper entirely.
LoopStreamFn retryingLoopStreamFn({
  required LoopStreamFn inner,
  ProviderBackoffPolicy policy = const ProviderBackoffPolicy(),
  Future<void> Function(Duration delay)? delay,
  Duration? Function(Object error)? retryAfter,
}) {
  if (!policy.retries) return inner;
  final wait = delay ?? Future<void>.delayed;
  final hint = retryAfter ?? _retryAfterFromError;
  return ({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) async* {
    for (var attempt = 1; ; attempt++) {
      if (_aborted(abortSignal)) return;
      MessageStart? heldStart;
      var forwarded = false;
      MessageEnd? failedEnd;
      Object? failedError;
      StackTrace? failedStack;

      try {
        await for (final event in inner(
          context: context,
          config: config,
          apiKey: apiKey,
          abortSignal: abortSignal,
        )) {
          if (event is MessageStart) {
            // Held: an attempt that retries must not leave a start behind.
            heldStart = event;
            continue;
          }
          if (event is MessageUpdate) {
            if (_carriesContent(event.message)) {
              if (heldStart != null) {
                yield heldStart;
                heldStart = null;
              }
              forwarded = true;
            } else if (!forwarded) {
              continue;
            }
            yield event;
            continue;
          }
          if (event is MessageEnd) {
            if (!forwarded && _isRetryableEnd(event)) {
              failedEnd = event;
              break;
            }
            if (heldStart != null) {
              yield heldStart;
              heldStart = null;
            }
            yield event;
            return;
          }
          // Anything else is a side effect: never replay it.
          if (heldStart != null) {
            yield heldStart;
            heldStart = null;
          }
          forwarded = true;
          yield event;
        }
      } on Object catch (error, stackTrace) {
        if (forwarded) rethrow;
        if (_aborted(abortSignal)) return;
        if (!_isRetryableError(error)) rethrow;
        failedError = error;
        failedStack = stackTrace;
      }

      if (failedEnd == null && failedError == null) return;
      if (_aborted(abortSignal)) return;
      if (attempt >= policy.maxAttempts) {
        if (heldStart != null) yield heldStart;
        if (failedEnd != null) {
          yield failedEnd;
        } else {
          Error.throwWithStackTrace(failedError!, failedStack!);
        }
        return;
      }
      final hintDelay = failedError == null ? null : hint(failedError);
      final backoff = hintDelay == null
          ? policy.delayFor(attempt)
          : Duration(
              microseconds: math.min(
                hintDelay.inMicroseconds,
                policy.maxDelay.inMicroseconds,
              ),
            );
      if (!await _waitThroughAbort(wait, backoff, abortSignal)) return;
    }
  };
}

bool _aborted(Completer<void>? abortSignal) =>
    abortSignal?.isCompleted ?? false;

/// Awaits [delay] unless the turn is aborted first; answers whether to go on.
Future<bool> _waitThroughAbort(
  Future<void> Function(Duration delay) wait,
  Duration delay,
  Completer<void>? abortSignal,
) async {
  if (abortSignal == null) {
    await wait(delay);
    return true;
  }
  if (abortSignal.isCompleted) return false;
  await Future.any<void>(<Future<void>>[wait(delay), abortSignal.future]);
  return !abortSignal.isCompleted;
}

/// Whether a message carries content a retry would duplicate.
bool _carriesContent(AgentMessage message) {
  if (message is! AssistantMessage) return true;
  return message.content.isNotEmpty;
}

/// Whether an end event is a transient provider failure worth retrying.
bool _isRetryableEnd(MessageEnd event) {
  final message = event.message;
  if (message is! AssistantMessage) return false;
  if (message.stopReason != StopReason.refused) return false;
  if (message.toolCalls.isNotEmpty) return false;
  return _isRetryableErrorText(message.text);
}

final RegExp _llmErrorStatus = RegExp(r'LLM error:\s*(\d{3})');

/// Classifies pi's `LLM error: …` text: 429/5xx/timeout retry, the rest not.
bool _isRetryableErrorText(String text) {
  final match = _llmErrorStatus.firstMatch(text);
  if (match != null) {
    final status = int.parse(match.group(1)!);
    return status == 429 || status >= 500;
  }
  final lower = text.toLowerCase();
  if (!lower.contains('llm error')) return false;
  return _transientMarkers.any(lower.contains);
}

const List<String> _transientMarkers = <String>[
  'timeout',
  'timed out',
  'deadline exceeded',
  'connection reset',
  'connection closed',
  'broken pipe',
  'temporarily unavailable',
  'socketexception',
  'service unavailable',
];

/// Whether a thrown error is transient (429/5xx/timeout/transport).
bool _isRetryableError(Object error) {
  if (error is TimeoutException) return true;
  final failure = classifyLlmFailure(error);
  if (failure is RateLimitFailure) return true;
  if (failure is NetworkFailure) {
    final status = failure.statusCode;
    if (status != null) return status >= 500;
    return failure.reason == NetworkFailureReason.connect ||
        failure.reason == NetworkFailureReason.reset;
  }
  return false;
}

/// The provider's `Retry-After` hint, read through the shared classifier.
Duration? _retryAfterFromError(Object error) {
  final failure = classifyLlmFailure(error);
  return failure is RateLimitFailure ? failure.retryAfter : null;
}
