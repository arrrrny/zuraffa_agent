/// REQ-20 — `zrf` CLI Subprocess Verification (`bin/zfa_agent.dart`)
/// (EXAMPLE_PLAN.md §4, CLI executable `zrf`).
library;

import 'dart:io';

import 'package:zuraffa_agent/zuraffa_agent.dart' show ZfaAgentExitCodes;

import 'support.dart';

const req20Title = 'zrf CLI Subprocess Verification';

/// The example directory, resolved from this script rather than the cwd.
final Directory _exampleDir = File.fromUri(Platform.script).parent.parent;

/// Every `ZFA_AGENT_*` variable stripped, so a scenario controls the model
/// descriptor explicitly.
Map<String, String> get _cleanEnvironment => {
  for (final entry in Platform.environment.entries)
    if (!entry.key.startsWith('ZFA_AGENT_')) entry.key: entry.value,
};

/// The version the package's own pubspec declares.
String _packageVersion() {
  final pubspec = File('${_exampleDir.parent.path}/pubspec.yaml');
  final match = RegExp(
    r'^version:\s*(\S+)\s*$',
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync());
  final version = match?.group(1);
  check(version != null, 'pubspec.yaml must declare a version');
  return version!;
}

/// Runs `zrf` as a real subprocess from the example directory.
Future<ProcessResult> _zrf(
  List<String> args, {
  Map<String, String>? environment,
  bool inheritModelEnv = true,
}) async {
  final env = inheritModelEnv
      ? Map<String, String>.from(Platform.environment)
      : _cleanEnvironment;
  if (environment != null) env.addAll(environment);
  // The internal entrypoint is run by path (the documented harness command).
  // `dart run <package>:<alias>` does not resolve the `executables:` alias,
  // so the public `zrf` name is pinned from the pubspec mapping and the
  // `--version` banner instead.
  return Process.run(
    'dart',
    ['run', '../bin/zfa_agent.dart', ...args],
    workingDirectory: _exampleDir.path,
    environment: env,
  ).timeout(const Duration(seconds: 120));
}

String _out(ProcessResult result) => '${result.stdout}${result.stderr}';

Future<void> runReq20() async {
  final version = _packageVersion();
  check(
    version != 'unknown' && version.contains(RegExp(r'^\d+\.\d+\.\d+')),
    'a concrete semver from pubspec.yaml, got "$version"',
  );

  Future<ProcessResult> expectExit(
    int code,
    String label,
    List<String> args, {
    Map<String, String>? environment,
    bool inheritModelEnv = true,
    String? stdoutContains,
  }) async {
    final result = await _zrf(
      args,
      environment: environment,
      inheritModelEnv: inheritModelEnv,
    );
    checkEquals(
      code,
      result.exitCode,
      '$label exit code; output: ${_out(result)}',
    );
    if (stdoutContains != null) {
      check(
        '${result.stdout}'.contains(stdoutContains),
        '$label stdout must contain "$stdoutContains"; got: ${result.stdout}',
      );
    }
    return result;
  }

  // Help and version exit 0 and never touch stdin or the network.
  await expectExit(ZfaAgentExitCodes.success, '--help', [
    '--help',
  ], stdoutContains: 'zrf');
  await expectExit(ZfaAgentExitCodes.success, 'help', [
    'help',
  ], stdoutContains: 'zrf');
  await expectExit(ZfaAgentExitCodes.success, '--version', [
    '--version',
  ], stdoutContains: version);
  await expectExit(ZfaAgentExitCodes.success, 'version', [
    'version',
  ], stdoutContains: version);

  // Usage errors exit 2 — the protocol's usage code, from the real binary.
  await expectExit(ZfaAgentExitCodes.usage, 'unknown command', [
    'bogus-command',
  ]);
  await expectExit(ZfaAgentExitCodes.usage, 'run without --prompt', ['run']);
  await expectExit(ZfaAgentExitCodes.usage, 'run without ZFA_AGENT_MODEL_ID', [
    'run',
    '--prompt',
    'hi',
  ], inheritModelEnv: false);
  await expectExit(
    ZfaAgentExitCodes.usage,
    'run with a malformed context window',
    ['run', '--prompt', 'hi'],
    environment: const {
      'ZFA_AGENT_MODEL_ID': 'mock-model',
      'ZFA_AGENT_CONTEXT_WINDOW': 'abc',
    },
    inheritModelEnv: false,
  );
  await expectExit(
    ZfaAgentExitCodes.usage,
    'run with a non-boolean capability',
    ['run', '--prompt', 'hi'],
    environment: const {
      'ZFA_AGENT_MODEL_ID': 'mock-model',
      'ZFA_AGENT_SUPPORTS_VISION': 'maybe',
    },
    inheritModelEnv: false,
  );
  await expectExit(ZfaAgentExitCodes.usage, 'serve without --token', ['serve']);
  await expectExit(
    ZfaAgentExitCodes.usage,
    'serve on a non-loopback host without --allow-remote',
    ['serve', '--host', '0.0.0.0', '--token', 'x'],
  );

  // An unreachable daemon fails with the failure code, not a usage error.
  await expectExit(ZfaAgentExitCodes.failure, 'attach to an unreachable port', [
    'attach',
    '--port',
    '1',
    '--token',
    'x',
  ]);

  // Battle-test probe: the version comes from the package's pubspec even when
  // the CLI runs from example/, so no stale constant can survive a release.
  final fromExample = await _zrf(['--version']);
  check(
    '${fromExample.stdout}'.contains(version) &&
        !'${fromExample.stdout}'.contains('unknown'),
    'zrf --version from example/ reports $version, got: ${fromExample.stdout}',
  );
}
