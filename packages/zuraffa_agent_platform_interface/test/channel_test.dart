// The platform contract of the zuraffa_agent federated plugin, pinned:
// the MethodChannel wire names and argument shapes (spec 115 FR-005), the
// ZfaPlatformPort registry lifecycle (zuraffa_core#362), and the kernel's
// platform conformance suite.
//
// Pure Dart: this package is the Flutter-free contract, so the bridge is
// driven through a recorded channel transport here. The real MethodChannel
// transport is exercised by the Flutter OS implementation packages.
import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

// The member is analyzed from the root workspace before packages/ resolves
// (`zci workspace all` runs no pub-get), so this package's `package:` URIs
// are not registered there: reach the library and the mirrors relatively so
// the test analyzes and runs from either context. The mirrors are internal
// test shapes, not public contract, so a relative import also keeps the test
// from reading as a consumer of its own package.
// ignore: avoid_relative_lib_imports
import '../lib/zuraffa_agent_platform_interface.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/platform_errors.dart';

void main() {
  group('channel contract (spec 115 FR-005)', () {
    late List<(String, Object?)> recorded;
    late ZfaAgentChannelInvoke invoke;

    setUp(() {
      recorded = <(String, Object?)>[];
      invoke = <T>(String method, [Object? arguments]) async {
        recorded.add((method, arguments));
        switch (method) {
          case 'getAgentHome':
            return '/support' as T?;
          case 'secureRead':
            return 'sk-test-value' as T?;
          default:
            return null;
        }
      };
    });

    test('method names + argument shapes', () async {
      final platform = ZuraffaAgentMethodChannelPlatform(invoke);
      final context = ZfaContext.root();

      expect((await platform.getAgentHome(context)).valueOrNull, '/support');
      expect(
        (await platform.secureRead('openai', context)).valueOrNull,
        'sk-test-value',
      );
      expect(
        (await platform.secureWrite('openai', 'sk-new', context)).isOk,
        isTrue,
      );
      expect((await platform.secureDelete('openai', context)).isOk, isTrue);

      expect(recorded.map((call) => call.$1), [
        'getAgentHome',
        'secureRead',
        'secureWrite',
        'secureDelete',
      ]);
      expect(recorded[1].$2, {'key': 'openai'});
      expect(recorded[2].$2, {'key': 'openai', 'value': 'sk-new'});
      expect(recorded[3].$2, {'key': 'openai'});
    });

    test('a channel error answers a typed platform failure', () async {
      invoke = <T>(String method, [Object? arguments]) async =>
          throw const PlatformException(code: 'secureStoreFailure');
      final result = await ZuraffaAgentMethodChannelPlatform(invoke)
          .secureRead('openai', ZfaContext.root());
      expect(result.isOk, isFalse);
      expect(result.errorOrNull?.code, zfaPlatformChannelErrorCode);
    });

    test('a missing plugin answers a typed not-found failure', () async {
      invoke = <T>(String method, [Object? arguments]) async =>
          throw const MissingPluginException('no implementation');
      final result = await ZuraffaAgentMethodChannelPlatform(invoke)
          .getAgentHome(ZfaContext.root());
      expect(result.isOk, isFalse);
      expect(result.errorOrNull?.code, zfaPlatformMissingPluginCode);
    });

    test('a cancelled context never reaches the channel', () async {
      final token = CancellationToken()..cancel();
      final result = await ZuraffaAgentMethodChannelPlatform(invoke)
          .getAgentHome(ZfaContext.root(cancellation: token));
      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(recorded, isEmpty);
    });

    test('validation runs before the channel (FR-003)', () {
      final platform = ZuraffaAgentMethodChannelPlatform(invoke);
      final context = ZfaContext.root();
      expect(() => platform.secureRead(' ', context), throwsArgumentError);
      expect(() => platform.secureWrite('', 'v', context), throwsArgumentError);
      expect(
        () => platform.secureDelete('a\u0000b', context),
        throwsArgumentError,
      );
      expect(recorded, isEmpty);
    });
  });

  group('ZfaPlatformPort registry', () {
    tearDown(() => zuraffaAgentPlatformRegistry.resetForTesting());

    test('the default port is unimplemented', () {
      expect(
        zuraffaAgentPlatform.getAgentHome(ZfaContext.root()),
        throwsUnimplementedError,
      );
    });

    test(
      'register binds an implementation; reset disposes and forgets it',
      () async {
        final fake = AgentPlatformFake(home: '/registered');
        zuraffaAgentPlatformRegistry.register(fake);
        expect(zuraffaAgentPlatform, same(fake));
        expect(
          (await zuraffaAgentPlatform.getAgentHome(ZfaContext.root()))
              .valueOrNull,
          '/registered',
        );

        await zuraffaAgentPlatformRegistry.resetForTesting();
        expect(fake.disposed, isTrue);
        expect(zuraffaAgentPlatform, isNot(same(fake)));
      },
    );
  });

  group('AgentPlatformFake', () {
    test('round-trips the secure store and logs calls', () async {
      final fake = AgentPlatformFake(home: '/support');
      final context = ZfaContext.root();
      expect((await fake.getAgentHome(context)).valueOrNull, '/support');
      await fake.secureWrite('k', 'v', context);
      expect((await fake.secureRead('k', context)).valueOrNull, 'v');
      await fake.secureDelete('k', context);
      expect((await fake.secureRead('k', context)).valueOrNull, isNull);
      expect(fake.calls, [
        'getAgentHome',
        'secureWrite:k',
        'secureRead:k',
        'secureDelete:k',
        'secureRead:k',
      ]);
    });
  });

  final harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: (actual, expected, {reason}) =>
        expect(actual, expected, reason: reason),
    fail: (message) => fail(message),
    addTearDown: addTearDown,
  );
  ZfaPlatformConformanceSuite(
    harness: harness,
    subject: ZuraffaAgentPlatformConformanceSubject(),
  ).run();
}
