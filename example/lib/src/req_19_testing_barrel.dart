/// REQ-19 — Testing Barrel (`MockPiProvider`, Scenarios & `XrayTestClient`)
/// (EXAMPLE_PLAN.md §4, `zuraffa_agent` / `testing.dart`: 21 symbols).
library;

import 'dart:async';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req19Title = 'Testing Barrel: MockPiProvider, Scenarios & XrayTestClient';

const _model = Model(provider: 'test', modelId: 'mock', contextWindow: 1000);

Agent _agent(MockPiProvider provider) => Agent(
  model: _model,
  streamFn: (context, config) =>
      turnLoop(context, config, streamFn: provider.call),
);

Future<void> runReq19() async {
  await _mockProviderScript();
  await _mockChunks();
  await _scenarios();
  await _xrayClient();
}

Future<void> _mockProviderScript() async {
  final provider = MockPiProvider(
    turns: [
      MockTurn.thinkingThenText(
        'let me think',
        'Hello',
        usage: const Usage(inputTokens: 10, outputTokens: 5),
        id: 'turn-0',
      ),
      MockTurn.toolCall(
        name: 'read',
        arguments: const {'path': 'a.dart'},
        toolCallId: 'call-1',
        usage: const Usage(inputTokens: 4, outputTokens: 2),
      ),
      MockTurn.text('all done'),
    ],
  );
  final agent = _agent(provider);
  await agent.prompt('hi');
  // The tool call ends the first run; a second prompt drains the rest.
  await agent.prompt('continue');

  // Every request is recorded in order, without the key. The tool call in
  // turn 1 has no registered tool, so pi continues the loop into the third
  // scripted turn: three provider calls across the two prompts.
  checkEquals(3, provider.callCount, 'three calls');
  checkEquals(3, provider.requests.length, 'requests recorded');
  final first = provider.requests.first;
  checkEquals('mock', first.modelId, 'model id');
  checkEquals('test', first.provider, 'provider');
  checkEquals(false, first.apiKeyProvided, 'no key recorded');
  check(
    first.messages.whereType<UserMessage>().isNotEmpty,
    'the prompt was served',
  );
  // `Usage` has no value equality; compare its fields.
  checkEquals(
    14,
    provider.totalUsage.inputTokens,
    'input usage summed: 10 + 4',
  );
  checkEquals(
    7,
    provider.totalUsage.outputTokens,
    'output usage summed: 5 + 2',
  );
  checkEquals(0, provider.remainingTurns, 'script exhausted');

  // The script replays after a reset.
  provider.reset();
  checkEquals(0, provider.callCount, 'reset clears requests');
  checkEquals(3, provider.remainingTurns, 'reset rewinds the script');
  final again = _agent(provider);
  await again.prompt('hi');
  checkEquals(1, provider.callCount, 'replayed');

  // The named-parameter form is the same script.
  final loop = provider.loopStreamFn;
  check(loop == provider.call, 'loopStreamFn is the call tear-off');
}

Future<void> _mockChunks() async {
  // Chunk values carry their payloads.
  const thinking = MockThinking('hmm');
  const text = MockText('hello');
  const tool = MockToolCall(name: 'read', arguments: {'path': 'a'}, id: 'c1');
  const corrupt = MockCorruptToolCall(
    name: 'read',
    rawArguments: '{bad',
    id: 'c2',
    reason: 'broken',
  );
  checkEquals('hmm', thinking.text, 'MockThinking.text');
  checkEquals('hello', text.text, 'MockText.text');
  checkEquals('read', tool.name, 'MockToolCall.name');
  checkEquals('a', tool.arguments['path'], 'MockToolCall.arguments');
  checkEquals('c1', tool.id, 'MockToolCall.id');
  checkEquals('{bad', corrupt.rawArguments, 'MockCorruptToolCall.rawArguments');
  checkEquals('broken', corrupt.reason, 'MockCorruptToolCall.reason');
  const List<MockChunk> chunks = [thinking, text, tool, corrupt];
  checkEquals(4, chunks.length, 'every chunk kind is a MockChunk');

  // Factories derive stop reasons and gates.
  final textTurn = MockTurn.text(
    'x',
    usage: const Usage(inputTokens: 1, outputTokens: 1),
  );
  check(textTurn.stopReason == null, 'stopReason is left to the stream');
  final callTurn = MockTurn.toolCall(name: 'read', arguments: const {});
  check(callTurn.chunks.single is MockToolCall, 'toolCall factory');
  final gated = MockTurn.gated();
  check(gated.gate != null, 'gated turn has a gate');
  check(!gated.gate!.isCompleted, 'gate starts closed');

  // A corrupt tool call reaches the model boundary as a marked payload.
  final provider = MockPiProvider(
    turns: [
      MockTurn(id: 'c', chunks: const [corrupt]),
    ],
  );
  final agent = _agent(provider);
  await agent.prompt('hi');
  final toolCalls = agent.state.messages
      .whereType<AssistantMessage>()
      .expand((message) => message.content)
      .whereType<ToolCallBlock>()
      .toList();
  checkEquals(1, toolCalls.length, 'one tool call block');
  checkEquals(
    '__corrupt_boundary__',
    toolCalls.single.arguments['__corrupt_boundary__'] == 'broken'
        ? '__corrupt_boundary__'
        : '',
    'marked',
  );
  checkEquals('{bad', toolCalls.single.arguments['raw'], 'raw payload kept');
  // An exhausted script serves a final empty turn so loops terminate.
  checkEquals(0, provider.remainingTurns, 'script exhausted');
}

