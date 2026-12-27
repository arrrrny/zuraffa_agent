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
    expect(source, contains('val executor = ioExecutor'));
    expect(source, contains('executor.execute'));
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

  test('recreates the I/O executor on re-attach and clears it on detach', () {
    expect(source, contains('private var ioExecutor: ExecutorService? = null'));
    final attach = source.indexOf('override fun onAttachedToEngine');
    final detach = source.indexOf('override fun onDetachedFromEngine');
    final create = source.indexOf(
      'ioExecutor = Executors.newSingleThreadExecutor()',
    );
    final shutdown = source.indexOf('ioExecutor?.shutdown()');
    final clear = source.indexOf('ioExecutor = null');
    expect(attach, greaterThanOrEqualTo(0));
    expect(detach, greaterThan(attach));
    expect(create, greaterThan(attach), reason: 'recreated on attach');
    expect(create, lessThan(detach), reason: 'created inside attach');
    expect(shutdown, greaterThan(detach), reason: 'shut down on detach');
    expect(clear, greaterThan(shutdown), reason: 'cleared after shutdown');
  });

  test('settles unavailable when a call races executor shutdown', () {
    expect(
      source,
      contains('import java.util.concurrent.RejectedExecutionException'),
    );
    expect(
      RegExp(
        r'catch \(e: RejectedExecutionException\)[\s\S]*?'
        r'result\.error\(\s*"unavailable"',
      ).hasMatch(code),
      isTrue,
    );
  });

  test('versions AAD-bound entries and fails closed on a v2 tamper', () {
    expect(source, contains('private const val V2_PREFIX = "v2:"'));
    expect(
      source,
      contains('V2_PREFIX + encodeBase64(iv) + ":" + encodeBase64(ciphertext)'),
    );
    expect(source, contains('packed.startsWith(V2_PREFIX)'));
    // A v2 entry decrypts with AAD only: no AAD-less retry can follow.
    expect(
      source,
      contains('if (versioned) return decrypt(iv, ciphertext, aad)'),
    );
  });

  test(
    'the I/O thread catches Exception, not Throwable, so JVM Errors escape',
    () {
      // The issue narrows the I/O-thread catch to Exception: a fatal JVM Error
      // must not be swallowed and reported as secureStoreFailure.
      final ioThread = source.substring(source.indexOf('executor.execute {'));
      expect(
        RegExp(r'catch \(e: Exception\)').hasMatch(ioThread),
        isTrue,
        reason: 'runOffMainThread catches Exception',
      );
      expect(
        RegExp(r'catch \(e: Throwable\)').hasMatch(ioThread),
        isFalse,
        reason: 'runOffMainThread must not swallow JVM Errors',
      );
    },
  );

  test('runs home-directory creation off the platform thread', () {
    expect(source, contains('"getAgentHome" -> runOffMainThread'));
  });

  test('resolves the Kotlin plugin version it declares', () {
    // Inside the nested `dependencies` closure `$ext.` resolves a different
    // ExtraPropertiesExtension than the one the assignment set, so the
    // Kotlin plugin classpath cannot be resolved and the native android job
    // dies before compiling anything. The bare name resolves the declared
    // extra property.
    final gradle = File('android/build.gradle').readAsStringSync();
    expect(gradle, contains('ext.kotlin_version = "2.1.0"'));
    expect(gradle, isNot(contains(r'$ext.kotlin_version')));
    expect(
      gradle,
      contains(
        r'classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlin_version")',
      ),
    );
  });
}
