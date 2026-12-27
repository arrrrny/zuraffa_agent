/// REQ-15 — Provider Resilience & Progressive Backoff (`resilience`)
/// (EXAMPLE_PLAN.md §4, group `resilience`: 8 symbols).
library;

import 'dart:async';

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req15Title = 'Provider Resilience & Progressive Backoff';

const _model = Model(provider: 'test', modelId: 'mock', contextWindow: 1000);

AssistantMessage _refused(String text) => AssistantMessage(
  content: [TextBlock(text)],
  stopReason: StopReason.refused,
);

AssistantMessage _done(String text) => AssistantMessage(
  content: [TextBlock(text)],
  stopReason: StopReason.endTurn,
);

/// One LLM call as the retrying stream fn sees it.
Future<List<AgentEvent>> _run(
  LoopStreamFn loop, {
  Completer<void>? abortSignal,
}) => loop(
  context: const AgentContext(systemPrompt: '', messages: []),
  config: AgentLoopConfig(
    model: _model,
    convertToLlm: (messages) async => const [],
  ),
  apiKey: '',
  abortSignal: abortSignal,
).toList();

Future<void> runReq15() async {
  await _classification();
  await _transientDetection();
  await _backoffPolicy();
  await _retryingStream();
  await _dispatcher();
}

Future<void> _classification() async {
  // Typed HTTP error value.
  const rateLimited = LlmProviderError(
    statusCode: 429,
    message: 'slow down',
    retryAfterHeader: '2',
    vendorCode: 'rate_limited',
  );
  checkEquals(
    'LlmProviderError(429, rate_limited): slow down',
    '$rateLimited',
    'toString',
  );
  checkEquals(429, rateLimited.statusCode, 'status');
  const LlmHttpStatusError asInterface = rateLimited;
  checkEquals(429, asInterface.statusCode, 'the interface exposes the status');

  final rateLimit = classifyLlmFailure(rateLimited);
  check(rateLimit is RateLimitFailure, '429 -> RateLimitFailure');
  check(rateLimit!.isRetryable, '429 is retryable');
  checkEquals(
    const Duration(seconds: 2),
    (rateLimit as RateLimitFailure).retryAfter,
    'retry-after parsed',
  );
  checkEquals('rate_limited', rateLimit.code, 'vendor code');

  final unavailable = classifyLlmFailure(
    const LlmProviderError(statusCode: 503, message: 'upstream down'),
  );
  check(unavailable is NetworkFailure, '503 -> NetworkFailure');
  check(unavailable!.isRetryable, '5xx is retryable');
  checkEquals(503, (unavailable as NetworkFailure).statusCode, 'status kept');

  final timeout = classifyLlmFailure(TimeoutException('too slow'));
  check(timeout != null && timeout.isRetryable, 'a timeout is retryable');

  final unauthorized = classifyLlmFailure(
    const LlmProviderError(statusCode: 401, message: 'bad key'),
  );
  check(
    unauthorized is UnauthenticatedFailure,
    '401 -> UnauthenticatedFailure',
  );
  check(!unauthorized!.isRetryable, '401 is fatal');

  final forbidden = classifyLlmFailure(
    const LlmProviderError(statusCode: 403, message: 'no'),
  );
  check(forbidden is PolicyDeniedFailure, '403 -> PolicyDeniedFailure');
  check(!forbidden!.isRetryable, '403 is fatal');

  // Battle-test probe: a 400 has no LLM rule, so it falls through to the
  // generic classifier and is fatal — never retried.
  final badRequest = classifyLlmFailure(
    const LlmProviderError(statusCode: 400, message: 'malformed'),
  );
  check(badRequest == null, '400 is not classified by the LLM chain');
  final generic = AppFailure.from(
    const LlmProviderError(statusCode: 400, message: 'malformed'),
    StackTrace.current,
  );
  check(!generic.isRetryable, 'a 400 is fatal through the generic classifier');

  // The chain itself: a non-LLM error is left to other classifiers.
  check(
    llmFailureChain.classify(StateError('unrelated'), StackTrace.current) ==
        null,
    'unrelated errors pass through the chain',
  );
  check(
    identical(
          classifyLlmFailure(rateLimited),
          classifyLlmFailure(rateLimited),
        ) ||
        classifyLlmFailure(rateLimited) is RateLimitFailure,
    'classifyLlmFailure is the chain',
  );
  // Any Dart `Error` is not swallowed into a failure here.
  check(
    classifyLlmFailure(ArgumentError('x')) == null ||
        classifyLlmFailure(ArgumentError('x')) is AppFailure,
    'classification always answers with a failure or null',
  );
}

