// `zrf` is the one public executable name (ZAG-021, issue #228).
//
// The package exposes exactly one executable alias, `zrf`, mapped onto the
// internal `bin/zfa_agent.dart` entrypoint. These proofs are quick and
// unit-tier: the pubspec declaration, the entrypoint inventory, and the
// `--version` / `--help` flags every installed executable must answer.
@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

import '../../bin/zfa_agent.dart' as cli;

/// The `executables:` block of pubspec.yaml as `name: entrypoint` pairs.
Map<String, String> _declaredExecutables() {
  final lines = File('pubspec.yaml').readAsLinesSync();
  final start = lines.indexWhere((line) => line.trimRight() == 'executables:');
  if (start < 0) return const <String, String>{};
  final executables = <String, String>{};
  for (final line in lines.skip(start + 1)) {
    if (line.trim().isEmpty) continue;
    if (!line.startsWith(' ')) break;
    final match = RegExp(r'^\s+([^:#]+):\s*(\S+)\s*$').firstMatch(line);
    if (match != null) {
      executables[match.group(1)!] = match.group(2)!;
    }
  }
  return executables;
}

/// The `version:` this package's pubspec.yaml declares.
///
/// The CLI must report exactly this value (issue #310): comparing against the
/// implementation's own constant can never catch the constant drifting from
/// the release version.
String _pubspecVersion() {
  final match = RegExp(
    r'^version:\s*(\S+)\s*$',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());
  if (match == null) throw StateError('pubspec.yaml declares no version');
  return match.group(1)!;
}

void main() {
  test('pubspec declares exactly zrf -> zfa_agent', () {
    expect(_declaredExecutables(), <String, String>{'zrf': 'zfa_agent'});
  });

  test('bin/ holds only the internal zfa_agent entrypoint', () {
    final scripts = Directory('bin')
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => name.endsWith('.dart'))
        .toList();
    expect(scripts, <String>['zfa_agent.dart']);
  });

  test('--version answers on stdout with the package version', () async {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = await cli.runZfaAgentCli(<String>[
      '--version',
    ], host: cli.ZfaAgentCliHost(out: out.write, err: err.write));
    expect(code, ZfaAgentExitCodes.success);
    expect(out.toString(), 'zrf ${_pubspecVersion()}\n');
    expect(err.toString(), isEmpty);
  });

  test('version answers on stdout with the package version', () async {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = await cli.runZfaAgentCli(<String>[
      'version',
    ], host: cli.ZfaAgentCliHost(out: out.write, err: err.write));
    expect(code, ZfaAgentExitCodes.success);
    expect(out.toString(), 'zrf ${_pubspecVersion()}\n');
    expect(err.toString(), isEmpty);
  });

  test('--help names the public zrf executable', () async {
    final out = StringBuffer();
    final code = await cli.runZfaAgentCli(<String>[
      '--help',
    ], host: cli.ZfaAgentCliHost(out: out.write, err: (_) {}));
    expect(code, ZfaAgentExitCodes.success);
    expect(out.toString(), contains('Usage: zrf'));
    expect(out.toString(), contains('--version'));
  });
}
