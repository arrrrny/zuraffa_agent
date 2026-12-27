/// REQ-02 — Host Injection Ports & In-Memory Adapters (`ports`)
/// (EXAMPLE_PLAN.md §4, group `ports`, all 20 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

/// The seven in-memory host adapters bundled into an [AgentPortRegistry].
///
/// Every example check that opens a runtime injects this bundle, so the
/// composition root is spelled the same way a host app would write it.
final class HostPorts {
  HostPorts.inMemory({
    this.decision = ApprovalDecision.approved,
    this.egressResponse = const AgentHttpResponse(statusCode: 200),
  }) : credentials = InMemoryAgentCredentialPort(),
       storage = InMemoryAgentStoragePort(),
       egress = InMemoryAgentEgressPort(response: egressResponse),
       telemetry = InMemoryAgentTelemetryPort(),
       artifacts = InMemoryAgentArtifactPort(),
       approvals = InMemoryAgentApprovalPort(decision: decision),
       lifecycle = InMemoryAgentLifecyclePort();

  final ApprovalDecision decision;
  final AgentHttpResponse egressResponse;

  final InMemoryAgentCredentialPort credentials;
  final InMemoryAgentStoragePort storage;
  final InMemoryAgentEgressPort egress;
  final InMemoryAgentTelemetryPort telemetry;
  final InMemoryAgentArtifactPort artifacts;
  final InMemoryAgentApprovalPort approvals;
  final InMemoryAgentLifecyclePort lifecycle;

  AgentPortRegistry get registry => AgentPortRegistry(
    credentials: credentials,
    storage: storage,
    egress: egress,
    telemetry: telemetry,
    artifacts: artifacts,
    approvals: approvals,
    lifecycle: lifecycle,
  );
}

const req02Title = 'Host Injection Ports & In-Memory Adapters';

/// Exercises every in-memory adapter against its port contract.
Future<void> runReq02() async {
  final ports = HostPorts.inMemory(decision: ApprovalDecision.denied);

  // Approval: the request is recorded and the configured decision returned.
  const approval = AgentApprovalRequest(
    id: 'call-1',
    prompt: 'Approve deploy?',
    details: {'env': 'prod'},
  );
  checkEquals(
    ApprovalDecision.denied,
    await ports.approvals.request(approval),
    'approval decision',
  );
  check(identical(ports.approvals.requests.single, approval), 'approval log');

  // Artifact: store returns a descriptor; resolve returns the exact bytes;
  // a missing id resolves to null (never a raw StateError).
  final descriptor = await ports.artifacts.store('screenshot', [1, 2, 3]);
  checkEquals('artifact-0', descriptor.id, 'artifact id');
  checkEquals('screenshot', descriptor.kind, 'artifact kind');
  checkEquals(3, descriptor.byteCount, 'artifact byte count');
  checkEquals([1, 2, 3], await ports.artifacts.resolve('artifact-0'), 'bytes');
  check(
    await ports.artifacts.resolve('artifact-missing') == null,
    'a missing artifact resolves to null',
  );

  // Credential: store/resolve/clear; a missing provider resolves to null and
  // the adapter never prints its keys.
  const secret = 'sk-example-not-a-real-key';
  await ports.credentials.storeApiKey('openai', secret);
  checkEquals(secret, await ports.credentials.resolveApiKey('openai'), 'key');
  check(
    await ports.credentials.resolveApiKey('anthropic') == null,
    'a missing credential resolves to null',
  );
  check(
    !ports.credentials.toString().contains(secret),
    'credential toString() must not leak the key',
  );
  await ports.credentials.clearApiKey('openai');
  check(
    await ports.credentials.resolveApiKey('openai') == null,
    'a cleared credential resolves to null',
  );

  // Egress: the request is recorded and the configured response returned.
  final request = AgentHttpRequest(
    method: 'POST',
    url: 'https://example.invalid/hook',
    headers: const {'content-type': 'application/json'},
    body: const [0x7b, 0x7d],
  );
  final response = await ports.egress.send(request);
  check(identical(response, ports.egressResponse), 'egress response');
  check(identical(ports.egress.requests.single, request), 'egress log');

  // Lifecycle: the four hooks fire in order and are recorded.
  await ports.lifecycle.onOpening();
  await ports.lifecycle.onOpened();
  await ports.lifecycle.onClosing();
  await ports.lifecycle.onClosed();
  checkEquals(
    ['opening', 'opened', 'closing', 'closed'],
    ports.lifecycle.calls,
    'lifecycle call order',
  );

  // Storage: open yields an initialised pi SessionStorage; close releases it.
  final session = await ports.storage.open();
  check(session is InMemorySessionStorage, 'in-memory session storage');
  await ports.storage.close();
  // A second open after close yields a fresh storage (no stale handle).
  final reopened = await ports.storage.open();
  check(reopened is InMemorySessionStorage, 'storage reopens after close');
  await ports.storage.close();

  // Telemetry: spans, events and errors are all retained in order.
  const span = AgentSpan('turn', attributes: {'index': 0});
  const event = AgentTelemetryEvent('tool.call', attributes: {'name': 'read'});
  final error = StateError('boom');
  ports.telemetry
    ..recordSpan(span)
    ..recordEvent(event)
    ..recordError(error, null);
  check(identical(ports.telemetry.spans.single, span), 'telemetry span');
  check(identical(ports.telemetry.events.single, event), 'telemetry event');
  check(identical(ports.telemetry.errors.single, error), 'telemetry error');
}
