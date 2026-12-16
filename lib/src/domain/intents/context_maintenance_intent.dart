import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

part 'context_maintenance_intent.zorphy.dart';

/// Context-window maintenance commands.
///
/// Compaction rewrites derived context from durable entries; replaying it
/// yields the same compacted view, so it is replay safe.
@ZorphyIntent(replaySafe: true, name: 'context_maintenance')
abstract class $ContextMaintenanceIntent implements ZfaReplayDeclaringIntent {
  String get sessionId;
}

@ZorphyIntent(replaySafe: true, name: 'compact_session')
abstract class $CompactSessionIntent
    implements $ContextMaintenanceIntent, ZfaReplayDeclaringIntent {
  String get strategy;
  int? get targetTokens;
}

/// Discovers the agent's on-disk instruction and skill resources.
///
/// Read-only, so it is replay safe: loading the same tree twice yields the
/// same catalog and changes nothing.
@ZorphyIntent(replaySafe: true, name: 'load_agent_skills')
abstract class $LoadAgentSkillsIntent
    implements $ContextMaintenanceIntent, ZfaReplayDeclaringIntent {
  String get workingDirectory;
  List<String> get skillDirectories;
}
