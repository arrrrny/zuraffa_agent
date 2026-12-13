import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa/zuraffa.dart';

part 'agent_session_document.zorphy.dart';

@ZorphyUnion(discriminator: 'phase')
abstract class $AgentRunPhase {}

@ZorphyValue()
abstract class $AgentRunPhaseIdle implements $AgentRunPhase {}

@ZorphyValue()
abstract class $AgentRunPhaseThinking implements $AgentRunPhase {
  int get turnIndex;
  String get streamingThought;
}

@ZorphyValue()
abstract class $AgentRunPhaseStreaming implements $AgentRunPhase {
  int get turnIndex;
  String get streamingText;
}

@ZorphyValue()
abstract class $AgentRunPhaseExecutingTool implements $AgentRunPhase {
  String get toolCallId;
  String get toolName;
}

@ZorphyValue()
abstract class $AgentRunPhaseAwaitingApproval implements $AgentRunPhase {
  String get toolCallId;
  String get toolName;
  Map<String, Object?> get args;
}

@ZorphyValue()
abstract class $AgentRunPhaseCompacting implements $AgentRunPhase {}

@ZorphyValue()
abstract class $AgentRunPhaseFailed implements $AgentRunPhase {
  AppFailure get failure;
}

@ZorphyEntity(principalKey: #sessionId)
abstract class $AgentSessionDocument {
  String get sessionId;
  String get workingDirectory;
  String get modelId;
  String get providerId;
  AgentRunPhase get runPhase;
  String? get activeLeafEntryId;
  int get turnCount;
  int get inputTokens;
  int get outputTokens;
  int get cacheReadTokens;
  double get totalCostUsd;
  int get supervisorCrashCount;
}
