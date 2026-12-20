// Progressive backoff tests (issue #314): the delay schedule, the
// retry/no-retry decisions, and abort during a pending backoff.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

AgentContext _context() =>
    AgentContext(systemPrompt: 'test', messages: const <AgentMessage>[]);

AgentLoopConfig _config() => AgentLoopConfig(
  model: const Model(
    provider: 'test',
    modelId: 'test-model',
    contextWindow: 4096,
  ),
  convertToLlm: (messages) async => <Map<String, dynamic>>[],
);

AssistantMessage _failure(String body) => AssistantMessage(
  content: <dynamic>[TextBlock('LLM error: $body')],
  stopReason: StopReason.refused,
);

AssistantMessage _answer(String text) => AssistantMessage(
  content: <dynamic>[TextBlock(text)],
  stopReason: StopReason.endTurn,
);

/// An [LoopStreamFn] answering each attempt from [attempts] in order (the
/// last one repeats), recording the attempt numbers in [calls].
LoopStreamFn _scripted(List<List<AgentEvent>> attempts, {List<int>? calls}) {
  var index = 0;
  return ({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) {
    final position = index < attempts.length ? index : attempts.length - 1;
    final events = attempts[position];
    calls?.add(++index);
    return Stream<AgentEvent>.fromIterable(events);
  };
}

Future<List<AgentEvent>> _run(
  LoopStreamFn fn, {
  Completer<void>? abortSignal,
}) => fn(
  context: _context(),
  config: _config(),
  apiKey: 'test-key',
  abortSignal: abortSignal,
).toList();

void main() {
  group('ProviderBackoffPolicy', () {
    test('the delay grows exponentially and is capped', () {
      const policy = ProviderBackoffPolicy(
        maxAttempts: 5,
        initialDelay: Duration(milliseconds: 100),
        multiplier: 3,
        maxDelay: Duration(milliseconds: 500),
      );
      expect(policy.delayFor(1), const Duration(milliseconds: 100));
      expect(policy.delayFor(2), const Duration(milliseconds: 300));
      expect(policy.delayFor(3), const Duration(milliseconds: 500));
      expect(policy.delayFor(9), const Duration(milliseconds: 500));
    });

    test('jitter is deterministic per attempt', () {
      const policy = ProviderBackoffPolicy(jitter: 0.5);
      expect(policy.delayFor(2), policy.delayFor(2));
      expect(
        policy.delayFor(2),
        greaterThanOrEqualTo(const ProviderBackoffPolicy().delayFor(2)),
      );
    });

    test('jitter never exceeds the documented ceiling', () {
      const policy = ProviderBackoffPolicy(
        maxAttempts: 5,
        initialDelay: Duration(seconds: 5),
        maxDelay: Duration(seconds: 1),
        jitter: 1,
      );
      for (var attempt = 1; attempt <= 9; attempt++) {
        expect(policy.delayFor(attempt), lessThanOrEqualTo(policy.maxDelay));
      }
    });

    test('none disables retries', () {
      expect(ProviderBackoffPolicy.none.maxAttempts, 1);
    });

    test('a zero initial delay never overflows to NaN', () {
      const policy = ProviderBackoffPolicy(
        initialDelay: Duration.zero,
        jitter: 0.5,
      );
      expect(policy.delayFor(64), Duration.zero);
      // 2^1999 is double.infinity, so 0 * infinity used to be NaN.
      expect(policy.delayFor(2000), Duration.zero);
    });

    test('a huge exponent caps at maxDelay instead of overflowing', () {
      const policy = ProviderBackoffPolicy(
        initialDelay: Duration(milliseconds: 1),
        multiplier: 10,
        maxDelay: Duration(seconds: 2),
      );
      expect(policy.delayFor(400), const Duration(seconds: 2));
    });
  });

  group('isTransientProviderFailure', () {
    test('classifies statuses', () {
      expect(isTransientProviderFailure(_failure('429 - slow down')), isTrue);
      expect(isTransientProviderFailure(_failure('503 - unavailable')), isTrue);
      expect(isTransientProviderFailure(_failure('401 - bad key')), isFalse);
      expect(
        isTransientProviderFailure(_failure('400 - bad request')),
        isFalse,
      );
    });

    test('a 4xx body merely containing a status digit is not retried', () {
      expect(
        isTransientProviderFailure(
          _failure('400 - bad request: token count 429 exceeds the limit'),
        ),
        isFalse,
      );
    });

    test('classifies transport markers', () {
      expect(
        isTransientProviderFailure(_failure('read timeout while streaming')),
        isTrue,
      );
      expect(
        isTransientProviderFailure(_failure('connection reset by peer')),
        isTrue,
      );
    });

    test('an ordinary refusal is not retryable', () {
      final refusal = AssistantMessage(
        content: <dynamic>[TextBlock('I cannot help with that.')],
        stopReason: StopReason.refused,
      );
      expect(isTransientProviderFailure(refusal), isFalse);
    });
  });

  group('retryingLoopStreamFn', () {
    test('retries a 429 and yields only the successful end', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('429 - slow down'))],
          [
            MessageUpdate(message: _answer('hel')),
            MessageEnd(message: _answer('hello')),
          ],
        ], calls: calls),
        sleep: (delay) async => delays.add(delay),
      );

      final events = await _run(fn);

      expect(calls, [1, 2]);
      expect(delays, [const Duration(milliseconds: 500)]);
      final ends = events.whereType<MessageEnd>().toList();
      expect(ends, hasLength(1));
      expect((ends.single.message as AssistantMessage).text, 'hello');
    });

    test('abandons the failed attempt before retrying', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [
            MessageEnd(message: _failure('429 - slow down')),
            MessageEnd(message: _answer('stale tail of the failed attempt')),
          ],
          [MessageEnd(message: _answer('ok'))],
        ], calls: calls),
        sleep: (delay) async {},
      );

      final events = await _run(fn);

      expect(calls, [1, 2]);
      final ends = events.whereType<MessageEnd>().toList();
      expect(ends, hasLength(1));
      expect((ends.single.message as AssistantMessage).text, 'ok');
    });

    test('a provider retry hint replaces the policy delay', () async {
      final delays = <Duration>[];
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('429 - try again in 5s'))],
          [MessageEnd(message: _answer('ok'))],
        ], calls: calls),
        retryAfterOf: (_) => const Duration(seconds: 2),
        sleep: (delay) async => delays.add(delay),
      );

      await _run(fn);

      expect(calls, [1, 2]);
      expect(delays, [const Duration(seconds: 2)]);
    });

    test(
      'a provider retry hint above the ceiling is clamped to maxDelay',
      () async {
        final delays = <Duration>[];
        final fn = retryingLoopStreamFn(
          inner: _scripted([
            [MessageEnd(message: _failure('429 - slow down'))],
            [MessageEnd(message: _answer('ok'))],
          ], calls: <int>[]),
          retryAfterOf: (_) => const Duration(minutes: 5),
          sleep: (delay) async => delays.add(delay),
        );

        await _run(fn);

        expect(delays, [const Duration(seconds: 8)]);
      },
    );

    test('a negative provider retry hint waits zero', () async {
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('429 - slow down'))],
          [MessageEnd(message: _answer('ok'))],
        ], calls: <int>[]),
        retryAfterOf: (_) => const Duration(seconds: -5),
        sleep: (delay) async => delays.add(delay),
      );

      await _run(fn);

      expect(delays, [Duration.zero]);
    });

    test('gives up after the policy attempts', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('503 - unavailable'))],
        ], calls: calls),
        policy: const ProviderBackoffPolicy(
          initialDelay: Duration(milliseconds: 10),
        ),
        sleep: (delay) async => delays.add(delay),
      );

      final events = await _run(fn);

      expect(calls, [1, 2, 3]);
      expect(delays, [
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 20),
      ]);
      expect(events.whereType<MessageEnd>(), hasLength(1));
    });

    test('does not retry a 401', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('401 - bad key'))],
        ], calls: calls),
        sleep: (delay) async => delays.add(delay),
      );

      await _run(fn);

      expect(calls, [1]);
      expect(delays, isEmpty);
    });

    test('does not retry once content was streamed', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [
            MessageUpdate(message: _answer('partial')),
            MessageEnd(message: _failure('429 - slow down')),
          ],
        ], calls: calls),
        sleep: (delay) async => delays.add(delay),
      );

      final events = await _run(fn);

      expect(calls, [1]);
      expect(delays, isEmpty);
      expect(events, hasLength(2));
    });

    test('a successful turn passes through untouched', () async {
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _answer('fine'))],
        ]),
        sleep: (delay) async => delays.add(delay),
      );

      final events = await _run(fn);

      expect(events, hasLength(1));
      expect(delays, isEmpty);
    });

    test(
      'an abort during the backoff surfaces the failure, stops retry',
      () async {
        final calls = <int>[];
        final abort = Completer<void>();
        final delays = <Duration>[];
        final fn = retryingLoopStreamFn(
          inner: _scripted([
            [MessageEnd(message: _failure('429 - slow down'))],
            [MessageEnd(message: _answer('never'))],
          ], calls: calls),
          sleep: (delay) async {
            delays.add(delay);
            abort.complete();
          },
        );

        final events = await _run(fn, abortSignal: abort);

        expect(calls, [1]);
        expect(delays, hasLength(1));
        final ends = events.whereType<MessageEnd>().toList();
        expect(ends, hasLength(1));
        expect(
          (ends.single.message as AssistantMessage).text,
          'LLM error: 429 - slow down',
        );
      },
    );

    test('an abort during the default sleep cancels the delay timer', () async {
      final abort = Completer<void>();
      final calls = <int>[];
      final timers = <Timer>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted([
          [MessageEnd(message: _failure('429 - slow down'))],
          [MessageEnd(message: _answer('never'))],
        ], calls: calls),
      );

      final events = <AgentEvent>[];
      await runZoned(
        () async {
          final done = Completer<void>();
          fn(
            context: _context(),
            config: _config(),
            apiKey: 'test-key',
            abortSignal: abort,
          ).listen(events.add, onDone: done.complete);
          await Future<void>.delayed(Duration.zero);
          expect(timers, hasLength(1));
          expect(timers.single.isActive, isTrue);
          abort.complete();
          await done.future;
        },
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            final timer = parent.createTimer(zone, duration, callback);
            if (duration > Duration.zero) timers.add(timer);
            return timer;
          },
        ),
      );

      expect(calls, [1]);
      expect(timers.single.isActive, isFalse);
      expect(events.whereType<MessageEnd>(), hasLength(1));
    });

    test('retries a transient throw before any content', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner:
            ({
              required AgentContext context,
              required AgentLoopConfig config,
              required String apiKey,
              required Completer<void>? abortSignal,
            }) {
              calls.add(calls.length + 1);
              if (calls.length == 1) {
                throw TimeoutException('connect timed out');
              }
              return Stream<AgentEvent>.fromIterable([
                MessageEnd(message: _answer('ok')),
              ]);
            },
        sleep: (delay) async => delays.add(delay),
      );

      final events = await _run(fn);

      expect(calls, [1, 2]);
      expect(delays, [const Duration(milliseconds: 500)]);
      expect(events.whereType<MessageEnd>(), hasLength(1));
    });

    test('rethrows a non-transient throw before any content', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner:
            ({
              required AgentContext context,
              required AgentLoopConfig config,
              required String apiKey,
              required Completer<void>? abortSignal,
            }) {
              calls.add(1);
              throw StateError('bug');
            },
        sleep: (delay) async {},
      );

      await expectLater(_run(fn), throwsA(isA<StateError>()));
      expect(calls, hasLength(1));
    });

    test('a throw after content is never retried', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner:
            ({
              required AgentContext context,
              required AgentLoopConfig config,
              required String apiKey,
              required Completer<void>? abortSignal,
            }) async* {
              calls.add(1);
              yield MessageUpdate(message: _answer('partial'));
              throw TimeoutException('late');
            },
        sleep: (delay) async {},
      );

      await expectLater(_run(fn), throwsA(isA<TimeoutException>()));
      expect(calls, [1]);
    });
  });
}
