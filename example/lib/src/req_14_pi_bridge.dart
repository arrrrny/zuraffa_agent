/// REQ-14 — `pi` Bridge, Wire Tools, Projector & Deadline Scheduler
/// (EXAMPLE_PLAN.md §4, group `pi_bridge`: 22 symbols).
library;

import 'dart:async';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'req_02_ports.dart';
import 'support.dart';

const req14Title = 'pi Bridge, Wire Tools, Projector & Deadline Scheduler';

const _model = Model(provider: 'test', modelId: 'mock', contextWindow: 4096);

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    AgentTurnRecord.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

/// The decoded form of an echo call: its raw argument map.
final class _EchoIntent implements ZorphyIntentBase {
  const _EchoIntent(this.raw);

  final Map<String, Object?> raw;
}

/// Captures the `ToolCallArguments` the bridge hands to `execute`.
final class _EchoTool {
  final executed = <String>[];
  Map<String, Object?>? receivedArguments;

  PiWireTool tool({ToolApprovalPolicy approval = const ToolApprovalAuto()}) =>
      PiWireTool(
        name: 'echo',
        description: 'Echo a text back.',
        parameters: const {
          'type': 'object',
          'properties': {
            'text': {'type': 'string'},
          },
          'required': ['text'],
          'additionalProperties': false,
        },
        decode: (raw) => BoundaryOk<ZorphyIntentBase>(_EchoIntent(raw)),
        execute: (decoded, arguments, ctx) async {
          receivedArguments = arguments.values;
          final text = (arguments.values['text'] as String?) ?? '';
          executed.add(text);
          return Result<Object?, AppFailure>.ok('echoed: $text');
        },
        approval: approval,
      );
}

Future<void> runReq14() async {
  await _runtimeAdapterAndSessionSync();
  await _builtinToolsAndRegistry();
  await _projectorAndSchedulers();
  await _contextAdapter();
}

