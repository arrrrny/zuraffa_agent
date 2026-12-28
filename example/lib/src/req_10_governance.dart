/// REQ-10 — Governance Policy, Redaction & Audit (`governance`)
/// (EXAMPLE_PLAN.md §4, group `governance`: 7 symbols).
library;

import 'dart:convert';

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req10Title = 'Governance Policy, Redaction & Audit';

final _policy = GovernancePolicy.fromTrusted(
  id: 'example',
  toolAllowList: const ['read', 'write', 'bash', 'deploy'],
  toolDenyList: const ['rm'],
  riskTiers: const {
    'read': RiskTier.low,
    'write': RiskTier.medium,
    'bash': RiskTier.high,
    'deploy': RiskTier.critical,
  },
  redactionRules: [
    RedactionRule.fromTrusted(
      name: 'ticket',
      pattern: r'TICKET-\d+',
      replacement: '[REDACTED:ticket]',
    ),
  ],
  requireApprovalForTiers: const [RiskTier.high, RiskTier.critical],
  oversizedResultThreshold: 64,
);

BeforeToolCallContext _call(
  String tool, {
  Map<String, Object?> args = const {},
}) => BeforeToolCallContext(
  toolCallId: 'call-$tool',
  toolName: tool,
  args: args,
  overrideArgs: (_) {},
);

AfterToolCallContext _result(String tool, String text) => AfterToolCallContext(
  toolCallId: 'call-$tool',
  toolName: tool,
  args: const {},
  result: AgentToolResult<Object?>(
    content: [TextBlock(text)],
    details: PiToolWireDetails(
      toolName: tool,
      toolCallId: 'call-$tool',
      isError: false,
    ),
  ),
);

String _text(AfterToolCallResult? result) =>
    (result!.content!.single as TextBlock).text;

List<String> _auditOutcomes(InMemoryAgentTelemetryPort telemetry) => [
  for (final event in telemetry.events)
    if (event.name == AuditRecorder.eventName)
      event.attributes['outcome'] as String,
];

Future<void> runReq10() async {
  await _wireRoundTrips();
  await _policyResolution();
  await _governanceExtension();
}

Future<void> _wireRoundTrips() async {
  checkEquals(
    _policy,
    GovernancePolicy.fromWire(_policy.toWire()).valueOrNull,
    'GovernancePolicy wire round-trip',
  );
  final rule = _policy.redactionRules.single;
  checkEquals(
    rule,
    RedactionRule.fromWire(rule.toWire()).valueOrNull,
    'RedactionRule wire round-trip',
  );
  final audit = AgentAuditRecord.fromTrusted(
    id: 'audit-1',
    at: DateTime.utc(2026, 12, 27, 12),
    phase: 'tool-call',
    outcome: 'deny',
    redacted: false,
    unredactedOptIn: false,
    error: null,
  );
  checkEquals(
    audit,
    AgentAuditRecord.fromWire(audit.toWire()).valueOrNull,
    'AgentAuditRecord wire round-trip',
  );
  final report = AgentEvaluationReport.fromTrusted(
    id: 'eval-1',
    at: DateTime.utc(2026, 12, 27, 12),
    suite: 'smoke',
    caseName: 'greets',
    outcome: 'pass',
    redactedTranscript: 'ref-1',
  );
  checkEquals(
    report,
    AgentEvaluationReport.fromWire(report.toWire()).valueOrNull,
    'AgentEvaluationReport wire round-trip',
  );
  checkEquals(RiskTier.values.map((tier) => tier.name).toList(), const [
    'low',
    'medium',
    'high',
    'critical',
  ], 'every RiskTier is present, strictest last');
}

