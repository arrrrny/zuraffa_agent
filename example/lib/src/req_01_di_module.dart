/// REQ-01 — DI Registration, Package Module & `AgentPortRegistry`
/// (EXAMPLE_PLAN.md §4, group `di` + `module` + `config`).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'req_02_ports.dart';
import 'support.dart';

/// A one-method `ZfaPlatformPort` stand-in proving `stop()` owns teardown.
final class _FakePlatformPort implements ZfaPlatformPort {
  int disposeCalls = 0;

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

const req01Title = 'DI Registration, Package Module & AgentPortRegistry';

/// Registers the package into a `ZfaTypeRegistry` through both the
/// standalone registrar and the `ZfaModule`, offline and Flutter-free.
Future<void> runReq01() async {
  final hostPorts = HostPorts.inMemory();
  final registry = hostPorts.registry;

  // All seven host ports are exposed, non-null, and are the injected ones.
  check(identical(registry.credentials, hostPorts.credentials), 'credentials');
  check(identical(registry.storage, hostPorts.storage), 'storage');
  check(identical(registry.egress, hostPorts.egress), 'egress');
  check(identical(registry.telemetry, hostPorts.telemetry), 'telemetry');
  check(identical(registry.artifacts, hostPorts.artifacts), 'artifacts');
  check(identical(registry.approvals, hostPorts.approvals), 'approvals');
  check(identical(registry.lifecycle, hostPorts.lifecycle), 'lifecycle');

  // The registrar bundles all seven entity descriptors in one pass.
  final types = ZfaTypeRegistry();
  registerZuraffaAgentPackage(types);
  for (final typeName in const [
    'AgentSessionDocument',
    'AgentTurnRecord',
    'ToolExecutionRecord',
    'AgentArtifactDescriptor',
    'AgentAuditRecord',
    'GovernancePolicy',
    'AgentEvaluationReport',
  ]) {
    check(
      types.contains(typeName),
      'registerZuraffaAgentPackage must register $typeName; '
      'got ${types.typeNames}',
    );
  }

  // Battle-test probe: double registration is last-write-wins and harmless.
  final before = types.typeNames.length;
  registerZuraffaAgentPackage(types);
  checkEquals(
    before,
    types.typeNames.length,
    'type count after a second registration',
  );
  check(
    types.require('AgentSessionDocument').typeName == 'AgentSessionDocument',
    'the entity descriptor must survive re-registration',
  );

  // The module contributes the same descriptors and owns platform teardown.
  final module = ZuraffaAgentPackageModule(platform: _FakePlatformPort());
  checkEquals('zuraffa_agent', module.id, 'module id');
  final moduleTypes = ZfaTypeRegistry();
  module.registerDescriptors(moduleTypes);
  checkEquals(
    types.typeNames.toSet(),
    moduleTypes.typeNames.toSet(),
    'descriptors registered through the module',
  );
  module.configure(ZfaBootstrapBuilder());
  await module.stop();
  final port = module.platform;
  check(port is _FakePlatformPort, 'module keeps the platform it owns');
  checkEquals(
    1,
    (port as _FakePlatformPort).disposeCalls,
    'stop() disposes the owned platform exactly once',
  );
  // A module without a platform stops cleanly too (nothing to release).
  await const ZuraffaAgentPackageModule().stop();
}
