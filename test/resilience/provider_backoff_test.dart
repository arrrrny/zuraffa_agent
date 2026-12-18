// Progressive backoff for 429/transient provider responses (issue #314).
//
// The policy is a pure value (deterministic schedule, optional jitter) and the
// wrapper is a pi `LoopStreamFn`: it retries only an attempt that produced no
// content, honors a provider Retry-After hint, and stops the moment the turn
// is aborted.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import '../support/scripted_provider_server.dart';

const AgentContext _context = AgentContext(
  systemPrompt: '',
  messages: <AgentMessage>[],
);

const AgentLoopConfig _config = AgentLoopConfig(
  model: Model(provider: 'test', modelId: 'test', contextWindow: 1000),
  convertToLlm: _convert,
);

Future<List<Map<String, dynamic>>> _convert(
  List<AgentMessage> messages,
) async => const <Map<String, dynamic>>[];

/// One scripted attempt: returns the stream the n-th inner call serves.
typedef _Attempt = Stream<AgentEvent> Function();

/// A pi stream function serving [attempts] in order and recording each call.
LoopStreamFn _scripted(List<_Attempt> attempts, List<int> calls) {
  return ({
    required AgentContext context,
    required AgentLoopConfig config,
    required String apiKey,
    required Completer<void>? abortSignal,
  }) {
    final index = calls.length;
    calls.add(index);
    if (index >= attempts.length) {
      return const Stream<AgentEvent>.empty();
    }
    return attempts[index]();
  };
}

Stream<AgentEvent> _events(List<AgentEvent> events) =>
    Stream<AgentEvent>.fromIterable(events);

MessageEnd _refused(String errorText) => MessageEnd(
  message: AssistantMessage(
    content: <Object?>[TextBlock(errorText)],
    stopReason: StopReason.refused,
  ),
);

Stream<AgentEvent> _textTurn(String text) async* {
  yield MessageStart(message: AssistantMessage(content: const <Object?>[]));
  yield MessageUpdate(
    message: AssistantMessage(content: <Object?>[TextBlock(text)]),
  );
  yield MessageEnd(
    message: AssistantMessage(
      content: <Object?>[TextBlock(text)],
      stopReason: StopReason.endTurn,
    ),
  );
}

Future<List<AgentEvent>> _collect(
  LoopStreamFn fn, {
  Completer<void>? abortSignal,
}) => fn(
  context: _context,
  config: _config,
  apiKey: '',
  abortSignal: abortSignal,
).toList();