Future<void> _runtimeAdapterAndSessionSync() async {
  final ports = HostPorts.inMemory();
  final hookCalls = <String>[];
  final extension = ZuraffaExtension(
    id: 'probe',
    beforeToolCall: (ctx, {isAborted}) async {
      hookCalls.add(ctx.toolName);
      return null;
    },
  );
  final hooks = const ExtensionBootstrap().compose([extension]);
  final echo = _EchoTool();
  final provider = MockPiProvider(
    turns: [
      MockTurn.toolCall(name: 'echo', arguments: const {'text': 'hello'}),
      MockTurn.text('done'),
    ],
  );

  // The adapter is consumed through its interface and opens offline.
  final PiRuntimeAdapter adapter = DefaultPiRuntimeAdapter(
    toolRegistry: PiToolRegistry([echo.tool()]),
    backoff: ProviderBackoffPolicy.none,
  );
  final conversation = await adapter.open(
    AgentRuntimeConfig.fromTrusted(
      modelProvider: 'test',
      modelId: 'mock',
      toolNames: const ['echo'],
      contextWindow: 4096,
    ),
    ports.registry,
    hooks,
  );
  try {
    final agent = conversation.agent;
    checkEquals('mock', agent.state.model.modelId, 'model id');
    checkEquals(4096, agent.state.model.contextWindow, 'context window');
    check(agent.state.model.supportsTools, 'tools enabled by default');
    // The registry's tools reach the model and the composed hooks run on
    // the call: both are proven by the offline turn below, which swaps the
    // real stream fn for the scripted mock.
    agent.streamFn = (context, config) =>
        turnLoop(context, config, streamFn: provider.call);
    await conversation.prompt('hi');
    checkEquals(['hello'], echo.executed, 'the tool ran through the bridge');
    checkEquals(
      ['echo'],
      provider.requests.first.toolNames,
      'model sees tools',
    );
    check(
      provider.requests[1].messages.whereType<ToolResultMessage>().isNotEmpty,
      'the tool result fed the next turn',
    );
    check(hookCalls.contains('echo'), 'the composed hook saw the call');
  } finally {
    await conversation.close();
  }

  // PiSessionSync projects the tree, resumes through the intent, and is
  // idempotent.
  final synced = await Conversation.create(
    InMemorySessionStorage(),
    model: _model,
  );
  final store = _store();
  final sync = PiSessionSync(
    session: synced.session,
    store: store,
    sessionId: 's1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
  );
  try {
    await synced.session.appendMessage(UserMessage.text('q1'));
    final a1 = await synced.session.appendMessage(_assistant('a1'));
    await synced.session.appendMessage(UserMessage.text('q2'));
    final a2 = await synced.session.appendMessage(_assistant('a2'));
    final first = await sync.resume();
    checkEquals(a2, first.activeLeafEntryId, 'leaf');
    checkEquals(2, first.turnCount, 'turns');
    checkEquals('mock', first.modelId, 'model projected');
    final again = await sync.sync();
    checkEquals(first, again, 'a second sync converges');
    checkEquals(
      2,
      store.readAll(AgentTurnRecord.descriptor).length,
      'turn rows',
    );

    final viaIntent = await sync.resumeFor(
      ResumeSessionIntent(sessionId: 's1', leafEntryId: a1),
      ZfaContext.root(),
    );
    check(viaIntent.isOk, 'resumeFor: ${viaIntent.errorOrNull}');
    checkEquals(a1, viaIntent.valueOrNull!.activeLeafEntryId, 'intent leaf');
    checkEquals(1, store.readAll(AgentTurnRecord.descriptor).length, 'pruned');

    final foreign = await sync.resumeFor(
      ResumeSessionIntent(sessionId: 'other', leafEntryId: a1),
      ZfaContext.root(),
    );
    check(!foreign.isOk, 'foreign session rejected');
    check(foreign.errorOrNull is AppFailure, 'typed failure');

    final token = CancellationToken()..cancel('stop');
    final cancelled = await sync.resumeFor(
      ResumeSessionIntent(sessionId: 's1', leafEntryId: a2),
      ZfaContext.root(cancellation: token),
    );
    check(!cancelled.isOk, 'a cancelled context does not resume');
    check(cancelled.errorOrNull is CancelledFailure, 'typed cancellation');

    final switched = await sync.switchBranch(a2);
    checkEquals(a2, switched.activeLeafEntryId, 'switchBranch');
  } finally {
    store.dispose();
  }
}

AssistantMessage _assistant(String text) => AssistantMessage(
  content: [TextBlock(text)],
  usage: const Usage(inputTokens: 5, outputTokens: 1),
  stopReason: StopReason.endTurn,
);

