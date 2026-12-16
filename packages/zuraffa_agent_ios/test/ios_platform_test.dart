import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_ios/zuraffa_agent_ios.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

  test('registerWith() binds the iOS port into the registry', () {
    ZuraffaAgentIos.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentIos>());
  });
}
