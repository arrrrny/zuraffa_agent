@TestOn('vm')
library;

// Contract of the AgentUseCase template (review finding on #270): `call`
// passes Ok through untouched and folds a thrown AppFailure or an aborted
// context into Err, so a subclass never has to hand-roll the try/catch.

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

final class _TestIntent implements ZorphyIntentBase {}

final class _OkUseCase extends AgentUseCase<_TestIntent, int> {
  @override
  Future<Result<int, AppFailure>> execute(
    _TestIntent intent,
    ZfaContext ctx,
  ) async => const Result<int, AppFailure>.ok(7);
}

final class _ThrowingUseCase extends AgentUseCase<_TestIntent, int> {
  @override
  Future<Result<int, AppFailure>> execute(
    _TestIntent intent,
    ZfaContext ctx,
  ) async => throw AppFailure.unexpected(message: 'boom');
}

void main() {
  final intent = _TestIntent();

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
}
