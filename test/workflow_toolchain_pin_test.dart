/// The scheduled and mutation workflows must run on the toolchain the tree
/// declares, not on a standalone Dart SDK older than `pubspec.yaml`'s floor.
///
/// `pubspec.yaml` requires `sdk: ^3.14.0` and `flutter: ">=3.47.0"`. A
/// `dart-lang/setup-dart` step pinned to `3.13.7` fails at
/// `dart pub get --enforce-lockfile` before any job does work (issue #382),
/// and the mutation caller's reusable-workflow pin must carry Flutter
/// auto-detection plus the `zuraffa_mutation_test` engine.
library;

import 'dart:io';

import 'package:test/test.dart';

/// The `zuraffa_mutation_gate` pin this PR was reviewed at: the reusable
/// workflow carries Flutter auto-detection (gate #44/#47) and the
/// `zuraffa_mutation_test` engine (#66). Bump this together with
/// `.github/workflows/mutation.yml` so a pin change is always deliberate.
const String expectedMutationGatePin =
    'ad8fa32b62b0e70fb5cd151e8b79a754a959111c';

/// This repository's root: the nearest ancestor carrying `.github/workflows`.
Directory repositoryRoot() {
  var directory = Directory.current;
  for (var depth = 0; depth < 4; depth++) {
    if (Directory('${directory.path}/.github/workflows').existsSync()) {
      return directory;
    }
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  fail('no .github/workflows above ${Directory.current.path}');
}

/// One workflow file's text.
String workflow(String name) =>
    File('${repositoryRoot().path}/.github/workflows/$name').readAsStringSync();

/// The toolchain `ci.yml` pins: the action commit and the Flutter version
/// every other workflow must agree with (one source of truth, no copies).
({String action, String version}) ciToolchain() {
  final source = workflow('ci.yml');
  final action = RegExp(r'subosito/flutter-action@([0-9a-f]{40})')
      .firstMatch(source);
  final version = RegExp(r'flutter-version:\s*"([^"]+)"').firstMatch(source);
  expect(action, isNotNull, reason: 'ci.yml pins subosito/flutter-action');
  expect(version, isNotNull, reason: 'ci.yml pins a Flutter version');
  return (action: action!.group(1)!, version: version!.group(1)!);
}

void main() {
  for (final name in ['nightly.yml', 'dependency-freshness.yml']) {
    group(name, () {
      test('sets up the pinned Flutter toolchain, not a stale Dart SDK', () {
        final source = workflow(name);
        final ci = ciToolchain();
        expect(
          source,
          contains('subosito/flutter-action@${ci.action}'),
          reason:
              'The job must install the toolchain the tree is pinned to '
              '(.github/workflows/ci.yml), so `dart pub get` resolves the '
              '`sdk: ^3.14.0` / `flutter: >=3.47.0` constraints.',
        );
        expect(
          source,
          contains("FLUTTER_VERSION: '${ci.version}'"),
          reason:
              'The env pin is the single source of truth and must match '
              'ci.yml (${ci.version}).',
        );
        final inputs = RegExp(r'flutter-version:\s*(.+)').allMatches(source);
        expect(
          inputs,
          isNotEmpty,
          reason: 'Every Flutter setup step declares a version.',
        );
        for (final input in inputs) {
          expect(
            input.group(1)!.trim(),
            r'${{ env.FLUTTER_VERSION }}',
            reason:
                'A literal here drifts from the env pin on the next bump; '
                'read the env instead.',
          );
        }
        expect(
          source,
          isNot(contains('dart-lang/setup-dart')),
          reason:
              'A standalone Dart SDK cannot satisfy the Flutter constraint '
              'and drifts from the pinned toolchain (issue #382).',
        );
        expect(
          source,
          isNot(contains("DART_SDK: '3.13.7'")),
          reason:
              '3.13.7 is below the pubspec floor (^3.14.0); pub get fails '
              'before the job starts (issue #382).',
        );
      });
    });
  }

  test('nightly.yml runs the zuraffa_mutation_test engine', () {
    final source = workflow('nightly.yml');
    expect(
      RegExp(r'dart run mutation_test\b').hasMatch(source),
      isFalse,
      reason: 'The maintained engine is the zuraffa_mutation_test fork.',
    );
    expect(
      source,
      contains('dart run zuraffa_mutation_test'),
      reason:
          'The nightly sweep must invoke the engine the mutation gate '
          'supports (issue #382).',
    );
  });

  test('mutation.yml pins the reviewed reusable workflow', () {
    final source = workflow('mutation.yml');
    final pin = RegExp(
      r'zuraffa_mutation_gate/\.github/workflows/reusable-mutation\.yml@([0-9a-f]{40})',
    ).firstMatch(source);
    expect(
      pin,
      isNotNull,
      reason:
          'The reusable workflow is pinned to a full 40-hex commit SHA so a '
          'moving branch cannot change the gate under us.',
    );
    expect(
      pin!.group(1),
      expectedMutationGatePin,
      reason:
          'A pin change must be deliberate: update mutation.yml and this '
          'expectation together (the old pin predated Flutter '
          'auto-detection and the zuraffa_mutation_test engine).',
    );
    expect(
      source,
      contains('statuses: write'),
      reason:
          'The pinned gate requests `statuses: write` for its aggregate '
          'certification job; a caller that does not grant it fails at '
          'startup with no jobs at all (the run is a startup_failure).',
    );
  });

  test('the mutation engine is a declared dev dependency', () {
    final pubspec = File('${repositoryRoot().path}/pubspec.yaml')
        .readAsStringSync();
    expect(
      pubspec,
      matches(RegExp(r'^\s+zuraffa_mutation_test:', multiLine: true)),
      reason:
          'Both workflows invoke `dart run zuraffa_mutation_test`; an '
          'undeclared package exits 255 before a single mutant runs '
          '(issue #382).',
    );
  });
}
