/// Projects pi's canonical JSONL session tree into the Zuraffa store.
///
/// pi owns the transcript: [Session] over a [SessionStorage] is an
/// append-only, tree-structured log of entries (messages, model changes,
/// compaction summaries, branch summaries). [PiSessionSync] only ever READS
/// that tree and rebuilds the Zuraffa projections
/// ([AgentSessionDocument] + [AgentTurnRecord] rows) in a [ZfaStore] from it.
///
/// The projection is therefore disposable: a partially written commit, a
/// stale row or a fresh store are all healed by the next [sync], because the
/// JSONL tree is the source of truth and the store is a rebuildable view.
library;

import 'package:pi/pi.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/entities/agent_session_document/agent_session_document.dart';
import '../domain/entities/agent_turn_record/agent_turn_record.dart';
import '../domain/intents/agent_session_intent.dart';

/// Keeps pi's append-only session tree and the ZfaStore projections in step.
class PiSessionSync {
  /// Creates a projection over [session]'s canonical tree.
  ///
  /// [sessionId] is the projection identity. It is supplied by the caller
  /// rather than read from pi's metadata because [JsonlSessionStorage] does not
  /// persist a metadata header, so a reopened file has no reliable id.
  /// [modelId] / [providerId] are the defaults used until the branch carries a
  /// [ModelChangeEntry].
  PiSessionSync({
    required this.session,
    required this.store,
    required this.sessionId,
    required this.workingDirectory,
    this.modelId = 'unknown',
    this.providerId = 'unknown',
  });

  /// pi's canonical session tree.
  final Session session;

  /// The store holding the rebuildable projection.
  final ZfaStore store;

  /// Identity of the projected session.
  final String sessionId;

  /// Working directory stamped onto [AgentSessionDocument].
  final String workingDirectory;

  /// Model id used before the branch names one.
  final String modelId;

  /// Provider id used before the branch names one.
  final String providerId;

  /// Hydrates the projections from an existing JSONL session file.
  ///
  /// Equivalent to [sync]: the tree is re-read and the projection rebuilt, so
  /// a resumed session converges on whatever the file actually contains.
  Future<AgentSessionDocument> resume() => sync();

  /// Resumes the branch [intent] names as a kernel-shaped `Result` call.
  ///
  /// The shape a generated `ZfaUseCase` body folds: the intent's session id
  /// must name this projection (a resume for another session is a boundary
  /// violation, never a silent branch move), then the leaf moves to the
  /// intent's entry and the projection is rebuilt. A cancellation surfaces as
  /// its typed abort and a raw pi error is normalized, so the caller always
  /// gets a typed [AppFailure] instead of an uncaught throw.
  Future<Result<AgentSessionDocument, AppFailure>> resumeFor(
    ResumeSessionIntent intent,
    ZfaContext ctx,
  ) async {
    if (intent.sessionId != sessionId) {
      return Result<AgentSessionDocument, AppFailure>.err(
        AppFailure.boundaryViolation(
          message:
              'ResumeSessionIntent.sessionId (${intent.sessionId}) does not '
              'name this projection ($sessionId)',
          violations: [
            FieldViolation(
              path: '/sessionId',
              expected: sessionId,
              actual: intent.sessionId,
            ),
          ],
        ),
      );
    }
    try {
      ctx.throwIfCancelled();
      return Result<AgentSessionDocument, AppFailure>.ok(
        await switchBranch(intent.leafEntryId),
      );
    } on ZfaContextAbortedException catch (aborted) {
      return Result<AgentSessionDocument, AppFailure>.err(aborted.failure);
    } on AppFailure catch (failure) {
      return Result<AgentSessionDocument, AppFailure>.err(failure);
    } on Object catch (error, stackTrace) {
      return Result<AgentSessionDocument, AppFailure>.err(
        AppFailure.from(error, stackTrace),
      );
    }
  }

  /// Moves pi's leaf to [entryId] and rebuilds the projection for that branch.
  ///
  /// The previous branch is not touched on disk — pi's tree keeps every
  /// historical entry, and only the projection follows the new leaf.
  Future<AgentSessionDocument> switchBranch(String? entryId) async {
    await session.moveTo(entryId);
    return sync();
  }