Future<void> _policyResolution() async {
  const resolver = PolicyResolver();
  final merged = resolver.merge([_policy]);

  // Low risk is allowed without approval; denied tools are denied even when
  // another rule would allow them.
  check(!resolver.isDenied(merged, 'read'), 'read allowed');
  check(!resolver.requiresApproval(merged, 'read'), 'read needs no approval');
  check(resolver.isDenied(merged, 'rm'), 'rm denied');
  check(!resolver.requiresApproval(merged, 'write'), 'medium tier is auto');

  // High and critical tiers gate behind approval.
  check(resolver.requiresApproval(merged, 'bash'), 'bash (high) gated');
  check(resolver.requiresApproval(merged, 'deploy'), 'deploy (critical) gated');
  checkEquals(RiskTier.critical, resolver.tierOf(merged, 'deploy'), 'tier');
  checkEquals(64, resolver.oversizedThreshold(merged), 'policy threshold');
  checkEquals(
    PolicyResolver.defaultOversizedThreshold,
    resolver.oversizedThreshold(
      resolver.merge([
        GovernancePolicy.fromTrusted(
          id: 'bare',
          toolAllowList: const [],
          toolDenyList: const [],
          riskTiers: const {},
          redactionRules: const [],
          requireApprovalForTiers: const [],
          oversizedResultThreshold: cleared<int>(),
        ),
      ]),
    ),
    'no threshold configured falls back to the default',
  );

  // Battle-test probe: an unknown tool fails closed on every axis.
  check(resolver.isDenied(merged, 'unknown-tool'), 'unknown tools are denied');
  checkEquals(
    RiskTier.critical,
    resolver.tierOf(merged, 'unknown-tool'),
    'unknown tools default to the critical tier',
  );
  check(
    resolver.requiresApproval(merged, 'unknown-tool'),
    'unknown tools would require approval',
  );

  // Merging: deny wins over allow, the stricter tier wins, the smaller
  // threshold wins, and rules dedupe by name.
  final other = GovernancePolicy.fromTrusted(
    id: 'other',
    toolAllowList: const ['read', 'extra', 'rm'],
    toolDenyList: const ['extra'],
    riskTiers: const {'read': RiskTier.low, 'write': RiskTier.critical},
    redactionRules: [
      RedactionRule.fromTrusted(
        name: 'ticket',
        pattern: r'SHOULD-NOT-WIN',
        replacement: 'x',
      ),
      RedactionRule.fromTrusted(
        name: 'email',
        pattern: r'[^@]+@[^@]+',
        replacement: '[REDACTED:email]',
      ),
    ],
    requireApprovalForTiers: const [RiskTier.medium],
    oversizedResultThreshold: 16,
  );
  final both = resolver.merge([_policy, other]);
  check(resolver.isDenied(both, 'rm'), 'deny wins over a later allow');
  check(resolver.isDenied(both, 'extra'), 'deny wins over an allow');
  checkEquals(
    RiskTier.critical,
    resolver.tierOf(both, 'write'),
    'the stricter tier wins',
  );
  checkEquals(
    16,
    resolver.oversizedThreshold(both),
    'the smaller threshold wins',
  );
  checkEquals(
    r'TICKET-\d+',
    both.redactionRules.singleWhere((rule) => rule.name == 'ticket').pattern,
    'the first rule registered for a name wins',
  );
  checkEquals(2, both.redactionRules.length, 'rules are keyed by name');
  checkEquals('merged', both.id, 'the merged policy is labelled');
}

