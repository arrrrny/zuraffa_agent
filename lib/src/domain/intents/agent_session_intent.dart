import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

part 'agent_session_intent.zorphy.dart';

/// Session lifecycle commands.
///
/// Replay safety is a per-variant decision, not a property of the family:
/// starting a session opens new durable state, while resuming or branching an
/// existing one only re-reads it and is idempotent on replay.
@ZorphyIntent(replaySafe: false, name: 'agent_session')
abstract class $AgentSessionIntent {
  String get sessionId;
}

@ZorphyIntent(replaySafe: false, name: 'start_session')
abstract class $StartSessionIntent implements $AgentSessionIntent {
  String get workingDirectory;
  String get modelId;
}

@ZorphyIntent(replaySafe: true, name: 'resume_session')
abstract class $ResumeSessionIntent
    implements $AgentSessionIntent, ZfaReplayDeclaringIntent {
  String get leafEntryId;
}

@ZorphyIntent(replaySafe: true, name: 'branch_session')
abstract class $BranchSessionIntent
    implements $AgentSessionIntent, ZfaReplayDeclaringIntent {
  String get parentEntryId;
}