  /// Rebuilds the projection for the current branch.
  ///
  /// The document and every turn row are applied as ONE [ZfaStore.batch], so
  /// observers never see a document that points at a branch whose turns have
  /// not landed (or a stale turn from the branch just left). Rows the tree no
  /// longer contains are deleted, which is what recovers a partially projected
  /// commit.
  Future<AgentSessionDocument> sync() async {
    final chronological = (await session.getBranch()).reversed.toList();
    final projection = _project(chronological);
    final existing = store.read(AgentSessionDocument.descriptor, sessionId);
    // `runPhase` is runtime state, not branch-derived: a sync during a live
    // turn must not clobber thinking/streaming/tool phases back to idle, so
    // the patch leaves the field untouched.
    final patch = AgentSessionDocumentPatch(
      modelId: PatchValue.set(projection.modelId),
      providerId: PatchValue.set(projection.providerId),
      activeLeafEntryId: PatchValue.set(projection.activeLeafEntryId),
      turnCount: PatchValue.set(projection.turns.length),
      inputTokens: PatchValue.set(projection.inputTokens),
      outputTokens: PatchValue.set(projection.outputTokens),
      cacheReadTokens: PatchValue.set(projection.cacheReadTokens),
    );
    final document = existing == null
        ? AgentSessionDocument.fromTrusted(
            sessionId: sessionId,
            workingDirectory: workingDirectory,
            modelId: projection.modelId,
            providerId: projection.providerId,
            runPhase: const AgentRunPhaseIdle(),
            activeLeafEntryId: projection.activeLeafEntryId,
            turnCount: projection.turns.length,
            inputTokens: projection.inputTokens,
            outputTokens: projection.outputTokens,
            cacheReadTokens: projection.cacheReadTokens,
            totalCostUsd: 0,
            supervisorCrashCount: 0,
          )
        : patch.apply(existing);
    // Every patch field is a `PatchValue.set`, so `patch.isEmpty` is always
    // false: compare the applied document with the stored one instead, or an
    // unchanged sync rewrites the row and notifies every watcher.
    final documentChanged = existing == null || document != existing;

    final currentTurns = <int, AgentTurnRecord>{
      for (final turn
          in store
              .query(AgentTurnRecord.descriptor)
              .where(AgentTurnRecordFields.sessionId.equals(sessionId))
              .all())
        turn.turnIndex: turn,
    };
    final desiredTurns = <int, AgentTurnRecord>{
      for (final turn in projection.turns) turn.turnIndex: turn,
    };

    store.batch((batch) {
      if (existing == null) {
        batch.upsert(AgentSessionDocument.descriptor, document);
      } else if (documentChanged) {
        batch.patch(AgentSessionDocument.descriptor, sessionId, patch);
      }
      for (final turn in currentTurns.values) {
        if (!desiredTurns.containsKey(turn.turnIndex)) {
          batch.delete(AgentTurnRecord.descriptor, <String, Object?>{
            'sessionId': sessionId,
            'turnIndex': turn.turnIndex,
          });
        }
      }
      for (final turn in desiredTurns.values) {
        if (currentTurns[turn.turnIndex] != turn) {
          batch.upsert(AgentTurnRecord.descriptor, turn);
        }
      }
    });

    return document;
  }

  _Projection _project(List<SessionTreeEntry> chronological) {
    var currentModelId = modelId;
    var currentProviderId = providerId;
    final turns = <AgentTurnRecord>[];
    var inputTokens = 0;
    var outputTokens = 0;
    var cacheReadTokens = 0;

    for (final entry in chronological) {
      switch (entry) {
        case ModelChangeEntry(
          provider: final provider,
          modelId: final nextModelId,
        ):
          currentProviderId = provider;
          currentModelId = nextModelId;
        case MessageEntry(role: 'assistant', message: AssistantMessage message):
          final usage = message.usage;
          final turnInput = usage?.inputTokens ?? 0;
          final turnOutput = usage?.outputTokens ?? 0;
          turns.add(
            AgentTurnRecord.fromTrusted(
              sessionId: sessionId,
              turnIndex: turns.length,
              modelId: currentModelId,
              inputTokens: turnInput,
              outputTokens: turnOutput,
              stopReason: message.stopReason?.name,
            ),
          );
          inputTokens += turnInput;
          outputTokens += turnOutput;
          cacheReadTokens += usage?.cacheReadInputTokens ?? 0;
        default:
          break;
      }
    }

    return _Projection(
      activeLeafEntryId: chronological.isEmpty ? null : chronological.last.id,
      modelId: currentModelId,
      providerId: currentProviderId,
      turns: turns,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      cacheReadTokens: cacheReadTokens,
    );
  }
}

/// The branch-derived values a [PiSessionSync.sync] writes.
final class _Projection {
  const _Projection({
    required this.activeLeafEntryId,
    required this.modelId,
    required this.providerId,
    required this.turns,
    required this.inputTokens,
    required this.outputTokens,
    required this.cacheReadTokens,
  });

  final String? activeLeafEntryId;
  final String modelId;
  final String providerId;
  final List<AgentTurnRecord> turns;
  final int inputTokens;
  final int outputTokens;
  final int cacheReadTokens;
}
