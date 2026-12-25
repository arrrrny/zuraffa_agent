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

part 'agent_supervisor_runner/crash_recovery.dart';
part 'agent_supervisor_runner/supervised_dispatch.dart';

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
}
