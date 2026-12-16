// Agent X-Ray inspector seam (issue #280).
//
// The inspector is debug/profile-only state fed by the runtime seams, and the
// XrayTestClient reaches it through the same extension dispatch a live VM
// service client uses. These are the unit proofs; the MockPiProvider E2E and
// the release-mode tree-shaking guard live in their own suites.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

AgentSessionDocument _session({String sessionId = 's1', int turnCount = 0}) =>
    AgentSessionDocument.fromTrusted(
      sessionId: sessionId,
      workingDirectory: '/work',
      modelId: 'model-1',
      providerId: 'provider-1',
      runPhase: const AgentRunPhaseIdle(),
      turnCount: turnCount,
      inputTokens: 10,
      outputTokens: 5,
      cacheReadTokens: 0,
      totalCostUsd: 0.25,
      supervisorCrashCount: 0,
    );

ToolExecutionRecord _tool({
  String toolCallId = 't1',
  String sessionId = 's1',
}) => ToolExecutionRecord.fromTrusted(
  sessionId: sessionId,
  toolCallId: toolCallId,
  toolName: 'search',
  arguments: const <String, Object?>{'q': 'x'},
  isError: false,
  turnIndex: 1,
);

void main() {
  tearDown(AgentXray.detach);

  test('attach is idempotent and detach drops the inspector', () {
    expect(AgentXray.active, isNull);
    final first = AgentXray.attach(sessionId: 's1');
    final second = AgentXray.attach(sessionId: 'other');
    expect(first, isNotNull);
    expect(second, same(first));
    expect(AgentXray.active!.sessionId, 's1');

    AgentXray.detach();
    expect(AgentXray.active, isNull);
  });

  test('session and tool rows are recorded in wire form', () {
    AgentXray.attach(sessionId: 's1');
    AgentXray.noteSession(_session(turnCount: 3));
    AgentXray.noteTool(_tool());

    final xray = XrayTestClient.inProcess();
    final sessions = xray.sessions();
    expect(sessions, hasLength(1));
    expect(sessions.single['sessionId'], 's1');
    expect(sessions.single['turnCount'], 3);

    final tools = xray.tools();
    expect(tools, hasLength(1));
    expect(tools.single['toolName'], 'search');

    expect(xray.describe()['counts'], <String, Object?>{
      'sessions': 1,
      'tools': 1,
      'pendingApprovals': 0,
      'approvalHistory': 0,
      'events': 2,
    });
  });

  test('a newer row replaces the older one for the same key', () {
    AgentXray.attach();
    AgentXray.noteSession(_session(turnCount: 1));
    AgentXray.noteSession(_session(turnCount: 2));

    final sessions = XrayTestClient.inProcess().sessions();
    expect(sessions, hasLength(1));
    expect(sessions.single['turnCount'], 2);
  });

  test('approvals move pending -> resolved and the history is bounded', () {
    AgentXray.attach();
    final id = AgentXray.noteApprovalRequested(
      toolName: 'deploy',
      tier: 'high',
      deadline: const Duration(seconds: 5),
      args: const <String, Object?>{'env': 'prod'},
    );

    final xray = XrayTestClient.inProcess();
    expect(xray.approvals().single['status'], 'pending');
    expect(xray.approvals().single['toolName'], 'deploy');
    expect(xray.approvals().single['id'], startsWith('approval-'));

    AgentXray.noteApprovalResolved(id, 'granted');
    expect(xray.approvals(), isEmpty);
    expect(xray.approvalHistory().single['outcome'], 'granted');

    for (var i = 0; i < agentXrayRetention + 8; i++) {
      final pending = AgentXray.noteApprovalRequested(
        toolName: 'tool-$i',
        tier: 'low',
        deadline: Duration.zero,
      );
      AgentXray.noteApprovalResolved(pending, 'denied');
    }
    expect(xray.approvalHistory(), hasLength(agentXrayRetention));
  });

  test('cost snapshots expose the ledger budget', () {
    AgentXray.attach();
    final ledger = ZfaCostLedger(
      limits: const CostBudget(maxTokens: 100, maxUsd: 1.0, maxRequests: 10),
    )..recordCost(tokens: 30, usd: 0.4, requests: 2);
    AgentXray.noteCost(ledger);

    final cost = XrayTestClient.inProcess().cost()!;
    expect(cost['maxTokens'], 100);
    expect(cost['spentTokens'], 30);
    expect(cost['spentUsd'], closeTo(0.4, 1e-9));
    expect(cost['spentRequests'], 2);
    expect(cost['exhausted'], isFalse);
  });

  test('the same abort is recorded once', () {
    AgentXray.attach();
    final xray = XrayTestClient.inProcess();
    AgentXray.noteAbort('deadline exceeded');
    AgentXray.noteAbort('deadline exceeded');

    expect(xray.abort()!['reason'], 'deadline exceeded');
    expect(xray.events().where((e) => e['kind'] == 'abort'), hasLength(1));
  });

  test('streams page events by cursor and stop after cancel', () {
    AgentXray.attach();
    AgentXray.noteTool(_tool(toolCallId: 'a'));
    AgentXray.noteTool(_tool(toolCallId: 'b'));

    final xray = XrayTestClient.inProcess();
    final streamId = xray.openStream();
    expect(streamId, startsWith('agent-xray-stream-'));
    final first = xray.pollStream(streamId);
    expect(first, hasLength(2));
    expect(first.map((e) => e['seq']), <int>[0, 1]);
    expect(xray.pollStream(streamId), isEmpty);

    AgentXray.noteTool(_tool(toolCallId: 'c'));
    final second = xray.pollStream(streamId);
    expect(second.single['seq'], 2);

    expect(xray.cancelStream(streamId), isTrue);
    expect(xray.cancelStream(streamId), isFalse);
  });

  test('the event buffer is bounded', () {
    AgentXray.attach();
    for (var i = 0; i < agentXrayEventRetention + 20; i++) {
      AgentXray.noteTool(_tool(toolCallId: 't$i'));
    }
    final events = XrayTestClient.inProcess().events();
    expect(events, hasLength(agentXrayEventRetention));
    expect(events.last['seq'], agentXrayEventRetention + 19);
  });

  test('query limit keeps the newest rows and 0 keeps none', () {
    AgentXray.attach();
    AgentXray.noteTool(_tool(toolCallId: 'old'));
    AgentXray.noteTool(_tool(toolCallId: 'new'));

    final xray = XrayTestClient.inProcess();
    expect(xray.tools(limit: 1).single['toolCallId'], 'new');
    expect(xray.tools(limit: 0), isEmpty);
  });

  test('the all query carries every kind recorded so far', () {
    AgentXray.attach();
    AgentXray.noteSession(_session());
    AgentXray.noteTool(_tool());
    AgentXray.noteCost(
      ZfaCostLedger(
        limits: const CostBudget(maxTokens: 1, maxUsd: 1, maxRequests: 1),
      )..recordCost(tokens: 1),
    );

    final rows = XrayTestClient.inProcess().all();
    expect(rows, hasLength(3));
  });

  test('the same tool call id in two sessions stays two rows', () {
    AgentXray.attach();
    AgentXray.noteTool(_tool());
    AgentXray.noteTool(_tool(sessionId: 's2'));

    final tools = XrayTestClient.inProcess().tools();
    expect(tools.map((tool) => tool['sessionId']), <String>['s1', 's2']);
  });

  test('tool rows are keyed by an unambiguous separator', () {
    AgentXray.attach();
    // Collides only if the key joins with '*': 'a' + 'b*c' and 'a*b' + 'c'
    // both become 'a*b*c', while the '/' join keeps them apart.
    AgentXray.noteTool(_tool(sessionId: 'a', toolCallId: 'b*c'));
    AgentXray.noteTool(_tool(sessionId: 'a*b', toolCallId: 'c'));

    expect(XrayTestClient.inProcess().tools(), hasLength(2));
  });

  test('cost and approval transitions are in the event stream', () {
    AgentXray.attach();
    AgentXray.noteCost(
      ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1, maxRequests: 1),
      )..recordCost(tokens: 2),
    );
    final id = AgentXray.noteApprovalRequested(
      toolName: 'deploy',
      tier: 'high',
      deadline: Duration.zero,
    );
    AgentXray.noteApprovalResolved(id, 'denied');

    final xray = XrayTestClient.inProcess();
    final kinds = xray.events().map((event) => event['kind']).toList();
    expect(kinds, <String>['cost', 'approval', 'approval']);
    expect(xray.approvals(), isEmpty);
    expect(xray.approvalHistory().single['outcome'], 'denied');
  });

  test('nothing is retained while detached, and the client refuses', () {
    AgentXray.noteSession(_session());
    AgentXray.noteTool(_tool());
    expect(
      AgentXray.noteApprovalRequested(
        toolName: 'deploy',
        tier: 'high',
        deadline: Duration.zero,
      ),
      isNull,
    );
    expect(
      () => XrayTestClient.inProcess().describe(),
      throwsA(isA<StateError>()),
    );

    AgentXray.attach();
    final xray = XrayTestClient.inProcess();
    expect(xray.sessions(), isEmpty);
    expect(xray.tools(), isEmpty);
  });

  test('the snapshot is JSON encodable and carries the release marker', () {
    AgentXray.attach(sessionId: 's1');
    AgentXray.noteSession(_session());
    AgentXray.noteTool(_tool());

    final describe = XrayTestClient.inProcess().describe();
    expect(describe['marker'], 'zfa-agent-xray');
    expect(() => jsonEncode(describe), returnsNormally);
  });

  test('an unknown extension method answers an error object', () {
    AgentXray.attach();
    final answer = handleAgentXrayExtension(
      '$agentXrayExtensionNamespace.nope',
      const <String, String>{},
    );
    expect(jsonDecode(answer!)['error'], contains('unknown method'));
  });
}
