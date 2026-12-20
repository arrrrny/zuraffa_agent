import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'agent_run_phase.zorphy.dart';

/// The run-phase subset the workspace document binds to.
///
/// `agent_workspace_screen.json` binds the chat leaf to
/// `store:AgentSessionDocument/{id}/runPhase/streamingText`, so the mirror
/// needs the same nested contract the root entity carries: `runPhase` is a
/// zorphy entity of its own and the parent's generated `resolvePath`
/// delegates the `/runPhase/...` pointer to it.
@ZorphyEntity(principalKey: #id)
abstract class $AgentRunPhase {
  /// Stable identity of the phase record.
  String get id;

  /// The token text a streaming turn has produced so far.
  String get streamingText;
}