Future<void> _scenarios() async {
  // Every policy leaf round-trips through wire codecs and is distinct.
  const nominal = NominalScenario();
  final failing = FailingScenario.fromTrusted(message: 'provider said no');
  final corrupt = CorruptBoundaryScenario.fromTrusted(reason: 'malformed');
  final crash = CrashAfterScenario.fromTrusted(turns: 1, afterCommit: true);
  final policies = <MockScenarioPolicy>[nominal, failing, corrupt, crash];
  for (final policy in policies) {
    final name = MockScenarioPolicyWireCodecs.table.typeNameOf(policy);
    check(name != null, 'codec names ${policy.runtimeType}');
    checkEquals(
      policy,
      MockScenarioPolicy.fromWire(policy.toWire()).valueOrNull,
      '${policy.runtimeType} wire round-trip',
    );
    checkEquals(
      policy,
      MockScenarioPolicyWireCodecs.table.decodeWire(name!, policy.toWire()),
      '${policy.runtimeType} codec-table round-trip',
    );
  }
  checkEquals(
    const [
      'nominal',
      'fail:provider said no',
      'corrupt:malformed',
      'crash:1/true',
    ],
    policies
        .map(
          (policy) => policy.when(
            nominalScenario: (_) => 'nominal',
            failingScenario: (v) => 'fail:${v.message}',
            corruptBoundaryScenario: (v) => 'corrupt:${v.reason}',
            crashAfterScenario: (v) => 'crash:${v.turns}/${v.afterCommit}',
          ),
        )
        .toList(),
    'exhaustive when over every scenario',
  );
  checkEquals(
    failing,
    nominal.changeToFailingScenario(message: 'provider said no'),
    'nominal -> failing',
  );
  checkEquals(
    corrupt,
    nominal.changeToCorruptBoundaryScenario(reason: 'malformed'),
    'nominal -> corrupt',
  );
  checkEquals(
    crash,
    nominal.changeToCrashAfterScenario(turns: 1, afterCommit: true),
    'nominal -> crash',
  );
  final NominalScenario backToNominal = failing.changeToNominalScenario();
  final CrashAfterScenario asCrash = corrupt.changeToCrashAfterScenario(
    turns: 2,
    afterCommit: false,
  );
  final CorruptBoundaryScenario asCorrupt = crash
      .changeToCorruptBoundaryScenario(reason: 'r');
  check(
    backToNominal == const NominalScenario() &&
        asCrash.turns == 2 &&
        !asCrash.afterCommit &&
        asCorrupt.reason == 'r',
    'morphing across every leaf',
  );
  check(
    !MockScenarioPolicy.fromWire({'policy': 'bogus'}).isOk,
    'an unknown scenario discriminates',
  );

  // FailingScenario answers like a provider error.
  final failingProvider = MockPiProvider(
    turns: [MockTurn.text('never')],
    policy: failing,
  );
  final failed = _agent(failingProvider);
  await failed.prompt('hi');
  final failedMessage = failed.state.messages
      .whereType<AssistantMessage>()
      .last;
  checkEquals(StopReason.refused, failedMessage.stopReason, 'refused');
  checkEquals('LLM error: provider said no', failedMessage.text, 'error text');
  check(
    !isTransientProviderFailure(failedMessage),
    'a custom message is not transient',
  );

  // CorruptBoundaryScenario rewrites tool arguments.
  final corruptProvider = MockPiProvider(
    turns: [
      MockTurn.toolCall(name: 'read', arguments: const {'path': 'a'}),
    ],
    policy: corrupt,
  );
  final corrupted = _agent(corruptProvider);
  await corrupted.prompt('hi');
  final corruptBlock = corrupted.state.messages
      .whereType<AssistantMessage>()
      .expand((message) => message.content)
      .whereType<ToolCallBlock>()
      .single;
  checkEquals(
    'malformed',
    corruptBlock.arguments['__corrupt_boundary__'],
    'corrupted',
  );

  // CrashAfterScenario throws MockPiCrash after the scripted turns.
  final crashProvider = MockPiProvider(
    turns: [MockTurn.text('one')],
    policy: crash,
  );
  // The crash lands on the call AFTER `turns` commits: the first call
  // completes, the second throws the typed crash inside the stream.
  Future<List<AgentEvent>> drain(MockPiProvider p) => p
      .call(
        context: const AgentContext(systemPrompt: '', messages: []),
        config: AgentLoopConfig(
          model: _model,
          convertToLlm: (messages) async => const [],
        ),
        apiKey: '',
        abortSignal: null,
      )
      .toList();
  checkEquals(
    1,
    (await drain(crashProvider)).whereType<MessageEnd>().length,
    'first call commits',
  );
  await expectThrows<MockPiCrash>(
    () => drain(crashProvider),
    textContains: 'crash after commit',
    because: 'CrashAfterScenario(afterCommit)',
  );
  checkEquals(2, crashProvider.callCount, 'two calls: one commit, one crash');
  // A crash before the first commit throws mid-turn on the very first call.
  final immediate = MockPiProvider(
    turns: [MockTurn.text('boom')],
    policy: const CrashAfterScenario.fromTrusted(turns: 0, afterCommit: false),
  );
  await expectThrows<MockPiCrash>(
    () => drain(immediate),
    textContains: 'before commit',
    because: 'CrashAfterScenario(turns: 0)',
  );
  checkEquals(1, immediate.callCount, 'one call, no commit');
  // Through pi's loop the stream error is contained by the agent run: the
  // prompt completes and both provider calls were made.
  final agentCrash = MockPiProvider(
    turns: [MockTurn.toolCall(name: 'read', arguments: const {})],
    policy: crash,
  );
  final crashing = _agent(agentCrash);
  await crashing.prompt('hi').timeout(const Duration(seconds: 10));
  checkEquals(2, agentCrash.callCount, 'commit then crash inside one prompt');
}

