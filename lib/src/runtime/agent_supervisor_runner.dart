/// Supervises one [AgentIsolateWorker] turn with the durable kernel's
/// [ZfaSupervisor] + [ZfaWalJournal] (ZAG-012, issue #216).
///
/// The runner is the seam between the isolate worker and the durable WAL:
///
/// - every side effect is journaled as a pending record BEFORE it runs
///   ([ZfaSupervisor.dispatch] appends first, executes second);
/// - a successful effect commits its receipt, and a committed receipt is
///   never replayed, so the WAL gives **at-least-once** replay, not
///   exactly-once: an effect that ran before its receipt committed is
///   replayed after a crash, and every supervised effect must therefore be
///   idempotent on replay (`prompt_agent` is `replaySafe: false` for exactly
///   that reason);
/// - after a crash the kernel [ZfaSupervisor.recover] replays `replaySafe:
///   true` records and surfaces [InterruptedFailure] for the first
///   `replaySafe: false` one (the crash fence);
/// - [AgentSessionDocument.supervisorCrashCount] is projected through a
///   `ZorphyPatch` for live UI telemetry and reset to zero ONLY after a
///   verified committed receipt;
/// - [restartLimit] consecutive crashes without a committed checkpoint halt
///   the run with `AppFailure.policyDenied(code: 'restartLimit')`.
///
/// A runner is **not reentrant**: [run], [supervise] and [recover] are
/// serialized, so overlapping calls queue behind each other instead of
/// cross-wiring their bound effects.
///
/// The journal storage is injectable so a host persists the WAL as
/// `.zfa/runs/{runId}/wal.jsonl` through [JsonlJournalStorage] over a
/// [ZfaJournalSegment] backed by that file; the default is in-memory.
library;

import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/intents/agent_turn_intent.dart';
import 'agent_isolate_worker.dart';
import 'app_lifecycle.dart';

/// Wraps an [AgentIsolateWorker] in the durable kernel's WAL + supervisor.
final class AgentSupervisorRunner {
  /// Creates a runner over [worker], projecting crash telemetry into [store].
  ///
  /// [store] must hold the [AgentSessionDocument] row keyed by [sessionId]
  /// (the worker's projector seeds it); [journalStorage] is where the WAL
  /// lives; [runTurn] overrides the supervised turn body (default:
  /// [AgentIsolateWorker.prompt]) so a test can inject a crash.
  ///
  /// [compactionThreshold] bounds the WAL: once that many committed records
  /// have accumulated, the journal is compacted through the highest sequence
  /// that is still committed (never past a pending record).
  AgentSupervisorRunner({
    required AgentIsolateWorker worker,
    required ZfaStore store,
    required String sessionId,
    ZfaJournalStorage? journalStorage,
    ZfaContext? context,
    this.restartLimit = 5,
    int recoveryBound = 64,
    this.compactionThreshold = 64,
    this.retryAttempts = 1,
    this.flightRecorder,
    Future<void> Function(Object input)? runTurn,
  }) : _worker = worker,
       _store = store,
       _sessionId = sessionId,
       _context = context ?? ZfaContext.root(),
       _runTurn = runTurn ?? worker.prompt,
       _crashCount =
           store
               .read(AgentSessionDocument.descriptor, sessionId)
               ?.supervisorCrashCount ??
           0,
       _turnIndex =
           store.read(AgentSessionDocument.descriptor, sessionId)?.turnCount ??
           0 {
    _supervisor = ZfaSupervisor(
      storage: journalStorage ?? InMemoryJournalStorage(),
      recoveryBound: recoveryBound,
    );
    _journal = _supervisor.journal;
  }

  final AgentIsolateWorker _worker;
  final ZfaStore _store;
  final String _sessionId;
  final ZfaContext _context;
  final Future<void> Function(Object input) _runTurn;

  /// How many consecutive crashes without a committed checkpoint are allowed.
  final int restartLimit;

  /// How many committed WAL records may accumulate before the journal is
  /// compacted.
  final int compactionThreshold;

  /// How many attempts one supervised side effect gets (the first included).
  ///
  /// The default of one disables retrying: a prompt is not idempotent, so a
  /// host opts in only for effects it knows are safe to re-run. The retry
  /// layer sits in the kernel middleware stack beside dedupe and policy.
  final int retryAttempts;