Future<void> _builtinToolsAndRegistry() async {
  // The builtin intent is a plain value.
  const intent = PiBuiltinIntent('read', {'path': 'a.dart'});
  checkEquals('read', intent.tool, 'PiBuiltinIntent.tool');
  checkEquals('a.dart', intent.arguments['path'], 'PiBuiltinIntent.arguments');

  final executed = <String>[];
  PiBuiltinExecutor execute = (tool, arguments, ctx) async =>
      Result<Object?, AppFailure>.err(AppFailure.unexpected(message: 'ran'));
  final tools = BuiltinPiUseCaseTools.all(
    execute: (tool, arguments, ctx) => execute(tool, arguments, ctx),
  );
  final byName = {for (final tool in tools) tool.name: tool};
  checkEquals(
    const ['bash', 'edit', 'read', 'write'],
    byName.keys.toList()..sort(),
    'builtin tool set',
  );
  checkEquals(RiskTier.low, byName['read']!.riskTier, 'read tier');
  checkEquals(RiskTier.high, byName['write']!.riskTier, 'write tier');
  checkEquals(RiskTier.high, byName['edit']!.riskTier, 'edit tier');
  checkEquals(RiskTier.critical, byName['bash']!.riskTier, 'bash tier');
  for (final tool in tools) {
    final approval = tool.approval;
    check(approval is ToolApprovalAsk, '${tool.name} asks for approval');
    checkEquals(
      [tool.name],
      (approval as ToolApprovalAsk).toolNames,
      '${tool.name} gates itself',
    );
  }
  checkEquals('read', BuiltinPiUseCaseTools.read, 'name constant');

  // Without an approval port the gate parks; the use case resolves it.
  execute = (tool, arguments, ctx) async {
    executed.add('$tool:${arguments['path'] ?? arguments['command']}');
    return Result<Object?, AppFailure>.ok('$tool ok');
  };
  final parked = PiToolWireBridge(tools: tools, sessionId: 's1');
  final pending = parked.invoke(
    name: 'read',
    toolCallId: 'c1',
    arguments: const {'path': 'a.dart'},
    context: ZfaContext.root(),
  );
  await Future<void>.delayed(Duration.zero);
  checkEquals({'c1'}, parked.pendingApprovals, 'the ask gate parks');
  check(executed.isEmpty, 'nothing ran while parked');
  await ApproveToolUseCase(bridge: parked)
      .call(ApproveToolIntent(toolCallId: 'c1'), ZfaContext.root());
  final approved = await pending;
  check(!approved.details.isError, 'approved read succeeds');
  check(approved.details.approved == true, 'details record approval');
  checkEquals(['read:a.dart'], executed, 'executor ran');
  check(approved.content.whereType<TextBlock>().isNotEmpty, 'text content');

  // With an approval port the bridge consults the gate itself.
  final port = InMemoryAgentApprovalPort(decision: ApprovalDecision.approved);
  final autoApproved = PiToolWireBridge(
    tools: tools,
    sessionId: 's1',
    approvalPort: port,
  );
  final granted = await autoApproved.invoke(
    name: 'bash',
    toolCallId: 'c2',
    arguments: const {'command': 'ls'},
    context: ZfaContext.root(),
  );
  check(!granted.details.isError, 'an approved port lets the call run');
  checkEquals(1, port.requests.length, 'the port was asked');
  checkEquals(
    'bash',
    port.requests.single.prompt.contains('bash') ? 'bash' : '',
    'tool named',
  );
  port.decision = ApprovalDecision.denied;
  final refused = await autoApproved.invoke(
    name: 'bash',
    toolCallId: 'c3',
    arguments: const {'command': 'rm'},
    context: ZfaContext.root(),
  );
  check(refused.details.isError, 'a denied port blocks the call');
  checkEquals(['read:a.dart', 'bash:ls'], executed, 'denied never ran');
  check(refused.details.approved == false, 'details record the denial');

  // Argument validation: empty, extra, and missing fields are rejected
  // before the executor runs.
  for (final (label, args) in <(String, Map<String, Object?>)>[
    ('empty path', {'path': ''}),
    ('undeclared field', {'path': 'a.dart', 'extra': 1}),
    ('missing required', <String, Object?>{}),
  ]) {
    final rejected = await parked.invoke(
      name: 'read',
      toolCallId: 'c-$label',
      arguments: args,
      context: ZfaContext.root(),
    );
    check(rejected.details.isError, '$label is rejected');
    check(
      rejected.content.whereType<TextBlock>().any((b) => b.text.isNotEmpty),
      '$label explains itself',
    );
  }
  final unknown = await parked.invoke(
    name: 'nope',
    toolCallId: 'c4',
    arguments: const {},
    context: ZfaContext.root(),
  );
  check(unknown.details.isError, 'an unregistered tool is denied by default');
  checkEquals(
    ['read:a.dart', 'bash:ls'],
    executed,
    'no rejected call reached the executor',
  );
  checkEquals('nope', unknown.details.toolName, 'details name the tool');
  checkEquals('c4', unknown.details.toolCallId, 'details name the call');

  // Registry: sorted names, containment, dedupe, typed unknown, duplicates.
  final registry = PiToolRegistry(tools);
  checkEquals(byName.keys.toList()..sort(), registry.names, 'names sorted');
  check(registry.contains('read'), 'contains');
  check(!registry.contains('nope'), 'not contained');
  checkEquals(1, registry.resolve(['read', 'read']).length, 'dedupes');
  checkEquals(2, registry.resolve(['bash', 'read']).length, 'resolves');
  final exception = expectThrowsSync<UnknownPiToolException>(
    () => registry.resolve(['read', 'nope', 'ghost']),
    because: 'unknown names',
  );
  checkEquals(['nope', 'ghost'], exception.unknown, 'unknown list');
  check(registry.names.every(exception.known.contains), 'known list');
  expectThrowsSync<ArgumentError>(
    () => PiToolRegistry([byName['read']!, byName['read']!]),
    textContains: 'duplicate tool name',
    because: 'duplicate names',
  );
  check(PiToolRegistry.empty.names.isEmpty, 'empty registry');

  // Wire details are a plain value.
  const details = PiToolWireDetails(
    toolName: 'read',
    toolCallId: 'c1',
    isError: false,
  );
  checkEquals('read', details.toolName, 'details.toolName');
  check(details.record == null && details.approved == null, 'optional fields');
}

