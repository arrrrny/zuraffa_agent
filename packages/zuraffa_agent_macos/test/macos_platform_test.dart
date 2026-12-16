import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_macos/zuraffa_agent_macos.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

  test('registerWith() binds the macOS port into the registry', () {
    ZuraffaAgentMacos.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentMacos>());
  });
}