  /// The incident timeline every supervised intent and failure is recorded on,
  /// or `null` for none.
  final ZfaFlightRecorder? flightRecorder;

  late final ZfaSupervisor _supervisor;
  late final ZfaWalJournal _journal;

  /// The kernel middleware every supervised side effect runs through
  /// (issue #279): a duplicate in-flight intent is collapsed, a suspended
  /// runner is denied, and a retryable failure may be retried.
  late final ZfaPipeline<ZorphyIntentBase, void> _middleware =
      ZfaPipeline<ZorphyIntentBase, void>(
        middlewares: [
          DedupeMiddleware<ZorphyIntentBase, void>(),
          PolicyMiddleware<ZorphyIntentBase, void>(
            decide: (intent, ctx) => _suspended
                ? AppFailure.cancelled(
                    message: 'agent supervisor suspended by app lifecycle',
                  )
                : null,
          ),
          RetryMiddleware<ZorphyIntentBase, void>(
            maxAttempts: retryAttempts,
            // A park outcome is not retried: an expired credential or a
            // foreground-only step cannot succeed on a second attempt, and
            // its checkpoint belongs to the foreground tier (issue #341).
            retryOn: (failure) =>
                !AgentSupervisorRunner.projectRunOutcome(failure)
                    .parksForForeground,
          ),
        ],
      );
  final Map<String, _Binding> _bindings = <String, _Binding>{};
  Future<void> _tail = Future<void>.value();
  int _committedSinceCompaction = 0;
  int _crashCount;
  int _turnIndex;
  Future<void>? _turnFloorHydration;
  bool _suspended = false;

  /// The worker this runner supervises.
  AgentIsolateWorker get worker => _worker;

  /// The kernel supervisor that journals and recovers this runner's intents.
  ZfaSupervisor get supervisor => _supervisor;

  /// The write-ahead journal `dispatch` and `recover` share.
  ZfaWalJournal get journal => _journal;

  /// The projected consecutive-crash count (mirrors
  /// [AgentSessionDocument.supervisorCrashCount]).
  int get crashCount => _crashCount;

  /// Whether a lifecycle suspend is holding new turns.
  bool get isSuspended => _suspended;

  /// Handles one app-lifecycle transition (issue #279).
  ///
  /// This is the hook a Flutter host forwards `AppLifecycleListener`'s
  /// `onStateChange` to: a foreground state resumes, every other state
  /// checkpoints. Backgrounding is not a crash: the aborted turn settles
  /// through the normal cancelled path.
  Future<void> handleAppLifecycleState(ZfaAppLifecycleState state) async {
    if (state.isForeground) {
      resumeLifecycle();
      return;
    }
    await suspendForLifecycle();
  }

  /// Suspends the runner and checkpoints the WAL (issue #279).
  ///
  /// No new turn starts while suspended, the active pi turn is aborted
  /// cooperatively through the worker, the in-flight dispatch is awaited, and
  /// the journal is flushed to durable media. Idempotent.
  Future<void> suspendForLifecycle() async {
    if (_suspended) return;
    _suspended = true;
    final inFlight = _tail;
    _worker.abort('app lifecycle suspended');
    await inFlight;
    await _journal.flush();
  }

  /// Resumes the runner after [suspendForLifecycle].
  ///
  /// It does not re-drive anything: pending WAL records replay only through
  /// [recover], which the host calls when it decides the session continues.
  void resumeLifecycle() {
    _suspended = false;
  }

  /// Waits for every queued WAL append and fsyncs the storage when it can.
  ///
  /// The checkpoint half of [suspendForLifecycle], usable on its own.
  Future<void> checkpoint() => _journal.flush();

