// Real-provider e2e: progressive backoff (issue #314).
//
// The first attempt is scripted as a 429 refusal; the retry wrapper must wait
// its backoff and then reach the live SUBQ endpoint, which answers the turn.
//
// Needs SUBQ credentials; runs only in the integration lane:
//   dart test -P integration test/e2e
@Tags(['integration'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support/subq_e2e.dart';

void main() {
  final subq = resolveSubqE2eConfig();
  final skip = subq == null
      ? 'SUBQ credentials are not available (SUBQ_API_KEY or '
            '~/.kimi-code/config.toml)'
      : null;

  test(
    'a scripted 429 is retried with backoff and the real provider answers',
    () async {
      final live = subq!;
      var attempts = 0;
      final delays = <Duration>[];
      Stream<AgentEvent> inner({
        required AgentContext context,
        required AgentLoopConfig config,
        required String apiKey,
        required Completer<void>? abortSignal,
      }) {
        attempts++;
        if (attempts == 1) {
          return Stream<AgentEvent>.fromIterable(<AgentEvent>[
            MessageEnd(
              message: AssistantMessage(
                content: <dynamic>[TextBlock('LLM error: 429 - rate limited')],
                stopReason: StopReason.refused,
              ),
            ),
          ]);
        }
        return streamLLM(
          context: context,
          config: config,
          apiKey: apiKey,
          abortSignal: abortSignal,
        );
      }

      final agent = Agent(
        model: live.model,
        getApiKey: (_) async => live.apiKey,
        loopStreamFn: retryingLoopStreamFn(
          inner: inner,
          sleep: (delay) async => delays.add(delay),
        ),
      );

      final turn = await runTurn(agent, 'Reply with exactly: BACKOFF');

      expect(turn.finalText, contains('BACKOFF'));
      // A second live 429 is correct behavior, not a failure: the wrapper
      // keeps retrying up to the policy's attempts.
      expect(attempts, greaterThanOrEqualTo(2));
      expect(delays, hasLength(attempts - 1));
      expect(delays.first, const Duration(milliseconds: 500));
    },
    skip: skip,
  );
}
