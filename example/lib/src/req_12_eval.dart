/// REQ-12 — Eval Adapter Seam (`eval`)
/// (EXAMPLE_PLAN.md §4, group `eval`: 8 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req12Title = 'Eval Adapter Seam';

/// A delegate that rejects a cassette, as a corrupt pi-evals cassette would.
final class _CassetteDelegate implements EvalDelegate {
  @override
  Future<List<EvalCaseResult>> run(EvalSuite suite, {String? cassette}) async {
    if (cassette != null) {
      throw CassetteException('cassette "$cassette" is corrupt');
    }
    return const [];
  }
}

List<String> _evalOutcomes(InMemoryAgentTelemetryPort telemetry) => [
  for (final event in telemetry.events)
    if (event.name == EvalAdapter.eventName)
      event.attributes['outcome'] as String,
];

Future<void> runReq12() async {
  checkEquals('agent.eval', EvalAdapter.eventName, 'event name');
  final telemetry = InMemoryAgentTelemetryPort();
  final adapter = EvalAdapter(
    delegate: InMemoryEvalDelegate(
      results: const [
        EvalCaseResult(
          caseName: 'greets',
          passed: true,
          transcriptRef: 'ref-1',
        ),
        EvalCaseResult(caseName: 'refuses', passed: false),
      ],
    ),
    telemetry: telemetry,
  );

  // A run aggregates the delegate's cases into per-case reports.
  final run = await adapter.run(const EvalSuite('smoke'));
  checkEquals(2, run.reports.length, 'one report per case');
  checkEquals(
    const ['pass', 'fail'],
    run.reports.map((report) => report.outcome).toList(),
    'outcomes',
  );
  checkEquals(
    const ['greets', 'refuses'],
    run.reports.map((report) => report.caseName).toList(),
    'case names',
  );
  checkEquals('smoke', run.reports.first.suite, 'suite');
  checkEquals('ref-1', run.reports.first.redactedTranscript, 'transcript ref');
  check(
    run.reports.last.redactedTranscript == null,
    'a case without a transcript carries none',
  );
  check(
    run.reports.every((report) => report.id.startsWith('eval-smoke-')),
    'report ids are suite-scoped',
  );
  checkEquals(
    const ['pass', 'fail'],
    _evalOutcomes(telemetry),
    'each case tapped telemetry',
  );

  // Battle-test probe: an empty result set is an empty run, not an error.
  final empty = await EvalAdapter(
    delegate: InMemoryEvalDelegate(results: const []),
    telemetry: telemetry,
  ).run(const EvalSuite('empty'));
  check(empty.reports.isEmpty, 'no cases, no reports');
  checkEquals(2, _evalOutcomes(telemetry).length, 'no phantom taps');

  // No delegate: typed EvalUnavailableException, tapped.
  final bare = EvalAdapter(delegate: null, telemetry: telemetry);
  await expectThrows<EvalUnavailableException>(
    () => bare.run(const EvalSuite('s')),
    textContains: 'pi-evals is unavailable',
    because: 'no delegate',
  );
  checkEquals('evalUnavailable', _evalOutcomes(telemetry).last, 'tapped');

  // A corrupt cassette rethrows the typed CassetteException, tapped.
  final cassette = EvalAdapter(
    delegate: _CassetteDelegate(),
    telemetry: telemetry,
  );
  await expectThrows<CassetteException>(
    () => cassette.run(const EvalSuite('s'), cassette: 'bad'),
    textContains: 'corrupt',
    because: 'cassette',
  );
  checkEquals('cassetteError', _evalOutcomes(telemetry).last, 'tapped');
  // The same delegate without a cassette runs cleanly.
  final clean = await cassette.run(const EvalSuite('s'));
  check(clean.reports.isEmpty, 'no cassette, no rejection');
}
