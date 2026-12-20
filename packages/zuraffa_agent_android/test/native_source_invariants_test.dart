import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source-level guards for the Android Kotlin plugin.
///
/// `flutter test` never builds Kotlin: the `native` CI workflow owns
/// compilation. These assertions pin the security and correctness invariants
/// a compiler cannot check, so a regression still fails on a Linux host.
void main() {
  final source = File(
    'android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/'
    'ZuraffaAgentAndroidPlugin.kt',
  ).readAsStringSync();
  // Strip comments: a comment may name the forbidden API while explaining it.
  final code = source
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('//'))
      .join('\n');

  test('uses android.util.Base64, which exists on minSdk 24', () {
    expect(code, contains('import android.util.Base64'));
    expect(code, isNot(contains('java.util.Base64')));
  });

  test('binds the GCM AAD to the key name', () {
    expect(
      source,
      contains('cipher.updateAAD(key.toByteArray(Charsets.UTF_8))'),
    );
  });

  test('serializes master-key creation', () {
    expect(source, contains('synchronized(MASTER_KEY_LOCK)'));
  });

  test('checks the home directory creation result', () {
    expect(source, contains('!home.mkdirs() && !home.isDirectory'));
  });

  test('maps invalid keys to badArgs', () {
    expect(source, contains('result.error("badArgs"'));
    expect(source, contains("key != key.trim()"));
    expect(source, contains("key.contains('\\u0000')"));
  });

  test('does crypto and disk I/O off the main thread, durably', () {
    expect(source, contains('ioExecutor.execute'));
    expect(source, contains('.commit()'));
    expect(source, isNot(contains('.apply()')));
  });

  test('fails closed on a corrupted stored entry', () {
    expect(source, contains('corrupted secure store entry'));
    expect(source, contains('if (parts.size != 2) throw'));
  });

  test('migrates entries written before the AAD binding', () {
    expect(source, contains('catch (e: AEADBadTagException)'));
    expect(source, contains('decrypt(iv, ciphertext, null)'));
    expect(source, contains('writeSecret(context, key, legacy)'));
  });

  test('settles the result even when an Error escapes the I/O thread', () {
    expect(source, contains('catch (e: Throwable)'));
  });

  test('runs home-directory creation off the platform thread', () {
    expect(source, contains('"getAgentHome" -> runOffMainThread'));
  });
}
