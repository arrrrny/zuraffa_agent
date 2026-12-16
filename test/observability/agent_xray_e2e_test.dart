// Agent X-Ray E2E: the inspector observes a real pi loop (issue #280).
//
// Every run here is offline and deterministic: MockPiProvider scripts the
// assistant turns, the worker/host pair runs in this isolate, and the
// XrayTestClient reads the inspector through the extension dispatch. The
// suite covers multi-turn prompts, tool approvals, abort/deadline
// cancellation and cost-ledger assertions.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

const _sessionId = 's1';

ZfaStore _store() => ZfaStore(
  registry: ZfaTypeRegistry([
    AgentSessionDocument.descriptor,
    ToolExecutionRecord.descriptor,
  ]),
);

Future<Isolate?> _inProcessSpawner(
  void Function(AgentIsolateBootstrap) entryPoint,
  AgentIsolateBootstrap bootstrap,
) async {
  entryPoint(bootstrap);
  return null;
}

Future<void> _waitFor(
  bool Function() condition, {
  required String reason,
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 10)) fail(reason);
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// One wired host/worker pair, both halves in this isolate.
final class _Rig {
  _Rig({required this.host, required this.uiStore});

  final AgentIsolateHost host;
  final ZfaStore uiStore;
}

Future<_Rig> _start(Agent agent, {ZfaContext? context}) async {
  final uiStore = _store();
  final workerStore = _store();
  final worker = AgentIsolateWorker(
    agent: agent,
    store: workerStore,
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
  );
  final host = await AgentIsolateHost.spawn(
    store: uiStore,
    context: context ?? ZfaContext.root(),
    sessionId: _sessionId,
    workingDirectory: '/work',
    modelId: 'test-model',
    providerId: 'test-provider',
    entryPoint: worker.start,
    spawner: _inProcessSpawner,
  );
  return _Rig(host: host, uiStore: uiStore);
}

AgentTool<dynamic, dynamic> _tool(
  String name,
  Future<String> Function(Map<String, dynamic>) run,
) => AgentTool<dynamic, dynamic>(
  name: name,
  description: '$name test tool',
  parameters: const <String, dynamic>{'type': 'object'},
  execute: (toolCallId, params, {onUpdate, isAborted}) async {
    final text = await run(params);
    return AgentToolResult<dynamic>(
      content: <ContentBlock>[TextBlock(text)],
      details: null,
    );
  },
);

AgentLoopConfig _config() => AgentLoopConfig(
  model: const Model(
    provider: 'mock',
    modelId: 'mock-model',
    contextWindow: 4096,
  ),
  convertToLlm: (messages) async => <Map<String, dynamic>>[],
);

AgentContext _context() =>
    AgentContext(systemPrompt: 'test', messages: const <AgentMessage>[]);

/// An approval port whose decision the test completes.
final class _PendingApprovalPort implements AgentApprovalPort {
  final List<AgentApprovalRequest> requests = [];
  final List<Completer<ApprovalDecision>> _decisions =
      <Completer<ApprovalDecision>>[];

  @override
  Future<ApprovalDecision> request(AgentApprovalRequest request) {
    requests.add(request);
    final decision = Completer<ApprovalDecision>();
    _decisions.add(decision);
    return decision.future;
  }

  void decide(ApprovalDecision decision) =>
      _decisions.removeAt(0).complete(decision);
}