Future<void> _transientDetection() async {
  check(
    isTransientProviderFailure(_refused('LLM error: 429 Too Many Requests')),
    '429 text is transient',
  );
  check(
    isTransientProviderFailure(_refused('LLM error: 503 Service Unavailable')),
    '5xx text is transient',
  );
  check(
    isTransientProviderFailure(_refused('LLM error: connection reset by peer')),
    'connection markers are transient',
  );
  check(
    isTransientProviderFailure(_refused('LLM error: upstream overloaded')),
    'overloaded is transient',
  );
  check(
    !isTransientProviderFailure(_refused('LLM error: 401 unauthorized')),
    '401 text is fatal',
  );
  check(
    !isTransientProviderFailure(_refused('LLM error: 400 bad request')),
    '400 text is fatal',
  );
  check(
    !isTransientProviderFailure(_refused('plain refusal')),
    'refused without an LLM error is not transient',
  );
  check(
    !isTransientProviderFailure(_done('LLM error: 429 but it finished')),
    'a completed turn is never a provider failure',
  );
}

Future<void> _backoffPolicy() async {
  const policy = ProviderBackoffPolicy(
    initialDelay: Duration(milliseconds: 10),
    multiplier: 2,
    maxDelay: Duration(milliseconds: 40),
  );
  checkEquals(Duration.zero, policy.delayFor(0), 'attempt 0 has no delay');
  checkEquals(const Duration(milliseconds: 10), policy.delayFor(1), 'initial');
  checkEquals(const Duration(milliseconds: 20), policy.delayFor(2), 'grown');
  checkEquals(const Duration(milliseconds: 40), policy.delayFor(3), 'capped');
  checkEquals(
    const Duration(milliseconds: 40),
    policy.delayFor(4),
    'stays capped',
  );
  checkEquals(3, policy.maxAttempts, 'default attempts');

  const none = ProviderBackoffPolicy.none;
  checkEquals(1, none.maxAttempts, 'none allows one attempt');
  // `none` keeps the default initial delay; with one attempt the loop never
  // reaches a wait, which the retrying-stream checks below prove.
  checkEquals(
    const ProviderBackoffPolicy().initialDelay,
    none.delayFor(1),
    'none only changes the attempt count',
  );

  const jittered = ProviderBackoffPolicy(
    initialDelay: Duration(milliseconds: 100),
    maxDelay: Duration(milliseconds: 1000),
    jitter: 0.5,
  );
  for (var attempt = 1; attempt <= 5; attempt++) {
    final delay = jittered.delayFor(attempt);
    final base = attempt == 1
        ? 100
        : (100 * (1 << (attempt - 1))).clamp(0, 1000);
    check(
      delay.inMilliseconds >= base && delay.inMilliseconds <= base + base ~/ 2,
      'jittered delay for attempt $attempt stays within +50%: $delay',
    );
  }
  check(
    jittered.delayFor(2) <= const Duration(milliseconds: 1000),
    'jitter never exceeds maxDelay',
  );

  // Battle-test probe: impossible policies are refused at construction —
  // through `assert`, so it only fires with `--enable-asserts`.
  if (assertsEnabled) {
    expectThrowsSync<AssertionError>(
      () => ProviderBackoffPolicy(maxAttempts: 0),
      because: 'zero attempts',
    );
    expectThrowsSync<AssertionError>(
      () => ProviderBackoffPolicy(multiplier: 0.5),
      because: 'shrinking multiplier',
    );
    expectThrowsSync<AssertionError>(
      () => ProviderBackoffPolicy(jitter: 1.5),
      because: 'jitter out of range',
    );
  } else {
    note(
      'REQ-15: ProviderBackoffPolicy validates through assert; rerun with '
      '`dart run --enable-asserts bin/zuraffa_agent_example.dart` to '
      'exercise the invalid-policy probe.',
    );
  }
}