  /// Runs [input] as one supervised prompt turn.
  ///
  /// The turn is journaled as the `prompt_agent` intent (its archetype is
  /// `replaySafe: false`, so a crash during it is the crash fence). A
  /// successful turn is followed by a receipt verification and a crash-count
  /// reset; a crashed turn recovers the safe records and throws the kernel's
  /// failure when the sweep stops.
  Future<void> run(Object input) async {
    await _hydrateTurnFloor();
    _turnIndex++;
    // The journaled payload is the intent's OWN wire map: zorphy 3.9's
    // boundary verifies the discriminator on a concrete intent, so a
    // hand-assembled map without `kind` no longer rehydrates.
    final intent = PromptAgentIntent(
      sessionId: _sessionId,
      turnIndex: _turnIndex,
      prompt: input is String ? input : '$input',
    );
    await supervise(
      intentName: 'prompt_agent',
      wirePayload: intent.toWire(),
      decodeIntent: (wire) => PromptAgentIntent.fromWire(wire).getOrThrow(),
      // The original input is preserved for the live run; the wire payload is
      // only what recovery would rehydrate (and an unsafe intent never does).
      sideEffect: (intent) => _runTurn(input),
    );
  }

  /// Raises [_turnIndex] once per runner to the highest turn a pending WAL
  /// record already carries.
  ///
  /// The session document's turn count is the primary source, but a crashed
  /// turn may not have reached the projector yet: its pending record is the
  /// only persisted trace of that turn index, and a restart must never reuse
  /// it (issue #341). One shared read serves concurrent callers.
  Future<void> _hydrateTurnFloor() async {
    try {
      await (_turnFloorHydration ??= _readTurnFloor());
    } on Object catch (_) {
      // A transient WAL read failure (or a torn segment) must not poison
      // every later turn: the memo holds the failed future forever, so it is
      // cleared here and the next run() retries the read.
      _turnFloorHydration = null;
      rethrow;
    }
  }

  Future<void> _readTurnFloor() async {
    for (final record in await _journal.readUncommitted()) {
      final turn = record.wirePayload['turnIndex'];
      if (turn is int && turn > _turnIndex) _turnIndex = turn;
    }
  }

  /// Registers [decodeIntent] and [sideEffect] for [intentName] without
  /// dispatching anything, so a fresh runner can [recover] records an earlier
  /// runner left pending.
  ///
  /// Returns `true` when this call made the binding and `false` when
  /// [intentName] was already bound (the first registration wins, mirroring
  /// the kernel registry, which refuses a duplicate decoder).
  bool bind({
    required String intentName,
    required ZorphyIntentBase Function(Map<String, Object?>) decodeIntent,
    required Future<void> Function(ZorphyIntentBase intent) sideEffect,
  }) {
    if (_bindings.containsKey(intentName)) return false;
    _bindings[intentName] = _Binding(
      decodeIntent: decodeIntent,
      sideEffect: sideEffect,
    );
    _supervisor.registerUseCase<ZorphyIntentBase, void>(
      intentName: intentName,
      decodeIntent: decodeIntent,
      useCase: _SideEffectUseCase(
        intentName,
        _bindings,
        _middleware,
        flightRecorder,
      ),
    );
    return true;
  }

  /// Journals and runs one intent under the supervisor.
  ///
  /// [decodeIntent] is the recovery decoder for [intentName] (the first
  /// registration wins: the kernel registry refuses a duplicate).
  /// [sideEffect] is the effect being supervised; it is bound for this
  /// dispatch and stays available while a post-crash recovery replays the
  /// same intent.
  Future<void> supervise({
    required String intentName,
    required Map<String, Object?> wirePayload,
    required ZorphyIntentBase Function(Map<String, Object?>) decodeIntent,
    required Future<void> Function(ZorphyIntentBase intent) sideEffect,
  }) {
    return _serialized(() async {
      _bindForDispatch(intentName, decodeIntent, sideEffect);
      final failure = await _dispatch(intentName, wirePayload);
      if (failure == null) {
        await _resetCrashCountIfCommitted(intentName, wirePayload);
        _committedSinceCompaction++;
        await _compactIfNeeded();
        return;
      }
      await _onCrash(failure, intentName: intentName, wirePayload: wirePayload);
    });
  }

  /// Replays pending WAL records through the kernel recovery sweep.
  ///
  /// Returns the number replayed and throws the sweep's failure when it stops
  /// (the first `replaySafe: false` record is the crash fence). Every pending
  /// intent that must replay needs a [bind] on this runner first. The crash
  /// count resets only when the replayed receipts read back committed.
  Future<int> recover() => _serialized(_recoverLocked);

