/// REQ-07 — Approval Gate & Outcome Union (`approvals`)
/// (EXAMPLE_PLAN.md §4, group `approvals`: 9 symbols).
library;

import 'dart:async';

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req07Title = 'Approval Gate & Outcome Union';

/// A port that never answers, so the gate's deadline is what resolves.
final class _SilentPort implements AgentApprovalPort {
  final Completer<ApprovalDecision> _never = Completer<ApprovalDecision>();

  @override
  Future<ApprovalDecision> request(AgentApprovalRequest request) =>
      _never.future;
}

/// Labels an outcome through the exhaustive sealed hierarchy.
String _outcomeName(ApprovalOutcome outcome) => switch (outcome) {
  ApprovalGranted() => 'granted',
  ApprovalDenied() => 'denied',
  ApprovalExpired() => 'expired',
  ApprovalAborted() => 'aborted',
  MissingApprovalPort() => 'missingPort',
  DurableUnavailable() => 'durableUnavailable',
};

Future<void> runReq07() async {
  const request = ApprovalRequest(
    toolName: 'deploy',
    tier: RiskTier.high,
    deadline: Duration(seconds: 5),
    args: {'env': 'prod'},
  );

  // Granted: the prompt names the tool and tier, details pass through.
  final approvedPort = InMemoryAgentApprovalPort(
    decision: ApprovalDecision.approved,
  );
  final granted = await ApprovalGate(port: approvedPort).request(request);
  check(granted is ApprovalGranted, 'an approved port grants');
  final asked = approvedPort.requests.single;
  check(asked.prompt.contains('deploy'), 'the prompt names the tool');
  check(asked.prompt.contains('high'), 'the prompt names the tier');
  checkEquals('prod', asked.details['env'], 'args reach the port');
  check(asked.id.startsWith('deploy#'), 'the request id is tool-scoped');

  // Denied.
  final denied = await ApprovalGate(
    port: InMemoryAgentApprovalPort(decision: ApprovalDecision.denied),
  ).request(request);
  check(denied is ApprovalDenied, 'a denied port denies');

  // Expired: the port never answers within the deadline.
  final expired = await ApprovalGate(port: _SilentPort()).request(
    const ApprovalRequest(
      toolName: 'deploy',
      tier: RiskTier.high,
      deadline: Duration(milliseconds: 20),
    ),
  );
  check(expired is ApprovalExpired, 'a silent port expires');

  // Aborted before the gate even asks.
  final askedPort = InMemoryAgentApprovalPort();
  final abortedUpfront = await ApprovalGate(port: askedPort)
      .request(request, isAborted: () => true);
  check(abortedUpfront is ApprovalAborted, 'a pre-aborted call aborts');
  check(askedPort.requests.isEmpty, 'an aborted call never asks the port');

  // Aborted mid-wait: the signal flips while the port is still deciding.
  var aborted = false;
  final flip = Timer(const Duration(milliseconds: 15), () => aborted = true);
  final abortedMidway = await ApprovalGate(port: _SilentPort())
      .request(request, isAborted: () => aborted);
  flip.cancel();
  check(abortedMidway is ApprovalAborted, 'a mid-wait abort wins the race');

  // Missing port fails closed: nothing is granted.
  final missing = await ApprovalGate(port: null).request(request);
  check(missing is MissingApprovalPort, 'no port, no grant');

  // Battle-test probe: a durable gate fails closed even with an approving port.
  final durable = await ApprovalGate(
    port: InMemoryAgentApprovalPort(decision: ApprovalDecision.approved),
    durable: true,
  ).request(request);
  check(durable is DurableUnavailable, 'durable mode never auto-grants');

  // Every leaf is distinct under the exhaustive switch.
  checkEquals(
    const [
      'granted',
      'denied',
      'expired',
      'aborted',
      'missingPort',
      'durableUnavailable',
    ],
    [
      granted,
      denied,
      expired,
      abortedUpfront,
      missing,
      durable,
    ].map(_outcomeName).toList(),
    'all six outcomes are reachable and distinct',
  );
}
