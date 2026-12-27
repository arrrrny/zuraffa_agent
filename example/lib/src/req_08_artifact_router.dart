/// REQ-08 — Artifact Router (`artifacts`)
/// (EXAMPLE_PLAN.md §4, group `artifacts`: 6 symbols).
library;

import 'package:zuraffa_agent/zuraffa_agent.dart';

import 'support.dart';

const req08Title = 'Artifact Router';

Future<void> runReq08() async {
  final port = InMemoryAgentArtifactPort();
  final router = ArtifactRouter(port: port, threshold: 4);

  // Small payload stays inline and never touches the port.
  final small = await router.route('read', [1, 2, 3]);
  check(small is InlineArtifact, 'a small payload is inline');
  checkEquals([1, 2, 3], (small as InlineArtifact).bytes, 'inline bytes');
  check(await port.resolve('artifact-0') == null, 'nothing was stored');

  // Battle-test probe: exactly at the threshold is still inline.
  final atLimit = await router.route('read', [1, 2, 3, 4]);
  check(atLimit is InlineArtifact, 'limit bytes stay inline');

  // One byte over: the port stores it and the outcome carries a ref.
  final over = await router.route('bash', [1, 2, 3, 4, 5]);
  check(over is ArtifactRefOutcome, 'limit + 1 byte is routed to the port');
  final ref = (over as ArtifactRefOutcome).ref;
  checkEquals('artifact-0', ref.id, 'ref id');
  checkEquals('oversized-result', ref.kind, 'ref kind');
  checkEquals(5, ref.byteSize, 'ref size');
  check(ref.summary.contains('bash'), 'the summary names the tool');
  check(ref.summary.contains('5'), 'the summary names the size');
  checkEquals([1, 2, 3, 4, 5], await port.resolve(ref.id), 'payload intact');

  // No port: the outcome reports the withheld size instead of truncating.
  final noPort = ArtifactRouter(port: null, threshold: 4);
  final withheld = await noPort.route('bash', [1, 2, 3, 4, 5]);
  check(withheld is MissingArtifactPortOutcome, 'no port, typed outcome');
  checkEquals(
    5,
    (withheld as MissingArtifactPortOutcome).byteSize,
    'the withheld size is reported, never dropped',
  );
  final stillInline = await noPort.route('read', [1, 2]);
  check(stillInline is InlineArtifact, 'small payloads need no port');

  // `AgentArtifactRef` is a plain value with all four fields.
  const direct = AgentArtifactRef(
    id: 'a',
    kind: 'k',
    byteSize: 1,
    summary: 's',
  );
  checkEquals('a', direct.id, 'AgentArtifactRef.id');
  checkEquals('k', direct.kind, 'AgentArtifactRef.kind');
  checkEquals(1, direct.byteSize, 'AgentArtifactRef.byteSize');
  checkEquals('s', direct.summary, 'AgentArtifactRef.summary');
}
