/// REQ-13 — Observability, Agent X-Ray & Secret Scrubber (`observability`)
/// (EXAMPLE_PLAN.md §4, group `observability`: 11 symbols).
library;

import 'dart:convert';

import 'package:zuraffa_agent/testing.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'support.dart';

const req13Title = 'Observability, Agent X-Ray & Secret Scrubber';

final _ticketRule = RedactionRule.fromTrusted(
  name: 'ticket',
  pattern: r'TICKET-\d+',
  replacement: '[REDACTED:ticket]',
);

AgentSessionDocument _session(String id) => AgentSessionDocument.fromTrusted(
  sessionId: id,
  workingDirectory: '/work',
  modelId: 'mock',
  providerId: 'test',
  runPhase: const AgentRunPhaseIdle(),
  turnCount: 1,
  inputTokens: 10,
  outputTokens: 5,
  cacheReadTokens: 0,
  totalCostUsd: 0,
  supervisorCrashCount: 0,
);

ToolExecutionRecord _tool(String callId) => ToolExecutionRecord.fromTrusted(
  sessionId: 's1',
  toolCallId: callId,
  toolName: 'read',
  arguments: const {'path': 'a.dart'},
  output: 'TICKET-42 was in the file',
  isError: false,
  turnIndex: 0,
);

int _rowCount(Map<String, Object?> answer) => (answer['rows'] as List).length;

Future<void> runReq13() async {
  await _auditRecorder();
  await _secretScrubber();
  await _agentXray();
  // Detach so later requirements see a clean process.
  AgentXray.detach();
}

Future<void> _auditRecorder() async {
  checkEquals('agent.audit', AuditRecorder.eventName, 'event name');
  final telemetry = InMemoryAgentTelemetryPort();
  final recorder = AuditRecorder(telemetry: telemetry);
  final record = AgentAuditRecord.fromTrusted(
    id: 'a1',
    at: DateTime.utc(2026, 12, 27, 12),
    phase: 'tool-call',
    outcome: 'deny',
    redacted: false,
    unredactedOptIn: false,
    error: 'policy',
  );
  recorder.record(record);
  final event = telemetry.events.single;
  checkEquals('agent.audit', event.name, 'event name');
  checkEquals('a1', event.attributes['id'], 'id');
  checkEquals('tool-call', event.attributes['phase'], 'phase');
  checkEquals('deny', event.attributes['outcome'], 'outcome');
  checkEquals('policy', event.attributes['error'], 'error');
  check(
    event.attributes['at'] == record.at.toIso8601String(),
    'timestamp in ISO-8601',
  );

  final first = recorder.recordOutcome(
    phase: 'provider-request',
    outcome: 'redact',
    redacted: true,
  );
  final second = recorder.recordOutcome(
    phase: 'approval',
    outcome: 'approvalGranted',
  );
  checkEquals('audit-0', first.id, 'ids are sequenced per recorder');
  checkEquals('audit-1', second.id, 'ids are sequenced per recorder');
  check(first.redacted, 'redacted flag');
  check(!first.unredactedOptIn, 'opt-in defaults to false');
  checkEquals(3, telemetry.events.length, 'every record is one event');
  final noError = telemetry.events[2].attributes;
  check(!noError.containsKey('error'), 'no error key without an error');
}

Future<void> _secretScrubber() async {
  final scrubber = SecretScrubber(rules: [_ticketRule]);
  check(scrubber.matches('see TICKET-12345'), 'matches');
  check(!scrubber.matches('nothing here'), 'no match');
  checkEquals(
    'see [REDACTED:ticket]',
    scrubber.scrub('see TICKET-12345'),
    'scrub',
  );
  checkEquals(
    '[REDACTED:ticket] and [REDACTED:ticket]',
    scrubber.scrub('TICKET-1 and TICKET-2'),
    'every occurrence',
  );
  checkEquals('plain', scrubber.scrub('plain'), 'untouched text');
  checkEquals([_ticketRule], scrubber.rules, 'rules are kept');

  // Battle-test probe: an invalid pattern is a typed SecretScrubberError.
  expectThrowsSync<SecretScrubberError>(
    () => SecretScrubber(
      rules: [
        RedactionRule.fromTrusted(
          name: 'broken',
          pattern: r'(',
          replacement: 'x',
        ),
      ],
    ),
    because: 'unbalanced regex',
  );
  check(
    const SecretScrubberError('x').toString().contains('SecretScrubberError'),
    'error text',
  );

  // Defaults carry the built-in rules and let policy rules shadow by name.
  final defaults = SecretScrubber.defaults(policyRules: [_ticketRule]);
  check(defaults.matches('TICKET-7'), 'policy rule present');
  check(defaults.matches('someone@example.com'), 'default rules present');
  check(
    defaults.rules.where((rule) => rule.name == 'ticket').length == 1,
    'a policy rule wins over a same-named default',
  );

  // ReDoS-safety probe: a long payload with many near-matches resolves.
  final stopwatch = Stopwatch()..start();
  final long = '${'TICKET-'}${'9' * 20000}';
  scrubber.scrub(long);
  stopwatch.stop();
  check(
    stopwatch.elapsed < const Duration(seconds: 2),
    'a long payload is scrubbed promptly (${stopwatch.elapsed})',
  );
}

