import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

part 'agent_reaction_intent.zorphy.dart';

/// Choreography events and requests consumed by the default reaction rules
/// (ZAG-013, issue #217).
///
/// These are the wrapper's own Zuraffa vocabulary: a host dispatches an event
/// and the [ZfaReactionBus] rules in `runtime/agent_reactions.dart` map it to
/// the next command. None of them touches pi, and all are replay safe: they
/// only describe a reading or a request, they never spend model tokens.
@ZorphyIntent(replaySafe: true, name: 'agent_context_threshold')
abstract class $AgentContextThreshold implements ZfaReplayDeclaringIntent {
  String get sessionId;

  /// Input tokens the session has consumed so far.
  int get inputTokens;

  /// The model's context window in tokens.
  int get contextBudget;

  /// The post-compaction target, when the host already knows it.
  int? get targetTokens;
}

/// A dynamic-UI mutation, reported so the browser pane can be re-inspected.
@ZorphyIntent(replaySafe: true, name: 'agent_ui_patch')
abstract class $AgentUiPatch implements ZfaReplayDeclaringIntent {
  String get sessionId;

  /// Deterministic contract ids of the UI elements the patch touched
  /// (`agent.prompt.input`, `agent.hud.cost_label`, …).
  List<String> get contractIds;
}

/// A request to capture a fresh DOM/visual snapshot of the browser pane.
///
/// The browser lane owns the actual capture; this intent is only the
/// choreography's request, so the wrapper imports no browser package.
@ZorphyIntent(replaySafe: true, name: 'capture_dom_snapshot')
abstract class $CaptureDomSnapshotIntent implements ZfaReplayDeclaringIntent {
  String get sessionId;

  /// Contract ids to focus the snapshot on; empty captures the whole page.
  List<String> get contractIds;

  /// Why the snapshot was requested (the reaction id that fired).
  String? get reason;
}
