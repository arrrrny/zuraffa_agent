// Platform-contract test (spec 115 SC-003): the Dart side encodes the
// pinned method names and argument shapes, host responses decode, and the
// contract's token + ZfaPlatformPortRegistry lifecycle hold.
//
// Runs under `flutter test` (binding-required); the transcript is recorded
// in the feature cycle-log.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';

/// A class that only `implements` the contract, so it never received the
/// private token.
final class _RoguePlatform implements ZuraffaAgentPlatform {
  @override
  Future<String?> getAgentHome() async => null;

  @override
  Future<String?> secureRead(String key) async => null;

  @override
  Future<void> secureWrite(String key, String value) async {}

  @override
  Future<void> secureDelete(String key) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => ZuraffaAgentPlatform.registry.resetForTesting());

  test('channel contract: method names + argument shapes (FR-005)', () async {
    final recorded = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.zuraffa/agent_platform'),
          (call) async {
            recorded.add(call);
            switch (call.method) {
              case 'getAgentHome':
                return '/support';
              case 'secureRead':
                return 'sk-test-value';
              default:
                return null;
            }
          },
        );

    final platform = ZuraffaAgentMethodChannelPlatform();
    expect(await platform.getAgentHome(), '/support');
    expect(await platform.secureRead('openai'), 'sk-test-value');
    await platform.secureWrite('openai', 'sk-new');
    await platform.secureDelete('openai');

    expect(recorded.map((c) => c.method), [
      'getAgentHome',
      'secureRead',
      'secureWrite',
      'secureDelete',
    ]);
    expect(recorded[1].arguments, {'key': 'openai'});
    expect(recorded[2].arguments, {'key': 'openai', 'value': 'sk-new'});
    expect(recorded[3].arguments, {'key': 'openai'});
  });

  test('fake round-trip and shared conformance (US2)', () async {
    final fake = FakeZuraffaAgentPlatform(home: '/support');
    expect(await fake.getAgentHome(), '/support');
    await fake.secureWrite('k', 'v');
    expect(await fake.secureRead('k'), 'v');
    await fake.secureDelete('k');
    expect(await fake.secureRead('k'), isNull);
    expect(fake.calls, [
      'getAgentHome',
      'secureWrite:k',
      'secureRead:k',
      'secureDelete:k',
      'secureRead:k',
    ]);
    await runZuraffaAgentPlatformConformance(FakeZuraffaAgentPlatform());
  });

  test('engine validation runs before the channel (FR-003)', () async {
    var channelCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.zuraffa/agent_platform'),
          (call) async {
            channelCalls++;
            return null;
          },
        );
    final platform = ZuraffaAgentMethodChannelPlatform();
    expect(() => platform.secureRead(' '), throwsArgumentError);
    expect(() => platform.secureWrite('', 'v'), throwsArgumentError);
    expect(channelCalls, 0);
  });

  test('channel rejections cross as the typed failure', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.zuraffa/agent_platform'),
          (call) async {
            throw PlatformException(code: 'boom', message: 'native exploded');
          },
        );
    final platform = ZuraffaAgentMethodChannelPlatform();
    await expectLater(
      platform.secureRead('openai'),
      throwsA(
        isA<ZuraffaAgentPlatformFailure>()
            .having((f) => f.code, 'code', 'boom')
            .having((f) => f.key, 'key', 'openai')
            .having((f) => f.operation, 'operation', 'read')
            .having((f) => f.classified, 'classified', isNotNull),
      ),
    );
  });

  test(
    'the kernel classification names a missing plugin (zuraffa_core#362)',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.zuraffa/agent_platform'),
            (call) async {
              throw MissingPluginException('no implementation for $call');
            },
          );
      final platform = ZuraffaAgentMethodChannelPlatform();
      await expectLater(
        platform.secureRead('openai'),
        throwsA(
          isA<ZuraffaAgentPlatformFailure>()
              .having((f) => f.code, 'code', 'platform_missing_plugin')
              .having((f) => f.classified, 'classified', isNotNull)
              .having((f) => f.stackTrace, 'stackTrace', isNotNull),
        ),
      );
    },
  );

  test('the contract verifies its token', () {
    expect(
      () => ZuraffaAgentPlatform.instance = _RoguePlatform(),
      throwsA(isA<AssertionError>()),
    );
  });

  test('the port registry is resettable (zuraffa_core#362)', () async {
    final fake = FakeZuraffaAgentPlatform();
    ZuraffaAgentPlatform.instance = fake;
    expect(ZuraffaAgentPlatform.registry.port, same(fake));
    expect(ZuraffaAgentPlatform.instance, same(fake));

    await ZuraffaAgentPlatform.registry.resetForTesting();
    expect(
      ZuraffaAgentPlatform.instance,
      isA<ZuraffaAgentMethodChannelPlatform>(),
    );
  });
}
