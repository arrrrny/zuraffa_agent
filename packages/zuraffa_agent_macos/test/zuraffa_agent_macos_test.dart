import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_macos/zuraffa_agent_macos.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  tearDown(() => ZuraffaAgentPlatform.registry.resetForTesting());

  test('ZuraffaAgentMacos.registerWith installs the platform', () {
    ZuraffaAgentMacos.registerWith();
    expect(ZuraffaAgentPlatform.instance, isA<ZuraffaAgentMacos>());
    expect(ZuraffaAgentPlatform.registry.port, isA<ZuraffaAgentMacos>());
  });
}
