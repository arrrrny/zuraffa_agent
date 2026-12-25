// Supervised dispatch for the supervisor runner: binding an intent's recovery
// decoder and effect, dispatching it under the journal, serializing calls, and
// the middleware-backed use case the kernel supervisor runs.
part of '../agent_supervisor_runner.dart';

extension _AgentSupervisorDispatch on AgentSupervisorRunner {
  /// Binds [sideEffect] for [intentName], keeping the first decoder.
  ///
  /// A repeated turn of the same intent replaces only its effect (a fresh
  /// turn body), never its decoder: the kernel registry already holds the
  /// first one, and a second decoder for the same name is refused outright.
  void _bindForDispatch(
    String intentName,
    ZorphyIntentBase Function(Map<String, Object?>) decodeIntent,
    Future<void> Function(ZorphyIntentBase intent) sideEffect,
  ) {
    final existing = _bindings[intentName];
    if (existing == null) {
      bind(
        intentName: intentName,
        decodeIntent: decodeIntent,
        sideEffect: sideEffect,
      );
      return;
    }
    _bindings[intentName] = _Binding(
      decodeIntent: existing.decodeIntent,
      sideEffect: sideEffect,
    );
  }

  /// Dispatches one intent; returns `null` on success, the failure otherwise.
  ///
  /// A raw error escaping the use case is normalized here: the kernel keeps
  /// raw errors observable, and the supervisor still has the record pending.
  Future<AppFailure?> _dispatch(
    String intentName,
    Map<String, Object?> wirePayload,
  ) async {
    try {
      final result = await _supervisor.dispatch(
        intentName,
        wirePayload,
        _context,
      );
      return result.errorOrNull;
    } on AppFailure catch (failure) {
      return failure;
    } on Object catch (error, stackTrace) {
      return AppFailure.from(error, stackTrace);
    }
  }

  /// Runs [action] after every previously queued action settled.
  ///
  /// The queue tail never carries an error: a failed action completes its gate
  /// in a `finally`, so one failure cannot poison the actions behind it.
  Future<T> _serialized<T>(Future<T> Function() action) async {
    final previous = _tail;
    final gate = Completer<void>();
    _tail = gate.future;
    await previous;
    try {
      if (_suspended) {
        throw AppFailure.cancelled(
          message: 'agent supervisor suspended by app lifecycle',
        );
      }
      return await action();
    } finally {
      gate.complete();
    }
  }
}

/// One intent's recovery decoder and current effect.
final class _Binding {
  const _Binding({required this.decodeIntent, required this.sideEffect});

  final ZorphyIntentBase Function(Map<String, Object?>) decodeIntent;
  final Future<void> Function(ZorphyIntentBase intent) sideEffect;
}

/// The use case the supervisor runs: delegates to the intent's bound effect.
final class _SideEffectUseCase extends ZfaUseCase<ZorphyIntentBase, void> {
  _SideEffectUseCase(
    this._intentName,
    this._bindings,
    this._middleware,
    this._flightRecorder,
  );

  final String _intentName;
  final Map<String, _Binding> _bindings;
  final ZfaPipeline<ZorphyIntentBase, void> _middleware;
  final ZfaFlightRecorder? _flightRecorder;

  /// Keeps the [Result] channel single-layered.
  ///
  /// The kernel [ZfaUseCase.call] wraps [execute]'s value in `Ok`, but this
  /// use case's [execute] already answers a [Result]: inheriting that template
  /// would hand [ZfaSupervisor.dispatch] an `Ok(Ok(null))` and `_dispatch` reads
  /// only the outer `errorOrNull`, so an inner `Err` would read as success.
  /// Folding here (the same cancellation checkpoint and typed-failure fold as
  /// the kernel template, without the extra wrap) keeps the channel honest.
  @override
  Future<Result<void, AppFailure>> call(
    ZorphyIntentBase intent,
    ZfaContext context,
  ) async {
    try {
      context.throwIfCancelled();
      return await execute(intent, context);
    } on ZfaContextAbortedException catch (aborted) {
      return Result<void, AppFailure>.err(aborted.failure);
    } on AppFailure catch (failure) {
      return Result<void, AppFailure>.err(failure);
    }
  }

  @override
  Future<Result<void, AppFailure>> execute(
    ZorphyIntentBase intent,
    ZfaContext context,
  ) async {
    final binding = _bindings[_intentName];
    if (binding == null) {
      throw AppFailure.unexpected(
        message:
            'No supervised side effect is bound for '
            '$_intentName (${intent.runtimeType}).',
      );
    }
    _flightRecorder?.recordIntent(
      intent,
      traceId: context.traceId,
      spanId: context.spanId,
      name: _intentName,
    );
    final result = await _middleware.run(
      intent,
      context,
      handler: (intent, ctx) async {
        try {
          await binding.sideEffect(intent);
          return Result<void, AppFailure>.ok(null);
        } on AppFailure catch (failure) {
          _recordFailure(failure, ctx);
          return Result<void, AppFailure>.err(failure);
        } on Object catch (error, stackTrace) {
          final failure = AppFailure.from(error, stackTrace);
          _recordFailure(failure, ctx);
          return Result<void, AppFailure>.err(failure);
        }
      },
    );
    if (result.isErr) throw result.errorOrNull!;
    return result;
  }

  void _recordFailure(AppFailure failure, ZfaContext context) {
    _flightRecorder?.recordFailure(
      failure,
      traceId: context.traceId,
      spanId: context.spanId,
      name: _intentName,
    );
  }
}
