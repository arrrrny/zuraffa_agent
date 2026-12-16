import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  tearDown(() => ZuraffaAgentPlatform.registry.resetForTesting());

  test('ZuraffaAgentAndroid.registerWith installs the platform', () {
    ZuraffaAgentAndroid.registerWith();
    expect(ZuraffaAgentPlatform.instance, isA<ZuraffaAgentAndroid>());
    expect(ZuraffaAgentPlatform.registry.port, isA<ZuraffaAgentAndroid>());
  });
}
