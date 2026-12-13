import 'package:zorphy_annotation/zorphy_annotation.dart';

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

/// Seedable projection of a runtime failure.
///
/// The runtime kernel's `AppFailure` is a union the mock emitter cannot seed,
/// so `AgentRunPhaseFailedMockData` aborted `AgentSessionDocumentMockData.list`
/// with `UnsupportedError`. This summary keeps the wire-safe fields and stays
/// seedable. Upstream emitter gap: arrrrny/zorphy#1084 (fixed on master,
/// unreleased as of zorphy 3.8.3).
@ZorphyValue()
abstract class $AgentRunFailure {
  String get message;
  String? get code;
  bool get isRetryable;
}

@ZorphyValue()
abstract class $AgentRunPhaseFailed implements $AgentRunPhase {
  AgentRunFailure get failure;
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

  /// Instantaneous estimate of the context the model would see next,
  /// written by the compactor after a successful compaction.
  ///
  /// Distinct from [inputTokens], which is the cumulative per-turn sum
  /// `PiSessionSync` projects from the session tree: a branch sync owns that
  /// field and would revert any instantaneous value written there.
  int? get contextTokens;

  double get totalCostUsd;
  int get supervisorCrashCount;
}