Future<void> _governanceExtension() async {
  final telemetry = InMemoryAgentTelemetryPort();
  final approvals = InMemoryAgentApprovalPort(
    decision: ApprovalDecision.approved,
  );
  final artifacts = InMemoryAgentArtifactPort();
  final extension = GovernanceExtension.create(
    _policy,
    telemetry: telemetry,
    artifacts: artifacts,
    approvals: approvals,
  );
  checkEquals('zuraffa-governance', extension.id, 'extension id');
  final hooks = const ExtensionBootstrap().compose([extension]);
  check(hooks.beforeToolCall != null, 'beforeToolCall installed');
  check(hooks.afterToolCall != null, 'afterToolCall installed');
  check(hooks.transformContext != null, 'transformContext installed');

  // Denied tool: blocked before it runs, with an audit row.
  final denied = await hooks.beforeToolCall!(_call('rm'));
  check(denied != null, 'rm is blocked');
  check(denied!.reason!.contains('denied by governance policy'), 'deny reason');
  check(denied.block is TextBlock, 'a block message is attached');
  checkEquals('deny', _auditOutcomes(telemetry).last, 'deny audited');

  // Low risk: proceeds (null) and is audited as allowed; no approval asked.
  final allowed = await hooks.beforeToolCall!(_call('read'));
  check(allowed == null, 'read proceeds');
  checkEquals('allow', _auditOutcomes(telemetry).last, 'allow audited');
  check(approvals.requests.isEmpty, 'low risk asks nobody');

  // High tier: the gate is consulted; an approved port lets the call through.
  final gated = await hooks.beforeCallWithArgs('bash', {'command': 'ls'});
  check(gated == null, 'an approved high-tier call proceeds');
  checkEquals(1, approvals.requests.length, 'the approval port was asked');
  check(
    approvals.requests.single.details['command'] == 'ls',
    'the call args reached the approval prompt',
  );
  checkEquals(
    'approvalGranted',
    _auditOutcomes(telemetry).last,
    'grant audited',
  );

  // A denied approval blocks the call.
  approvals.decision = ApprovalDecision.denied;
  final refused = await hooks.beforeToolCall!(_call('deploy'));
  check(refused != null, 'a refused approval blocks the call');
  checkEquals('approvalDenied', _auditOutcomes(telemetry).last, 'deny audited');

  // afterToolCall scrubs the policy's secret pattern out of tool results.
  final scrubbed = await hooks.afterToolCall!(
    _result('read', 'see TICKET-12345 for details'),
  );
  checkEquals(
    'see [REDACTED:ticket] for details',
    _text(scrubbed),
    'policy redaction rules scrub tool results',
  );
  checkEquals('redact', _auditOutcomes(telemetry).last, 'redaction audited');

  // transformContext scrubs the same pattern before the provider request.
  final messages = [UserMessage.text('my TICKET-9 is open')];
  final clean = await hooks.transformContext!(messages);
  final cleanText =
      ((clean.single as UserMessage).content.single as TextBlock).text;
  checkEquals('my [REDACTED:ticket] is open', cleanText, 'egress scrubbed');
  checkEquals('redact', _auditOutcomes(telemetry).last, 'egress audited');

  // Oversized results are routed through the artifact port (threshold 64).
  final big = await hooks.afterToolCall!(_result('read', 'x' * 200));
  check(big != null, 'an oversized result yields a replacement result');
  final stored = await artifacts.resolve('artifact-0');
  check(stored != null, 'the oversized payload reached the artifact port');
  check(
    utf8.decode(stored!).contains('x' * 200),
    'the stored payload is the complete scrubbed result',
  );
  final routedRef = big!.details;
  check(routedRef is AgentArtifactRef, 'details carry the AgentArtifactRef');
  checkEquals('artifact-0', (routedRef as AgentArtifactRef).id, 'ref id');
  checkEquals(200, routedRef.byteSize, 'ref size is the scrubbed byte count');
  checkEquals(
    routedRef.summary,
    _text(big),
    'the inline content is the ref summary',
  );
  checkEquals('artifactRef', _auditOutcomes(telemetry).last, 'route audited');

  // Without any ports the extension still composes and fails closed.
  final bare = GovernanceExtension.create(_policy);
  final bareHooks = const ExtensionBootstrap().compose([bare]);
  final bareDenied = await bareHooks.beforeToolCall!(_call('rm'));
  check(bareDenied != null, 'no ports: deny still blocks');
  final bareGated = await bareHooks.beforeToolCall!(_call('bash'));
  check(bareGated != null, 'no approval port: a gated tool never proceeds');
  check(
    bareGated!.reason!.contains('approval'),
    'the fail-closed reason names the approval: ${bareGated.reason}',
  );
}

extension on AgentExtensionHooks {
  /// Runs `beforeToolCall` for [tool] with [args] (a readability helper).
  Future<BeforeToolCallResult?> beforeCallWithArgs(
    String tool,
    Map<String, Object?> args,
  ) => beforeToolCall!(
    BeforeToolCallContext(
      toolCallId: 'call-$tool',
      toolName: tool,
      args: args,
      overrideArgs: (_) {},
    ),
  );
}
