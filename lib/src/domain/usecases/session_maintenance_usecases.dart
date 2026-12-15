/// Session-maintenance use cases over pi's canonical session tree (ZAG-010,
/// issue #219).
///
/// pi owns the transcript, the compaction summary and the skill loader; these
/// use cases only orchestrate them behind the Zuraffa kernel's
/// [ZfaUseCase] contract and project the result through
/// [PiSessionSync] into the [ZfaStore] view:
///
/// - [CompactSessionUseCase] drives pi's context-window summarization, marks
///   the projection [AgentRunPhaseCompacting] while it runs, restores
///   [AgentRunPhaseIdle] with the compacted token count afterwards, and meters
///   the summarization request into [ZfaContext.costLedger].
/// - [BranchSessionUseCase] moves pi's leaf to another tree node and rebuilds
///   the projection for that branch.
/// - [LoadAgentSkillsUseCase] discovers the `AGENTS.md` instruction files on
///   the working directory's ancestor chain and the `SKILL.md` skills pi's
///   loader understands.
///
/// Every pi call stays on pi's public API; the Zuraffa/Zorphy projection work
/// is [PiSessionSync] / [AgentSessionDocumentPatch], the pi bridge this
/// package already owns.
library;

import 'dart:io';

import 'package:pi/pi.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../../pi_bridge/pi_context_adapter.dart';
import '../../pi_bridge/pi_session_sync.dart';
import '../entities/agent_session_document/agent_session_document.dart';
import '../intents/agent_session_intent.dart';
import '../intents/context_maintenance_intent.dart';
import 'agent_usecase.dart';

/// One discovered `AGENTS.md` instruction file.
///
/// [path] is absolute and `content` is the file's verbatim text. A record,
/// deliberately: this is a read result, not a persisted domain entity.
typedef AgentInstructionsFile = ({String path, String content});

/// What [LoadAgentSkillsUseCase] discovered in one pass.
///
/// `instructions` is ordered root-most first, so a more specific (deeper)
/// `AGENTS.md` comes later and can refine an earlier one; `skills` is ordered
/// by source path. A record, deliberately: this is a read result, not a
/// persisted domain entity.
typedef AgentSkillsCatalog = ({
  List<Skill> skills,
  List<AgentInstructionsFile> instructions,
});

