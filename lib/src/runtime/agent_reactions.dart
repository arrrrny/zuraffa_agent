/// Default agent choreography over the [ZfaReactionBus] (ZAG-013, issue #217).
///
/// A reaction is a typed edge: when a hop consumes an `I` and produces an `O`,
/// the registered rule maps that pair to the next intent. These rules are the
/// agent's built-in edges:
///
/// - `agent.context_threshold` -> [CompactSessionIntent]: a context reading
///   over the compaction threshold asks for a compaction.
/// - `agent.ui_patch` -> [CaptureDomSnapshotIntent]: a dynamic-UI mutation can
///   ask the browser pane for a fresh DOM/visual check (opt-in).
///
/// Both rules stay inside the Zuraffa/Zorphy integration: they never import
/// pi or a browser package, so the upstream pi Dart port remains pure.
library;

import 'package:zuraffa_core/zuraffa_core.dart';

import '../domain/intents/agent_reaction_intent.dart';
import '../domain/intents/context_maintenance_intent.dart';

/// The share of a context budget consumed before auto-compaction fires.
///
/// The issue's built-in rule is `inputTokens > contextBudget * 0.85`: the
/// budget is the model's context window, a runtime value the
/// [AgentContextThreshold] event carries, so no context size is hardcoded
/// here.
const double kAgentCompactionThresholdRatio = 0.85;

/// Registers the built-in agent choreography on [bus].
///
/// The rules are:
///
/// - **`agent.context_threshold`** matches an [AgentContextThreshold] event
///   and, when `inputTokens > contextBudget * compactAtRatio`, dispatches a
///   [CompactSessionIntent] for the event's session. Below the threshold it
///   resolves to `null` (a no-op hop), so no compaction is dispatched.
///   [ZfaReaction.maxDepth] is pinned to one, so a single run can never
///   compact twice, and [ZfaReaction.retryKey] keys each attempt by its token
///   count (zuraffa_core#155).
/// - **`agent.ui_patch`** matches an [AgentUiPatch] event and dispatches a
///   [CaptureDomSnapshotIntent] for the patched contract ids. It is opt-in
///   through [captureBrowserSnapshotOnUiPatch] because a snapshot costs a
///   browser round trip.
///
/// [compactAtRatio] must be in `(0, 1]`; it defaults to
/// [kAgentCompactionThresholdRatio]. A non-finite ratio (NaN or infinity) is
/// rejected too: `NaN <= 0` and `NaN > 1` are both false, so a naive range
/// check would accept it and the rule would compact on every reading.
///
/// Both rules are registered with `O = Object`, and [ZfaReactionBus] matches
/// a hop with `intent is I && output is O`. `O` is non-nullable, so a hop
/// whose handler answers `Result.ok(null)` never fires a rule: the runner
/// dispatching these intents must produce a non-null output for the
/// choreography to continue.
void registerDefaultAgentReactions(
  ZfaReactionBus bus, {
  double compactAtRatio = kAgentCompactionThresholdRatio,
  bool captureBrowserSnapshotOnUiPatch = false,
}) {
  // The negated form also rejects NaN and infinity: `x <= 0` and `x > 1` are
  // both false for NaN, so the positive form would let it through.
  if (!(compactAtRatio > 0 && compactAtRatio <= 1)) {
    throw ArgumentError.value(
      compactAtRatio,
      'compactAtRatio',
      'must be in (0, 1]',
    );
  }
  bus.onSuccess<AgentContextThreshold, Object>(
    (event, _) {
      // A non-positive budget is a wiring mistake, not "always compact":
      // refuse to fire rather than compact on every turn.
      if (event.contextBudget <= 0) return null;
      if (event.inputTokens <= event.contextBudget * compactAtRatio) {
        return null;
      }
      return CompactSessionIntent(
        sessionId: event.sessionId,
        strategy: 'auto_threshold',
        targetTokens: event.targetTokens,
      );
    },
    reactionId: 'agent.context_threshold',
    // One compaction per run: the rule can never cascade into itself.
    maxDepth: 1,
    // Each attempt is distinct by its token count, so a refresh-style
    // re-entry is not mistaken for a cycle (zuraffa_core#155).
    retryKey: (event, _) => event.inputTokens,
  );
  if (captureBrowserSnapshotOnUiPatch) {
    bus.onSuccess<AgentUiPatch, Object>(
      (patch, _) => CaptureDomSnapshotIntent(
        sessionId: patch.sessionId,
        contractIds: patch.contractIds,
        reason: 'agent.ui_patch',
      ),
      reactionId: 'agent.ui_patch',
      maxDepth: 1,
      retryKey: (patch, _) => patch.contractIds.join(','),
    );
  }
}
