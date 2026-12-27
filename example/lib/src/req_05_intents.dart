/// REQ-05 — Domain Intents & Wire Codecs
/// (EXAMPLE_PLAN.md §4, `domain` part 3: 25 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req05Title = 'Domain Intents & Wire Codecs';

Future<void> runReq05() async {
  await _reactionIntents();
  await _sessionIntents();
  await _turnIntents();
  await _contextMaintenanceIntents();
  await _toolApprovalIntents();
}

Future<void> _reactionIntents() async {
  final threshold = AgentContextThreshold(
    sessionId: 's1',
    inputTokens: 900,
    contextBudget: 1000,
    targetTokens: 500,
  );
  final uiPatch = AgentUiPatch(
    sessionId: 's1',
    contractIds: const ['c1', 'c2'],
  );
  final snapshot = CaptureDomSnapshotIntent(
    sessionId: 's1',
    contractIds: const ['c1'],
    reason: 'debugging a layout shift',
  );

  checkEquals(
    threshold,
    AgentContextThreshold.fromWire(threshold.toWire()).valueOrNull,
    'AgentContextThreshold wire round-trip',
  );
  checkEquals(
    threshold,
    AgentContextThresholdWireCodecs.table.decodeWire(
      AgentContextThresholdWireCodecs.table.typeNameOf(threshold)!,
      AgentContextThresholdWireCodecs.table.encodeWire(threshold)!,
    ),
    'AgentContextThreshold codec-table round-trip',
  );
  checkEquals(
    uiPatch,
    AgentUiPatch.fromWire(uiPatch.toWire()).valueOrNull,
    'AgentUiPatch wire round-trip',
  );
  checkEquals(
    uiPatch,
    AgentUiPatchWireCodecs.table.decodeWire(
      AgentUiPatchWireCodecs.table.typeNameOf(uiPatch)!,
      AgentUiPatchWireCodecs.table.encodeWire(uiPatch)!,
    ),
    'AgentUiPatch codec-table round-trip',
  );
  checkEquals(
    snapshot,
    CaptureDomSnapshotIntent.fromWire(snapshot.toWire()).valueOrNull,
    'CaptureDomSnapshotIntent wire round-trip',
  );
  checkEquals(
    snapshot,
    CaptureDomSnapshotIntentWireCodecs.table.decodeWire(
      CaptureDomSnapshotIntentWireCodecs.table.typeNameOf(snapshot)!,
      CaptureDomSnapshotIntentWireCodecs.table.encodeWire(snapshot)!,
    ),
    'CaptureDomSnapshotIntent codec-table round-trip',
  );

  // Battle-test probe: a cleared optional field stays cleared on the wire.
  final noTarget = threshold.copyWith(targetTokens: cleared<int>());
  check(noTarget.targetTokens == null, 'targetTokens cleared');
  check(
    !noTarget.toWire().containsKey('targetTokens') ||
        noTarget.toWire()['targetTokens'] == null,
    'a cleared targetTokens is not re-serialised with a value',
  );
  checkEquals(
    noTarget,
    AgentContextThreshold.fromWire(noTarget.toWire()).valueOrNull,
    'a cleared targetTokens survives the round-trip',
  );
  final noReason = snapshot.copyWith(reason: cleared<String>());
  check(noReason.reason == null, 'reason cleared');
  checkEquals(
    noReason,
    CaptureDomSnapshotIntent.fromWire(noReason.toWire()).valueOrNull,
    'a cleared reason survives the round-trip',
  );
  final emptied = uiPatch.copyWith(contractIds: const <String>[]);
  checkEquals(
    const <String>[],
    emptied.contractIds,
    'contractIds can be emptied in place',
  );
  checkEquals(
    emptied,
    AgentUiPatch.fromWire(emptied.toWire()).valueOrNull,
    'an emptied contractIds list survives the round-trip',
  );
}

