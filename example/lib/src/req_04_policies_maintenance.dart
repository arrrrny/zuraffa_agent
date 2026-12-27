/// REQ-04 — Policies, Instructions, Skills & Maintenance Use Cases
/// (EXAMPLE_PLAN.md §4, `domain` part 2: 23 symbols).
library;

import 'dart:io';

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req04Title = 'Policies, Instructions, Skills & Maintenance Use Cases';

Future<void> runReq04() async {
  await _policies();
  await _skillsDiscovery();
  await _branchAndCompact();
}

Future<void> _policies() async {
  const auto = ToolApprovalAuto();
  final ask = ToolApprovalAsk.fromTrusted(toolNames: const ['bash', 'write']);
  final deny = ToolApprovalDeny.fromTrusted(reason: 'no shell on this host');
  final approvals = [auto, ask, deny];

  const disabled = CompactionDisabled();
  final threshold = CompactionThreshold.fromTrusted(
    maxInputTokens: 12000,
    keepRecentTurns: 2,
  );
  final summarize = CompactionSummarize.fromTrusted(targetTokens: 4000);
  final compactions = [disabled, threshold, summarize];

  // Every leaf survives both wire paths for both unions.
  for (final policy in approvals) {
    final name = ToolApprovalPolicyWireCodecs.table.typeNameOf(policy);
    check(name != null, 'approval codec table names ${policy.runtimeType}');
    checkEquals(
      policy,
      ToolApprovalPolicy.fromWire(policy.toWire()).valueOrNull,
      '${policy.runtimeType} fromWire(toWire())',
    );
    checkEquals(
      policy,
      ToolApprovalPolicyWireCodecs.table.decodeWire(
        name!,
        ToolApprovalPolicyWireCodecs.table.encodeWire(policy)!,
      ),
      '${policy.runtimeType} codec-table round-trip',
    );
  }
  for (final policy in compactions) {
    final name = CompactionPolicyWireCodecs.table.typeNameOf(policy);
    check(name != null, 'compaction codec table names ${policy.runtimeType}');
    checkEquals(
      policy,
      CompactionPolicy.fromWire(policy.toWire()).valueOrNull,
      '${policy.runtimeType} fromWire(toWire())',
    );
    checkEquals(
      policy,
      CompactionPolicyWireCodecs.table.decodeWire(
        name!,
        CompactionPolicyWireCodecs.table.encodeWire(policy)!,
      ),
      '${policy.runtimeType} codec-table round-trip',
    );
  }

  // Exhaustive when over both unions.
  checkEquals(
    const ['auto', 'ask:2', 'deny:no shell on this host'],
    approvals
        .map(
          (p) => p.when(
            toolApprovalAuto: (_) => 'auto',
            toolApprovalAsk: (v) => 'ask:${v.toolNames.length}',
            toolApprovalDeny: (v) => 'deny:${v.reason}',
          ),
        )
        .toList(),
    'ToolApprovalPolicy when',
  );
  checkEquals(
    const ['disabled', 'threshold:12000/2', 'summarize:4000'],
    compactions
        .map(
          (p) => p.when(
            compactionDisabled: (_) => 'disabled',
            compactionThreshold: (v) =>
                'threshold:${v.maxInputTokens}/${v.keepRecentTurns}',
            compactionSummarize: (v) => 'summarize:${v.targetTokens}',
          ),
        )
        .toList(),
    'CompactionPolicy when',
  );

  // Morphing across every leaf, both unions.
  checkEquals(
    ask,
    auto.changeToToolApprovalAsk(toolNames: const ['bash', 'write']),
    'auto -> ask',
  );
  checkEquals(
    deny,
    auto.changeToToolApprovalDeny(reason: 'no shell on this host'),
    'auto -> deny',
  );
  checkEquals(auto, ask.changeToToolApprovalAuto(), 'ask -> auto');
  checkEquals(
    deny,
    ask.changeToToolApprovalDeny(reason: 'no shell on this host'),
    'ask -> deny',
  );
  checkEquals(auto, deny.changeToToolApprovalAuto(), 'deny -> auto');
  checkEquals(
    ask,
    deny.changeToToolApprovalAsk(toolNames: const ['bash', 'write']),
    'deny -> ask',
  );
  checkEquals(
    threshold,
    disabled.changeToCompactionThreshold(
      maxInputTokens: 12000,
      keepRecentTurns: 2,
    ),
    'disabled -> threshold',
  );
  checkEquals(
    summarize,
    disabled.changeToCompactionSummarize(targetTokens: 4000),
    'disabled -> summarize',
  );
  checkEquals(
    disabled,
    threshold.changeToCompactionDisabled(),
    'threshold -> disabled',
  );
  checkEquals(
    summarize,
    threshold.changeToCompactionSummarize(targetTokens: 4000),
    'threshold -> summarize',
  );
  checkEquals(
    disabled,
    summarize.changeToCompactionDisabled(),
    'summarize -> disabled',
  );
  checkEquals(
    threshold,
    summarize.changeToCompactionThreshold(
      maxInputTokens: 12000,
      keepRecentTurns: 2,
    ),
    'summarize -> threshold',
  );

  // Battle-test probe: an unknown discriminator is a typed boundary error.
  check(
    ToolApprovalPolicy.fromWire({'policy': 'tool_approval_bogus'})
        is BoundaryErr<ToolApprovalPolicy>,
    'unknown approval policy discriminates',
  );
  check(
    CompactionPolicy.fromWire({'policy': 'compaction_bogus'})
        is BoundaryErr<CompactionPolicy>,
    'unknown compaction policy discriminates',
  );
}

