/// REQ-03 — Domain Config, `AgentRunPhase`, Failure & Durable Records
/// (EXAMPLE_PLAN.md §4, `domain` part 1: 27 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req03Title = 'Domain Config, AgentRunPhase, Failure & Durable Records';

/// A failing phase built from a retryable failure.
final _failure = AgentRunFailure.fromTrusted(
  message: 'provider timed out',
  code: 'E_TIMEOUT',
  isRetryable: true,
);

/// One value of every `AgentRunPhase` leaf, in union declaration order.
List<AgentRunPhase> _everyPhase() => [
  const AgentRunPhaseIdle(),
  AgentRunPhaseThinking.fromTrusted(turnIndex: 1, streamingThought: 'hmm'),
  AgentRunPhaseStreaming.fromTrusted(turnIndex: 1, streamingText: 'Hel'),
  AgentRunPhaseExecutingTool.fromTrusted(toolCallId: 'c1', toolName: 'read'),
  AgentRunPhaseAwaitingApproval.fromTrusted(
    toolCallId: 'c2',
    toolName: 'bash',
    args: const {'command': 'ls'},
  ),
  const AgentRunPhaseCompacting(),
  AgentRunPhaseFailed.fromTrusted(failure: _failure),
];

/// Labels a phase through the exhaustive `when`, proving every arm fires.
String _label(AgentRunPhase phase) => phase.when(
  agentRunPhaseIdle: (_) => 'idle',
  agentRunPhaseThinking: (v) => 'thinking:${v.turnIndex}:${v.streamingThought}',
  agentRunPhaseStreaming: (v) => 'streaming:${v.streamingText}',
  agentRunPhaseExecutingTool: (v) => 'executing:${v.toolName}',
  agentRunPhaseAwaitingApproval: (v) => 'awaiting:${v.toolCallId}',
  agentRunPhaseCompacting: (_) => 'compacting',
  agentRunPhaseFailed: (v) => 'failed:${v.failure.code}',
);

Future<void> runReq03() async {
  await _runtimeConfig();
  await _artifactDescriptor();
  await _runPhaseUnion();
  await _durableRecords();
}

Future<void> _runtimeConfig() async {
  final config = AgentRuntimeConfig.fromTrusted(
    modelProvider: 'test-provider',
    modelId: 'test-model',
    systemPrompt: 'be terse',
    thinkingLevel: 'medium',
    toolNames: const ['read', 'bash'],
    contextWindow: 32000,
    supportsVision: true,
  );
  checkEquals('be terse', config.systemPrompt, 'systemPrompt');

  // Battle-test probe: nullable copyWith clears with an explicit null and
  // leaves untouched fields alone. The generated copyWith defaults optional
  // fields to an opaque sentinel, so `null` is the documented clearing value.
  final withoutPrompt = config.copyWith(systemPrompt: cleared<String>());
  check(
    withoutPrompt.systemPrompt == null,
    'copyWith(systemPrompt: null) clears',
  );
  checkEquals(
    config.toolNames,
    withoutPrompt.toolNames,
    'copyWith keeps toolNames',
  );
  final renamed = config.copyWith(modelId: 'other-model');
  checkEquals('be terse', renamed.systemPrompt, 'copyWith keeps systemPrompt');

  checkEquals(
    config,
    AgentRuntimeConfig.fromWire(config.toWire()).valueOrNull,
    'AgentRuntimeConfig wire round-trip',
  );
  final missing = AgentRuntimeConfig.fromWire({'modelProvider': 'p'});
  check(!missing.isOk, 'a wire map without modelId is a boundary error');
}

Future<void> _artifactDescriptor() async {
  final descriptor = AgentArtifactDescriptor.fromTrusted(
    id: 'artifact-0',
    kind: 'screenshot',
    byteCount: 42,
  );
  checkEquals('artifact-0', descriptor.principalKey, 'descriptor key');
  checkEquals(
    descriptor,
    AgentArtifactDescriptor.fromWire(descriptor.toWire()).valueOrNull,
    'AgentArtifactDescriptor wire round-trip',
  );
}