Future<void> _sessionIntents() async {
  final intents = <AgentSessionIntent>[
    StartSessionIntent(
      sessionId: 's1',
      workingDirectory: '/work',
      modelId: 'test-model',
    ),
    ResumeSessionIntent(sessionId: 's1', leafEntryId: 'e1'),
    BranchSessionIntent(sessionId: 's1', parentEntryId: 'p1'),
  ];
  for (final intent in intents) {
    checkEquals(
      intent,
      AgentSessionIntent.fromWire(intent.toWire()).valueOrNull,
      '${intent.runtimeType} wire round-trip',
    );
    checkEquals(
      intent,
      AgentSessionIntentWireCodecs.table.decodeWire(
        AgentSessionIntentWireCodecs.table.typeNameOf(intent)!,
        intent.toWire(),
      ),
      '${intent.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    const ['start', 'resume:e1', 'branch:p1'],
    intents.map(_sessionLabel).toList(),
    'every session intent leaf is reachable through a sealed switch',
  );
  check(
    AgentSessionIntent.fromWire({'kind': 'start_session_bogus'})
        is BoundaryErr<AgentSessionIntent>,
    'an unknown session intent discriminates',
  );
  // Replay-safety is declared per leaf and visible on the descriptor.
  check(
    ResumeSessionIntent.lenses.toString().isNotEmpty,
    'ResumeSessionIntent exposes lenses',
  );
}

String _sessionLabel(AgentSessionIntent intent) => switch (intent) {
  StartSessionIntent() => 'start',
  ResumeSessionIntent(:final leafEntryId) => 'resume:$leafEntryId',
  BranchSessionIntent(:final parentEntryId) => 'branch:$parentEntryId',
};

Future<void> _turnIntents() async {
  final intents = <AgentTurnIntent>[
    PromptAgentIntent(
      prompt: 'summarise the repo',
      sessionId: 's1',
      turnIndex: 0,
    ),
    SteerAgentIntent(
      sessionId: 's1',
      turnIndex: 0,
      instruction: 'focus on lib/',
    ),
    FollowUpAgentIntent(sessionId: 's1', turnIndex: 0, prompt: 'now the tests'),
    AbortTurnIntent(sessionId: 's1', turnIndex: 0),
  ];
  for (final intent in intents) {
    checkEquals(
      intent,
      AgentTurnIntent.fromWire(intent.toWire()).valueOrNull,
      '${intent.runtimeType} wire round-trip',
    );
    checkEquals(
      intent,
      AgentTurnIntentWireCodecs.table.decodeWire(
        AgentTurnIntentWireCodecs.table.typeNameOf(intent)!,
        intent.toWire(),
      ),
      '${intent.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    const ['prompt', 'steer:focus on lib/', 'follow_up', 'abort'],
    intents.map(_turnLabel).toList(),
    'every turn intent leaf is reachable through a sealed switch',
  );
  check(
    AgentTurnIntent.fromWire({'kind': 'prompt_agent_bogus'})
        is BoundaryErr<AgentTurnIntent>,
    'an unknown turn intent discriminates',
  );
}

String _turnLabel(AgentTurnIntent intent) => switch (intent) {
  PromptAgentIntent() => 'prompt',
  SteerAgentIntent(:final instruction) => 'steer:$instruction',
  FollowUpAgentIntent() => 'follow_up',
  AbortTurnIntent() => 'abort',
};

Future<void> _contextMaintenanceIntents() async {
  final intents = <ContextMaintenanceIntent>[
    CompactSessionIntent(
      sessionId: 's1',
      strategy: 'summarize',
      targetTokens: 512,
    ),
    LoadAgentSkillsIntent(
      sessionId: 's1',
      workingDirectory: '/work',
      skillDirectories: const ['/work/.agents/skills'],
    ),
  ];
  for (final intent in intents) {
    checkEquals(
      intent,
      ContextMaintenanceIntent.fromWire(intent.toWire()).valueOrNull,
      '${intent.runtimeType} wire round-trip',
    );
    checkEquals(
      intent,
      ContextMaintenanceIntentWireCodecs.table.decodeWire(
        ContextMaintenanceIntentWireCodecs.table.typeNameOf(intent)!,
        intent.toWire(),
      ),
      '${intent.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    const ['compact:summarize:512', 'skills:/work/.agents/skills'],
    intents.map(_maintenanceLabel).toList(),
    'every maintenance intent leaf is reachable through a sealed switch',
  );
  check(
    ContextMaintenanceIntent.fromWire({'kind': 'compact_session_bogus'})
        is BoundaryErr<ContextMaintenanceIntent>,
    'an unknown maintenance intent discriminates',
  );
}

String _maintenanceLabel(ContextMaintenanceIntent intent) => switch (intent) {
  CompactSessionIntent(:final strategy, :final targetTokens) =>
    'compact:$strategy:$targetTokens',
  LoadAgentSkillsIntent(:final skillDirectories) =>
    'skills:${skillDirectories.join(',')}',
};

Future<void> _toolApprovalIntents() async {
  final intents = <ToolApprovalIntent>[
    ApproveToolIntent(toolCallId: 'c1'),
    RejectToolIntent(toolCallId: 'c1', reason: 'writes outside the workspace'),
  ];
  for (final intent in intents) {
    checkEquals(
      intent,
      ToolApprovalIntent.fromWire(intent.toWire()).valueOrNull,
      '${intent.runtimeType} wire round-trip',
    );
    checkEquals(
      intent,
      ToolApprovalIntentWireCodecs.table.decodeWire(
        ToolApprovalIntentWireCodecs.table.typeNameOf(intent)!,
        intent.toWire(),
      ),
      '${intent.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    const ['approve', 'reject:writes outside the workspace'],
    intents.map(_approvalLabel).toList(),
    'every approval intent leaf is reachable through a sealed switch',
  );
  check(
    ToolApprovalIntent.fromWire({'kind': 'approve_tool_bogus'})
        is BoundaryErr<ToolApprovalIntent>,
    'an unknown approval intent discriminates',
  );
}

String _approvalLabel(ToolApprovalIntent intent) => switch (intent) {
  ApproveToolIntent() => 'approve',
  RejectToolIntent(:final reason) => 'reject:$reason',
};