/// Discovers `AGENTS.md` and `SKILL.md` files in a temp tree and skips
/// malformed frontmatter without crashing.
Future<void> _skillsDiscovery() async {
  await withTempDir('za_skills_', (dir) async {
    final repo = Directory('${dir.path}/repo')..createSync();
    final app = Directory('${repo.path}/packages/app')
      ..createSync(recursive: true);
    File('${repo.path}/AGENTS.md').writeAsStringSync('# repo rules\nbe terse');
    File('${app.path}/AGENTS.md').writeAsStringSync('# app rules\ntest first');
    final skills = Directory('${repo.path}/.agents/skills')
      ..createSync(recursive: true);
    Directory('${skills.path}/demo').createSync();
    File('${skills.path}/demo/SKILL.md').writeAsStringSync(
      '---\nname: demo\ndescription: A demo skill\n'
      'invocation: demo <arg>\n---\nRun the demo.\n',
    );
    // Battle-test probe: malformed frontmatter and a stray file are skipped.
    Directory('${skills.path}/broken').createSync();
    File('${skills.path}/broken/SKILL.md')
        .writeAsStringSync('---\nname: [unterminated\nno closing fence\n');
    File('${skills.path}/stray.md').writeAsStringSync('no frontmatter here');

    final result = await LoadAgentSkillsUseCase().call(
      LoadAgentSkillsIntent(
        sessionId: 's1',
        workingDirectory: app.path,
        skillDirectories: [skills.path],
      ),
      ZfaContext.root(),
    );
    check(result.isOk, 'LoadAgentSkillsUseCase: ${result.errorOrNull}');
    final catalog = result.valueOrNull!;
    final own = catalog.instructions
        .where((file) => file.path.startsWith(repo.path))
        .toList();
    checkEquals(
      const ['# repo rules\nbe terse', '# app rules\ntest first'],
      own.map((file) => file.content).toList(),
      'AGENTS.md files discovered root-first',
    );
    checkEquals(
      const ['demo'],
      catalog.skills.map((skill) => skill.name).toList(),
      'only well-formed skills are catalogued',
    );
    checkEquals('demo <arg>', catalog.skills.single.invocation, 'invocation');
  });
}

