// The runner registry under package:test: `zci workspace all` runs `dart test
// -j 2` in every workspace package, so this gates the EXAMPLE_ONLY selection,
// one fast requirement and the CLI's exit-code contract without running the
// whole tour. The full REQ-01..20 run stays in
// `dart run bin/zuraffa_agent_example.dart` (pipeline.yml `example`).
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_agent_example/src/requirements.dart';
import 'package:zuraffa_agent_example/src/support.dart';

void main() {
  test('the registry lists REQ-01..REQ-20 in plan order', () {
    final ids = requirements().map((r) => r.id).toList();
    expect(ids, [
      for (var i = 1; i <= 20; i++) 'REQ-${i.toString().padLeft(2, '0')}',
    ]);
    expect(ids.toSet().length, ids.length);
    for (final requirement in requirements()) {
      expect(
        requirement.title,
        isNotEmpty,
        reason: '${requirement.id} needs its EXAMPLE_PLAN.md title',
      );
    }
  });

  test('EXAMPLE_ONLY parses comma-separated ids and drops blanks', () {
    expect(parseExampleOnly(null), isNull);
    expect(parseExampleOnly(''), isEmpty);
    expect(parseExampleOnly(' REQ-03, REQ-20 ,'), {'REQ-03', 'REQ-20'});
  });

  test('the selection narrows to the listed ids and keeps plan order', () {
    final selected = selectRequirements(requirements(), {'REQ-20', 'REQ-03'});
    expect(selected.map((r) => r.id), ['REQ-03', 'REQ-20']);
    expect(selectRequirements(requirements(), null).length, 20);
  });

  test('a filter that matches nothing is a usage error', () {
    expect(
      () => selectRequirements(requirements(), {'REQ-99'}),
      throwsA(isA<CheckFailure>()),
    );
  });

  test('REQ-01 runs green under package:test as well', () async {
    await requirements().first.run();
  });

  test('the CLI exits non-zero when EXAMPLE_ONLY matches nothing', () async {
    final result = await Process.run(
      'dart',
      ['run', 'bin/zuraffa_agent_example.dart'],
      environment: {...Platform.environment, 'EXAMPLE_ONLY': 'REQ-99'},
    );
    expect(result.exitCode, 1, reason: '${result.stderr}');
    expect(result.stderr, contains('EXAMPLE_ONLY matched no requirement'));
    expect(result.stdout, isNot(contains('ALL CHECKS PASSED')));
  });

  test(
    'the CLI runs the narrowed selection and reports ALL CHECKS PASSED',
    () async {
      final result = await Process.run(
        'dart',
        ['run', 'bin/zuraffa_agent_example.dart'],
        environment: {...Platform.environment, 'EXAMPLE_ONLY': 'REQ-01'},
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(result.stdout, contains('[PASS] REQ-01: DI Registration'));
      expect(result.stdout, contains('ALL CHECKS PASSED'));
    },
  );
}
