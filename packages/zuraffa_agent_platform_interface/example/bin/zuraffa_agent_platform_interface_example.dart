/// Offline, self-verifying tour of `zuraffa_agent_platform_interface`
/// (EXAMPLE_PLAN.md REQ-21).
///
///   dart run bin/zuraffa_agent_platform_interface_example.dart
///
/// Runs against the working copy through a local `path:` dependency: a fake
/// channel invoke, the certified `AgentPlatformFake`, and the full
/// `ZfaPlatformConformanceSuite` through a script-driven harness. Nothing
/// touches Flutter or the network; any failure exits non-zero.
library;

import 'dart:async';
import 'dart:io';

import 'package:zuraffa_agent_platform_interface_example/src/req_21_platform_interface.dart';

typedef Requirement = ({String id, String title, Future<void> Function() run});

List<Requirement> requirements() => [
  (id: 'REQ-21', title: req21Title, run: runReq21),
];

Future<void> main() async {
  // A stray unhandled asynchronous error, or a failure outside the
  // per-requirement loop, must fail the run loudly instead of tearing the VM
  // down. The exit code is set inside the zone: once the guard handler has
  // run, the guarded future never completes, so code after the `await` would
  // not execute.
  await runZonedGuarded(
    () async {
      try {
        await _run();
      } on Object catch (error, stackTrace) {
        stderr
          ..writeln('[FAIL] $error')
          ..writeln(
            '  ${stackTrace.toString().split('\n').take(3).join('\n  ')}',
          );
        exitCode = 1;
      }
    },
    (error, stackTrace) {
      stderr
        ..writeln('[FAIL] unhandled asynchronous error: $error')
        ..writeln('  $stackTrace');
      exitCode = 1;
    },
  );
}

Future<void> _run() async {
  var failed = 0;
  for (final requirement in requirements()) {
    try {
      await requirement.run();
      stdout.writeln('[PASS] ${requirement.id}: ${requirement.title}');
    } on Object catch (error, stackTrace) {
      failed++;
      stderr
        ..writeln('[FAIL] ${requirement.id}: ${requirement.title}')
        ..writeln('  $error')
        ..writeln(
          error.toString().startsWith('unhandled')
              ? '  $stackTrace'
              : '  ${stackTrace.toString().split('\n').take(3).join('\n  ')}',
        );
    }
  }
  if (failed != 0) {
    stderr.writeln('$failed requirement(s) FAILED');
    exitCode = 1;
    return;
  }
  if (exitCode != 0) return;
  stdout.writeln('ALL CHECKS PASSED');
}
