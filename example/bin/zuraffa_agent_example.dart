/// Offline, self-verifying tour of `zuraffa_agent` (EXAMPLE_PLAN.md).
///
/// Runs every requirement `REQ-01`..`REQ-20` against the working copy of the
/// package through a local `path:` dependency, printing one `[PASS]` line per
/// requirement and ending with `ALL CHECKS PASSED`. Any unexpected failure
/// exits non-zero, so CI can gate on this file alone.
///
///   dart run bin/zuraffa_agent_example.dart
///   EXAMPLE_ONLY=REQ-17,REQ-20 dart run bin/zuraffa_agent_example.dart
///
/// Nothing here touches the network or reads a credential: scripted
/// `MockPiProvider` turns, in-memory host ports, loopback daemons bound to
/// `127.0.0.1:0`, and temp directories carry every scenario. The registry
/// and the `EXAMPLE_ONLY` selection live in `lib/src/requirements.dart`,
/// where `dart test` covers them.
library;

import 'dart:async';
import 'dart:io';

import 'package:zuraffa_agent_example/src/requirements.dart';
import 'package:zuraffa_agent_example/src/support.dart';

Future<void> main() async {
  // A stray unhandled asynchronous error, or a failure outside the
  // per-requirement loop (an EXAMPLE_ONLY filter that matches nothing), must
  // fail the run loudly instead of tearing the VM down mid-way through the
  // remaining requirements. The exit code is set inside the zone: once the
  // guard handler has run, the guarded future never completes, so code after
  // the `await` would not execute.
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
  // `EXAMPLE_ONLY=REQ-03,REQ-20` narrows the run to the listed requirements.
  final selected = selectRequirements(
    requirements(),
    parseExampleOnly(Platform.environment['EXAMPLE_ONLY']),
  );
  for (final requirement in selected) {
    try {
      await requirement.run();
      stdout.writeln('[PASS] ${requirement.id}: ${requirement.title}');
    } on Object catch (error, stackTrace) {
      failed++;
      stderr
        ..writeln('[FAIL] ${requirement.id}: ${requirement.title}')
        ..writeln('  $error')
        ..writeln(
          error is CheckFailure
              ? '  ${stackTrace.toString().split('\n').take(3).join('\n  ')}'
              : '  $stackTrace',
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
