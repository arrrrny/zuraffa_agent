import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_macos/zuraffa_agent_macos.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

  test('registerWith() binds the macOS port into the registry', () {
    ZuraffaAgentMacos.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentMacos>());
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

      final result = await ZuraffaAgentMacos().getAgentHome(ZfaContext.root());

      expect(result.valueOrNull, '/support');
      expect(recorded.single.method, 'getAgentHome');
    },
  );
}