Future<void> _projectorAndSchedulers() async {
  checkEquals(1024, piContextMessageRetention, 'retention constant');
  checkEquals(
    0.2,
    const PiUsageCost(
      inputUsdPerToken: 0.001,
      outputUsdPerToken: 0.002,
    ).of(const Usage(inputTokens: 100, outputTokens: 50)),
    'PiUsageCost.of prices input and output',
  );
  checkEquals(
    0.0,
    const PiUsageCost().of(const Usage(inputTokens: 100, outputTokens: 50)),
    'zero rates cost nothing',
  );

  // Deadline scheduler: a cancelled handle never fires.
  const deadlines = TimerPiDeadlineScheduler();
  var fired = 0;
  deadlines.schedule(const Duration(milliseconds: 10), () => fired++);
  final withdrawn = deadlines.schedule(
    const Duration(milliseconds: 10),
    () => fired++,
  );
  withdrawn.cancel();
  await Future<void>.delayed(const Duration(milliseconds: 40));
  checkEquals(1, fired, 'one deadline fired, the cancelled one did not');

  // Projector with a hand-driven frame scheduler.
  final store = _store();
  void Function()? frame;
  var framesScheduled = 0;
  PiProjectorCancel scheduler(Duration delay, void Function() onFrame) {
    framesScheduled++;
    frame = onFrame;
    return () => frame = null;
  }

  final projector = PiEventPatchProjector(
    store: store,
    sessionId: 'p1',
    workingDirectory: '/work',
    modelId: 'mock',
    providerId: 'test',
    scheduler: scheduler,
    costEstimator: (usage) => usage.outputTokens * 0.01,
  );
  try {
    final seeded = store.read(AgentSessionDocument.descriptor, 'p1');
    check(seeded != null, 'the projector seeds the session document');
    check(seeded!.runPhase is AgentRunPhaseIdle, 'seeded idle');
    check(projector.session.value?.sessionId == 'p1', 'session signal seeded');
    check(projector.toolExecutions.value.isEmpty, 'no tools yet');

    AgentSessionDocument doc() =>
        store.read(AgentSessionDocument.descriptor, 'p1')!;
    void runFrame() {
      final pending = frame;
      frame = null;
      pending?.call();
    }

    projector.project(const AgentStart());
    check(framesScheduled > 0, 'a frame was scheduled');
    runFrame();
    check(doc().runPhase is AgentRunPhaseThinking, 'thinking on start');

    projector.project(
      MessageUpdate(
        message: AssistantMessage(content: const [TextBlock('Hel')]),
      ),
    );
    runFrame();
    final streaming = doc().runPhase as AgentRunPhaseStreaming;
    checkEquals('Hel', streaming.streamingText, 'streaming text projected');

    projector.project(
      const ToolExecutionStart(
        toolCallId: 't1',
        toolName: 'read',
        args: {'path': 'a.dart'},
      ),
    );
    runFrame();
    check(doc().runPhase is AgentRunPhaseExecutingTool, 'executing tool phase');
    // WORKAROUND(composite-principal-key-record): https://github.com/arrrrny/zorphy/issues/1392 — .workarounds/composite-principal-key-record/workaround.md
    workaround(
      'arrrrny/zorphy#1392',
      'the projected tool row is read back by its components map, the form '
          'ZfaStore accepts for a composite principalKey',
    );
    final started = store.read(ToolExecutionRecord.descriptor, const {
      'sessionId': 'p1',
      'toolCallId': 't1',
    });
    check(started != null, 'the tool row is seeded');
    checkEquals('read', started!.toolName, 'tool name');
    checkEquals({'path': 'a.dart'}, started.arguments, 'tool args');

    projector.project(
      const ToolExecutionEnd(
        toolCallId: 't1',
        toolName: 'read',
        args: {'path': 'a.dart'},
        result: 'ok',
        isError: false,
      ),
    );
    // A string result is rendered verbatim into `output`.
    Map<String, Object?> toolRow() => {'sessionId': 'p1', 'toolCallId': 't1'};
    final settled = store.read(ToolExecutionRecord.descriptor, toolRow());
    check(settled != null, 'the tool row survived the terminal event');
    checkEquals(
      'ok',
      settled!.output,
      'terminal events settle without a frame',
    );
    check(!settled.isError, 'not an error');
    // A structured result is JSON-encoded.
    projector.project(
      const ToolExecutionEnd(
        toolCallId: 't1',
        toolName: 'read',
        args: {'path': 'a.dart'},
        result: {'lines': 3, 'ok': true},
        isError: true,
      ),
    );
    final structured = store.read(ToolExecutionRecord.descriptor, toolRow())!;
    checkEquals('{"lines":3,"ok":true}', structured.output, 'JSON-rendered');
    check(structured.isError, 'error flag projected');
    checkEquals(1, projector.toolExecutions.value.length, 'tools signal');

    final assistant = AssistantMessage(
      content: const [TextBlock('done')],
      usage: const Usage(inputTokens: 10, outputTokens: 5),
      stopReason: StopReason.endTurn,
    );
    projector
      ..project(MessageEnd(message: assistant))
      ..project(TurnEnd(message: assistant, toolResults: const []))
      ..project(AgentEnd(messages: [assistant]));
    final finalDoc = doc();
    checkEquals(1, finalDoc.turnCount, 'one turn committed');
    checkEquals(10, finalDoc.inputTokens, 'input tokens');
    checkEquals(5, finalDoc.outputTokens, 'output tokens');
    checkEquals(0.05, finalDoc.totalCostUsd, 'cost from the estimator');
    check(finalDoc.runPhase is AgentRunPhaseIdle, 'idle at the end');
    // Turn rows (AgentTurnRecord) are PiSessionSync's projection of the pi
    // tree; the projector owns the session document and tool rows.
    projector.dispose();
  } finally {
    store.dispose();
  }
}

