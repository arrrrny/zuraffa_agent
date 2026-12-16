import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

  test('registerWith() binds the Android port into the registry', () {
    ZuraffaAgentAndroid.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentAndroid>());
  });
}