  Future<int> _recoverLocked() async {
    final pending = (await _journal.readUncommitted()).toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    final result = await _supervisor.recover(_context);
    if (result.isErr) throw result.errorOrNull!;
    final replayed = result.valueOrNull ?? 0;
    await _resetCrashCountIfCommittedRecords(
      pending.take(replayed).toList(growable: false),
    );
    _committedSinceCompaction += replayed;
    await _compactIfNeeded();
    return replayed;
  }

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

  /// Projects one turn's ending onto the OS background outcome vocabulary
  /// (zuraffa_core#412, issue #332).
  ///
  /// A completed turn is [ZfaBackgroundRunOutcome.completed]; a lifecycle
  /// suspension or other cancellation is
  /// [ZfaBackgroundRunOutcome.checkpointedForForeground] (the checkpoint stays
  /// for the next foreground open); an [UnauthenticatedFailure] is
  /// [ZfaBackgroundRunOutcome.requiresUserAuth]; any other failure is
  /// [ZfaBackgroundRunOutcome.failedRetryable], the only outcome that charges
  /// the retry budget.
  static ZfaBackgroundRunOutcome projectRunOutcome(AppFailure? failure) {
    if (failure == null) return ZfaBackgroundRunOutcome.completed;
    if (failure is UnauthenticatedFailure) {
      return ZfaBackgroundRunOutcome.requiresUserAuth;
    }
    if (failure is CancelledFailure) {
      return ZfaBackgroundRunOutcome.checkpointedForForeground;
    }
    return ZfaBackgroundRunOutcome.failedRetryable;
  }

  /// Runs [input] as one supervised turn and answers its projected
  /// [ZfaBackgroundRunOutcome] instead of throwing.
  ///
  /// The park outcomes ([ZfaBackgroundRunOutcome.checkpointedForForeground],
  /// [ZfaBackgroundRunOutcome.requiresUserAuth]) keep the WAL checkpoint and
  /// charge no crash toward [restartLimit]: a background wake the OS cut
  /// short, or a session that needs a login, is not a crash. A raw error
  /// escaping the storage layer is normalized into an [AppFailure] first, so
  /// the OS callback never sees an uncaught exception.
  Future<ZfaBackgroundRunOutcome> runForBackground(Object input) async {
    try {
      await run(input);
      return ZfaBackgroundRunOutcome.completed;
    } on AppFailure catch (failure) {
      return projectRunOutcome(failure);
    } on Object catch (error, stackTrace) {
      return projectRunOutcome(AppFailure.from(error, stackTrace));
    }
  }

  /// Records one crash, enforces the restart limit, then recovers safe work.
  ///
  /// A cancelled turn is not a crash: the caller aborted it, so it never
  /// counts toward [restartLimit] (a few user aborts must not halt the run).
  /// A park outcome ([ZfaBackgroundRunOutcome.parksForForeground]) is not a
  /// crash either: the checkpoint is flushed and kept for the foreground tier,
  /// and no restart is charged (issue #332). A cancellation is a park too:
  /// the flush here is idempotent with the one [suspendForLifecycle] already
  /// took, and it is the only checkpoint when the abort did not come from a
  /// lifecycle suspend.
  /// Recovery runs before the limit is enforced, so a replay-safe record that
  /// can still commit is never stranded by the halt; when that recovery resets
  /// the count the run continues instead of halting.
  Future<void> _onCrash(
    AppFailure failure, {
    required String intentName,
    required Map<String, Object?> wirePayload,
  }) async {
    if (projectRunOutcome(failure).parksForForeground) {
      await _journal.flush();
      throw failure;
    }
    final crashes = _recordCrash();
    final digest = ZfaWalJournal.computeIntentDigest(wirePayload);
    final attempted = (await _journal.readUncommitted()).toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    // The failing turn's record, when the dispatch got as far as journaling
    // it: the newest pending record with this intent's name and payload.
    String? failingRecordId;
    for (final record in attempted) {
      if (record.intentName == intentName && record.intentDigest == digest) {
        failingRecordId = record.recordId;
      }
    }
    final result = await _supervisor.recover(_context);
    final stillPending = <String>{
      for (final record in await _journal.readUncommitted()) record.recordId,
    };
    if (result.isOk) {
      final replayed = result.valueOrNull ?? 0;
      final attemptedIds = attempted
          .take(replayed)
          .map((record) => record.recordId)
          .toList(growable: false);
      if (attemptedIds.isNotEmpty &&
          attemptedIds.every((id) => !stillPending.contains(id))) {
        _resetCrashCount();
      }
      _committedSinceCompaction += replayed;
      await _compactIfNeeded();
    }
    if (_crashCount >= restartLimit) {
      throw AppFailure.policyDenied(
        message:
            'Supervisor restart limit ($restartLimit) reached after '
            '$crashes consecutive crashes without a committed checkpoint: '
            '${failure.message}',
        code: 'restartLimit',
      );
    }
    if (result.isErr) throw result.errorOrNull!;
    // A sweep that returned Ok without committing this turn's record (e.g.
    // recover() == Ok(0) because the failure happened before the WAL append,
    // or a bounded sweep that stopped short) did not recover the failing
    // intent: swallowing it would report a failed turn as completed.
    final recovered =
        failingRecordId != null && !stillPending.contains(failingRecordId);
    if (!recovered) throw failure;
  }

