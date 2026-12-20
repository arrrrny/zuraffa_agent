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

  test('session and tool rows are bounded by the retention constant', () {
    AgentXray.attach();
    for (var i = 0; i < agentXrayRetention + 8; i++) {
      AgentXray.noteTool(_tool(toolCallId: 't$i'));
      AgentXray.noteSession(_session(sessionId: 's$i'));
    }

    final xray = XrayTestClient.inProcess();
    final tools = xray.tools();
    final sessions = xray.sessions();
    expect(tools, hasLength(agentXrayRetention));
    expect(sessions, hasLength(agentXrayRetention));
    expect(tools.first['toolCallId'], 't8');
    expect(tools.last['toolCallId'], 't${agentXrayRetention + 7}');
    expect(sessions.first['sessionId'], 's8');
  });

  test('an updated row is the newest and survives eviction', () {
    AgentXray.attach();
    for (var i = 0; i < agentXrayRetention; i++) {
      AgentXray.noteTool(_tool(toolCallId: 't$i'));
    }
    // Refreshing the oldest key moves it to the newest slot; the next insert
    // must evict t1, not the row just written.
    AgentXray.noteTool(_tool(toolCallId: 't0'));
    AgentXray.noteTool(_tool(toolCallId: 'extra'));

    final tools = XrayTestClient.inProcess().tools();
    expect(tools, hasLength(agentXrayRetention));
    expect(tools.map((tool) => tool['toolCallId']), contains('t0'));
    expect(tools.map((tool) => tool['toolCallId']), isNot(contains('t1')));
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
    AgentXray.noteAbort('deadline exceeded');
    final approval = AgentXray.noteApprovalRequested(
      toolName: 'deploy',
      tier: 'high',
      deadline: Duration.zero,
    );
    AgentXray.noteApprovalResolved(approval, 'granted');

    final rows = XrayTestClient.inProcess().all();
    // The snapshot rows of every kind…
    expect(rows.where((row) => row['aborted'] == true), hasLength(1));
    expect(rows.where((row) => row['outcome'] == 'granted'), hasLength(1));
    expect(rows.where((row) => row['toolName'] == 'search'), isNotEmpty);
    expect(rows.where((row) => row['sessionId'] == 's1'), isNotEmpty);
    expect(rows.where((row) => row['spentTokens'] == 1), hasLength(1));
    // …and the event log itself.
    expect(rows.where((row) => row['kind'] == 'abort'), hasLength(1));
    expect(rows.where((row) => row['kind'] == 'approval'), hasLength(2));
    expect(rows.where((row) => row['kind'] == 'session'), hasLength(1));
    expect(rows.where((row) => row['kind'] == 'tool'), hasLength(1));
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

  test('a stream poll reports events evicted before it read them', () {
    AgentXray.attach();
    final xray = XrayTestClient.inProcess();
    final streamId = xray.openStream();
    // The first poll reads ten events, so the stream cursor is 10.
    for (var i = 0; i < 10; i++) {
      AgentXray.noteTool(_tool(toolCallId: 't$i'));
    }

    Map<String, Object?> poll() => jsonDecode(
      handleAgentXrayExtension(
        '$agentXrayExtensionNamespace.stream.poll',
        <String, String>{
          agentXrayRequestParam: jsonEncode(<String, Object?>{
            'streamId': streamId,
          }),
        },
      )!,
    ) as Map<String, Object?>;

    expect(poll()['dropped'], 0);
    for (var i = 10; i < agentXrayEventRetention + 30; i++) {
      AgentXray.noteTool(_tool(toolCallId: 't$i'));
    }

    // Retained seq 30..285: the cursor lost 20 events (30 - 10), not 40.
    final truncated = poll();
    expect(truncated['dropped'], 20);
    expect(truncated['events'], hasLength(agentXrayEventRetention));
    expect(truncated['cursor'], agentXrayEventRetention + 30);

    final caughtUp = poll();
    expect(caughtUp['dropped'], 0);
    expect(caughtUp['events'], isEmpty);
  });

  test('hand-typed string params decode without throwing', () {
    AgentXray.attach();
    AgentXray.noteSession(_session());

    final typed = jsonDecode(
      handleAgentXrayExtension('$agentXrayExtensionNamespace.query', const {
        'kind': 'sessions',
        'limit': '10',
      })!,
    ) as Map<String, Object?>;
    expect(typed['kind'], 'sessions');
    expect(typed['rows'], hasLength(1));

    final jsonTyped = jsonDecode(
      handleAgentXrayExtension('$agentXrayExtensionNamespace.query', const {
        'request': '{"kind": 1, "limit": "5"}',
      })!,
    ) as Map<String, Object?>;
    expect(jsonTyped['kind'], 'all');
  });

  test('stream poll and cancel need a string stream id', () {
    AgentXray.attach();
    for (final method in <String>['stream.poll', 'stream.cancel']) {
      final answer = jsonDecode(
        handleAgentXrayExtension('$agentXrayExtensionNamespace.$method', const {
          'request': '{"streamId": 1}',
        })!,
      ) as Map<String, Object?>;
      expect(answer['error'], contains('streamId'), reason: method);
    }
  });

  test('a malformed request decodes as the empty query', () {
    AgentXray.attach();
    final answer = jsonDecode(
      handleAgentXrayExtension('$agentXrayExtensionNamespace.query', const {
        'request': '{not json',
      })!,
    ) as Map<String, Object?>;
    expect(answer['kind'], 'all');
  });

  test('polling an unknown stream answers an error row', () {
    AgentXray.attach(sessionId: 's1');
    final answer = AgentXray.active!.pollStream('missing');
    expect(answer['streamId'], 'missing');
    expect(answer['error'], 'unknown or cancelled stream');
  });

  test('a non-encodable argument is stringified, never thrown', () {
    AgentXray.attach(sessionId: 's1');
    AgentXray.noteApprovalRequested(
      toolName: 'odd',
      tier: 'low',
      deadline: const Duration(seconds: 1),
      args: <String, Object?>{'f': () {}},
    );
    final approvals = XrayTestClient.inProcess().approvals();
    expect(approvals.single['args'], contains('Closure'));
  });

  test('an unknown extension method answers an error object', () {
    AgentXray.attach();
    final answer = handleAgentXrayExtension(
      '$agentXrayExtensionNamespace.nope',
      const <String, String>{},
    );
    expect(
      (jsonDecode(answer!) as Map<String, Object?>)['error'],
      contains('unknown method'),
    );
  });

  test('pending approvals are bounded by the retention constant', () {
    AgentXray.attach();
    for (var i = 0; i < agentXrayRetention + 8; i++) {
      AgentXray.noteApprovalRequested(
        toolName: 'tool-$i',
        tier: 'low',
        deadline: Duration.zero,
      );
    }

    final approvals = XrayTestClient.inProcess().approvals();
    expect(approvals, hasLength(agentXrayRetention));
    expect(approvals.first['toolName'], 'tool-8');
    expect(approvals.last['toolName'], 'tool-${agentXrayRetention + 7}');
  });

  test('open streams are bounded by the retention constant', () {
    AgentXray.attach();
    final xray = XrayTestClient.inProcess();
    final streamIds = <String>[
      for (var i = 0; i < agentXrayRetention + 8; i++) xray.openStream(),
    ];

    // The oldest cursors were evicted; the newest are still live.
    expect(xray.cancelStream(streamIds.first), isFalse);
    expect(xray.cancelStream(streamIds[8]), isTrue);
    expect(xray.cancelStream(streamIds.last), isTrue);
  });

  test('tool and approval payloads are scrubbed before retention', () {
    const secret = 'sk-ant-abcdefghijklmnopqrstuvwx';
    AgentXray.attach(sessionId: 's1');
    AgentXray.noteTool(
      ToolExecutionRecord.fromTrusted(
        sessionId: 's1',
        toolCallId: 't1',
        toolName: 'search',
        arguments: const <String, Object?>{'apiKey': secret},
        output: 'token=$secret',
        isError: false,
        turnIndex: 1,
      ),
    );
    AgentXray.noteApprovalRequested(
      toolName: 'deploy',
      tier: 'high',
      deadline: Duration.zero,
      args: const <String, Object?>{'apiKey': secret},
    );

    final xray = XrayTestClient.inProcess();
    final tool = jsonEncode(xray.tools().single);
    expect(tool, isNot(contains(secret)));
    expect(tool, contains('[REDACTED:anthropic-api-key]'));
    final approval = jsonEncode(xray.approvals().single);
    expect(approval, isNot(contains(secret)));
    expect(approval, contains('[REDACTED:anthropic-api-key]'));
  });

  test('session and abort payloads are scrubbed before retention', () {
    const secret = 'sk-ant-abcdefghijklmnopqrstuvwx';
    AgentXray.attach(sessionId: 's1');
    AgentXray.noteSession(
      AgentSessionDocument.fromTrusted(
        sessionId: 's1',
        workingDirectory: '/work',
        modelId: 'model-1',
        providerId: 'provider-1',
        runPhase: AgentRunPhaseStreaming.fromTrusted(
          turnIndex: 1,
          streamingText: 'token=$secret',
        ),
        turnCount: 1,
        inputTokens: 0,
        outputTokens: 0,
        cacheReadTokens: 0,
        totalCostUsd: 0,
        supervisorCrashCount: 0,
      ),
    );
    AgentXray.noteAbort('aborted with token=$secret');

    final xray = XrayTestClient.inProcess();
    final session = jsonEncode(xray.sessions().single);
    expect(session, isNot(contains(secret)));
    expect(session, contains('[REDACTED:anthropic-api-key]'));
    final abort = jsonEncode(xray.abort());
    expect(abort, isNot(contains(secret)));
    expect(abort, contains('[REDACTED:anthropic-api-key]'));
  });
}
