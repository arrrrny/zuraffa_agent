/// REQ-21 — Platform Interface & Conformance Testing
/// (EXAMPLE_PLAN.md §4, `zuraffa_agent_platform_interface`, both barrels).
library;

import 'dart:async';

// Both barrels are imported side by side on purpose (REQ-21: they must
// coexist without a single symbol clash); the main barrel re-exports the
// testing one, so the analyzer would otherwise call this import redundant.
// ignore: unnecessary_import
import 'package:zuraffa_agent_platform_interface/testing.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart'
    show ZfaConformanceHarness, ZfaPlatformConformanceSuite;

import 'support.dart';

const req21Title = 'Platform Interface & Conformance Testing';

/// A sequential, script-driven harness so the conformance suite runs from a
/// plain `dart run` without a test runner.
final class ScriptHarness {
  final List<({String description, Future<void> Function() body})> _pending =
      [];
  final List<FutureOr<void> Function()> _tearDowns = [];
  var passed = 0;
  final List<String> failures = [];
  String _group = '';

  ZfaConformanceHarness get harness => ZfaConformanceHarness(
    group: (description, body) {
      _group = description;
      body();
    },
    test: (description, body) {
      _pending.add((
        description: _group.isEmpty ? description : '$_group › $description',
        body: () async => body(),
      ));
    },
    expectEqual: (actual, expected, {reason}) {
      if (!deepEquals(expected, actual)) {
        throw CheckFailure(
          '${reason ?? 'expected $expected'}: expected <$expected>, got <$actual>',
        );
      }
    },
    fail: (message) => throw CheckFailure(message),
    addTearDown: (callback) => _tearDowns.add(callback),
  );

  /// Runs every registered test in order; tearDowns run after each test.
  Future<void> run() async {
    for (final entry in _pending) {
      try {
        await entry.body();
        passed++;
      } on Object catch (error) {
        failures.add('${entry.description}: $error');
      } finally {
        for (final tearDown in _tearDowns) {
          await tearDown();
        }
        _tearDowns.clear();
      }
    }
  }
}

/// Stand-ins for the platform channel error shapes. The kernel's failure
/// mapper recognises these by runtime type name, so the names are the contract.
final class PlatformException implements Exception {
  const PlatformException({required this.code, this.message});

  final String code;
  final String? message;

  @override
  String toString() => 'PlatformException($code, $message)';
}

final class MissingPluginException implements Exception {
  const MissingPluginException([this.message]);

  final String? message;

  @override
  String toString() => 'MissingPluginException($message)';
}

/// A fake `ZfaAgentChannelInvoke` recording every call.
final class _FakeChannel {
  final calls = <(String, Object?)>[];
  Object? Function(String method)? answer;

  ZfaAgentChannelInvoke get invoke =>
      <T>(String method, [Object? arguments]) async {
        calls.add((method, arguments));
        final reply = answer?.call(method);
        if (reply is Exception) throw reply;
        return reply as T?;
      };
}

Future<void> runReq21() async {
  _keyValidation();
  await _unimplementedPort();
  await _methodChannel();
  await _registry();
  await _fake();
  await _conformance();
}

void _keyValidation() {
  for (final key in const ['openai', 'anthropic.key', 'a/b', 'k-1']) {
    validateSecureStoreKey(key);
  }
  for (final (key, because) in const [
    ('', 'empty'),
    (' ', 'blank'),
    (' padded', 'leading whitespace'),
    ('padded ', 'trailing whitespace'),
    ('a\u0000b', 'NUL byte'),
  ]) {
    expectThrowsSync<ArgumentError>(
      () => validateSecureStoreKey(key),
      textContains: 'secure-store key',
      because: because,
    );
  }
}

Future<void> _unimplementedPort() async {
  const port = UnimplementedZuraffaAgentPlatform();
  for (final (label, call) in <(String, Future<Object?> Function())>[
    ('getAgentHome', () => port.getAgentHome(ZfaContext.root())),
    ('secureRead', () => port.secureRead('k', ZfaContext.root())),
    ('secureWrite', () => port.secureWrite('k', 'v', ZfaContext.root())),
    ('secureDelete', () => port.secureDelete('k', ZfaContext.root())),
  ]) {
    await expectThrows<UnimplementedError>(
      call,
      textContains: 'add the OS package',
      because: 'unimplemented $label',
    );
  }
  await port.dispose();
}

