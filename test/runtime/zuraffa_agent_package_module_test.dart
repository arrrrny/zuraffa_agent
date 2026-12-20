// The runtime module a consuming app activates (spec 025, FR-005/FR-006).
import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The platform contract a host hands the module, recording its release.
final class _RecordingPlatform implements ZfaPlatformPort {
  int disposeCalls = 0;

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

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

  test('stop() disposes the platform contract it was handed', () async {
    final platform = _RecordingPlatform();
    final module = ZuraffaAgentPackageModule(platform: platform);

    await module.stop();

    expect(platform.disposeCalls, 1);
  });

  test('stop() without a platform is a safe no-op, twice', () async {
    const module = ZuraffaAgentPackageModule();

    await module.stop();
    await module.stop();
  });
}