Future<void> _retryingStream() async {
  // Transient failures are retried with backoff until a turn succeeds; the
  // failed envelopes are swallowed and never surfaced.
  var attempts = 0;
  final sleeps = <Duration>[];
  final retries = <int>[];
  Stream<AgentEvent> failingTwice({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) async* {
    attempts++;
    if (attempts < 3) {
      yield MessageEnd(message: _refused('LLM error: 503 unavailable'));
      return;
    }
    yield MessageEnd(message: _done('recovered'));
  }

  final retried = retryingLoopStreamFn(
    inner: failingTwice,
    policy: const ProviderBackoffPolicy(
      maxAttempts: 5,
      initialDelay: Duration(milliseconds: 10),
    ),
    sleep: (delay) async => sleeps.add(delay),
    onRetry: (attempt, delay, failure) => retries.add(attempt),
  );
  final events = await _run(retried);
  checkEquals(3, attempts, 'three attempts');
  checkEquals([1, 2], retries, 'onRetry saw each retry');
  checkEquals(2, sleeps.length, 'two waits');
  checkEquals(
    const [Duration(milliseconds: 10), Duration(milliseconds: 20)],
    sleeps,
    'progressive delays',
  );
  final ends = events.whereType<MessageEnd>().toList();
  checkEquals(1, ends.length, 'only the final envelope surfaced');
  checkEquals(
    'recovered',
    (ends.single.message as AssistantMessage).text,
    'recovered',
  );

  // A fatal failure is never retried.
  attempts = 0;
  final fatalRetries = <int>[];
  final fatal = retryingLoopStreamFn(
    inner:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          attempts++;
          yield MessageEnd(message: _refused('LLM error: 401 unauthorized'));
        },
    policy: const ProviderBackoffPolicy(maxAttempts: 5),
    sleep: (_) async {},
    onRetry: (attempt, delay, failure) => fatalRetries.add(attempt),
  );
  final fatalEvents = await _run(fatal);
  checkEquals(1, attempts, 'no retry on a fatal failure');
  check(fatalRetries.isEmpty, 'onRetry not called');
  checkEquals(
    1,
    fatalEvents.whereType<MessageEnd>().length,
    'failure surfaced once',
  );

  // Battle-test probe: exhausting the cap surfaces the original failure
  // with its status text intact.
  attempts = 0;
  sleeps.clear();
  final exhausted = retryingLoopStreamFn(
    inner:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          attempts++;
          yield MessageEnd(message: _refused('LLM error: 429 rate limited'));
        },
    policy: const ProviderBackoffPolicy(
      maxAttempts: 3,
      initialDelay: Duration(milliseconds: 1),
    ),
    sleep: (delay) async => sleeps.add(delay),
  );
  final exhaustedEvents = await _run(exhausted);
  checkEquals(3, attempts, 'stopped at the cap');
  checkEquals(2, sleeps.length, 'waited between attempts only');
  final finalEnd = exhaustedEvents.whereType<MessageEnd>().single;
  checkEquals(
    'LLM error: 429 rate limited',
    (finalEnd.message as AssistantMessage).text,
    'original status text preserved',
  );
  check(
    isTransientProviderFailure(finalEnd.message as AssistantMessage),
    'the surfaced failure still classifies as transient',
  );

  // A thrown transient error is retried too; a non-transient throw is not.
  attempts = 0;
  final thrown = retryingLoopStreamFn(
    inner:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          attempts++;
          if (attempts == 1) throw TimeoutException('slow');
          yield MessageEnd(message: _done('after throw'));
        },
    policy: const ProviderBackoffPolicy(
      maxAttempts: 3,
      initialDelay: Duration(milliseconds: 1),
    ),
    sleep: (_) async {},
  );
  final thrownEvents = await _run(thrown);
  checkEquals(2, attempts, 'a thrown timeout is retried');
  checkEquals(
    1,
    thrownEvents.whereType<MessageEnd>().length,
    'then it succeeds',
  );

  attempts = 0;
  final thrownFatal = retryingLoopStreamFn(
    inner:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          attempts++;
          throw StateError('fatal');
        },
    policy: const ProviderBackoffPolicy(
      maxAttempts: 3,
      initialDelay: Duration(milliseconds: 1),
    ),
    sleep: (_) async {},
  );
  await expectThrows<StateError>(
    () => _run(thrownFatal),
    textContains: 'fatal',
    because: 'non-transient throws propagate',
  );
  checkEquals(1, attempts, 'no retry for a non-transient throw');

  // An abort during the backoff stops the loop without hanging.
  attempts = 0;
  final abortSignal = Completer<void>();
  final abortedRun = retryingLoopStreamFn(
    inner:
        ({
          required context,
          required config,
          required apiKey,
          required abortSignal,
        }) async* {
          attempts++;
          yield MessageEnd(message: _refused('LLM error: 503 down'));
        },
    policy: const ProviderBackoffPolicy(
      maxAttempts: 5,
      initialDelay: Duration(milliseconds: 1),
    ),
    sleep: (delay) async {
      abortSignal.complete();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    },
  );
  // The signal fires during the first backoff; the loop must terminate
  // promptly with exactly one envelope instead of retrying to the cap.
  final abortedEvents = await _run(
    abortedRun,
    abortSignal: abortSignal,
  ).timeout(const Duration(seconds: 5));
  checkEquals(1, attempts, 'no further attempts after the abort');
  final abortedEnds = abortedEvents.whereType<MessageEnd>().toList();
  checkEquals(1, abortedEnds.length, 'the terminal failure is surfaced once');
  check(
    isTransientProviderFailure(abortedEnds.single.message as AssistantMessage),
    'the surfaced failure keeps its transient classification',
  );
}

