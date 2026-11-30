The `zuraffa_agent` package deliberately ships **no evaluation engine of its own**. Instead, it exposes a thin delegation layer — `EvalAdapter` — that hands suite execution and cassette replay to **pi-evals** and records one Zuraffa `AgentEvaluationReport` row per case on top, through the host's telemetry port. This page explains that boundary: what the wrapper owns, what pi-evals owns, how a run flows through the adapter, and how the contract tests keep both sides honest. The entire shipped surface is four files — the adapter, its report entity, the package export, and the contract test — which is the clearest possible expression of the wrapper-over-pi philosophy.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L10), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L71-L72)

## The Delegation Thesis: One Eval Engine, Two-Layer Reporting

The architecture rests on a single rule from the governance-over-pi specification: **eval/cassette support MUST use pi-evals plus Zuraffa reporting, and the package MUST NOT ship a parallel transcript, cassette store, or eval engine**. pi-evals owns the hard parts — cassette storage, deterministic replay, case execution, and pass/fail evaluation — while the wrapper contributes only a reporting layer that is already fluent in Zuraffa's governance and observability model. This mirrors the MCP delegation pattern exactly: a typed delegate interface, a typed "unavailable" failure when the delegate is absent, and zero fallback machinery. The spec's User Story 4 frames the motivation pragmatically: result discipline and eval parity keep the wrapper small and let existing Zuraffa eval/cassette assets survive the migration.

Sources: [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L260-L265), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L147-L172), [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L5-L7)

The following diagram shows the delegation topology. Read it left-to-right: the host constructs the adapter; the adapter fans out to two sinks — pi-evals for replay, and the telemetry port for report rows. No arrow crosses from the wrapper into cassette storage directly.

```mermaid
flowchart LR
    subgraph Host["Host application"]
        H[composes adapter]
    end
    subgraph Wrapper["zuraffa_agent (wrapper)"]
        EA[EvalAdapter]
        ER[AgentEvaluationReport rows]
        TP[AgentTelemetryPort]
    end
    subgraph PIE["pi-evals (delegate)"]
        ED[EvalDelegate]
        CS[(Cassette store)]
        RP[Replay + pass/fail]
    end
    H -->|constructs| EA
    EA -->|"run(suite, cassette)"| ED
    ED --> CS
    ED --> RP
    RP -->|"List&lt;EvalCaseResult&gt;"| EA
    EA --> ER
    EA -->|"agent.eval events"| TP
```

Sources: [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L37-L47), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L73-L86)

## The Delegation Seam: EvalDelegate and Its Shaped Types

The seam is a four-type vocabulary. An **`EvalSuite`** is just a named suite; **`EvalCaseResult`** is one case outcome carrying a `passed` flag and an optional `transcriptRef` documented as *a redacted replay-transcript reference — never a raw payload*; **`EvalRunResult`** aggregates the Zuraffa report rows the adapter produces; and **`EvalDelegate`** is the single abstract method pi-evals must satisfy: `Future<List<EvalCaseResult>> run(EvalSuite suite, {String? cassette})`. The `cassette` parameter is optional and nullable, so a suite can run against a named cassette or against whatever the delegate considers current.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L16-L44)

Two implementations of the seam exist, and the contract explicitly requires that the same test suite pass against both **with no branching**: `InMemoryEvalDelegate` is a pure-Dart, scripted stand-in that returns a fixed result list — the "scripted pi-evals" of the contract — while the production pi-evals adapter is injected by the host. This is the FR-009/SC-009 no-branching rule, and it is what keeps the adapter honest: because the in-memory delegate flows through the identical `run` path, the wrapper's reporting behavior is provable without pi-evals being installed.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L63-L70), [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L49-L53), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L274-L276)

## Anatomy of a Run: EvalAdapter.run Step by Step

`EvalAdapter` holds two collaborators — a nullable `EvalDelegate?` and a required `AgentTelemetryPort` — and exposes one telemetry event name, `agent.eval`, under which every report row is written. The `run` method has exactly three terminal outcomes, and the flow below is the complete control path; there is no fourth branch, no silent degradation, and no retry.

