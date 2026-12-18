/// Summarizes the JSON-lines report written by
/// `dart test --file-reporter json:<path>` into a per-suite table.
///
/// The nightly integration job runs `dart test -P integration` with the
/// expanded console reporter (the human log) plus this file reporter (the
/// machine record), then appends this summary to `integration-tests.log` so
/// the uploaded artifact tells skipped, passed and failed apart per e2e file
/// (issue #313).
///
/// Usage: `dart run tool/summarize_test_json.dart integration-tests.json`
/// (no argument reads the report from stdin).
library;

import 'dart:convert';
import 'dart:io';

/// The counted outcomes of one test suite (one test file).
class SuiteOutcome {
  /// Creates the counters for the suite at [path].
  SuiteOutcome(this.path);

  /// The suite's file path as the runner reported it.
  final String path;

  /// Tests that ran and passed.
  int passed = 0;

  /// Tests the runner skipped (their `skip` reason is in the log).
  int skipped = 0;

  /// Tests that failed, timed out or errored.
  int failed = 0;

  /// Whether every recorded test of this suite was skipped.
  bool get allSkipped => passed == 0 && failed == 0 && skipped > 0;
}

/// Folds the JSON report [lines] into one [SuiteOutcome] per suite path,
/// ordered by path.
///
/// Unknown event types, hidden loader tests (the synthetic
/// `loading <file>` entries) and malformed lines are ignored, so a report
/// truncated by a crashed runner still summarizes what did happen.
Map<String, SuiteOutcome> summarizeTestJsonLines(Iterable<String> lines) {
  final suitePaths = <int, String>{};
  final testSuites = <int, int>{};
  final outcomes = <String, SuiteOutcome>{};

  for (final line in lines) {
    if (line.trim().isEmpty) continue;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (decoded is! Map<String, dynamic>) continue;

    switch (decoded['type']) {
      case 'suite':
        final suite = decoded['suite'];
        if (suite is Map) {
          final id = suite['id'];
          final path = suite['path'];
          if (id is int && path is String) suitePaths[id] = path;
        }
      case 'testStart':
        final test = decoded['test'];
        if (test is Map) {
          final id = test['id'];
          final suiteID = test['suiteID'];
          if (id is int && suiteID is int) testSuites[id] = suiteID;
        }
      case 'testDone':
        if (decoded['hidden'] == true) continue;
        final path = suitePaths[testSuites[decoded['testID']]];
        if (path == null) continue;
        final outcome = outcomes.putIfAbsent(path, () => SuiteOutcome(path));
        if (decoded['skipped'] == true) {
          outcome.skipped++;
        } else if (decoded['result'] == 'success') {
          outcome.passed++;
        } else {
          // `failure` (an expectation) and `error` (a crash/timeout) both
          // mean the suite did not pass.
          outcome.failed++;
        }
    }
  }

  return Map.fromEntries(
    outcomes.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
}

/// Renders [outcomes] as the markdown block appended to the CI log.
String renderSummary(Map<String, SuiteOutcome> outcomes) {
  if (outcomes.isEmpty) {
    return '## Integration test summary\n\nno test events were recorded';
  }

  var passed = 0;
  var skipped = 0;
  var failed = 0;
  final rows = StringBuffer()
    ..writeln('## Integration test summary')
    ..writeln()
    ..writeln('| suite | passed | skipped | failed |')
    ..writeln('|---|---:|---:|---:|');
  for (final outcome in outcomes.values) {
    passed += outcome.passed;
    skipped += outcome.skipped;
    failed += outcome.failed;
    rows.writeln(
      '| ${outcome.path} | ${outcome.passed} | ${outcome.skipped} | '
      '${outcome.failed} |',
    );
  }
  rows
    ..writeln('| total | $passed | $skipped | $failed |')
    ..writeln();

  final allSkipped = passed == 0 && failed == 0 && skipped > 0;
  final verdict = failed > 0
      ? 'failed'
      : allSkipped
      ? 'passed (all skipped)'
      : 'passed';
  rows.write('verdict: $verdict');
  return rows.toString();
}

/// Reads the report at `args[0]` (or stdin) and prints the summary.
Future<void> main(List<String> args) async {
  final Stream<List<int>> bytes = args.isEmpty
      ? stdin
      : File(args.first).openRead();
  final lines = await bytes
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .toList();
  stdout.writeln(renderSummary(summarizeTestJsonLines(lines)));
}