void main() {
  group('ProviderBackoffPolicy', () {
    test('none disables retrying', () {
      expect(ProviderBackoffPolicy.none.retries, isFalse);
      expect(ProviderBackoffPolicy.none.maxAttempts, 1);
      expect(const ProviderBackoffPolicy().retries, isTrue);
    });

    test('the delay schedule is exponential, capped, and exact by default', () {
      const policy = ProviderBackoffPolicy(
        initialDelay: Duration(milliseconds: 100),
        multiplier: 2,
        maxDelay: Duration(seconds: 1),
      );
      expect(policy.delayFor(1), const Duration(milliseconds: 100));
      expect(policy.delayFor(2), const Duration(milliseconds: 200));
      expect(policy.delayFor(3), const Duration(milliseconds: 400));
      expect(policy.delayFor(4), const Duration(milliseconds: 800));
      expect(policy.delayFor(5), const Duration(seconds: 1));
      expect(policy.delayFor(40), const Duration(seconds: 1));
    });

    test('a fractional multiplier compounds', () {
      const policy = ProviderBackoffPolicy(
        initialDelay: Duration(seconds: 1),
        multiplier: 1.5,
        maxDelay: Duration(seconds: 10),
      );
      expect(policy.delayFor(1), const Duration(seconds: 1));
      expect(policy.delayFor(2), const Duration(milliseconds: 1500));
      expect(policy.delayFor(3), const Duration(milliseconds: 2250));
    });

    test('jitter is deterministic, bounded, and seed-dependent', () {
      const base = ProviderBackoffPolicy(
        initialDelay: Duration(seconds: 1),
        jitter: 0.5,
        jitterSeed: 7,
      );
      const twin = ProviderBackoffPolicy(
        initialDelay: Duration(seconds: 1),
        jitter: 0.5,
        jitterSeed: 7,
      );
      const other = ProviderBackoffPolicy(
        initialDelay: Duration(seconds: 1),
        jitter: 0.5,
        jitterSeed: 8,
      );
      final schedule = <Duration>[
        for (var i = 1; i <= 6; i++) base.delayFor(i),
      ];
      expect(
        <Duration>[for (var i = 1; i <= 6; i++) twin.delayFor(i)],
        schedule,
        reason: 'same policy inputs pin the same schedule',
      );
      for (var i = 1; i <= 6; i++) {
        final exponential = math.min(1000000 * math.pow(2, i - 1), 30000000);
        expect(
          schedule[i - 1].inMicroseconds,
          inInclusiveRange(exponential * 0.5, exponential * 1.5),
          reason: 'attempt $i stays inside the jitter band of its capped base',
        );
      }
      final otherSchedule = <Duration>[
        for (var i = 1; i <= 6; i++) other.delayFor(i),
      ];
      expect(otherSchedule, isNot(schedule));
    });

    test('fromEnvironment reads the ZFA_AGENT_LLM_ keys defensively', () {
      final policy = ProviderBackoffPolicy.fromEnvironment(
        const <String, String>{
          'ZFA_AGENT_LLM_MAX_ATTEMPTS': '5',
          'ZFA_AGENT_LLM_INITIAL_DELAY_MS': '250',
          'ZFA_AGENT_LLM_BACKOFF_MULTIPLIER': '3',
          'ZFA_AGENT_LLM_MAX_DELAY_MS': '9000',
          'ZFA_AGENT_LLM_BACKOFF_JITTER': '0.25',
        },
      );
      expect(policy.maxAttempts, 5);
      expect(policy.initialDelay, const Duration(milliseconds: 250));
      expect(policy.multiplier, 3);
      expect(policy.maxDelay, const Duration(milliseconds: 9000));
      expect(policy.jitter, 0.25);

      final defaults = ProviderBackoffPolicy.fromEnvironment(
        const <String, String>{},
      );
      expect(defaults.maxAttempts, 3);
      expect(defaults.initialDelay, const Duration(milliseconds: 500));

      final clamped = ProviderBackoffPolicy.fromEnvironment(
        const <String, String>{
          'ZFA_AGENT_LLM_MAX_ATTEMPTS': '0',
          'ZFA_AGENT_LLM_BACKOFF_MULTIPLIER': '-2',
          'ZFA_AGENT_LLM_BACKOFF_JITTER': '4',
        },
      );
      expect(clamped.maxAttempts, 1);
      expect(clamped.multiplier, 1);
      expect(clamped.jitter, 1);

      final disabled = ProviderBackoffPolicy.fromEnvironment(
        const <String, String>{'ZFA_AGENT_LLM_MAX_ATTEMPTS': '1'},
      );
      expect(disabled.retries, isFalse);
    });
  });

  group('retryingLoopStreamFn', () {
    test('none returns the inner stream function unchanged', () {
      final inner = _scripted(const <_Attempt>[], <int>[]);
      expect(
        identical(
          retryingLoopStreamFn(
            inner: inner,
            policy: ProviderBackoffPolicy.none,
          ),
          inner,
        ),
        isTrue,
      );
    });

    test('a 429 with no content is retried and the turn completes', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => _events(<AgentEvent>[_refused('LLM error: 429 - slow down')]),
          () => _textTurn('hello'),
        ], calls),
        delay: (delay) async => delays.add(delay),
      );
      final events = await _collect(fn);
      expect(calls, hasLength(2));
      expect(delays, <Duration>[const Duration(milliseconds: 500)]);
      final ends = events.whereType<MessageEnd>().toList();
      expect(ends, hasLength(1));
      expect((ends.single.message as AssistantMessage).text, 'hello');
      expect(
        events.whereType<MessageEnd>().single.message,
        isA<AssistantMessage>().having(
          (m) => m.stopReason,
          'stopReason',
          StopReason.endTurn,
        ),
      );
    });

    test('5xx is retried too', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => _events(<AgentEvent>[
            _refused('LLM error: 503 - service unavailable'),
          ]),
          () => _textTurn('recovered'),
        ], calls),
        delay: (_) async {},
      );
      final events = await _collect(fn);
      expect(calls, hasLength(2));
      expect(
        (events.whereType<MessageEnd>().single.message as AssistantMessage)
            .text,
        'recovered',
      );
    });

    test('a timeout error is retried', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () =>
              Stream<AgentEvent>.error(TimeoutException('provider timed out')),
          () => _textTurn('after timeout'),
        ], calls),
        delay: (_) async {},
      );
      final events = await _collect(fn);
      expect(calls, hasLength(2));
      expect(
        (events.whereType<MessageEnd>().single.message as AssistantMessage)
            .text,
        'after timeout',
      );
    });

    test('401 and 400 are not retried', () async {
      for (final status in <int>[401, 400]) {
        final calls = <int>[];
        final fn = retryingLoopStreamFn(
          inner: _scripted(<_Attempt>[
            () => _events(<AgentEvent>[
              _refused('LLM error: $status - rejected'),
            ]),
            () => _textTurn('must not run'),
          ], calls),
          delay: (_) async {},
        );
        final events = await _collect(fn);
        expect(calls, hasLength(1), reason: 'status $status');
        expect(
          (events.whereType<MessageEnd>().single.message as AssistantMessage)
              .text,
          contains('LLM error: $status'),
        );
      }
    });

    test('an ordinary refusal is not retried', () async {
      final calls = <int>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => _events(<AgentEvent>[_refused('I cannot help with that')]),
          () => _textTurn('must not run'),
        ], calls),
        delay: (_) async {},
      );
      final events = await _collect(fn);
      expect(calls, hasLength(1));
      expect(
        (events.whereType<MessageEnd>().single.message as AssistantMessage)
            .text,
        'I cannot help with that',
      );
    });

    test('streamed text is never duplicated: no retry after content', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => _events(<AgentEvent>[
            MessageUpdate(
              message: AssistantMessage(
                content: <Object?>[const TextBlock('partial')],
              ),
            ),
            _refused('LLM error: 429 - slow down'),
          ]),
          () => _textTurn('must not run'),
        ], calls),
        delay: (delay) async => delays.add(delay),
      );
      final events = await _collect(fn);
      expect(calls, hasLength(1));
      expect(delays, isEmpty);
      final text = events
          .whereType<MessageUpdate>()
          .map((e) => (e.message as AssistantMessage).text)
          .join();
      expect(text, 'partial');
      expect(
        (events.whereType<MessageEnd>().single.message as AssistantMessage)
            .stopReason,
        StopReason.refused,
      );
    });

    test(
      'a streamed tool call is never duplicated: no retry after it',
      () async {
        final calls = <int>[];
        final fn = retryingLoopStreamFn(
          inner: _scripted(<_Attempt>[
            () => _events(<AgentEvent>[
              MessageUpdate(
                message: AssistantMessage(
                  content: <Object?>[
                    const ToolCallBlock(
                      id: 'call-1',
                      name: 'read_file',
                      arguments: <String, dynamic>{'path': 'a.dart'},
                    ),
                  ],
                ),
              ),
              _refused('LLM error: 500 - after the call'),
            ]),
            () => _textTurn('must not run'),
          ], calls),
          delay: (_) async {},
        );
        final events = await _collect(fn);
        expect(calls, hasLength(1));
        expect(
          events.whereType<MessageUpdate>().expand(
            (e) => (e.message as AssistantMessage).toolCalls,
          ),
          hasLength(1),
        );
      },
    );

    test(
      'a held MessageStart is not duplicated when the attempt retries',
      () async {
        final calls = <int>[];
        final fn = retryingLoopStreamFn(
          inner: _scripted(<_Attempt>[
            () => _events(<AgentEvent>[
              MessageStart(
                message: AssistantMessage(content: const <Object?>[]),
              ),
              _refused('LLM error: 429 - slow down'),
            ]),
            () => _textTurn('second'),
          ], calls),
          delay: (_) async {},
        );
        final events = await _collect(fn);
        expect(events.whereType<MessageStart>(), hasLength(1));
        expect(events.whereType<MessageUpdate>(), hasLength(1));
      },
    );

    test('exhausted attempts forward the last failure end', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => _events(<AgentEvent>[_refused('LLM error: 429 - one')]),
          () => _events(<AgentEvent>[_refused('LLM error: 429 - two')]),
          () => _events(<AgentEvent>[_refused('LLM error: 429 - three')]),
        ], calls),
        policy: const ProviderBackoffPolicy(
          initialDelay: Duration(milliseconds: 10),
        ),
        delay: (delay) async => delays.add(delay),
      );
      final events = await _collect(fn);
      expect(calls, hasLength(3));
      expect(delays, <Duration>[
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 20),
      ]);
      final end = events.whereType<MessageEnd>().single;
      expect((end.message as AssistantMessage).text, 'LLM error: 429 - three');
    });

    test('a Retry-After hint replaces the exponential delay', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => Stream<AgentEvent>.error(
            const LlmProviderError(
              statusCode: 429,
              message: 'slow down',
              retryAfterHeader: '2',
            ),
          ),
          () => _textTurn('ok'),
        ], calls),
        policy: const ProviderBackoffPolicy(
          initialDelay: Duration(milliseconds: 50),
        ),
        delay: (delay) async => delays.add(delay),
      );
      await _collect(fn);
      expect(calls, hasLength(2));
      expect(delays, <Duration>[const Duration(seconds: 2)]);
    });

    test('a Retry-After hint is capped by maxDelay', () async {
      const policy = ProviderBackoffPolicy(maxDelay: Duration(seconds: 5));
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => Stream<AgentEvent>.error(
            const LlmProviderError(
              statusCode: 429,
              message: 'slow down',
              retryAfterHeader: '3600',
            ),
          ),
          () => _textTurn('ok'),
        ], calls),
        policy: policy,
        delay: (delay) async => delays.add(delay),
      );
      await _collect(fn);
      expect(calls, hasLength(2));
      expect(delays, <Duration>[policy.maxDelay]);
    });

    test('a host retryAfter extractor is consulted', () async {
      final calls = <int>[];
      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[
          () => Stream<AgentEvent>.error(
            const LlmProviderError(statusCode: 429, message: 'slow down'),
          ),
          () => _textTurn('ok'),
        ], calls),
        delay: (delay) async => delays.add(delay),
        retryAfter: (error) => const Duration(seconds: 7),
      );
      await _collect(fn);
      expect(delays, <Duration>[const Duration(seconds: 7)]);
    });

    test(
      'an abort during a pending backoff stops the retry immediately',
      () async {
        final calls = <int>[];
        final abort = Completer<void>();
        final fn = retryingLoopStreamFn(
          inner: _scripted(<_Attempt>[
            () => _events(<AgentEvent>[_refused('LLM error: 429 - slow down')]),
            () => _textTurn('must not run'),
          ], calls),
          policy: const ProviderBackoffPolicy(maxAttempts: 5),
          delay: (delay) => Completer<void>().future,
        );
        final events = <AgentEvent>[];
        final done = fn(
          context: _context,
          config: _config,
          apiKey: '',
          abortSignal: abort,
        ).forEach(events.add);
        await Future<void>.delayed(Duration.zero);
        abort.complete();
        await done.timeout(const Duration(seconds: 5));
        expect(calls, hasLength(1));
        expect(events, isEmpty);
      },
    );

    test('an already-aborted turn never calls the provider', () async {
      final calls = <int>[];
      final abort = Completer<void>()..complete();
      final fn = retryingLoopStreamFn(
        inner: _scripted(<_Attempt>[() => _textTurn('must not run')], calls),
      );
      final events = await _collect(fn, abortSignal: abort);
      expect(calls, isEmpty);
      expect(events, isEmpty);
    });
  });

  group('retryingLoopStreamFn e2e (real pi client)', () {
    test('a scripted first 429 is retried and the turn completes', () async {
      final server = await ScriptedProviderServer.start();
      addTearDown(server.close);

      final delays = <Duration>[];
      final fn = retryingLoopStreamFn(
        inner: streamLLM,
        policy: const ProviderBackoffPolicy(
          initialDelay: Duration(milliseconds: 25),
        ),
        delay: (delay) async => delays.add(delay),
      );
      final context = AgentContext(
        systemPrompt: 'be terse',
        messages: <AgentMessage>[UserMessage.text('hi')],
      );
      final config = AgentLoopConfig(
        model: Model(
          provider: 'openai',
          modelId: 'gpt-test',
          contextWindow: 1000,
          baseUrl: server.baseUrl,
        ),
        convertToLlm: (messages) async => <Map<String, dynamic>>[
          for (final message in messages)
            if (message is UserMessage)
              <String, dynamic>{
                'role': 'user',
                'content': message.content
                    .whereType<TextBlock>()
                    .map((block) => block.text)
                    .join(),
              },
        ],
      );
      final events = await fn(
        context: context,
        config: config,
        apiKey: 'test-key',
        abortSignal: null,
      ).toList();
      await server.served.timeout(const Duration(seconds: 10));

      expect(server.statuses, <int>[429, 200]);
      expect(delays, <Duration>[const Duration(milliseconds: 25)]);
      final ends = events.whereType<MessageEnd>().toList();
      expect(ends, hasLength(1));
      final message = ends.single.message as AssistantMessage;
      expect(message.text, 'hello from pi');
      expect(message.stopReason, StopReason.endTurn);
    });
  });
}