Future<void> _runPhaseUnion() async {
  final phases = _everyPhase();

  // Every leaf survives fromWire(toWire()) and the codec table.
  for (final phase in phases) {
    final typeName = AgentRunPhaseWireCodecs.table.typeNameOf(phase);
    check(typeName != null, 'the codec table must name ${phase.runtimeType}');
    checkEquals(
      phase,
      AgentRunPhase.fromWire(phase.toWire()).valueOrNull,
      '${phase.runtimeType} fromWire(toWire())',
    );
    checkEquals(
      phase,
      AgentRunPhaseWireCodecs.table.decodeWire(
        typeName!,
        AgentRunPhaseWireCodecs.table.encodeWire(phase)!,
      ),
      '${phase.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    7,
    AgentRunPhaseWireCodecs.table.typeNames.length,
    'the codec table carries one entry per leaf',
  );

  // Exhaustive when: one distinct label per leaf.
  checkEquals(
    const [
      'idle',
      'thinking:1:hmm',
      'streaming:Hel',
      'executing:read',
      'awaiting:c2',
      'compacting',
      'failed:E_TIMEOUT',
    ],
    phases.map(_label).toList(),
    'exhaustive when over every phase',
  );

  // Morphing: idle reaches every other leaf, and every leaf returns to idle.
  const idle = AgentRunPhaseIdle();
  checkEquals(
    phases[1],
    idle.changeToAgentRunPhaseThinking(turnIndex: 1, streamingThought: 'hmm'),
    'idle -> thinking',
  );
  checkEquals(
    phases[2],
    idle.changeToAgentRunPhaseStreaming(turnIndex: 1, streamingText: 'Hel'),
    'idle -> streaming',
  );
  checkEquals(
    phases[3],
    idle.changeToAgentRunPhaseExecutingTool(toolCallId: 'c1', toolName: 'read'),
    'idle -> executingTool',
  );
  checkEquals(
    phases[4],
    idle.changeToAgentRunPhaseAwaitingApproval(
      toolCallId: 'c2',
      toolName: 'bash',
      args: const {'command': 'ls'},
    ),
    'idle -> awaitingApproval',
  );
  checkEquals(
    phases[5],
    idle.changeToAgentRunPhaseCompacting(),
    'idle -> compacting',
  );
  checkEquals(
    phases[6],
    idle.changeToAgentRunPhaseFailed(failure: _failure),
    'idle -> failed',
  );
  for (final phase in phases.skip(1)) {
    final back = switch (phase) {
      AgentRunPhaseThinking() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseStreaming() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseExecutingTool() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseAwaitingApproval() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseCompacting() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseFailed() => phase.changeToAgentRunPhaseIdle(),
      AgentRunPhaseIdle() => phase,
    };
    checkEquals(idle, back, '${phase.runtimeType} -> idle');
  }
  // A leaf can also morph sideways without passing through idle.
  checkEquals(
    phases[2],
    (phases[1] as AgentRunPhaseThinking).changeToAgentRunPhaseStreaming(
      streamingText: 'Hel',
    ),
    'thinking -> streaming keeps turnIndex',
  );

  // Battle-test probe: an unknown discriminator is a typed boundary error.
  final unknown = AgentRunPhase.fromWire({'phase': 'agent_run_phase_bogus'});
  check(unknown is BoundaryErr<AgentRunPhase>, 'unknown phase discriminates');
  check(
    AgentRunPhaseWireCodecs.table.decodeWire(
          'agent_run_phase_bogus',
          const {},
        ) ==
        null,
    'the codec table refuses an unknown type name',
  );
}

Future<void> _durableRecords() async {
  final phases = _everyPhase();
  final document = AgentSessionDocument.fromTrusted(
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
    runPhase: phases[1],
    turnCount: 1,
    inputTokens: 10,
    outputTokens: 5,
    cacheReadTokens: 0,
    totalCostUsd: 0,
    supervisorCrashCount: 0,
  );
  final turn = AgentTurnRecord.fromTrusted(
    sessionId: 's1',
    turnIndex: 0,
    modelId: 'test-model',
    inputTokens: 10,
    outputTokens: 5,
    stopReason: 'endTurn',
  );
  final tool = ToolExecutionRecord.fromTrusted(
    sessionId: 's1',
    toolCallId: 'c1',
    toolName: 'read',
    arguments: const {'path': 'a.dart'},
    output: 'contents',
    isError: false,
    turnIndex: 0,
  );

  // Wire round-trips for all three entities.
  checkEquals(
    document,
    AgentSessionDocument.fromWire(document.toWire()).valueOrNull,
    'AgentSessionDocument wire round-trip',
  );
  checkEquals(
    turn,
    AgentTurnRecord.fromWire(turn.toWire()).valueOrNull,
    'AgentTurnRecord wire round-trip',
  );
  checkEquals(
    tool,
    ToolExecutionRecord.fromWire(tool.toWire()).valueOrNull,
    'ToolExecutionRecord wire round-trip',
  );

  // Battle-test probe: optional metadata clears with copyWith(null).
  final withLeaf = document.copyWith(activeLeafEntryId: 'e1');
  checkEquals('e1', withLeaf.activeLeafEntryId, 'activeLeafEntryId set');
  final withoutLeaf = withLeaf.copyWith(activeLeafEntryId: cleared<String>());
  check(
    withoutLeaf.activeLeafEntryId == null,
    'copyWith(activeLeafEntryId: null) clears',
  );
  final withoutStop = turn.copyWith(stopReason: cleared<String>());
  check(turn.stopReason == 'endTurn', 'stopReason kept on the original');
  check(withoutStop.stopReason == null, 'copyWith(stopReason: null) clears');

  // Typed keys: the record typedef and the principalKey getter agree.
  const AgentTurnRecordKey turnKey = (sessionId: 's1', turnIndex: 0);
  checkEquals(turnKey, turn.principalKey, 'AgentTurnRecordKey');
  const ToolExecutionRecordKey toolKey = (sessionId: 's1', toolCallId: 'c1');
  checkEquals(toolKey, tool.principalKey, 'ToolExecutionRecordKey');

  final store = ZfaStore(
    registry: ZfaTypeRegistry([
      AgentSessionDocument.descriptor,
      AgentTurnRecord.descriptor,
      ToolExecutionRecord.descriptor,
    ]),
  );
  try {
    store.batch((batch) {
      batch.upsert(AgentSessionDocument.descriptor, document);
      batch.upsert(AgentTurnRecord.descriptor, turn);
      batch.upsert(ToolExecutionRecord.descriptor, tool);
    });
    checkEquals(
      document,
      store.read(AgentSessionDocument.descriptor, 's1'),
      'AgentSessionDocument persisted by single key',
    );
    // WORKAROUND(composite-principal-key-record): https://github.com/arrrrny/zorphy/issues/1392 — .workarounds/composite-principal-key-record/workaround.md
    // The entity's record-typed `principalKey` is a predicate key; the store
    // addresses a composite identity by its components map (encodeKey).
    workaround(
      'arrrrny/zorphy#1392',
      'ZfaStore rejects the record form of a composite principalKey; '
          'AgentTurnRecord/ToolExecutionRecord are addressed by their '
          'components map.',
    );
    checkEquals(
      turn,
      store.read(AgentTurnRecord.descriptor, const <String, Object?>{
        'sessionId': 's1',
        'turnIndex': 0,
      }),
      'AgentTurnRecord persisted by components map',
    );
    checkEquals(
      turn,
      store.read(
        AgentTurnRecord.descriptor,
        AgentTurnRecord.descriptor.zfaPrincipalKeyOf(turn),
      ),
      'AgentTurnRecord read by the descriptor key (what upsert derived)',
    );
    checkEquals(
      tool,
      store.read(ToolExecutionRecord.descriptor, const <String, Object?>{
        'sessionId': 's1',
        'toolCallId': 'c1',
      }),
      'ToolExecutionRecord persisted by components map',
    );
    checkEquals(1, store.readAll(AgentTurnRecord.descriptor).length, 'readAll');
    // The typed key drives the predicate path it was emitted for.
    checkEquals(
      turn,
      store
          .query(AgentTurnRecord.descriptor)
          .where(
            AgentTurnRecordFields.key.equals(sessionId: 's1', turnIndex: 0),
          )
          .all()
          .single,
      'AgentTurnRecordFields.key.equals(...) finds the row',
    );
    checkEquals(
      tool,
      store
          .query(ToolExecutionRecord.descriptor)
          .where(
            ToolExecutionRecordFields.key.equals(
              sessionId: 's1',
              toolCallId: 'c1',
            ),
          )
          .all()
          .single,
      'ToolExecutionRecordFields.key.equals(...) finds the row',
    );
    check(
      store
          .query(AgentTurnRecord.descriptor)
          .where(
            AgentTurnRecordFields.key.equals(sessionId: 's1', turnIndex: 9),
          )
          .all()
          .isEmpty,
      'a missing composite key matches nothing',
    );
  } finally {
    store.dispose();
  }
}
