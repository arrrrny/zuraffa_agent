/// The wrapper's use-case template.
///
/// It mirrors the kernel's `ZfaUseCase` template (the intent is the subject,
/// [ZfaContext] is the ambient scope and always the last parameter, and
/// [call] runs the cooperative cancellation checkpoint before any work) while
/// keeping the operation body on the [Result] channel: [execute] answers
/// `Result<O, AppFailure>` directly, so the proof chain's trusted-boundary
/// rule holds for every method of a `*UseCase` class.
library;

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show AppFailure, Result, ZfaContext, ZfaContextAbortedException;

/// The async request/response use-case template.
///
/// [call] is the fixed entry point every consumer (the generated controller,
/// a CLI, a test) invokes: it checks cancellation once, then delegates to
/// [execute] and folds the typed abort or any [AppFailure] the body raises into
/// an `Err`, so a caller never sees an uncaught typed failure.
abstract base class AgentUseCase<I extends ZorphyIntentBase, O> {
  const AgentUseCase();

  Future<Result<O, AppFailure>> call(I intent, ZfaContext ctx) async {
    try {
      ctx.throwIfCancelled();
      return await execute(intent, ctx);
    } on ZfaContextAbortedException catch (aborted) {
      return Result<O, AppFailure>.err(aborted.failure);
    } on AppFailure catch (failure) {
      return Result<O, AppFailure>.err(failure);
    }
  }

  /// The operation's body. Implemented by subclasses; [call] owns the
  /// cancellation checkpoint and the typed-failure fold.
  Future<Result<O, AppFailure>> execute(I intent, ZfaContext ctx);
}
