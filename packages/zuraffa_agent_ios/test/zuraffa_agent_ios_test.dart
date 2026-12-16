import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_ios/zuraffa_agent_ios.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  tearDown(() => ZuraffaAgentPlatform.registry.resetForTesting());

  test('ZuraffaAgentIos.registerWith installs the platform', () {
    ZuraffaAgentIos.registerWith();
    expect(ZuraffaAgentPlatform.instance, isA<ZuraffaAgentIos>());
    expect(ZuraffaAgentPlatform.registry.port, isA<ZuraffaAgentIos>());
  });
}
