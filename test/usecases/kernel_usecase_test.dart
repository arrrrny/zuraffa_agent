@TestOn('vm')
library;

// The wrapper's use-case layer extends the kernel archetypes (issue #279):
// `ZfaUseCase` owns the cancellation checkpoint and the typed-failure fold,
// `ZfaStreamUseCase` re-checks the context before every emission, and
// `ZfaDurableUseCase` checkpoints through a task runner.

import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

final class _TestIntent implements ZorphyIntentBase {}

final class _OkUseCase extends ZfaUseCase<_TestIntent, int> {
  @override
  Future<int> execute(_TestIntent intent, ZfaContext ctx) async => 7;
}

final class _ThrowingUseCase extends ZfaUseCase<_TestIntent, int> {
  @override
  Future<int> execute(_TestIntent intent, ZfaContext ctx) async =>
      throw AppFailure.unexpected(message: 'boom');
}

final class _CountingStreamUseCase extends ZfaStreamUseCase<_TestIntent, int> {
  @override
  Stream<int> execute(_TestIntent intent, ZfaContext ctx) async* {
    for (var i = 0; i < 100 && !ctx.cancellation.isCancelled; i++) {
      yield i;
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  final intent = _TestIntent();

  group('ZfaUseCase', () {
    test('Ok passes through untouched', () async {
      final result = await _OkUseCase().call(intent, ZfaContext.root());
      expect(result.isOk, isTrue);
      expect(result.valueOrNull, 7);
    });

    test('a thrown AppFailure is folded into Err', () async {
      final result = await _ThrowingUseCase().call(intent, ZfaContext.root());
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.message, 'boom');
    });

    test('an aborted context is folded into Err(aborted.failure)', () async {
      final ctx = ZfaContext.root(
        cancellation: CancellationToken()..cancel('user abort'),
      );
      final result = await _OkUseCase().call(intent, ctx);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.message, 'user abort');
    });
  });

  group('ZfaStreamUseCase', () {
    test('emits values and closes', () async {
      final values = await _CountingStreamUseCase()
          .call(intent, ZfaContext.root())
          .take(3)
          .toList();
      expect(values, [0, 1, 2]);
    });

    test('a cancelled context surfaces one typed error and ends', () async {
      final token = CancellationToken();
      final ctx = ZfaContext.root(cancellation: token);
      final errors = <Object>[];
      final done = Completer<void>();
      final sub = _CountingStreamUseCase()
          .call(intent, ctx)
          .listen(
            (value) {
              if (value == 2) token.cancel('operator stop');
            },
            onError: errors.add,
            onDone: done.complete,
          );
      await done.future;
      await sub.cancel();
      expect(errors, hasLength(1));
      expect(errors.single, isA<CancelledFailure>());
    });
  });
}