/// Branches a pi session tree and compacts a long one, both offline.
Future<void> _branchAndCompact() async {
  const model = Model(provider: 'test', modelId: 'tiny', contextWindow: 100);

  // Branch: the active leaf moves to the chosen parent entry.
  final branchConversation = await Conversation.create(
    InMemorySessionStorage(),
    model: model,
  );
  final branchStore = ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      AgentTurnRecord.descriptor,
    ]),
  );
  final sync = PiSessionSync(
    session: branchConversation.session,
    store: branchStore,
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'tiny',
    providerId: 'test',
  );
  try {
    await branchConversation.session.appendMessage(UserMessage.text('q1'));
    final a1 = await branchConversation.session.appendMessage(_assistant('a1'));
    await branchConversation.session.appendMessage(UserMessage.text('q2'));
    final a2 = await branchConversation.session.appendMessage(_assistant('a2'));
    await sync.resume();
    checkEquals(
      a2,
      branchStore
          .read(AgentSessionDocument.descriptor, 's1')!
          .activeLeafEntryId,
      'the leaf is the last entry before branching',
    );

    final branched = await BranchSessionUseCase(sync: sync).call(
      BranchSessionIntent(sessionId: 's1', parentEntryId: a1),
      ZfaContext.root(),
    );
    check(branched.isOk, 'BranchSessionUseCase: ${branched.errorOrNull}');
    checkEquals(a1, branched.valueOrNull!.activeLeafEntryId, 'branch leaf');
    checkEquals(1, branched.valueOrNull!.turnCount, 'one turn on the branch');
    checkEquals(
      [0],
      branchStore
          .readAll(AgentTurnRecord.descriptor)
          .map((turn) => turn.turnIndex)
          .toList(),
      'the branch projects one turn row',
    );
  } finally {
    branchStore.dispose();
  }

  // Compact: the phase moves idle -> compacting -> idle and the summarizer
  // runs while the phase is compacting.
  final conversation = await Conversation.create(
    InMemorySessionStorage(),
    model: model,
  );
  final store = ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      AgentTurnRecord.descriptor,
    ]),
  );
  final compactSync = PiSessionSync(
    session: conversation.session,
    store: store,
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'tiny',
    providerId: 'test',
  );
  try {
    await conversation.session.appendMessage(UserMessage.text('q' * 200));
    await conversation.session.appendMessage(_assistant('a' * 200));
    await conversation.session.appendMessage(UserMessage.text('q' * 200));
    await conversation.session.appendMessage(_assistant('a' * 200));
    conversation.agent.state.messages =
        (await conversation.buildContext()).messages;
    await compactSync.resume();

    final phasesDuringSummary = <AgentRunPhase>[];
    final result =
        await CompactSessionUseCase(
          conversation: conversation,
          store: store,
          sync: compactSync,
          settings: const CompactionSettings(keepRecentTokens: 1),
          summarize: (messages, model) async {
            phasesDuringSummary.add(
              store.read(AgentSessionDocument.descriptor, 's1')!.runPhase,
            );
            return 'summary of the earlier turns';
          },
        ).call(
          CompactSessionIntent(sessionId: 's1', strategy: 'summarize'),
          ZfaContext.root(),
        );
    check(result.isOk, 'CompactSessionUseCase: ${result.errorOrNull}');
    check(
      phasesDuringSummary.single is AgentRunPhaseCompacting,
      'the phase is compacting while the summarizer runs',
    );
    final document = result.valueOrNull!;
    check(document.runPhase is AgentRunPhaseIdle, 'idle after compaction');
    check(
      document.contextTokens != null,
      'the compacted token estimate is recorded',
    );
    check(
      document.contextTokens! < 400,
      'the estimate reflects the compacted context, not the raw branch',
    );
    final branch = await conversation.session.getBranch();
    checkEquals(
      1,
      branch.whereType<CompactionEntry>().length,
      'one compaction entry on the tree',
    );
    // Unsupported strategies fail closed with a typed boundary violation.
    final rejected =
        await CompactSessionUseCase(
          conversation: conversation,
          store: store,
          sync: compactSync,
        ).call(
          CompactSessionIntent(sessionId: 's1', strategy: 'drop-everything'),
          ZfaContext.root(),
        );
    check(!rejected.isOk, 'an unsupported strategy is rejected');
    check(
      rejected.errorOrNull is AppFailure,
      'the rejection is a typed AppFailure',
    );
  } finally {
    store.dispose();
  }
}

AssistantMessage _assistant(String text) => AssistantMessage(
  content: [TextBlock(text)],
  usage: const Usage(inputTokens: 5, outputTokens: 1),
  stopReason: StopReason.endTurn,
);