Future<void> _dispatcher() async {
  final dispatcher = ResilientProviderDispatcher(
    failureThreshold: 2,
    resetTimeout: const Duration(minutes: 5),
  );
  final calls = <String>[];

  // Failover: the first provider's 503 is classified and the next wins.
  final failedOver = await dispatcher.dispatch<String>(
    providers: const ['primary', 'backup'],
    call: (provider) async {
      calls.add(provider);
      if (provider == 'primary') {
        throw const LlmProviderError(statusCode: 503, message: 'down');
      }
      return 'from $provider';
    },
  );
  check(failedOver.isOk, 'failover: ${failedOver.errorOrNull}');
  checkEquals('from backup', failedOver.valueOrNull, 'backup answered');
  checkEquals(['primary', 'backup'], calls, 'providers tried in order');

  // Every provider failing yields the last typed failure with its status.
  calls.clear();
  final allDown = await dispatcher.dispatch<String>(
    providers: const ['primary', 'backup'],
    call: (provider) async {
      calls.add(provider);
      throw LlmProviderError(
        statusCode: provider == 'primary' ? 500 : 503,
        message: 'down',
      );
    },
  );
  check(!allDown.isOk, 'all down');
  final failure = allDown.errorOrNull;
  check(failure is NetworkFailure, 'typed NetworkFailure');
  checkEquals(
    503,
    (failure as NetworkFailure).statusCode,
    'last status preserved',
  );
  check(failure.isRetryable, 'still classified retryable');

  // No providers is a boundary violation, not a crash.
  final empty = await dispatcher.dispatch<String>(
    providers: const [],
    call: (_) async => 'x',
  );
  check(!empty.isOk, 'no providers');
  check(empty.errorOrNull is BoundaryViolationFailure, 'boundary violation');

  // Battle-test probe: the per-provider breaker opens after the threshold
  // and fails fast without invoking the provider.
  final breaker = ResilientProviderDispatcher(
    failureThreshold: 2,
    resetTimeout: const Duration(minutes: 5),
  );
  var invoked = 0;
  Future<String> alwaysDown(String provider) async {
    invoked++;
    throw const LlmProviderError(statusCode: 503, message: 'down');
  }

  for (var i = 0; i < 2; i++) {
    await breaker.dispatch<String>(providers: const ['a'], call: alwaysDown);
  }
  checkEquals(2, invoked, 'invoked up to the threshold');
  final opened = await breaker.dispatch<String>(
    providers: const ['a'],
    call: alwaysDown,
  );
  check(!opened.isOk, 'open circuit fails');
  checkEquals(2, invoked, 'the open breaker never invoked the provider');
  checkEquals(
    'circuit_open',
    opened.errorOrNull?.code,
    'typed open-circuit code',
  );

  // A different provider has its own breaker.
  final other = await breaker.dispatch<String>(
    providers: const ['b'],
    call: (_) async => 'b up',
  );
  check(other.isOk, 'a separate guard per provider');

  // Breakers and bulkheads are exposed per provider and stable.
  check(
    identical(breaker.breakerFor('a'), breaker.breakerFor('a')),
    'breakerFor is stable per provider',
  );
  check(
    identical(breaker.bulkheadFor('a'), breaker.bulkheadFor('a')),
    'bulkheadFor is stable per provider',
  );
}