/// Summarizes a session's context window and records the result.
///
/// The phase transition is part of the contract, not a side note:
/// [AgentRunPhaseCompacting] is visible in the store for the whole
/// summarization (an observer can watch it), and the document is restored to
/// [AgentRunPhaseIdle] even when the run fails or is cancelled. A completed
/// compaction also records its post-compaction estimate in
/// [AgentSessionDocument.contextTokens].
///
/// pi's [Conversation.compact] does not surface a [Usage], so the cost meter is
/// fed from pi's own token estimate of the summarized context as input tokens.
/// [PiUsageCost] prices it and [ZfaContext.costLedger] enforces the budget. The
/// summary's own length is not surfaced, and the tokens compaction removed were
/// already charged as input, so nothing is billed again at the output rate.
final class CompactSessionUseCase
    extends AgentUseCase<CompactSessionIntent, AgentSessionDocument> {
  /// Creates the use case over one pi [conversation] and its projection.
  ///
  /// [settings] supply the pi compaction defaults; the intent's
  /// [CompactSessionIntent.targetTokens], when set, overrides
  /// [CompactionSettings.keepRecentTokens]. [cost] prices the metered usage.
  CompactSessionUseCase({
    required this.conversation,
    required this.store,
    required this.sync,
    this.settings = const CompactionSettings(),
    this.cost = const PiUsageCost(),
    this.summarize,
  });

  /// pi's durable conversation.
  final Conversation conversation;

  /// The store holding the [AgentSessionDocument] projection.
  final ZfaStore store;

  /// The projection rebuilt after compaction.
  final PiSessionSync sync;

  /// pi's compaction settings.
  final CompactionSettings settings;

  /// The pricing table for the metered summarization request.
  final PiUsageCost cost;

  /// How pi produces the summary, when the host overrides it.
  ///
  /// pi defaults to an LLM call through the conversation's own stream
  /// function; a host (or a proof) supplies its own to pin the result.
  final Future<String> Function(List<AgentMessage> messages, Model model)?
  summarize;

  @override
  Future<Result<AgentSessionDocument, AppFailure>> execute(
    CompactSessionIntent intent,
    ZfaContext ctx,
  ) async {
    final sessionId = intent.sessionId;
    if (sessionId != sync.sessionId) {
      throw AppFailure.boundaryViolation(
        message:
            'CompactSessionIntent.sessionId ($sessionId) does not name the '
            'session this use case projects (${sync.sessionId})',
        violations: [
          FieldViolation(
            path: '/sessionId',
            expected: sync.sessionId,
            actual: sessionId,
          ),
        ],
      );
    }
    switch (intent.strategy) {
      case 'summarize':
        break;
      default:
        throw AppFailure.boundaryViolation(
          message:
              'unsupported compaction strategy "${intent.strategy}" '
              '(supported: summarize)',
          violations: [
            FieldViolation(
              path: '/strategy',
              expected: 'summarize',
              actual: intent.strategy,
            ),
          ],
        );
    }

    final before =
        store.read(AgentSessionDocument.descriptor, sessionId) ??
        await sync.resume();
    final leafBefore = before.activeLeafEntryId;

    await _patchPhase(store, sessionId, const AgentRunPhaseCompacting());

    var compacted = false;
    var tokensBefore = 0;
    int? tokensAfter;
    Object? failure;
    StackTrace? failureStack;
    try {
      final messagesBefore = (await conversation.buildContext()).messages;
      tokensBefore = estimateContextTokens(messagesBefore);
      // [Conversation.compact] gates on the agent's live transcript; a durable
      // session reopened without [Conversation.resume] carries an empty one, so
      // refill it from the branch or the compaction would silently no-op.
      if (conversation.messages.isEmpty) {
        conversation.agent.state.messages = messagesBefore;
      }
      compacted = await conversation.compact(
        settings: _effectiveSettings(settings, intent),
        summarize: summarize,
      );
      final messagesAfter = (await conversation.buildContext()).messages;
      tokensAfter = estimateContextTokens(messagesAfter);
    } on Object catch (error, stackTrace) {
      failure = error;
      failureStack = stackTrace;
    }
    // Restore the phase even when the run failed, but never let a projection
    // error mask the compaction error that is the real cause.
    try {
      await sync.sync();
      store.patch(
        AgentSessionDocument.descriptor,
        sessionId,
        AgentSessionDocumentPatch(
          runPhase: PatchValue.set(const AgentRunPhaseIdle()),
          // A failed run keeps the last estimate: only a completed compaction
          // has a post-compaction count to publish. `inputTokens` is left to
          // [PiSessionSync], which owns the cumulative projection.
          contextTokens: tokensAfter == null
              ? const PatchValue.unchanged()
              : PatchValue.set(tokensAfter),
        ),
      );
    } on Object catch (error, stackTrace) {
      failure ??= error;
      failureStack ??= stackTrace;
    }
    if (failure != null) {
      Error.throwWithStackTrace(failure, failureStack!);
    }

    if (compacted) {
      _meter(
        cost,
        ctx,
        messageId: 'compact:$sessionId:${leafBefore ?? 'root'}',
        usage: Usage(inputTokens: tokensBefore, outputTokens: 0),
      );
    }

    return Result<AgentSessionDocument, AppFailure>.ok(
      store.read(AgentSessionDocument.descriptor, sessionId)!,
    );
  }
}

CompactionSettings _effectiveSettings(
  CompactionSettings settings,
  CompactSessionIntent intent,
) {
  final target = intent.targetTokens;
  if (target == null) return settings;
  return CompactionSettings(
    enabled: settings.enabled,
    reserveTokens: settings.reserveTokens,
    keepRecentTokens: target,
  );
}

void _meter(
  PiUsageCost cost,
  ZfaContext ctx, {
  required String messageId,
  required Usage usage,
}) {
  final adapter = PiContextAdapter(context: ctx, cost: cost);
  try {
    adapter.recordUsage(messageId, usage);
    // Surfaces an exhausted budget as the context's typed abort, which
    // AgentUseCase.call turns into an Err instead of an uncaught throw.
    adapter.checkpoint();
  } finally {
    adapter.dispose();
  }
}

