import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

  test('registerWith() binds the Android port into the registry', () {
    ZuraffaAgentAndroid.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentAndroid>());
  });

  test(
    'the MethodChannel transport answers the pinned wire contract',
    () async {
      final recorded = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel(
        ZuraffaAgentMethodChannelPlatform.channelName,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded.add(call);
        return call.method == 'getAgentHome' ? '/support' : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final result = await ZuraffaAgentAndroid().getAgentHome(
        ZfaContext.root(),
      );

      expect(result.valueOrNull, '/support');
      expect(recorded.single.method, 'getAgentHome');
    },
  );
}