  int _recordCrash() {
    _crashCount++;
    _writeCrashCount();
    return _crashCount;
  }

  void _resetCrashCount() {
    if (_crashCount == 0) return;
    _crashCount = 0;
    _writeCrashCount();
  }

  /// Projects the in-memory count into the session row as a `ZorphyPatch`.
  void _writeCrashCount() {
    final existing = _store.read(AgentSessionDocument.descriptor, _sessionId);
    if (existing == null || existing.supervisorCrashCount == _crashCount) {
      return;
    }
    _store.patch(
      AgentSessionDocument.descriptor,
      _sessionId,
      AgentSessionDocumentPatch().withSupervisorCrashCount(_crashCount),
    );
  }

  /// Resets the count only when the just-committed record reads committed.
  ///
  /// The committed check reads the pending set, not the whole WAL: a record
  /// that is no longer pending was committed (compaction only crosses
  /// committed sequences), so an empty pending match is the receipt.
  Future<void> _resetCrashCountIfCommitted(
    String intentName,
    Map<String, Object?> wirePayload,
  ) async {
    if (_crashCount == 0) return;
    final digest = ZfaWalJournal.computeIntentDigest(wirePayload);
    final stillPending = (await _journal.readUncommitted()).any(
      (record) =>
          record.intentName == intentName && record.intentDigest == digest,
    );
    if (stillPending) return;
    _resetCrashCount();
  }

  /// Resets the count only when every [attempted] record reads committed.
  Future<void> _resetCrashCountIfCommittedRecords(
    List<ZfaWalRecord> attempted,
  ) async {
    if (attempted.isEmpty) return;
    final pending = <String>{
      for (final record in await _journal.readUncommitted()) record.recordId,
    };
    final committed = attempted.every(
      (record) => !pending.contains(record.recordId),
    );
    if (!committed) return;
    _resetCrashCount();
  }

  /// Compacts the journal through the highest sequence that is committed,
  /// once [compactionThreshold] committed records have accumulated.
  ///
  /// The compaction never crosses a pending record: its bound is the lower of
  /// the highest committed sequence and one below the lowest pending one.
  Future<void> _compactIfNeeded() async {
    if (_committedSinceCompaction < compactionThreshold) return;
    _committedSinceCompaction = 0;
    // One read serves both bounds: the lowest pending sequence (a compaction
    // must never cross it) and the highest sequence (with nothing pending,
    // every record is committed and compactable). Asking the storage twice
    // would decode the whole segment twice on a durable journal.
    var lowestPending = 0;
    var highest = 0;
    for (final record in await _journal.readAll()) {
      if (record.sequence > highest) highest = record.sequence;
      if (record.status == ZfaWalStatus.pending &&
          (lowestPending == 0 || record.sequence < lowestPending)) {
        lowestPending = record.sequence;
      }
    }
    final through = lowestPending == 0 ? highest : lowestPending - 1;
    if (through <= 0) return;
    await _journal.compactThrough(through);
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
