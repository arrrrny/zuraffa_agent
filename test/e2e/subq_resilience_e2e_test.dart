// Real-provider e2e: the resilience seams around a live pi call.
//
// ResilientProviderDispatcher runs one call across an ordered provider list
// with per-provider circuit breaking; these tests fail a provider over and
// check that the real SUBQ endpoint still answers, then that an opened
// breaker fails fast instead of hammering the dead provider.
//
// Needs SUBQ credentials; runs only in the integration lane:
//   dart test -P integration test/e2e
@Tags(['integration'])
@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support/subq_e2e.dart';

void main() {
  final subq = resolveSubqE2eConfig();
  final skip = subq == null
      ? 'SUBQ credentials are not available (SUBQ_API_KEY or '
            '~/.kimi-code/config.toml)'
      : null;

  test('a failing provider fails over to the live endpoint', () async {
    final dispatcher = ResilientProviderDispatcher(failureThreshold: 2);
    final result = await dispatcher.dispatch<String>(
      providers: ['dead', 'SUBQ'],
      call: (provider) async {
        if (provider == 'dead') {
          throw const LlmProviderError(
            statusCode: 429,
            message: 'rate limited',
            retryAfterHeader: '1',
            vendorCode: 'rate_limit_error',
          );
        }
        final turn = await runTurn(
          subq!.newAgent(),
          'Reply with exactly: RESILIENT',
        );
        return turn.finalText;
      },
    );

    expect(result.isOk, isTrue, reason: '${result.errorOrNull}');
    expect(result.valueOrNull, contains('RESILIENT'));
    expect(dispatcher.breakerFor('dead').consecutiveFailures, 1);
  }, skip: skip);

  test(
    'an opened breaker fails fast instead of calling the provider',
    () async {
      final dispatcher = ResilientProviderDispatcher(failureThreshold: 2);
      var deadCalls = 0;
      Future<Result<String, AppFailure>> dispatchDead() =>
          dispatcher.dispatch<String>(
            providers: ['dead'],
            call: (provider) async {
              deadCalls++;
              throw const LlmProviderError(
                statusCode: 503,
                message: 'unavailable',
              );
            },
          );

      expect((await dispatchDead()).isErr, isTrue);
      expect((await dispatchDead()).isErr, isTrue);
      expect(dispatcher.breakerFor('dead').state, ZfaCircuitState.open);

      final afterOpen = await dispatchDead();
      expect(afterOpen.isErr, isTrue);
      expect(
        deadCalls,
        2,
        reason: 'the open breaker called the provider again',
      );

      final live = await dispatcher.dispatch<String>(
        providers: ['dead', 'SUBQ'],
        call: (provider) async {
          if (provider == 'dead') {
            deadCalls++;
            throw const LlmProviderError(
              statusCode: 503,
              message: 'unavailable',
            );
          }
          final turn = await runTurn(subq!.newAgent(), 'Say OK.');
          return turn.finalText;
        },
      );
      expect(live.isOk, isTrue, reason: '${live.errorOrNull}');
      expect(live.valueOrNull, isNotEmpty);
    },
    skip: skip,
  );
}
