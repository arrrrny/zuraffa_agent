import 'dart:convert';

import 'package:test/test.dart';

import '../../tool/summarize_test_json.dart';

/// One event per line, exactly as `dart test --file-reporter json:<path>`
/// writes them (trimmed to the fields the summary reads).
const _report = '''
{"protocolVersion":"0.1.2","runnerVersion":"1.34.0","type":"start"}
{"suite":{"id":0,"path":"test/e2e/subq_llm_e2e_test.dart"},"type":"suite"}
{"test":{"id":1,"name":"loading test/e2e/subq_llm_e2e_test.dart","suiteID":0},"type":"testStart"}
{"testID":1,"result":"success","skipped":false,"hidden":true,"type":"testDone"}
{"test":{"id":2,"name":"a text turn answers","suiteID":0},"type":"testStart"}
{"testID":2,"result":"success","skipped":false,"hidden":false,"type":"testDone"}
{"test":{"id":3,"name":"a skipped turn","suiteID":0},"type":"testStart"}
{"testID":3,"result":"success","skipped":true,"hidden":false,"type":"testDone"}
{"suite":{"id":1,"path":"test/e2e/subq_runtime_e2e_test.dart"},"type":"suite"}
{"test":{"id":4,"name":"runtime opens","suiteID":1},"type":"testStart"}
{"testID":4,"result":"failure","skipped":false,"hidden":false,"type":"testDone"}
{"test":{"id":5,"name":"daemon attaches","suiteID":1},"type":"testStart"}
{"testID":5,"result":"error","skipped":false,"hidden":false,"type":"testDone"}
{"success":false,"type":"done"}
''';

void main() {
  group('summarizeTestJsonLines', () {
    test('counts passed, skipped and failed per suite', () {
      final outcomes = summarizeTestJsonLines(
        const LineSplitter().convert(_report),
      );

      expect(outcomes.keys, [
        'test/e2e/subq_llm_e2e_test.dart',
        'test/e2e/subq_runtime_e2e_test.dart',
      ]);
      final llm = outcomes['test/e2e/subq_llm_e2e_test.dart']!;
      expect([llm.passed, llm.skipped, llm.failed], [1, 1, 0]);
      final runtime = outcomes['test/e2e/subq_runtime_e2e_test.dart']!;
      expect([runtime.passed, runtime.skipped, runtime.failed], [0, 0, 2]);
    });

    test('ignores hidden loader tests and malformed lines', () {
      final outcomes = summarizeTestJsonLines([
        'not json',
        '{"suite":{"id":0,"path":"test/e2e/x_test.dart"},"type":"suite"}',
        '{"test":{"id":1,"name":"loading","suiteID":0},"type":"testStart"}',
        '{"testID":1,"result":"success","skipped":false,"hidden":true,"type":"testDone"}',
        '{"test":{"id":2,"name":"a real test","suiteID":0},"type":"testStart"}',
        '{"testID":2,"result":"success","skipped":false,"hidden":false,"type":"testDone"}',
      ]);

      expect(outcomes['test/e2e/x_test.dart']!.passed, 1);
    });

    test('an empty report has no suites', () {
      expect(summarizeTestJsonLines(const []), isEmpty);
    });
  });

  group('renderSummary', () {
    test('renders a per-suite table with totals and the verdict', () {
      final rendered = renderSummary({
        'test/e2e/b_test.dart': SuiteOutcome('test/e2e/b_test.dart')
          ..passed = 2,
        'test/e2e/a_test.dart': SuiteOutcome('test/e2e/a_test.dart')
          ..skipped = 1
          ..failed = 1,
      });

      expect(rendered, contains('| suite | passed | skipped | failed |'));
      expect(rendered, contains('| test/e2e/a_test.dart | 0 | 1 | 1 |'));
      expect(rendered, contains('| test/e2e/b_test.dart | 2 | 0 | 0 |'));
      expect(rendered, contains('| total | 2 | 1 | 1 |'));
      expect(rendered, contains('verdict: failed'));
    });

    test('renders the all-skipped and empty cases distinctly', () {
      final skipped = renderSummary({
        'test/e2e/a_test.dart': SuiteOutcome('test/e2e/a_test.dart')
          ..skipped = 3,
      });
      expect(skipped, contains('verdict: passed (all skipped)'));

      expect(renderSummary({}), contains('no test events were recorded'));
    });
  });
}
