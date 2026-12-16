import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

part 'agent_turn_intent.zorphy.dart';

/// Turn-driving commands.
///
/// A prompt or follow-up spends model tokens and executes tools, so it is not
/// replay safe; steering, aborting and querying are idempotent on replay.
@ZorphyIntent(replaySafe: false, name: 'agent_turn')
abstract class $AgentTurnIntent {
  String get sessionId;
  int get turnIndex;
}

@ZorphyIntent(replaySafe: false, name: 'prompt_agent')
abstract class $PromptAgentIntent implements $AgentTurnIntent {
  String get prompt;
}

@ZorphyIntent(replaySafe: true, name: 'steer_agent')
abstract class $SteerAgentIntent
    implements $AgentTurnIntent, ZfaReplayDeclaringIntent {
  String get instruction;
}

@ZorphyIntent(replaySafe: false, name: 'follow_up_agent')
abstract class $FollowUpAgentIntent implements $AgentTurnIntent {
  String get prompt;
}

@ZorphyIntent(replaySafe: true, name: 'abort_turn')
abstract class $AbortTurnIntent
    implements $AgentTurnIntent, ZfaReplayDeclaringIntent {}
