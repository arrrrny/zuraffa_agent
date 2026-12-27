// REQ-22 — Android platform implementation, verified offline.
//
// The MethodChannel is answered by a mock handler on the test binding, so
// the real `ZuraffaAgentAndroid` port is exercised without a device: registration into
// the registry, the pinned wire contract, typed channel failures, key
// validation before the channel, and the platform conformance suite.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// Both barrels are imported side by side on purpose (REQ-21/22: they must
// coexist without a symbol clash); the main barrel re-exports the testing
// one, so the analyzer would otherwise call this import redundant.
// ignore: unnecessary_import
import 'package:zuraffa_agent_platform_interface/testing.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart'
    show ZfaConformanceHarness, ZfaPlatformConformanceSuite;
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';
import 'package:zuraffa_agent_android_example/main.dart';

const _home = '/data/user/0/dev.zuraffa.example/files';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(ZuraffaAgentMethodChannelPlatform.channelName);
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    // A native side answering like Android does: a files/Application Support
    // home and a Keystore/Keychain-backed secure store.
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final args = call.arguments;
      switch (call.method) {
        case 'getAgentHome':
          return _home;
        case 'secureWrite':
          return null;
        case 'secureRead':
          return args is Map && args['key'] == 'example.token'
              ? 'not-a-real-secret'
              : null;
        case 'secureDelete':
          return null;
      }
      throw PlatformException(code: 'unimplemented', message: call.method);
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    return zuraffaAgentPlatformRegistry.resetForTesting();
  });

  test('registerWith() binds the Android port into the registry', () {
    ZuraffaAgentAndroid.registerWith();
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentAndroid>());
    expect(zuraffaAgentPlatform, isA<ZuraffaAgentMethodChannelPlatform>());
  });

  test(
    'the port dispatches the pinned wire contract over the channel',
    () async {
      final port = ZuraffaAgentAndroid();
      final context = ZfaContext.root();

      expect((await port.getAgentHome(context)).valueOrNull, _home);
      expect(
        (await port.secureWrite('example.token', 'v', context)).isOk,
        isTrue,
      );
      expect(
        (await port.secureRead('example.token', context)).valueOrNull,
        'not-a-real-secret',
      );
      expect((await port.secureDelete('example.token', context)).isOk, isTrue);

      expect(calls.map((call) => call.method).toList(), [
        'getAgentHome',
        'secureWrite',
        'secureRead',
        'secureDelete',
      ]);
      expect(calls[0].arguments, isNull);
      expect(calls[1].arguments, {'key': 'example.token', 'value': 'v'});
      expect(calls[2].arguments, {'key': 'example.token'});
      expect(calls[3].arguments, {'key': 'example.token'});
    },
  );

  test('a PlatformException maps to the typed channel failure', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'secureStoreFailure', message: 'keystore');
    });
    final result = await ZuraffaAgentAndroid().secureRead(
      'k',
      ZfaContext.root(),
    );
    expect(result.isOk, isFalse);
    expect(result.errorOrNull?.code, zfaPlatformChannelErrorCode);
  });

  test(
    'a missing native implementation maps to the typed missing-plugin code',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw MissingPluginException('no implementation');
      });
      final result = await ZuraffaAgentAndroid().getAgentHome(
        ZfaContext.root(),
      );
      expect(result.isOk, isFalse);
      expect(result.errorOrNull?.code, zfaPlatformMissingPluginCode);
    },
  );

  test('key validation runs before the channel', () async {
    final port = ZuraffaAgentAndroid();
    final context = ZfaContext.root();
    expect(() => port.secureRead(' ', context), throwsArgumentError);
    expect(() => port.secureWrite('', 'v', context), throwsArgumentError);
    expect(() => port.secureDelete('a\u0000b', context), throwsArgumentError);
    expect(calls, isEmpty);
  });

  test('a cancelled context never reaches the channel', () async {
    final token = CancellationToken()..cancel('stop');
    final result = await ZuraffaAgentAndroid().getAgentHome(
      ZfaContext.root(cancellation: token),
    );
    expect(result.errorOrNull, isA<CancelledFailure>());
    expect(calls, isEmpty);
  });

  testWidgets('the showcase app renders the probed platform status', (
    tester,
  ) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();
    expect(find.text('zuraffa_agent_android'), findsOneWidget);
    expect(find.textContaining('home: $_home'), findsOneWidget);
    expect(
      find.textContaining('secureRead: not-a-real-secret'),
      findsOneWidget,
    );
    expect(find.textContaining('secureDelete: ok'), findsOneWidget);
  });

  // The suite registers its own group at the top level of main(), exactly as
  // the package's channel_test does; each registered test runs under the
  // setUp/tearDown above (mocked channel, registry reset).
  ZfaPlatformConformanceSuite(
    harness: ZfaConformanceHarness(
      group: group,
      test: test,
      expectEqual: (actual, expected, {reason}) =>
          expect(actual, expected, reason: reason),
      fail: (message) => fail(message),
      addTearDown: addTearDown,
    ),
    subject: ZuraffaAgentPlatformConformanceSubject(
      platform: ZuraffaAgentAndroid(),
    ),
  ).run();
}