Future<void> _patchPhase(
  ZfaStore store,
  String sessionId,
  AgentRunPhase phase,
) async {
  store.patch(
    AgentSessionDocument.descriptor,
    sessionId,
    AgentSessionDocumentPatch(runPhase: PatchValue.set(phase)),
  );
}

/// Moves a session onto another node of pi's session tree.
///
/// pi keeps every historical entry on disk; only the leaf pointer moves, and
/// the projection follows it ([PiSessionSync.switchBranch]).
final class BranchSessionUseCase
    extends AgentUseCase<BranchSessionIntent, AgentSessionDocument> {
  /// Creates the use case over [sync].
  BranchSessionUseCase({required this.sync});

  /// The projection that follows pi's leaf.
  final PiSessionSync sync;

  @override
  Future<Result<AgentSessionDocument, AppFailure>> execute(
    BranchSessionIntent intent,
    ZfaContext ctx,
  ) async => Result<AgentSessionDocument, AppFailure>.ok(
    await sync.switchBranch(intent.parentEntryId),
  );
}

/// Discovers the agent's on-disk instructions and skills.
///
/// `AGENTS.md` is read from [LoadAgentSkillsIntent.workingDirectory] and every
/// ancestor directory (root-most first) — the same convention agents use for
/// hierarchical instructions. Skills come from pi's [loadSkills] over
/// [LoadAgentSkillsIntent.skillDirectories] (defaulting to the working
/// directory), deduplicated by source path and sorted so a run is
/// deterministic.
final class LoadAgentSkillsUseCase
    extends AgentUseCase<LoadAgentSkillsIntent, AgentSkillsCatalog> {
  /// Creates the use case.
  ///
  /// [followSymlinks] is handed to pi's skill loader: a skills directory is
  /// often a symlink farm, and a host that does not want to resolve outside
  /// its tree turns it off.
  LoadAgentSkillsUseCase({this.followSymlinks = true});

  /// Whether pi's loader follows symlinked skill directories.
  final bool followSymlinks;

  @override
  Future<Result<AgentSkillsCatalog, AppFailure>> execute(
    LoadAgentSkillsIntent intent,
    ZfaContext ctx,
  ) async {
    ctx.throwIfCancelled();
    final instructions = await _discoverInstructions(
      intent.workingDirectory,
      ctx,
    );
    ctx.throwIfCancelled();
    final directories = intent.skillDirectories.isEmpty
        ? <String>[intent.workingDirectory]
        : intent.skillDirectories;
    final skills = await loadSkills(
      directories,
      followSymlinks: followSymlinks,
    );
    final unique = <String, Skill>{
      for (final skill in skills) skill.sourcePath: skill,
    };
    final sorted = unique.values.toList()
      ..sort((a, b) => a.sourcePath.compareTo(b.sourcePath));
    return Result<AgentSkillsCatalog, AppFailure>.ok((
      skills: sorted,
      instructions: instructions,
    ));
  }
}

Future<List<AgentInstructionsFile>> _discoverInstructions(
  String workingDirectory,
  ZfaContext ctx,
) async {
  final start = Directory(workingDirectory).absolute.path;
  final chain = <String>[];
  var current = start;
  while (true) {
    chain.add(current);
    final parent = Directory(current).parent.path;
    if (parent == current) break;
    current = parent;
  }

  final seen = <String>{};
  final found = <AgentInstructionsFile>[];
  var examined = 0;
  for (final directory in chain.reversed) {
    // A checkpoint per few ancestors keeps a deep walk cancellable.
    if (examined++ % 8 == 0) ctx.throwIfCancelled();
    final file = File('$directory/AGENTS.md');
    final String content;
    try {
      content = await file.readAsString();
    } on FileSystemException {
      // Missing is the normal case; a file removed or made unreadable
      // between the walk's lookups must not lose the rest of the catalog.
      continue;
    }
    final path = file.absolute.path;
    if (!seen.add(path)) continue;
    found.add((path: path, content: content));
  }
  return found;
}
