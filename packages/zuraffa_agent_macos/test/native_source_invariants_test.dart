import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source-level guards for the macOS Swift plugin.
///
/// `flutter test` never compiles Swift: the `native` CI workflow owns
/// compilation. These assertions pin the security and correctness invariants
/// a compiler cannot check, so a regression still fails on a Linux host.
void main() {
  final source = File('macos/Classes/ZuraffaAgentPlugin.swift')
      .readAsStringSync();

  test('imports FlutterMacOS and the macOS registrar API', () {
    expect(source, contains('import FlutterMacOS'));
    expect(source, isNot(contains('import Flutter\n')));
    expect(source, contains('registrar.messenger'));
    expect(source, isNot(contains('registrar.messenger()')));
  });

  test('the podspec depends on FlutterMacOS', () {
    final podspec = File('macos/zuraffa_agent_macos.podspec')
        .readAsStringSync();
    expect(podspec, contains("s.dependency 'FlutterMacOS'"));
  });

  test('casts arguments to a dictionary before subscripting value', () {
    expect(source, contains('(call.arguments as? [String: Any])?["value"]'));
    expect(source, isNot(contains('call.arguments?["value"]')));
  });

  test('writes the Keychain item atomically and device-bound', () {
    expect(source, contains('SecItemUpdate'));
    expect(source, contains('status == errSecItemNotFound'));
    expect(source, contains('SecItemAdd'));
    expect(
      source,
      contains('kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly'),
    );
    expect(
      RegExp(r'kSecAttrAccessibleAfterFirstUnlock\b').hasMatch(source),
      isFalse,
      reason: 'the bare accessibility lets the secret ride a backup',
    );
  });

  test('tightens the accessibility of existing items on update', () {
    expect(
      source,
      contains(
        'kSecAttrAccessible as String: '
        'kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly',
      ),
    );
  });

  test('reports corrupt UTF-8 as its own error, never keychain status 0', () {
    expect(source, contains('String(data: data, encoding: .utf8)'));
    expect(source, contains('secureStoreCorrupt'));
  });

  test('validates keys like validateSecureStoreKey', () {
    expect(source, contains('trimmingCharacters(in: .whitespacesAndNewlines)'));
    expect(source, contains('key == trimmed'));
    expect(source, contains('!key.contains("\\u{0000}")'));
  });

  test('runs Keychain IPC off the main thread and settles on main', () {
    expect(source, contains('DispatchQueue(label:'));
    expect(source, contains('keychainQueue.async'));
    expect(source, contains('DispatchQueue.main.async'));
  });

  test('never force-unwraps the UTF-8 data', () {
    expect(source, contains('Data(value.utf8)'));
    expect(source, isNot(contains('data(using: .utf8)!')));
  });
}