```mermaid
flowchart TD
    A["run(suite, cassette)"] --> B{"delegate present?"}
    B -- "no" --> C["record event: outcome=evalUnavailable"]
    C --> D["throw EvalUnavailableException"]
    B -- "yes" --> E["delegate.run(suite, cassette)"]
    E --> F{"CassetteException thrown?"}
    F -- "yes" --> G["record row: case=&lt;cassette&gt;, outcome=cassetteError"]
    G --> H["rethrow CassetteException"]
    F -- "no" --> I["build AgentEvaluationReport per case"]
    I --> J["record agent.eval event per case"]
    J --> K["return EvalRunResult"]
```

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L84-L126)

The three outcomes differ precisely in what gets recorded and what the caller sees. The table below is the full behavioral contract; note that the cassette-failure path still writes a report row (with the synthetic case name `<cassette>`) before rethrowing, so a broken cassette is **recorded, never silently dropped**.

| Scenario | Telemetry / report written | Caller observes |
|---|---|---|
| Delegate present, cases replayed | One `AgentEvaluationReport` + one `agent.eval` event per case (`suite`, `case`, `outcome`, `redactedTranscript`) | `EvalRunResult` with all rows |
| Delegate absent (`null`) | Single `agent.eval` event with `outcome: evalUnavailable` | `EvalUnavailableException` |
| Delegate throws `CassetteException` | One row/event with case `<cassette>`, `outcome: cassetteError` | `CassetteException` rethrown |

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L86-L104), [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L24-L35)

On the success path, the adapter materializes one entity per case with a deterministic id scheme — `eval-<suite>-<seq>` with a zero-based sequence — a UTC timestamp, the suite and case names, `outcome` as the string `pass` or `fail`, and the case's `transcriptRef` stored as `redactedTranscript`. Each row is then mirrored to telemetry through the private `_record` helper, which spreads the optional reference into the event attributes only when present. The two failure outcomes are expressed as **typed exceptions** — `EvalUnavailableException` and `CassetteException` — rather than return codes, so hosts can `catch` on type and never parse strings.

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L106-L140), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L47-L60)

## The Report Row: AgentEvaluationReport

The reporting artifact is a **Zorphy-generated entity** (`@Zorphy(generateJson: true, generateCompareTo: true)`) with five fields: `id`, `at` (UTC), `suite`, `caseName`, `outcome`, and a nullable `redactedTranscript`. Its doc comment states the invariant that governs the whole feature: it carries **references only** — the transcript field is a redacted replay reference, never a raw payload (FR-005, SC-007). The spec's data model phrases the same validation as "no raw payloads; references only."

Sources: [agent_evaluation_report.dart](lib/src/governance/entities/agent_evaluation_report.dart#L9-L22), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L56-L63)

| Field | Type | Role |
|---|---|---|
| `id` | `String` | Deterministic row id: `eval-<suite>-<seq>` |
| `at` | `DateTime` | UTC creation timestamp |
| `suite` | `String` | Suite name passed to `run` |
| `caseName` | `String` | Case name, or `<cassette>` on replay failure |
| `outcome` | `String` | `pass`, `fail`, or `cassetteError` |
| `redactedTranscript` | `String?` | Redacted replay-transcript reference; never raw bytes |

Sources: [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L106-L117), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L56-L63)

## Telemetry Plumbing and the References-Only Guarantee

Reports reach the host exclusively through `AgentTelemetryPort` — the same host-injection port used for spans and errors — so eval reporting requires no new host wiring beyond what governance and audit already need. The port ships with `InMemoryAgentTelemetryPort`, a pure-Dart collector that the contract tests use to assert on recorded events; production hosts implement the port against their own backend. The references-only guarantee is enforced structurally: the delegate's `EvalCaseResult.transcriptRef` is already redacted by contract, the adapter copies it verbatim into `redactedTranscript`, and no code path in the adapter ever materializes a raw transcript — redaction of secret-like payloads inside the wider telemetry stream is the separate concern of the secret scrubber.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L17-L45), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L22-L33), [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L37-L41)

