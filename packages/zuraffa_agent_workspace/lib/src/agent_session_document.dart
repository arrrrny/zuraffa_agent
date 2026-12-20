import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'agent_run_phase.dart';

part 'agent_session_document.zorphy.dart';

/// The subset of the agent session entity the workspace document binds to.
///
/// The root package is pure Dart and pins a newer zorphy line than
/// `zuraffa_ui` supports, so this Flutter host cannot import the real
/// entity. This mirror carries exactly the fields the document addresses
/// (`store:AgentSessionDocument/{id}/totalCostUsd` and
/// `store:AgentSessionDocument/{id}/runPhase/streamingText`) so the store
/// bindings resolve through a real descriptor.
@ZorphyEntity(principalKey: #id)
abstract class $AgentSessionDocument {
  /// The session identity the workspace document addresses.
  String get id;

  /// The running session cost the cost HUD renders.
  double get totalCostUsd;

  /// The live run phase; the chat leaf reads its `streamingText`.
  AgentRunPhase get runPhase;
}