Future<void> _agentXray() async {
  checkEquals(64, agentXrayRetention, 'row retention');
  checkEquals(256, agentXrayEventRetention, 'event retention');
  checkEquals('zfa-agent-xray', agentXrayMarker, 'marker');
  checkEquals('ext.zuraffa.agent', agentXrayExtensionNamespace, 'namespace');
  checkEquals('request', agentXrayRequestParam, 'request param');
  check(AgentXray.enabled, 'the inspector is enabled in a non-release run');

  // Attach is idempotent and process-wide.
  final xray = AgentXray.attach(
    sessionId: 's1',
    scrubber: SecretScrubber(rules: [_ticketRule]),
  );
  check(xray != null, 'attached');
  check(identical(xray, AgentXray.active), 'active is the attached one');
  check(
    identical(xray, AgentXray.attach(sessionId: 'other')),
    'a second attach returns the first inspector',
  );
  checkEquals('s1', xray!.sessionId, 'the first session id wins');

  // Without an attached inspector every feeder is a no-op.
  AgentXray.detach();
  AgentXray.noteSession(_session('orphan'));
  AgentXray.noteAbort('ignored');
  check(AgentXray.active == null, 'detached');

  final again = AgentXray.attach(
    sessionId: 's1',
    scrubber: SecretScrubber(rules: [_ticketRule]),
  )!;
  AgentXray.noteSession(_session('s1'));
  AgentXray.noteTool(_tool('c1'));
  final approvalId = AgentXray.noteApprovalRequested(
    toolName: 'bash',
    tier: 'high',
    deadline: const Duration(minutes: 5),
    args: const {
      'command': 'deploy TICKET-99',
      'nested': {'ticket': 'TICKET-98'},
    },
  );
  check(approvalId != null, 'approval id');
  checkEquals(1, _rowCount(again.query('approvals')), 'one pending approval');
  AgentXray.noteApprovalResolved(approvalId, 'granted');
  checkEquals(0, _rowCount(again.query('approvals')), 'resolved');
  checkEquals(1, _rowCount(again.query('approvalHistory')), 'history');

  // Retained payloads are scrubbed, including nested maps.
  final tools = again.query('tools')['rows'] as List;
  final toolWire = tools.single as Map;
  checkEquals(
    '[REDACTED:ticket] was in the file',
    toolWire['output'],
    'tool output scrubbed',
  );
  final history = again.query('approvalHistory')['rows'] as List;
  final historyWire = history.single as Map;
  check(
    jsonEncode(historyWire).contains('[REDACTED:ticket]') &&
        !jsonEncode(historyWire).contains('TICKET-99') &&
        !jsonEncode(historyWire).contains('TICKET-98'),
    'approval args scrubbed, nested maps included',
  );

  // Cost and abort snapshots.
  final ledger = ZfaCostLedger(limits: const CostBudget.unlimited());
  AgentXray.noteCost(ledger);
  AgentXray.noteAbort('operator stop');
  final described = again.describe();
  checkEquals(agentXrayMarker, described['marker'], 'describe marker');
  checkEquals('s1', described['sessionId'], 'describe session');
  check(described['cost'] != null, 'cost snapshot');
  checkEquals('operator stop', (described['abort'] as Map)['reason'], 'abort');
  final counts = described['counts'] as Map;
  checkEquals(1, counts['sessions'], 'session count');
  checkEquals(1, counts['tools'], 'tool count');
  checkEquals(1, counts['approvalHistory'], 'history count');

  // Retention: the newest rows win and the window is bounded.
  for (var i = 0; i < agentXrayRetention + 10; i++) {
    AgentXray.noteSession(_session('bulk-$i'));
  }
  final sessions = (again.query('sessions')['rows'] as List);
  checkEquals(agentXrayRetention, sessions.length, 'session rows are bounded');
  final ids = sessions.map((row) => (row as Map)['sessionId']).toList();
  check(!ids.contains('s1'), 'the oldest row was evicted');
  check(ids.contains('bulk-${agentXrayRetention + 9}'), 'the newest row stays');
  checkEquals(
    3,
    _rowCount(again.query('sessions', limit: 3)),
    'limit narrows the rows',
  );

  // Events are bounded too, and streams poll by cursor.
  for (var i = 0; i < agentXrayEventRetention + 10; i++) {
    AgentXray.noteSession(_session('evict-$i'));
  }
  final events = again.query('events')['rows'] as List;
  checkEquals(agentXrayEventRetention, events.length, 'events are bounded');
  final streamId = (again.openStream())['streamId'] as String;
  // A fresh stream starts at cursor 0 while the buffer already rolled over,
  // so the first poll reports how many events were evicted before it.
  final oldestSeq = (events.first as Map)['seq'] as int;
  final first = again.pollStream(streamId);
  checkEquals(
    agentXrayEventRetention,
    (first['events'] as List).length,
    'the whole retained buffer',
  );
  checkEquals(oldestSeq, first['dropped'], 'evicted events are accounted');
  final second = again.pollStream(streamId);
  checkEquals(0, (second['events'] as List).length, 'nothing new');
  AgentXray.noteAbort('again');
  final third = again.pollStream(streamId);
  checkEquals(1, (third['events'] as List).length, 'new event polled');
  check(again.cancelStream(streamId), 'cancel');
  check(!again.cancelStream(streamId), 'cancel is not repeatable');
  check(
    (again.pollStream(streamId) as Map).containsKey('error'),
    'a cancelled stream reports an error',
  );

  // Extension surface: registered once, served in-process.
  check(registerAgentXrayExtensions(), 'extensions registered');
  check(registerAgentXrayExtensions(), 'registration is idempotent');
  String? handle(String method, [Map<String, Object?> request = const {}]) =>
      handleAgentXrayExtension('$agentXrayExtensionNamespace.$method', {
        agentXrayRequestParam: jsonEncode(request),
      });
  final describedJson = jsonDecode(handle('describe')!) as Map;
  checkEquals(
    agentXrayMarker,
    describedJson['marker'],
    'describe over the wire',
  );
  final queryJson =
      jsonDecode(handle('query', {'kind': 'tools', 'limit': 1})!) as Map;
  checkEquals('tools', queryJson['kind'], 'query over the wire');
  checkEquals(1, (queryJson['rows'] as List).length, 'query limit');
  final unknown = jsonDecode(handle('bogus')!) as Map;
  check(
    unknown['error'].toString().contains('unknown method'),
    'unknown methods are refused',
  );

  // XrayTestClient reads the same inspector through the extension path.
  final client = XrayTestClient.inProcess();
  checkEquals(agentXrayMarker, client.describe()['marker'], 'client describe');
  checkEquals(1, client.tools().length, 'client tools');
  check(client.cost() != null, 'client cost');
  checkEquals('again', client.abort()?['reason'], 'client abort');
  checkEquals(1, client.approvalHistory().length, 'client history');
  check(client.events(limit: 5).length == 5, 'client events limited');
  final clientStream = client.openStream();
  check(
    client.pollStream(clientStream).length == agentXrayEventRetention,
    'client stream',
  );
  check(client.cancelStream(clientStream), 'client cancel');

  // Detached: the extension reports nothing and the client refuses loudly.
  AgentXray.detach();
  check(
    handleAgentXrayExtension('$agentXrayExtensionNamespace.describe', const {
          agentXrayRequestParam: '{}',
        }) ==
        null,
    'no inspector, no answer',
  );
  expectThrowsSync<StateError>(
    XrayTestClient.inProcess().describe,
    textContains: 'not attached',
    because: 'client without an inspector',
  );
}
