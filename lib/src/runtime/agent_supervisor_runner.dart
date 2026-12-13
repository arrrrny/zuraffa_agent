/// Supervises one [AgentIsolateWorker] turn with the durable kernel's
/// [ZfaSupervisor] + [ZfaWalJournal] (ZAG-012, issue #216).
///
/// The runner is the seam between the isolate worker and the durable WAL:
///
/// - every side effect is journaled as a pending record BEFORE it runs
///   ([ZfaSupervisor.dispatch] appends first, executes second);
/// - a successful effect commits its receipt, and a committed receipt is
///   never replayed (exactly-once);
/// - after a crash the kernel [ZfaSupervisor.recover] replays `replaySafe:
///   true` records and surfaces [InterruptedFailure] for the first
///   `replaySafe: false` one (the crash fence);
/// - [AgentSessionDocument.supervisorCrashCount] is projected through a
///   `ZorphyPatch` for live UI telemetry and reset to zero ONLY after a
///   verified committed receipt;
/// - [restartLimit] consecutive crashes without a committed checkpoint halt
///   the run with `AppFailure.policyDenied(code: 'restartLimit')`.
///
/// The journal storage is injectable so a host persists the WAL as
/// `.zfa/runs/{runId}/wal.jsonl` through [JsonlJournalStorage] over a
/// [ZfaJournalSegment] backed by that file; the default is in-memory.
library;

import 'package:zuraffa/zuraffa.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/intents/agent_turn_intent.dart';
import 'agent_isolate_worker.dart';

