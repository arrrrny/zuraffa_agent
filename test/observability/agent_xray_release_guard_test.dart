// Release-mode X-Ray guard (issue #280, ZFA020).
//
// The inspector is debug/profile-only by construction: its gates read
// `dart.vm.product`, a compile-time constant. This test proves the consequence
// on a REAL AOT executable instead of trusting the source shape: it compiles a
// harness twice-ways and asserts
//
//   1. the JIT (debug) control exposes the inspector, registers the
//      extensions and carries the diagnostic marker, so the harness really
//      exercises the surface; and
//   2. the release executable reports no inspector, registers nothing, keeps
//      no snapshot, and its bytes contain neither the extension names nor the
//      diagnostic marker.
//
// (2) is the tree-shaking proof: a retained registration string would fail it.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

/// The harness both builds compile. Raw so `$` stays an interpolation.
const String _harness = r'''
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  final xray = AgentXray.attach(sessionId: 'release-guard');
  final registered = registerAgentXrayExtensions();
  AgentXray.noteAbort('release-guard-secret');
  final describe = xray?.describe();
  print('active=$xray');
  print('registered=$registered');
  print('describe=$describe');
}
''';

void main() {
  test(
    'a release build registers no X-Ray extension and retains no diagnostics',
    () async {
      final packages =
          '${Directory.current.path}/.dart_tool/package_config.json';
      expect(File(packages).existsSync(), isTrue, reason: 'pub get first');

      final tmp = await Directory.systemTemp.createTemp(
        'issue-280-release-guard-',
      );
      addTearDown(() async {
        await tmp.delete(recursive: true);
      });
      final harness = File('${tmp.path}/main.dart');
      await harness.writeAsString(_harness);

      // Control: the same harness in JIT (debug) carries the whole surface.
      final jit = await Process.run(Platform.resolvedExecutable, <String>[
        '--packages=$packages',
        'run',
        harness.path,
      ]);
      expect(jit.exitCode, 0, reason: '${jit.stdout}\n${jit.stderr}');
      expect(jit.stdout, contains("active=Instance of 'AgentXray'"));
      expect(jit.stdout, contains('registered=true'));
      expect(jit.stdout, contains(agentXrayMarker));

      final exe = '${tmp.path}/guard';
      final compile = await Process.run(Platform.resolvedExecutable, <String>[
        'compile',
        'exe',
        '--packages=$packages',
        '-o',
        exe,
        harness.path,
      ]);
      expect(
        compile.exitCode,
        0,
        reason: '${compile.stdout}\n${compile.stderr}',
      );

      final release = await Process.run(exe, const <String>[]);
      expect(release.exitCode, 0);
      expect(release.stdout, contains('active=null'));
      expect(release.stdout, contains('registered=false'));
      expect(release.stdout, contains('describe=null'));

      final text = String.fromCharCodes(await File(exe).readAsBytes());
      expect(
        text.contains('ext.zuraffa.agent.describe'),
        isFalse,
        reason: 'extension registration was retained in a release build',
      );
      expect(
        text.contains(agentXrayMarker),
        isFalse,
        reason: 'the X-Ray diagnostic surface was retained in a release build',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