Future<void> _methodChannel() async {
  checkEquals(
    'dev.zuraffa/agent_platform',
    ZuraffaAgentMethodChannelPlatform.channelName,
    'channel name',
  );
  final channel = _FakeChannel()
    ..answer = (method) => switch (method) {
      'getAgentHome' => '/support',
      'secureRead' => 'sk-test-value',
      _ => null,
    };
  final platform = ZuraffaAgentMethodChannelPlatform(channel.invoke);
  final context = ZfaContext.root();

  // Method names and argument shapes on the wire.
  checkEquals(
    '/support',
    (await platform.getAgentHome(context)).valueOrNull,
    'home',
  );
  checkEquals(
    'sk-test-value',
    (await platform.secureRead('openai', context)).valueOrNull,
    'read',
  );
  check(
    (await platform.secureWrite('openai', 'sk-new', context)).isOk,
    'write ok',
  );
  check((await platform.secureDelete('openai', context)).isOk, 'delete ok');
  checkEquals(
    const ['getAgentHome', 'secureRead', 'secureWrite', 'secureDelete'],
    channel.calls.map((call) => call.$1).toList(),
    'method names',
  );
  checkEquals(null, channel.calls[0].$2, 'getAgentHome carries no arguments');
  checkEquals(const {'key': 'openai'}, channel.calls[1].$2, 'secureRead args');
  checkEquals(
    const {'key': 'openai', 'value': 'sk-new'},
    channel.calls[2].$2,
    'secureWrite args',
  );
  checkEquals(
    const {'key': 'openai'},
    channel.calls[3].$2,
    'secureDelete args',
  );
  await platform.dispose();

  // A channel error answers a typed platform failure.
  final failing = _FakeChannel()
    ..answer = (_) => const PlatformException(code: 'secureStoreFailure');
  final failed = await ZuraffaAgentMethodChannelPlatform(failing.invoke)
      .secureRead('openai', ZfaContext.root());
  check(!failed.isOk, 'channel error is a failure');
  checkEquals(
    zfaPlatformChannelErrorCode,
    failed.errorOrNull?.code,
    'channel code',
  );

  // A missing plugin answers a typed not-found failure.
  final missing = _FakeChannel()
    ..answer = (_) => const MissingPluginException('no implementation');
  final notFound = await ZuraffaAgentMethodChannelPlatform(missing.invoke)
      .getAgentHome(ZfaContext.root());
  check(!notFound.isOk, 'missing plugin is a failure');
  checkEquals(
    zfaPlatformMissingPluginCode,
    notFound.errorOrNull?.code,
    'missing code',
  );

  // A cancelled context never reaches the channel.
  final untouched = _FakeChannel();
  final token = CancellationToken()..cancel('stop');
  final cancelled = await ZuraffaAgentMethodChannelPlatform(untouched.invoke)
      .getAgentHome(ZfaContext.root(cancellation: token));
  check(cancelled.errorOrNull is CancelledFailure, 'typed cancellation');
  check(untouched.calls.isEmpty, 'the channel was never invoked');

  // Validation runs before the channel.
  final guarded = _FakeChannel();
  final validated = ZuraffaAgentMethodChannelPlatform(guarded.invoke);
  expectThrowsSync<ArgumentError>(() => validated.secureRead(' ', context));
  expectThrowsSync<ArgumentError>(
    () => validated.secureWrite('', 'v', context),
  );
  expectThrowsSync<ArgumentError>(
    () => validated.secureDelete('a\u0000b', context),
  );
  check(guarded.calls.isEmpty, 'invalid keys never reach the channel');
}

Future<void> _registry() async {
  await zuraffaAgentPlatformRegistry.resetForTesting();
  // The default port is unimplemented.
  await expectThrows<UnimplementedError>(
    () => zuraffaAgentPlatform.getAgentHome(ZfaContext.root()),
    because: 'default port',
  );
  // Register binds; reset disposes and forgets.
  final fake = AgentPlatformFake(home: '/registered');
  zuraffaAgentPlatformRegistry.register(fake);
  check(identical(zuraffaAgentPlatform, fake), 'the registry serves the fake');
  checkEquals(
    '/registered',
    (await zuraffaAgentPlatform.getAgentHome(ZfaContext.root())).valueOrNull,
    'home',
  );
  await zuraffaAgentPlatformRegistry.resetForTesting();
  check(fake.disposed, 'reset disposed the previous port');
  check(
    !identical(zuraffaAgentPlatform, fake),
    'reset forgot the previous port',
  );
  // Battle-test probe: the registry is clean for whatever runs next.
  await expectThrows<UnimplementedError>(
    () => zuraffaAgentPlatform.secureRead('k', ZfaContext.root()),
    because: 'back to unimplemented after reset',
  );
}

Future<void> _fake() async {
  final fake = AgentPlatformFake(home: '/fake-home');
  final context = ZfaContext.root();
  checkEquals(
    '/fake-home',
    (await fake.getAgentHome(context)).valueOrNull,
    'fake home',
  );
  check((await fake.secureWrite('openai', 'sk-1', context)).isOk, 'write');
  checkEquals(
    'sk-1',
    (await fake.secureRead('openai', context)).valueOrNull,
    'read back',
  );
  check((await fake.secureDelete('openai', context)).isOk, 'delete');
  check(
    (await fake.secureRead('openai', context)).valueOrNull == null,
    'deleted reads null',
  );
  checkEquals(
    const [
      'getAgentHome',
      'secureWrite:openai',
      'secureRead:openai',
      'secureDelete:openai',
      'secureRead:openai',
    ],
    fake.calls,
    'call log',
  );
  final token = CancellationToken()..cancel('stop');
  final cancelled = await fake.secureRead(
    'openai',
    ZfaContext.root(cancellation: token),
  );
  check(cancelled.errorOrNull is CancelledFailure, 'fake honours cancellation');
  checkEquals(5, fake.calls.length, 'a cancelled call is not logged');
  await fake.dispose();
  check(fake.disposed, 'fake dispose');
}

Future<void> _conformance() async {
  final script = ScriptHarness();
  final platform = AgentPlatformFake(home: '/conform');
  final subject = ZuraffaAgentPlatformConformanceSubject(platform: platform);
  checkEquals('zuraffa_agent_platform_interface', subject.name, 'subject name');
  ZfaPlatformConformanceSuite(harness: script.harness, subject: subject).run();
  await script.run();
  check(
    script.failures.isEmpty,
    'conformance failures: ${script.failures.join('; ')}',
  );
  check(script.passed > 0, 'the suite ran at least one check');
  note('REQ-21: ZfaPlatformConformanceSuite: ${script.passed} checks passed.');
  // The subject's module releases the registry on stop.
  await subject.module.stop();
  await expectThrows<UnimplementedError>(
    () => zuraffaAgentPlatform.getAgentHome(ZfaContext.root()),
    because: 'registry released by the conformance module',
  );
}