/// Wraps an [AgentIsolateWorker] in the durable kernel's WAL + supervisor.
final class AgentSupervisorRunner {
  /// Creates a runner over [worker], projecting crash telemetry into [store].
  ///
  /// [store] must hold the [AgentSessionDocument] row keyed by [sessionId]
  /// (the worker's projector seeds it); [journalStorage] is where the WAL
  /// lives; [runTurn] overrides the supervised turn body (default:
  /// [AgentIsolateWorker.prompt]) so a test can inject a crash.
  AgentSupervisorRunner({
    required AgentIsolateWorker worker,
    required ZfaStore store,
    required String sessionId,
    ZfaJournalStorage? journalStorage,
    ZfaContext? context,
    this.restartLimit = 5,
    int recoveryBound = 64,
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

  late final ZfaSupervisor _supervisor;
  late final ZfaWalJournal _journal;
  final Map<String, bool> _registered = <String, bool>{};
  Future<void> Function(ZorphyIntentBase intent)? _activeSideEffect;
  int _crashCount;
  int _turnIndex = 0;

  /// The worker this runner supervises.
  AgentIsolateWorker get worker => _worker;

  /// The kernel supervisor that journals and recovers this runner's intents.
  ZfaSupervisor get supervisor => _supervisor;

  /// The write-ahead journal `dispatch` and `recover` share.
  ZfaWalJournal get journal => _journal;

  /// The projected consecutive-crash count (mirrors
  /// [AgentSessionDocument.supervisorCrashCount]).
  int get crashCount => _crashCount;

  /// Runs [input] as one supervised prompt turn.
  ///
  /// The turn is journaled as the `prompt_agent` intent (its archetype is
  /// `replaySafe: false`, so a crash during it is the crash fence). A
  /// successful turn is followed by a receipt verification and a crash-count
  /// reset; a crashed turn recovers the safe records and throws the kernel's
  /// failure when the sweep stops.
  Future<void> run(Object input) {
    _turnIndex++;
    return supervise(
      intentName: 'prompt_agent',
      wirePayload: <String, Object?>{
        'sessionId': _sessionId,
        'turnIndex': _turnIndex,
        'prompt': input is String ? input : '$input',
      },
      decodeIntent: (wire) => PromptAgentIntent.fromWire(wire).getOrThrow(),
      // The original input is preserved for the live run; the wire payload is
      // only what recovery would rehydrate (and an unsafe intent never does).
      sideEffect: (intent) => _runTurn(input),
    );
  }

  /// Journals and runs one intent under the supervisor.
  ///
  /// [decodeIntent] registers the recovery decoder for [intentName] (the
  /// first registration wins: the kernel registry refuses a duplicate).
  /// [sideEffect] is the effect being supervised; it stays bound while a
  /// post-crash recovery replays the same intent.
  Future<void> supervise({
    required String intentName,
    required Map<String, Object?> wirePayload,
    required ZorphyIntentBase Function(Map<String, Object?>) decodeIntent,
    required Future<void> Function(ZorphyIntentBase intent) sideEffect,
  }) async {
    _register(intentName, decodeIntent);
    _activeSideEffect = sideEffect;
    try {
      final failure = await _dispatch(intentName, wirePayload);
      if (failure == null) {
        await _resetCrashCountIfCommitted(intentName, wirePayload);
        return;
      }
      await _onCrash(failure);
    } finally {
      _activeSideEffect = null;
    }
  }

  /// Replays pending WAL records through the kernel recovery sweep.
  ///
  /// Returns the number replayed and throws the sweep's failure when it stops
  /// (the first `replaySafe: false` record is the crash fence). The crash
  /// count resets only when the replayed receipts read back committed.
  Future<int> recover() async {
    final pending = (await _journal.readUncommitted()).toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    final result = await _supervisor.recover(_context);
    if (result.isErr) throw result.errorOrNull!;
    final replayed = result.valueOrNull ?? 0;
    await _resetCrashCountIfCommittedRecords(
      pending.take(replayed).toList(growable: false),
    );
    return replayed;
  }

  void _register(
    String intentName,
    ZorphyIntentBase Function(Map<String, Object?>) decodeIntent,
  ) {
    if (_registered[intentName] ?? false) return;
    _supervisor.registerUseCase<ZorphyIntentBase, void>(
      intentName: intentName,
      decodeIntent: decodeIntent,
      useCase: _SideEffectUseCase(this),
    );
    _registered[intentName] = true;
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

  /// Records one crash, enforces the restart limit, then recovers safe work.
  Future<void> _onCrash(AppFailure failure) async {
    final crashes = _recordCrash();
    if (crashes >= restartLimit) {
      throw AppFailure.policyDenied(
        message:
            'Supervisor restart limit ($restartLimit) reached after '
            '$crashes consecutive crashes without a committed checkpoint: '
            '${failure.message}',
        code: 'restartLimit',
      );
    }
    final pending = (await _journal.readUncommitted()).toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    final result = await _supervisor.recover(_context);
    if (result.isErr) throw result.errorOrNull!;
    final replayed = result.valueOrNull ?? 0;
    await _resetCrashCountIfCommittedRecords(
      pending.take(replayed).toList(growable: false),
    );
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
  Future<void> _resetCrashCountIfCommitted(
    String intentName,
    Map<String, Object?> wirePayload,
  ) async {
    final digest = ZfaWalJournal.computeIntentDigest(wirePayload);
    final matches =
        (await _journal.readAll())
            .where(
              (record) =>
                  record.intentName == intentName &&
                  record.intentDigest == digest,
            )
            .toList()
          ..sort((a, b) => a.sequence.compareTo(b.sequence));
    if (matches.isEmpty) return;
    if (matches.last.status != ZfaWalStatus.committed) return;
    _resetCrashCount();
  }

  /// Resets the count only when every [attempted] record reads committed.
  Future<void> _resetCrashCountIfCommittedRecords(
    List<ZfaWalRecord> attempted,
  ) async {
    if (attempted.isEmpty) return;
    final records = <String, ZfaWalRecord>{
      for (final record in await _journal.readAll()) record.recordId: record,
    };
    final committed = attempted.every(
      (record) => records[record.recordId]?.status == ZfaWalStatus.committed,
    );
    if (!committed) return;
    _resetCrashCount();
  }
}

/// The use case the supervisor runs: delegates to the runner's bound effect.
final class _SideEffectUseCase extends ZfaUseCase<ZorphyIntentBase, void> {
  _SideEffectUseCase(this._runner);

  final AgentSupervisorRunner _runner;

  @override
  Future<void> execute(ZorphyIntentBase intent, ZfaContext context) {
    final sideEffect = _runner._activeSideEffect;
    if (sideEffect == null) {
      throw AppFailure.unexpected(
        message:
            'No supervised side effect is bound for ${intent.runtimeType}.',
      );
    }
    return sideEffect(intent);
  }
}