## What Stays in the Wrapper vs. What Delegates to pi-evals

The contract draws the ownership line explicitly, and the table below is the authoritative split. Anything not in the left column does not exist in this package — there is no cassette reader, no replay comparator, and no pass@k scorer in `lib/`.

| Stays in `zuraffa_agent` | Delegates to pi-evals |
|---|---|
| `AgentEvaluationReport` row recording (suite, case, outcome, ref) | Cassette storage and replay |
| Redaction of the replay transcript reference (FR-005) | Case execution and pass/fail evaluation |
| Default-deny governance applied to any tool calls during replay | Transcript recording |

Sources: [eval-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/eval-adapter.md#L37-L47), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L381-L383)

A note from the codebase's archaeology explains why this surface is so small. Earlier specs in this repository — the golden-mission eval harness, recorded LLM/tool traffic, replay diffs, pass@k gating, and sealed graders — designed a **standalone evaluation engine** with its own cassette types and CLI surface. The wrapper-over-pi architecture superseded that design: pi-evals now owns replay, and the shipped package retains only the 141-line adapter plus its report entity. The old specs remain in `specs/` as design history, not as descriptions of shipped code.

Sources: [spec.md](specs/006-eval-harness-golden/spec.md#L1-L30), [spec.md](specs/059-recorded_traffic/spec.md#L1-L12), [spec.md](specs/085-eval-suite-health/spec.md#L1-L12), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L10)

## Proving the Contract: The Test Suite

`test/eval/eval_adapter_test.dart` contains exactly three tests, one per terminal outcome, and together they operationalize FR-009/SC-009. The success test wires an `InMemoryEvalDelegate` with two scripted cases (one pass, one fail) and asserts two report rows plus two `agent.eval` events carrying the suite name. The absence test constructs the adapter with `delegate: null` and asserts both the typed exception and an `evalUnavailable` telemetry event. The failure test injects a delegate that throws `CassetteException` and asserts the typed rethrow plus a `cassetteError` event — proving the case is recorded, not dropped. Because the production pi-evals delegate implements the same `EvalDelegate` interface, it must pass this identical suite with no per-adapter branching.

Sources: [eval_adapter_test.dart](test/eval/eval_adapter_test.dart#L12-L69), [eval_adapter_test.dart](test/eval/eval_adapter_test.dart#L73-L77)

## Wiring the Adapter in a Host

`EvalAdapter` is **not** registered in the package module or DI registrar — it is absent from both the module and the registrar, unlike the runtime facade and governance services. That is intentional: eval is a host-composed capability, constructed directly with the host's chosen delegate and telemetry port. The minimal wiring, lifted from the contract test, is a constructor call plus one `run`:

```dart
final adapter = EvalAdapter(
  delegate: InMemoryEvalDelegate( // swap for the pi-evals adapter in production
    results: const [
      EvalCaseResult(caseName: 'c1', passed: true, transcriptRef: 'ref-1'),
    ],
  ),
  telemetry: telemetry, // any AgentTelemetryPort implementation
);
final run = await adapter.run(const EvalSuite('suite-a'), cassette: 'my-cassette');
```

Sources: [eval_adapter_test.dart](test/eval/eval_adapter_test.dart#L13-L31), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L73-L86)

## Where to Go Next

The eval adapter is one of three delegation seams in the package; the MCP adapter follows the identical delegate-or-fail pattern and is documented in [MCP Tool Delegation via pi-mcp](16-mcp-tool-delegation-via-pi-mcp). Because report rows flow through `AgentTelemetryPort` and transcripts must stay redacted, the surrounding observability machinery is covered in [Audit Trails and Telemetry Recording](15-audit-trails-and-telemetry-recording) and [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction); the default-deny governance that guards any tool calls made during replay is explained in [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). To understand how the ports the adapter depends on are injected, read [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root), and for how the contract tests fit the wider quality strategy, see [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails).