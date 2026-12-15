@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// Contract survival after the v7 -> v1 data migration (issue #223, AC 4):
/// the #204 DI/port surface and the #205 governance/redaction/artifact/MCP/
/// eval/observability slice still compose over a migrated session, and the
/// migration adds no second runtime to do it.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('v1_contract_survival_');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<(AgentSessionDocument, ZfaStore)> migrateAndProject() async {
    final source = File('${dir.path}/legacy.jsonl');
    await source.writeAsString(
      [
        jsonEncode({
          '_schema': {'schemaVersion': 3},
        }),
        jsonEncode({'_meta': true, 'activeLeafId': 'a1'}),
        jsonEncode({
          '_type': 'message',
          'id': 'u1',
          'parentId': null,
          'timestamp': '2026-11-01T10:00:00.000Z',
          'message': {
            'role': 'user',
            'content': [
              {'_type': 'text', 'text': 'hello'},
            ],
          },
        }),
        jsonEncode({
          '_type': 'message',
          'id': 'a1',
          'parentId': 'u1',
          'timestamp': '2026-11-01T10:00:01.000Z',
          'message': {
            'role': 'assistant',
            'content': [
              {'_type': 'text', 'text': 'hi'},
            ],
          },
        }),
      ].map((line) => '$line\n').join(),
    );
    final target = '${dir.path}/pi.jsonl';
    await LegacySessionMigrator(
      sourcePath: source.path,
      targetPath: target,
    ).run();

    final store = ZfaStore(
      registry: ZfaTypeRegistry([
        AgentSessionDocument.descriptor,
        AgentTurnRecord.descriptor,
      ]),
    );
    final document = await projectMigratedSession(
      piSessionPath: target,
      store: store,
      sessionId: 'legacy-session',
      workingDirectory: '/work/legacy',
    );
    return (document, store);
  }

  test('the #204 DI surface composes from the seven in-memory ports', () {
    final factory = AgentRuntimeFactory(
      config: AgentRuntimeConfig.fromTrusted(
        modelProvider: 'openai',
        modelId: 'gpt-4o',
        toolNames: const ['search'],
      ),
      ports: AgentPortRegistry(
        credentials: InMemoryAgentCredentialPort(),
        storage: InMemoryAgentStoragePort(),
        egress: InMemoryAgentEgressPort(),
        telemetry: InMemoryAgentTelemetryPort(),
        artifacts: InMemoryAgentArtifactPort(),
        approvals: InMemoryAgentApprovalPort(),
        lifecycle: InMemoryAgentLifecyclePort(),
      ),
    );

    expect(factory.config.modelId, 'gpt-4o');
    expect(factory.ports.storage, isA<InMemoryAgentStoragePort>());
    expect(factory.ports.lifecycle, isA<InMemoryAgentLifecyclePort>());
  });

  test('the #205 capability slice still rides a migrated session', () async {
    final (document, store) = await migrateAndProject();
    expect(document.turnCount, 1);

    final telemetry = InMemoryAgentTelemetryPort();
    final artifacts = InMemoryAgentArtifactPort();
    final approvals = InMemoryAgentApprovalPort();
    final governance = GovernanceExtension.create(
      GovernancePolicy.fromTrusted(
        id: 'p',
        toolAllowList: const ['t'],
        toolDenyList: const [],
        riskTiers: const {},
        redactionRules: [
          RedactionRule.fromTrusted(
            name: 'email',
            pattern: r'\S+@\S+\.\S+',
            replacement: '[REDACTED:email]',
          ),
        ],
        requireApprovalForTiers: const [],
      ),
      telemetry: telemetry,
      artifacts: artifacts,
      approvals: approvals,
    );

    // Governance hooks are still composed over pi's real surfaces.
    expect(governance.beforeToolCall, isNotNull);
    expect(governance.afterToolCall, isNotNull);
    expect(governance.transformContext, isNotNull);

    final redacted = await governance.afterToolCall!(
      AfterToolCallContext(
        toolCallId: 'c1',
        toolName: 't',
        args: const {},
        result: AgentToolResult<dynamic>(
          content: [const TextBlock('mail a@b.com now')],
          details: null,
        ),
      ),
    );
    final redactedText = (redacted!.content!.single as TextBlock).text;
    expect(redactedText, isNot(contains('a@b.com')));
    expect(redactedText, contains('[REDACTED:email]'));
    expect(
      telemetry.events.any((event) => event.attributes['outcome'] == 'redact'),
      isTrue,
      reason: 'the audit row reaches the host telemetry port',
    );

    // MCP and eval delegate to their pi packages through the same telemetry
    // tap; neither ships a second client/engine.
    final mcp = McpAdapter(
      delegate: InMemoryMcpDelegate(tools: const [McpTool('search')]),
      telemetry: telemetry,
    );
    expect((await mcp.listTools()).single.name, 'search');

    final evalAdapter = EvalAdapter(
      delegate: InMemoryEvalDelegate(
        results: const [EvalCaseResult(caseName: 'case', passed: true)],
      ),
      telemetry: telemetry,
    );
    final evalRun = await evalAdapter.run(const EvalSuite('suite'));
    expect(evalRun.reports.single.outcome, 'pass');

    // Observability records through the same port.
    AuditRecorder(telemetry: telemetry).record(
      AgentAuditRecord.fromTrusted(
        id: 'audit-1',
        at: DateTime.utc(2026, 11),
        phase: 'afterTool',
        outcome: 'redact',
        redacted: true,
        unredactedOptIn: false,
      ),
    );
    expect(
      telemetry.events.any((event) => event.name == AuditRecorder.eventName),
      isTrue,
    );

    // The store is still only the projection of the pi tree.
    expect(
      store.read(AgentSessionDocument.descriptor, 'legacy-session'),
      document,
    );
  });
}
