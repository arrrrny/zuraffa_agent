// The runtime module a consuming app activates (spec 025, FR-005/FR-006).
import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  test('the package module names itself and registers its contributions', () {
    const module = ZuraffaAgentPackageModule();
    expect(module.id, 'zuraffa_agent');

    final registry = ZfaTypeRegistry();
    expect(() => module.registerDescriptors(registry), returnsNormally);

    final builder = ZfaBootstrapBuilder();
    module.configure(builder);
    expect(builder.reactionRegistrars, contains(registerDefaultAgentReactions));
  });
}
