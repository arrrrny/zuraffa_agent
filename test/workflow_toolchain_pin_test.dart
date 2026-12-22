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

/// The `subosito/flutter-action` commit `.github/workflows/ci.yml` pins
/// (v2.24.0).
const String flutterAction =
    'subosito/flutter-action@65e5822761c45b7f5db6a348c78e39e77e3ff2dc';

/// The Flutter version the fleet pins.
const String flutterVersion = '3.50.1';

/// The `zuraffa_mutation_gate` pin that predates Flutter auto-detection
/// (gate #44/#47) and the `zuraffa_mutation_test` rename (#66).
const String staleMutationGatePin = 'dada4ec42adf05735601bfaa20c36132e92df1df';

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

void main() {
  for (final name in ['nightly.yml', 'dependency-freshness.yml']) {
    group(name, () {
      test('sets up the pinned Flutter toolchain, not a stale Dart SDK', () {
        final source = workflow(name);
        expect(
          source,
          contains(flutterAction),
          reason:
              'The job must install the toolchain the tree is pinned to '
              '(.github/workflows/ci.yml), so `dart pub get` resolves the '
              '`sdk: ^3.14.0` / `flutter: >=3.47.0` constraints.',
        );
        expect(
          source,
          contains('flutter-version: "$flutterVersion"'),
          reason:
              'Every workflow pins the same Flutter version ($flutterVersion).',
        );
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

  test('mutation.yml does not pin the pre-Flutter reusable workflow', () {
    final source = workflow('mutation.yml');
    expect(
      source,
      isNot(contains(staleMutationGatePin)),
      reason:
          'That pin predates Flutter auto-detection and the '
          'zuraffa_mutation_test rename (issue #382).',
    );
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
  });
}
