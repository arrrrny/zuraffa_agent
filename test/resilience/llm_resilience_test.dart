// LLM/provider resilience proofs (issue #279).
//
// The classifier normalizes provider/transport errors into the kernel's
// typed failure vocabulary, and the dispatcher composes CircuitBreaker +
// Bulkhead per provider with failover across them.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart' show ZfaVirtualClock;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// An error whose runtime type is not a transport type but whose message is.
final class _StreamDisconnect implements Exception {
  const _StreamDisconnect();

  @override
  String toString() => 'StateError: SSE connection closed while receiving data';
}

/// Mimics `dart:io`'s private `_HttpException` runtime type, which the
/// classifier must recognize by name (the engine cannot import `dart:io`).
final class _HttpException implements Exception {
  const _HttpException(this.message);

  final String message;

  @override
  String toString() => 'HttpException: $message';
}

/// Mimics `package:http`'s `ClientException` runtime type.
final class ClientException implements Exception {
  const ClientException(this.message);

  final String message;

  @override
  String toString() => 'ClientException: $message';
}

void main() {
  group('classifyLlmFailure', () {
    test('HTTP 429 becomes a RateLimitFailure carrying Retry-After', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(
          statusCode: 429,
          message: 'slow down',
          retryAfterHeader: '2',
          vendorCode: 'rate_limit_exceeded',
        ),
      );
      expect(failure, isA<RateLimitFailure>());
      final rate = failure! as RateLimitFailure;
      expect(rate.retryAfter, const Duration(seconds: 2));
      expect(rate.scope, 'llm');
      expect(rate.code, 'rate_limit_exceeded');
      expect(rate.isRetryable, isTrue);
    });

    test('HTTP 401 becomes an UnauthenticatedFailure', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(
          statusCode: 401,
          message: 'invalid api key',
          vendorCode: 'invalid_api_key',
        ),
      );
      expect(failure, isA<UnauthenticatedFailure>());
      expect(failure!.code, 'invalid_api_key');
      expect(failure.isRetryable, isFalse);
    });

    test('HTTP 403 becomes a PolicyDeniedFailure', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(
          statusCode: 403,
          message: 'model not allowed for this key',
          vendorCode: 'permission_denied',
        ),
      );
      expect(failure, isA<PolicyDeniedFailure>());
      expect(failure!.code, 'permission_denied');
    });

    test('HTTP 408 becomes a NetworkFailure carrying the status', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(statusCode: 408, message: 'request timeout'),
      );
      expect(failure, isA<NetworkFailure>());
      final network = failure! as NetworkFailure;
      expect(network.statusCode, 408);
      expect(network.reason, NetworkFailureReason.connect);
    });

    test('HTTP 500 stays a NetworkFailure', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(statusCode: 500, message: 'boom'),
      );
      expect(failure, isA<NetworkFailure>());
      expect((failure! as NetworkFailure).statusCode, 500);
    });

    test('a context-window overflow becomes a PolicyDeniedFailure', () {
      final failure = classifyLlmFailure(
        const LlmProviderError(
          statusCode: 400,
          message: 'This model maximum context length is 128000 tokens',
          vendorCode: 'context_length_exceeded',
        ),
      );
      expect(failure, isA<PolicyDeniedFailure>());
      expect((failure! as PolicyDeniedFailure).code, 'context_length_exceeded');
    });

    test('a DNS socket error becomes NetworkFailure(dns)', () {
      final failure = classifyLlmFailure(
        const SocketException('Failed host lookup: api.example.com'),
      );
      expect(failure, isA<NetworkFailure>());
      expect((failure! as NetworkFailure).reason, NetworkFailureReason.dns);
    });

    test('a TLS handshake error becomes NetworkFailure(tls)', () {
      final failure = classifyLlmFailure(
        const HandshakeException('CERTIFICATE_VERIFY_FAILED'),
      );
      expect(failure, isA<NetworkFailure>());
      expect((failure! as NetworkFailure).reason, NetworkFailureReason.tls);
    });

    test('a socket reset becomes NetworkFailure(reset)', () {
      final failure = classifyLlmFailure(
        const SocketException('Connection reset by peer'),
      );
      expect((failure! as NetworkFailure).reason, NetworkFailureReason.reset);
    });

    test('an SSE disconnect becomes NetworkFailure(reset, sse_disconnect)', () {
      final failure = classifyLlmFailure(const _StreamDisconnect());
      expect(failure, isA<NetworkFailure>());
      final network = failure! as NetworkFailure;
      expect(network.reason, NetworkFailureReason.reset);
      expect(network.vendorCode, 'sse_disconnect');
    });

    test('malformed tool-call JSON becomes a BoundaryViolationFailure', () {
      final failure = classifyLlmFailure(
        FormatException(
          'Unexpected end of JSON input',
          '{"tool": "lookup", "arguments": ',
        ),
      );
      expect(failure, isA<BoundaryViolationFailure>());
      final boundary = failure! as BoundaryViolationFailure;
      expect(boundary.violations.single.path, '/toolCall/arguments');
      expect(boundary.code, 'tool_call_json');
    });

    test('an unrelated FormatException is not claimed', () {
      expect(classifyLlmFailure(const FormatException('bad int')), isNull);
    });

    test('an unrelated error is not claimed', () {
      expect(classifyLlmFailure(StateError('nope')), isNull);
    });

    test('LlmProviderError names its status, vendor code and message', () {
      expect(
        const LlmProviderError(
          statusCode: 429,
          message: 'slow',
          vendorCode: 'v',
        ).toString(),
        'LlmProviderError(429, v): slow',
      );
      expect(
        const LlmProviderError(statusCode: 500, message: 'boom').toString(),
        'LlmProviderError(500): boom',
      );
    });

    test('Retry-After accepts an HTTP date, and a past date waits zero', () {
      RateLimitFailure retryAfterOf(String header) =>
          classifyLlmFailure(
                LlmProviderError(
                  statusCode: 429,
                  message: 'slow',
                  retryAfterHeader: header,
                ),
              )!
              as RateLimitFailure;

      final soon = retryAfterOf(
        HttpDate.format(
          DateTime.now().toUtc().add(const Duration(seconds: 120)),
        ),
      );
      expect(soon.retryAfter, isNotNull);
      expect(soon.retryAfter!.inSeconds, inInclusiveRange(110, 120));

      expect(
        retryAfterOf(HttpDate.format(DateTime.utc(2000))).retryAfter,
        Duration.zero,
      );
    });

    test('an unreadable Retry-After degrades to no wait', () {
      RateLimitFailure retryAfterOf(String header) =>
          classifyLlmFailure(
                LlmProviderError(
                  statusCode: 429,
                  message: 'slow',
                  retryAfterHeader: header,
                ),
              )!
              as RateLimitFailure;

      for (final header in <String>[
        'not a date',
        'Sun, 06 Xxx 1994 08:49:37 GMT',
        'Sun, 06 Nov 1994 25:49:37 GMT',
        'Sun, 31 Feb 1994 08:49:37 GMT',
      ]) {
        expect(retryAfterOf(header).retryAfter, isNull, reason: header);
      }
    });

    test('Retry-After is clamped to a non-negative bounded wait', () {
      RateLimitFailure retryAfterOf(String header) =>
          classifyLlmFailure(
                LlmProviderError(
                  statusCode: 429,
                  message: 'slow',
                  retryAfterHeader: header,
                ),
              )!
              as RateLimitFailure;

      expect(retryAfterOf('-30').retryAfter, Duration.zero);
      expect(retryAfterOf('0').retryAfter, Duration.zero);
      expect(retryAfterOf('999999999999').retryAfter, const Duration(hours: 1));
      expect(
        retryAfterOf(
          HttpDate.format(DateTime.now().toUtc().add(const Duration(hours: 2))),
        ).retryAfter,
        const Duration(hours: 1),
      );
    });

    test('an HTTP transport error keeps its protocol family', () {
      final reset =
          classifyLlmFailure(
                const HttpException('Connection closed before full header'),
              )!
              as NetworkFailure;
      expect(reset.reason, NetworkFailureReason.reset);
      expect(reset.vendorCode, 'http');

      final protocol =
          classifyLlmFailure(const HttpException('Unexpected response format'))!
              as NetworkFailure;
      expect(protocol.reason, NetworkFailureReason.protocol);
    });

    test(
      'the private _HttpException runtime type is an HTTP transport error',
      () {
        final failure =
            classifyLlmFailure(
                  const _HttpException('Connection closed before full header'),
                )!
                as NetworkFailure;
        expect(failure.reason, NetworkFailureReason.reset);
        expect(failure.vendorCode, 'http');
      },
    );

    test('a ClientException is an HTTP transport error', () {
      final failure =
          classifyLlmFailure(
                const ClientException('Connection closed while receiving data'),
              )!
              as NetworkFailure;
      expect(failure.reason, NetworkFailureReason.reset);
      expect(failure.vendorCode, 'http');
    });

    test('a socket error names every offline hint', () {
      NetworkFailureReason? reasonOf(String message) =>
          (classifyLlmFailure(SocketException(message))! as NetworkFailure)
              .reason;

      expect(reasonOf('Network is unreachable'), NetworkFailureReason.offline);
      expect(reasonOf('No route to host'), NetworkFailureReason.offline);
      expect(reasonOf('device offline'), NetworkFailureReason.offline);
      expect(reasonOf('Connection refused'), NetworkFailureReason.connect);
    });

    test('a malformed tool-call JSON names every toolish hint', () {
      for (final source in <String>['arguments {"a":', 'function call {"a":']) {
        final failure =
            classifyLlmFailure(
                  FormatException('Unexpected end of JSON input', source),
                )!
                as BoundaryViolationFailure;
        expect(failure.code, 'tool_call_json', reason: source);
      }
    });
  });

  group('ResilientProviderDispatcher', () {
    test('fails over to the next provider when the first fails', () async {
      final dispatcher = ResilientProviderDispatcher(clock: ZfaVirtualClock(1));
      final tried = <String>[];
      final result = await dispatcher.dispatch(
        providers: ['a', 'b'],
        call: (provider) async {
          tried.add(provider);
          if (provider == 'a') {
            throw const LlmProviderError(statusCode: 429, message: '429');
          }
          return 'answer';
        },
      );
      expect(result.valueOrNull, 'answer');
      expect(tried, ['a', 'b']);
      expect(dispatcher.breakerFor('a').consecutiveFailures, 1);
      expect(dispatcher.breakerFor('a').state, ZfaCircuitState.closed);
    });

    test('a tripped breaker fails fast without calling the provider', () async {
      final clip = ZfaVirtualClock(2);
      final dispatcher = ResilientProviderDispatcher(
        clock: clip,
        failureThreshold: 2,
        resetTimeout: const Duration(seconds: 10),
      );
      var calls = 0;
      Future<Result<String, AppFailure>> call() => dispatcher.dispatch(
        providers: ['a'],
        call: (_) async {
          calls++;
          throw const LlmProviderError(statusCode: 503, message: 'down');
        },
      );

      await call();
      await call();
      expect(calls, 2);
      expect(dispatcher.breakerFor('a').state, ZfaCircuitState.open);

      final third = await call();
      expect(calls, 2, reason: 'the open breaker short-circuits the call');
      expect(third.isErr, isTrue);
      expect(third.errorOrNull?.code, 'circuit_open');

      // After the reset timeout one probe is admitted; a success closes it.
      clip.advance(const Duration(seconds: 11));
      final probe = await dispatcher.dispatch(
        providers: ['a'],
        call: (_) async => 'ok',
      );
      expect(probe.valueOrNull, 'ok');
      expect(dispatcher.breakerFor('a').state, ZfaCircuitState.closed);
    });

    test('the bulkhead bounds in-flight calls per provider', () async {
      final dispatcher = ResilientProviderDispatcher(
        clock: ZfaVirtualClock(3),
        maxConcurrent: 1,
      );
      final gate = Completer<void>();
      final first = dispatcher.dispatch(
        providers: ['a'],
        call: (_) async {
          await gate.future;
          return 1;
        },
      );
      // Let the first call take the only slot.
      await Future<void>.delayed(Duration.zero);

      final second = await dispatcher.dispatch(
        providers: ['a'],
        call: (_) async => 2,
      );
      expect(second.isErr, isTrue);
      expect(second.errorOrNull, isA<RateLimitFailure>());
      expect(second.errorOrNull?.message, contains('Bulkhead'));
      // A local capacity verdict is not endpoint degradation: the outer
      // bulkhead rejects before the breaker ever runs.
      expect(dispatcher.breakerFor('a').consecutiveFailures, 0);
      expect(dispatcher.breakerFor('a').state, ZfaCircuitState.closed);

      gate.complete();
      expect((await first).valueOrNull, 1);
      expect(dispatcher.bulkheadFor('a').inFlight, 0);
    });

    test('records each failed attempt on the flight recorder', () async {
      final clock = ZfaVirtualClock(4);
      final recorder = ZfaFlightRecorder(
        clock: clock,
        maxEntries: 16,
        maxBytes: 1 << 16,
      );
      final dispatcher = ResilientProviderDispatcher(
        clock: clock,
        flightRecorder: recorder,
      );
      await dispatcher.dispatch(
        providers: ['a', 'b'],
        call: (provider) async {
          if (provider == 'a') {
            throw const LlmProviderError(statusCode: 429, message: '429');
          }
          return 'ok';
        },
      );
      final failures = recorder.records
          .where((record) => record.kind == ZfaFlightRecordKind.failure)
          .toList();
      expect(failures, hasLength(1));
      expect(failures.single.name, 'llm.dispatch/a');
    });

    test('a cancellation stops the failover', () async {
      final dispatcher = ResilientProviderDispatcher(clock: ZfaVirtualClock(5));
      final token = CancellationToken();
      final tried = <String>[];
      final result = await dispatcher.dispatch(
        providers: ['a', 'b'],
        context: ZfaContext.root(cancellation: token),
        call: (provider) async {
          tried.add(provider);
          token.cancel('user abort');
          throw const SocketException('Connection reset by peer');
        },
      );
      expect(result.isErr, isTrue);
      expect(tried, ['a']);
    });

    test('an unclassified provider error becomes the kernel default', () async {
      final dispatcher = ResilientProviderDispatcher(clock: ZfaVirtualClock(7));
      final result = await dispatcher.dispatch<String>(
        providers: ['a'],
        call: (_) async => throw StateError('nope'),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<AppFailure>());
    });

    test('an empty provider list is a typed boundary violation', () async {
      final dispatcher = ResilientProviderDispatcher(clock: ZfaVirtualClock(6));
      final result = await dispatcher.dispatch<String>(
        providers: const [],
        call: (_) async => 'never',
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<BoundaryViolationFailure>());
    });
  });
}