void main() {
  tearDown(AgentXray.detach);

  test(
    'multi-turn prompts and a gated tool are visible while they run',
    () async {
      AgentXray.attach(sessionId: _sessionId);
      final xray = XrayTestClient.inProcess();
      final port = _PendingApprovalPort();
      final gate = ApprovalGate(port: port);
      final provider = MockPiProvider(
        turns: <MockTurn>[
          MockTurn.toolCall(
            name: 'deploy',
            arguments: const <String, dynamic>{'env': 'prod'},
            usage: const Usage(inputTokens: 10, outputTokens: 2),
          ),
          MockTurn.text(
            'first done',
            usage: const Usage(inputTokens: 5, outputTokens: 3),
          ),
          MockTurn.text(
            'second done',
            usage: const Usage(inputTokens: 2, outputTokens: 1),
          ),
        ],
      );
      final agent = Agent(
        streamFn: (context, config) =>
            turnLoop(context, config, streamFn: provider.call),
        tools: <AgentTool<dynamic, dynamic>>[
          _tool('deploy', (params) async {
            final outcome = await gate.request(
              ApprovalRequest(
                toolName: 'deploy',
                tier: RiskTier.high,
                deadline: const Duration(seconds: 10),
                args: params,
              ),
            );
            return 'deploy: ${outcome.runtimeType}';
          }),
        ],
      );
      final rig = await _start(agent);

      final firstRun = rig.host.prompt('one');
      await _waitFor(
        () => port.requests.isNotEmpty,
        reason: 'the gated tool never asked for approval',
      );
      final pending = xray.approvals();
      expect(pending, hasLength(1));
      expect(pending.single['toolName'], 'deploy');
      expect(pending.single['status'], 'pending');
      expect(pending.single['tier'], 'high');
      expect(pending.single['args'], <String, Object?>{'env': 'prod'});

      port.decide(ApprovalDecision.approved);
      await firstRun;
      await pumpEventQueue();

      expect(xray.approvals(), isEmpty);
      expect(xray.approvalHistory().single['outcome'], 'granted');
      final tools = xray.tools();
      expect(tools, hasLength(1));
      expect(tools.single['toolName'], 'deploy');
      expect(tools.single['isError'], isFalse);

      final session = xray.sessions().single;
      expect(session['turnCount'], greaterThanOrEqualTo(2));
      expect(session['inputTokens'], 15);
      expect(session['outputTokens'], 5);

      await rig.host.prompt('two');
      await pumpEventQueue();
      expect(xray.sessions().single['turnCount'], greaterThanOrEqualTo(3));
      expect(xray.sessions().single['inputTokens'], 17);

      await rig.host.close();
    },
  );

  test('an abort is recorded with its reason', () async {
    AgentXray.attach(sessionId: _sessionId);
    final xray = XrayTestClient.inProcess();
    final cancellation = CancellationToken();
    final adapter = PiContextAdapter(
      context: ZfaContext.root(cancellation: cancellation),
    );

    cancellation.cancel('operator stop');
    await _waitFor(
      () => xray.abort() != null,
      reason: 'cancelling the context never reached the inspector',
    );
    expect(xray.abort()!['reason'], contains('operator stop'));
    adapter.dispose();
  });

  test('a deadline is recorded as an abort', () async {
    AgentXray.attach(sessionId: _sessionId);
    final xray = XrayTestClient.inProcess();
    final adapter = PiContextAdapter(
      context: ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(milliseconds: 1)),
      ),
    );

    await _waitFor(
      () => xray.abort() != null,
      reason: 'the elapsed deadline never reached the inspector',
    );
    expect(xray.abort()!['reason'], contains('Deadline'));
    adapter.dispose();
  });

  test('MockPiProvider usage is charged into the cost ledger', () async {
    AgentXray.attach(sessionId: _sessionId);
    final xray = XrayTestClient.inProcess();
    final ledger = ZfaCostLedger(
      limits: const CostBudget(maxTokens: 1000, maxUsd: 1, maxRequests: 100),
    );
    final adapter = PiContextAdapter(
      context: ZfaContext.root(costLedger: ledger),
      cost: const PiUsageCost(
        inputUsdPerToken: 0.001,
        outputUsdPerToken: 0.002,
      ),
    );
    final provider = MockPiProvider(
      turns: <MockTurn>[
        MockTurn.text(
          'priced',
          usage: const Usage(inputTokens: 10, outputTokens: 5),
        ),
      ],
    );

    final events = await provider
        .call(
          context: _context(),
          config: _config(),
          apiKey: 'test-key',
          abortSignal: null,
        )
        .toList();
    final message =
        events.whereType<MessageEnd>().last.message as AssistantMessage;
    adapter.recordAssistantMessage(message);

    final cost = xray.cost()!;
    expect(cost['spentTokens'], 15);
    expect(cost['spentRequests'], 1);
    expect(cost['spentUsd'], closeTo(10 * 0.001 + 5 * 0.002, 1e-9));
    expect(cost['exhausted'], isFalse);
    adapter.dispose();
  });
}
