The `EvalAdapter` is the wrapper's **entire** evaluation surface — a thin delegation seam that hands cassette storage, deterministic replay, and pass/fail scoring to **pi-evals** while recording one Zuraffa-owned `AgentEvaluationReport` row per case on top. It carries no second eval engine, no cassette store, and no transcript of its own; when pi-evals is absent it fails with a typed outcome rather than silently degrading. This page explains that delegation contract, the telemetry/report bookkeeping layered above it, and how the adapter fits the same "delegate-and-tap" pattern used elsewhere in the governance slice.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L10), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L71-L72)

## The Delegation Contract

The design rests on a single principle stated at the top of the module: **pi-evals owns the engine, the wrapper owns the reporting**. The `EvalDelegate` abstract class is the narrow surface the wrapper depends on — a single `run(EvalSuite, {cassette})` method returning a list of `EvalCaseResult`. Production adapters wrap the real pi-evals; tests substitute `InMemoryEvalDelegate`, a pure-Dart scripted implementation that returns a fixed result list. This keeps the eval path `dart:io`-free and CI-portable, honoring the portability requirement inherited from the original eval-harness spec.

The data shapes are deliberately minimal. An `EvalSuite` is just a name; an `EvalCaseResult` carries a `caseName`, a `passed` flag, and an optional `transcriptRef` that is explicitly documented as a *redacted replay-transcript reference, never a raw payload*. That reference-only discipline is the security contract: the wrapper never materializes cassette bytes or unredacted transcripts in its own memory or telemetry.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L15-L44), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L62-L70), [006-eval-harness-golden/spec.md](specs/006-eval-harness-golden/spec.md#L75-L86)

## Replay Flow and Bookkeeping

The `run` method executes a fixed sequence: guard for a missing delegate, delegate the replay, translate each case result into a report row, and emit a telemetry event per row. The following diagram traces that path, including the two typed-failure branches.

```mermaid
flowchart TD
    A["EvalAdapter.run(suite, cassette)"] --> B{"delegate == null?"}
    B -- yes --> C["record event<br/>outcome=evalUnavailable"]
    C --> D["throw EvalUnavailableException"]
    B -- no --> E["delegate.run(suite, cassette)"]
    E --> F{"throws CassetteException?"}
    F -- yes --> G["record report<br/>outcome=cassetteError"]
    G --> H["rethrow CassetteException"]
    F -- no --> I["for each EvalCaseResult"]
    I --> J["build AgentEvaluationReport<br/>outcome = pass / fail"]
    J --> K["record event<br/>agent.eval"]
    K --> I
    I --> L["return EvalRunResult(reports)"]
```

Every report row is written under the single telemetry event name `agent.eval` (exposed as `EvalAdapter.eventName`), with attributes `suite`, `case`, `outcome`, and — only when present — `redactedTranscript`. Report identifiers are deterministic per run (`eval-<suite>-<seq>`), and timestamps are captured in UTC. The aggregation returned to the caller is an `EvalRunResult` wrapping the list of `AgentEvaluationReport` rows.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L83-L141), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L16-L29)

## Outcome and Failure Semantics

The adapter distinguishes three outcomes, each with a distinct telemetry signature and control-flow consequence. This table is the complete behavioral contract a host can rely on.

| Condition | Telemetry outcome | Report row | Control flow |
|---|---|---|---|
| Delegate present, cases replayed | `pass` / `fail` per case | One `AgentEvaluationReport` per case | Returns `EvalRunResult` |
| No delegate injected (pi-evals absent) | `evalUnavailable` | None | Throws `EvalUnavailableException` |
| Delegate throws `CassetteException` | `cassetteError` | One `<cassette>` report | Rethrows `CassetteException` |

The **fail-closed** posture is the important property: a missing delegate is never treated as "zero failures." It is a typed unavailability that a host must handle, mirroring the `mcpUnavailable` contract used by the MCP delegation seam. Likewise a cassette replay failure is surfaced loudly and recorded, never swallowed into a silent pass.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L46-L60), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L86-L104), [eval_adapter_test.dart](test/eval/eval_adapter_test.dart#L40-L69)

## The Report Entity

`AgentEvaluationReport` is a Zorphy-generated governance entity (issue #205) and represents one eval/cassette outcome row. Its fields are `id`, `at`, `suite`, `caseName`, `outcome`, and `redactedTranscript`. The generated code provides JSON serialization and value comparison via the `@Zorphy` annotation, so report rows are portable across the governance/audit boundary without hand-written boilerplate. The `redactedTranscript` field is the only place a reference is stored, and the entity's own documentation reiterates that it is a redacted reference, never a raw payload.

Sources: [agent_evaluation_report.dart](lib/src/governance/entities/agent_evaluation_report.dart#L9-L22), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L45-L50)

## Relationship to the Standalone Eval Engine

An important piece of code archaeology: the current tree contains **only** `eval_adapter.dart` under `lib/src/eval` — the earlier standalone engine (`suite_gate.dart`, the `PassAtK` estimator, empirical pass^k) described in specs 006/037/061/085 has been removed. Those specs still reference `lib/src/eval/suite_gate.dart`, but that file no longer exists. This is the concrete manifestation of the migration from a standalone engine to a pi wrapper: the wrapper deliberately does not ship a second eval engine, so the scoring/gating logic now lives behind the `EvalDelegate` seam (owned by pi-evals) rather than in this package. Hosts needing pass@k gating consume it through the delegate, not through a bundled `SuiteGate`.

Sources: [085-eval-suite-health/spec.md](specs/085-eval-suite-health/spec.md#L19-L59), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L10)

## Where to Go Next

The eval adapter is one of three "delegate-and-tap" seams in the governance slice. To see the sibling pattern that shares the typed-unavailable convention, read [MCP Tool Delegation and Governance Taps](21-mcp-tool-delegation-and-governance-taps). For the telemetry port that carries every `agent.eval` event, and how secret scrubbing protects it, see [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). To understand why the standalone engine was retired in favor of delegation, continue to [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper).