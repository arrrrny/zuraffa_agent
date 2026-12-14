# Agent workspace visual verification (ZAG-020, issue #224)

This is the recorded evidence for the dynamic agent workspace
(`lib/src/presentation/dynamic_ui/agent_workspace_screen.json`) driven
through the real `zuraffa_ui` v8 renderer. It states exactly what was run and
what was not: a mock-only or import/compile check is not visual verification,
and an unrun host check is listed here rather than implied.

## How to reproduce

```bash
cd packages/zuraffa_agent_workspace
flutter pub get
flutter test --concurrency=1
```

The suite is `test/agent_workspace_visual_test.dart` (17 tests) plus the
pre-existing `test/agent_workspace_contract_test.dart` (7 tests). Every test
uses the committed document through `UiScreenBoundaryParser` and
`UiScreenRenderer`; the contract-id testing surface emits `ZFA_VERIFY_V1`
receipts for each interaction and assertion.

Measured on this headless Linux host (`Linux 6.12`, Flutter 3.50.1, Dart from
that SDK).

## Checks that ran

| Check | Where | Evidence |
|---|---|---|
| Full workspace renders on desktop 1280x800@1x and mobile 390x844@3x | `rendering matrix` | every contract id `expectContractVisible`, cost label `1.25`, streamed text present |
| Token burst before/during/after | `rendering matrix` | 11 successive `expectContractText` receipts, final `Hello world` |
| Approval card renders and dispatches approve/reject | `rendering matrix` | tap receipts for `agent.tool.approve_btn` / `agent.tool.reject_btn` |
| Browser slot renders | `rendering matrix` | `agent.browser.slot` visible (host placeholder; no native browser) |
| Missing binding degrades and recovers | `rendering matrix` | entity removed → no exception; re-upserted at `2.5` → label `2.5` |
| Button semantics (label, `isButton`, tap action) | `accessibility` | semantics tree walk |
| Keyboard focus and Enter activation | `accessibility` | approve button focused, Enter dispatches `agent.tool.approve` |
| Every primary control is focusable in document order | `accessibility` | approve, reject, prompt input, send |
| Large text 1.5x on a phone viewport | `accessibility` | every contract id renders, no exception |
| Large text 2x records the phone and wide-layout overflows | `accessibility` | `A11Y_FINDING_V1` (below) |
| RTL direction | `localization` | `Directionality.of(renderer) == rtl`, every contract id renders |
| Unicode/localized strings | `localization` | Arabic, Japanese, Turkish, Hebrew round-trip; prompt dispatch keeps `こんにちは` |
| 100 high-frequency patches rebuild exactly one bound leaf each | `streaming budget` | `debugOnRebuildDirtyWidget`: 100 patches → 100 `ZfaBoundBuilder` rebuilds, one per patch |
| Frame budget under 100 patches | `streaming budget` | `FRAME_BUDGET_V1` (below) |
| Second `SocketZfaLink` replica renders the same workspace | `multi-client` | two links over real loopback sockets, broadcast patch renders on both, reconnect snapshot re-syncs replica B, next broadcast re-syncs both |

Frame budget from this run (wall clock around `tester.pump`, build + layout +
paint in the test harness; it varies per run):

```
FRAME_BUDGET_V1: {"host":"flutter-test (headless, no raster thread)","samples":100,"p50_ms":2.748,"p95_ms":4.364,"max_ms":6.489,"budget_ms":16.67}
```

The old "zero dropped frames" claim was unmeasurable here: the automated
test binding has no raster thread and emits no `FrameTiming`. This records a
wall-clock p95 instead; the printed figure is the measurement, and the
assertion is only a host-load sanity bound (`p95 < 50 ms`) so a GC or
scheduler spike on a shared runner cannot fail a correct implementation.

## Findings (measured, not fixed)

- **2x text overflows the phone approval row.** At 390 width and 2x text,
  `agent.tool.approval_actions` overflows 72 px horizontally:

  ```
  A11Y_FINDING_V1: {"host":"mobile 390x4000 @2.0x","widget":"agent.tool.approval_actions","measured":"A RenderFlex overflowed by 72 pixels on the right."}
  ```

- **2x text overflows the prompt bar on wide layouts.** The responsive
  scaffold maps `bottomBar` onto the 96 px navigation rail when the width is
  not compact, so the prompt bar overflows 48 px at 2x on 1280 width. The
  `large text (2x) records the wide-layout overflow` test reproduces it:

  ```
  A11Y_FINDING_V1: {"host":"desktop 1280x800 @2.0x","widget":"prompt bar (bottomBar on rail)","measured":"A RenderFlex overflowed by 48 pixels on the right."}
  ```

  Fixing either needs a layout container the current document cannot express
  (a wrapping/scroll row) and a regenerated contract-id registry, or row
  wrapping in `zuraffa_ui`; neither is available in this checkout. Both 2x
  cases are kept as explicit characterization tests that record the measured
  number without locking the defect in: they pass once the overflow is fixed.

## Checks that did NOT run (recorded explicitly)

- Physical desktop or mobile device rendering (no device or emulator on this
  host).
- A real screen reader (VoiceOver, TalkBack, NVDA); only the Flutter
  semantics tree was inspected.
- Device raster timings and real dropped-frame counts (no raster thread in
  the headless test binding).
- Native `zuraffa.browser` slot content (the slot renders its host
  placeholder; embedding a real browser needs a host app).
- Golden-image comparison (no golden files are committed, and the pixel
  output of this renderer on this host was not compared to a reference).
- Localization bundles (the document carries static English labels);
  directionality and unicode text were verified, translated strings were not.
- Session-lock and daemon authentication over the socket from this Flutter
  host: the daemon lives in the pure-Dart root package and cannot be imported
  here (zorphy line conflict). They are covered by
  `test/cli/zfa_agent_cli_test.dart`:
  - `a locked session exits 4`
  - `the session lock refuses a second daemon`
  - `a concurrent acquire of the same session in one process is refused`
  - `a wrong token is refused`
  - `logs never contain the daemon token`
  - `a client reconnects with the same id and keeps receiving`
