// Crash recovery for the supervisor runner: the crash counter projected into
// the session document, the restart-limit fence, receipt-derived resets, WAL
// compaction, pending-record recovery and turn-floor hydration.
part of '../agent_supervisor_runner.dart';

extension _AgentSupervisorCrashRecovery on AgentSupervisorRunner {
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
    if (AgentSupervisorRunner.projectRunOutcome(failure).parksForForeground) {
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
}