Future<void> _xrayClient() async {
  // XrayTestClient requires an attached inspector and reads it in-process.
  check(AgentXray.attach(sessionId: 's1') != null, 'attached');
  try {
    final client = XrayTestClient.inProcess();
    checkEquals('zfa-agent-xray', client.describe()['marker'], 'describe');
    check(client.sessions().isEmpty, 'no sessions yet');
    AgentXray.noteSession(
      AgentSessionDocument.fromTrusted(
        sessionId: 's1',
        workingDirectory: '/work',
        modelId: 'mock',
        providerId: 'test',
        runPhase: const AgentRunPhaseIdle(),
        turnCount: 1,
        inputTokens: 1,
        outputTokens: 1,
        cacheReadTokens: 0,
        totalCostUsd: 0,
        supervisorCrashCount: 0,
      ),
    );
    checkEquals('s1', client.sessions().single['sessionId'], 'session row');
    // A note lands both a session row and an event row.
    checkEquals(
      2,
      client.all().length,
      'all rows so far: one session + one event',
    );
    check(client.tools().isEmpty, 'no tool rows');
    check(client.approvals().isEmpty, 'no approvals');
    check(client.approvalHistory().isEmpty, 'no history');
    check(client.cost() == null, 'no cost yet');
    check(client.abort() == null, 'no abort yet');
    AgentXray.noteCost(ZfaCostLedger(limits: const CostBudget.unlimited()));
    AgentXray.noteAbort('stop');
    check(client.cost() != null, 'cost row');
    checkEquals('stop', client.abort()?['reason'], 'abort row');
    // noteSession, noteCost and noteAbort each append an event.
    checkEquals(3, client.events().length, 'event rows');
    final stream = client.openStream();
    check(client.pollStream(stream).length == 3, 'polled every event');
    check(client.cancelStream(stream), 'cancelled');
  } finally {
    AgentXray.detach();
  }
}