Future<void> _contextAdapter() async {
  final ledger = ZfaCostLedger(limits: const CostBudget.unlimited());
  const cost = PiUsageCost(inputUsdPerToken: 0.001, outputUsdPerToken: 0.002);
  var aborted = 0;
  final adapter = PiContextAdapter(
    context: ZfaContext.root(costLedger: ledger),
    onAbort: () => aborted++,
    cost: cost,
  );
  try {
    check(!adapter.isAborted, 'fresh adapter is live');
    check(!adapter.isCancelled, 'not cancelled');
    checkEquals(adapter.context.traceId, adapter.traceId, 'trace id');
    check(adapter.languageTag == null, 'no market');
    check(!adapter.isRtl, 'ltr by default');

    // Re-recording the same usage is idempotent; growth charges the delta.
    adapter.beginTurn();
    adapter.recordUsage('m1', const Usage(inputTokens: 10, outputTokens: 5));
    adapter.recordUsage('m1', const Usage(inputTokens: 10, outputTokens: 5));
    adapter.checkpoint();
    checkEquals(15, ledger.costSnapshot.spentTokens, 'idempotent');
    checkEquals(1, ledger.costSnapshot.spentRequests, 'one request');
    adapter.recordUsage('m1', const Usage(inputTokens: 20, outputTokens: 5));
    adapter.checkpoint();
    checkEquals(25, ledger.costSnapshot.spentTokens, 'delta only');
    checkEquals(25, adapter.turnTokens, 'turn tokens');
    checkEquals(0.03, adapter.turnUsd, 'turn usd');

    // Assistant messages are keyed by their id.
    adapter.recordAssistantMessage(
      AssistantMessage(
        id: 'm2',
        content: const [TextBlock('x')],
        usage: const Usage(inputTokens: 100, outputTokens: 0),
      ),
    );
    adapter.checkpoint();
    checkEquals(
      125,
      ledger.costSnapshot.spentTokens,
      'assistant message priced',
    );

    // Battle-test probe: the per-message spend ledger is bounded; once an
    // id falls out of the window its spend is forgotten, so re-recording it
    // charges in full again while totals stay finite.
    for (var i = 0; i < piContextMessageRetention + 1; i++) {
      adapter.recordUsage(
        'fill-$i',
        const Usage(inputTokens: 1, outputTokens: 0),
      );
    }
    adapter.checkpoint();
    final afterFill = ledger.costSnapshot.spentTokens;
    checkEquals(
      125 + piContextMessageRetention + 1,
      afterFill,
      'window filled',
    );
    adapter.recordUsage('m1', const Usage(inputTokens: 20, outputTokens: 5));
    adapter.checkpoint();
    checkEquals(
      afterFill + 25,
      ledger.costSnapshot.spentTokens,
      'evicted id recharged',
    );
    adapter.recordUsage(
      'fill-$piContextMessageRetention',
      const Usage(inputTokens: 1, outputTokens: 0),
    );
    adapter.checkpoint();
    checkEquals(
      afterFill + 25,
      ledger.costSnapshot.spentTokens,
      'retained id idempotent',
    );

    // Market propagates from the context.
    final market = ZfaMarketContext(
      languageTag: 'tr-TR',
      countryCode: 'TR',
      currencyCode: 'TRY',
      timeZoneId: 'Europe/Istanbul',
      isRtl: false,
    );
    final withMarket = PiContextAdapter(
      context: ZfaContext.root(market: market),
    );
    checkEquals('tr-TR', withMarket.languageTag, 'language');
    checkEquals('TR', withMarket.countryCode, 'country');
    checkEquals('TRY', withMarket.currencyCode, 'currency');
    checkEquals('ltr', withMarket.textDirection, 'text direction');
    withMarket.dispose();

    // Abort fires the callback once and makes checkpoint throw typed.
    adapter.abort();
    adapter.abort();
    checkEquals(1, aborted, 'onAbort fired once');
    check(adapter.isAborted, 'aborted');
    expectThrowsSync<ZfaContextAbortedException>(
      adapter.checkpoint,
      because: 'checkpoint after abort',
    );
    check(adapter.abortCheck(), 'abortCheck reflects the abort');
  } finally {
    adapter.dispose();
  }
  // After dispose, recording is a no-op.
  final before = ledger.costSnapshot.spentTokens;
  final disposed = PiContextAdapter(
    context: ZfaContext.root(costLedger: ledger),
  );
  disposed.dispose();
  disposed.recordUsage('late', const Usage(inputTokens: 1000, outputTokens: 0));
  checkEquals(
    before,
    ledger.costSnapshot.spentTokens,
    'no record after dispose',
  );

  // Budgets are validated at construction.
  expectThrowsSync<ArgumentError>(
    () => PiContextAdapter(context: ZfaContext.root(), maxTokenBudget: 0),
    textContains: 'maxTokenBudget',
    because: 'non-positive budget',
  );
  expectThrowsSync<ArgumentError>(
    () => PiContextAdapter(context: ZfaContext.root(), maxUsdBudget: -1),
    textContains: 'maxUsdBudget',
    because: 'negative budget',
  );
}
