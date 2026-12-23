/// The nightly workflow's pinned Dart SDK must satisfy the root package's
/// SDK constraint.
///
/// `nightly-verification` pins `DART_SDK` once in its top-level `env:` and
/// every job installs exactly that SDK before running
/// `dart pub get --enforce-lockfile`. A pin below the constraint
/// `pubspec.yaml` declares turns every job's `Pub get` red with
/// `version solving failed` (issue #383: the pin sat at 3.13.7 while the
/// root moved to `^3.14.0`), so the pin is asserted here instead of being
/// rediscovered by a red nightly.
library;

import 'dart:io';

import 'package:test/test.dart';

/// A parsed `major.minor.patch` version.
class _Version implements Comparable<_Version> {
  const _Version(this.major, this.minor, this.patch);

  factory _Version.parse(String text) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(text.trim());
    expect(
      match,
      isNotNull,
      reason: '"$text" is not a major.minor.patch version',
    );
    final parts = [
      match!.group(1)!,
      match.group(2)!,
      match.group(3)!,
    ].map(int.parse).toList();
    return _Version(parts[0], parts[1], parts[2]);
  }

  final int major;
  final int minor;
  final int patch;

  @override
  int compareTo(_Version other) {
    for (final pair in [
      (major, other.major),
      (minor, other.minor),
      (patch, other.patch),
    ]) {
      final comparison = pair.$1.compareTo(pair.$2);
      if (comparison != 0) return comparison;
    }
    return 0;
  }

  @override
  String toString() => '$major.$minor.$patch';
}

/// The half-open range a caret constraint allows.
class _CaretRange {
  const _CaretRange(this.lower, this.upperExclusive);

  final _Version lower;
  final _Version upperExclusive;

  bool allows(_Version version) =>
      version.compareTo(lower) >= 0 && version.compareTo(upperExclusive) < 0;
}

/// The `environment.sdk` constraint declared by the root `pubspec.yaml`.
String _rootSdkConstraint() {
  var inEnvironment = false;
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    if (!line.startsWith(' ')) {
      if (trimmed == 'environment:') {
        inEnvironment = true;
      } else if (inEnvironment) {
        break; // left the environment block
      }
      continue;
    }
    if (!inEnvironment) continue;
    final match = RegExp(r'^\s+sdk:\s*(\S+)\s*$').firstMatch(line);
    if (match != null) return match.group(1)!;
  }
  fail('pubspec.yaml declares no environment.sdk constraint');
}

/// Parses a caret constraint (`^x.y.z`); anything else must update this test.
_CaretRange _parseCaret(String constraint) {
  expect(
    constraint,
    startsWith('^'),
    reason:
        'only a caret SDK constraint is understood; update this test for '
        '"$constraint" instead of dropping the guard',
  );
  final lower = _Version.parse(constraint.substring(1));
  // Dart's caret rule: the upper bound is the next major, except that a 0.x
  // constraint narrows to the next minor (0.0.x: the next patch).
  final _Version upper;
  if (lower.major > 0) {
    upper = _Version(lower.major + 1, 0, 0);
  } else if (lower.minor > 0) {
    upper = _Version(0, lower.minor + 1, 0);
  } else {
    upper = _Version(0, 0, lower.patch + 1);
  }
  return _CaretRange(lower, upper);
}

/// Every `DART_SDK` pin in the nightly workflow.
List<String> _nightlySdkPins() {
  final file = File('.github/workflows/nightly.yml');
  expect(
    file.existsSync(),
    isTrue,
    reason: 'nightly.yml is the workflow this guard pins',
  );
  return [
    for (final line in file.readAsLinesSync())
      if (RegExp(r'''^\s*DART_SDK:\s*['"]?([^'"\s]+)['"]?\s*$''')
              .firstMatch(line)
          case final match?)
        match.group(1)!,
  ];
}

void main() {
  test('nightly-verification pins a Dart SDK inside the root constraint', () {
    final constraint = _rootSdkConstraint();
    final range = _parseCaret(constraint);
    final pins = _nightlySdkPins();

    expect(
      pins,
      isNotEmpty,
      reason:
          'nightly.yml pins DART_SDK; without a pin the setup-dart step has '
          'nothing to install and every job runs an arbitrary SDK',
    );
    for (final pin in pins) {
      expect(
        range.allows(_Version.parse(pin)),
        isTrue,
        reason:
            'nightly.yml pins Dart $pin, but pubspec.yaml requires '
            '$constraint. Every nightly job installs the pin and then runs '
            '`dart pub get --enforce-lockfile`, which fails version solving '
            'when the pin is outside the constraint (issue #383).',
      );
    }
  });
}
