This page reconstructs the single most consequential architectural transition in this repository's history: the v8.0.0 clean break that retired an independent, fully-featured agent engine and rebuilt the package as a thin Zuraffa wrapper around the `pi` runtime. It is written for developers who need to understand *why* the package no longer contains an agent loop, *what* replaced it, and *which invariants* were deliberately preserved across the rewrite. The narrative is evidence-driven: every claim traces to a spec, a source file, or a release record in the repository.

## Two Architectures in One Repository

The repository currently contains exactly one runtime, but its specs directory documents two. The **standalone engine** (v0.1 through v7.6.1) implemented missions, turns, provider calls, transcripts, compaction, and evaluation itself. The **wrapper** (v8.0.0 onward) implements none of those; it opens pi's runtime from injected configuration, composes Zuraffa capability extensions into pi's hook surfaces, and returns pi's own types. The transition was not a refactor — it was a deliberate, next-major, backward-incompatible replacement of the runtime substrate, executed as a single commit that deleted roughly ninety-nine thousand lines and added under two thousand.

```mermaid
flowchart TB
    subgraph BEFORE["Standalone Engine (v0.1 - v7.6.1)"]
        E1["MissionRunner / LlmToolLoop"]
        E2["Own LLM clients + fallback chain"]
        E3["Own session/message models + JSONL/Hive storage"]
        E4["Own compaction + episodic memory"]
        E5["Own MCP transports + eval harness"]
        E6["Own event bus + stop policies"]
    end

    subgraph AFTER["pi Wrapper (v8.0.0+)"]
        W1["ZuraffaAgent facade + AgentRuntimeFactory"]
        W2["7 host-injection ports (required, non-nullable)"]
        W3["Extension seam: ZuraffaExtension -> AgentOptions hooks"]
        W4["PiRuntimeAdapter: the only pi construction site"]
        W5["Governance / observability / artifacts / MCP / eval adapters"]
        PI["pi runtime: loop, providers, transcript, compaction, durable scheduler"]
        W1 --> W3 --> W4 --> PI
        W2 --> W1
        W5 --> W3
    end

    BEFORE ==>|"v8.0.0 clean break, issue #204"| AFTER
```

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L14-L39), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [CHANGELOG.md](CHANGELOG.md#L1-L3)

## The Standalone Engine Era

The original engine was specified as a turn-based while-loop over LLM finish reasons, with no external state machine, and it grew from there into a production agent library. Spec 002 defined the `EngineLoop` as the turn executor, a sealed `EngineEvent` hierarchy as the typed lifecycle stream, and a `StopPolicy` producing typed outcomes for max-turns, wall-clock, and repetition aborts. The engine kept assistant thinking blocks alongside tool calls across turns, supported mid-mission steering queues, and emitted every lifecycle event as an ordered, sequence-identified stream — all capabilities the model of a "complete agent runtime" demanded at the time.

Sources: [spec.md](specs/002-engine-core-loop/spec.md#L15-L29), [spec.md](specs/002-engine-core-loop/spec.md#L97-L118)

A 2026-08-27 gap analysis against the mature `dart_agent_core` library records the full breadth of what the engine eventually owned: three production LLM provider clients with streaming, retry, and multimodal content; a fallback chain with circuit breakers; LLM-based context compression; episodic memory; loop detection; a nine-point agent hooks pipeline; an event bus; a planner/TODO system; MCP transports; and an eval harness with graders and pass@k metrics. The architecture notes document the same surface from the inside: three `SessionStorage` backends (in-memory, JSONL, Hive) behind one port, schema-versioned session files with atomic migration, a structured-logging facade over `package:logging`, and a single `LlmTransport` seam carrying retry, breakers, and failover.

Sources: [GAP-ANALYSIS-dart_agent_core.md](specs/GAP-ANALYSIS-dart_agent_core.md#L6-L32), [ARCHITECTURE.md](ARCHITECTURE.md#L8-L19), [ARCHITECTURE.md](ARCHITECTURE.md#L101-L128)

| Capability area | Standalone engine evidence | v8.0.0 disposition |
|---|---|---|
| Agent loop | `EngineLoop`, `MissionRunner`, `LlmToolLoop` | Removed; pi owns it |
| Provider clients | `OpenAiCompatibleClient`, `AnthropicClient`, `GeminiClient` | Removed; pi owns provider calls |
| Transcript/session | JSONL, Hive, in-memory `SessionStorage` + schema migrations | Removed; pi `SessionStorage` injected via host port |
| Compaction | `compaction.dart` (438 lines) + heuristic/LLM compressors | Removed; pi owns compaction |
| MCP | `IoStdioMcpTransport`, `IoSseMcpTransport`, resilience | Replaced by delegation to pi-mcp |
| Eval | Suites, cassettes, graders, pass@k | Replaced by delegation to pi-evals |
| Governance | `ToolResultSanitizer`, approval callbacks, audit log | Rebuilt as a pi-hook extension (#205) |

Sources: [GAP-ANALYSIS-dart_agent_core.md](specs/GAP-ANALYSIS-dart_agent_core.md#L34-L108), [CHANGELOG.md](CHANGELOG.md#L134-L176), [CHANGELOG.md](CHANGELOG.md#L178-L191)

## Why the Engine Was Retired

The retirement argument is stated explicitly in the wrapper specification: the package shipped "a second agent runtime that duplicates what pi already owns and drifts semantically from it." The engine had its own session/message models, its own provider loop, and its own compaction — each a parallel implementation of a concern pi already solved, and each a surface on which the two could diverge. The decision was therefore not "pi is better" but "one runtime, owned upstream, is cheaper than two runtimes kept in semantic sync." The spec draws the boundary precisely: pi alone owns agent loops, provider/model calls, transcript/session format, compaction, and durable execution; the wrapper contributes only the generic Zuraffa ecosystem integration — DI, lifecycle, and the extension-installation seam — and carries no parallel result models.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L14-L27), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L151-L171)

Two constraints made the break clean rather than gradual. First, the next-major version was explicitly allowed to break the public API: repository and history are preserved, but no behavior is kept for backward compatibility, and the existing order-agent code was declared a scratchpad rather than a compatibility requirement. Second, the feature was born locked on `arrrrny/pi#12` — the durable agent runtime slice — with no pre-pi#12 substitute, no non-durable fallback, and no outcome model of the wrapper's own. The wrapper was permitted to ship only what pi could already do.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L242-L252), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L201-L204)

## The Clean Break at v8.0.0

The rebuild landed as commit `6d8e3d5` ("feat: rebuild zuraffa_agent as a thin pi wrapper (#204)"), whose diff touched 858 files, added 1,993 lines, and deleted 99,917. The deletion list reads as a catalogue of the old engine: the benchmark harness, the golden-mission eval cassettes and suites, the runnable example, the artifact service and oversized-result policy, `compaction.dart`, the entire `zuraffa_config` loader stack, the data-source and mock-data layers, the engine-loop executor and bounded stream buffer, the LLM client provider and HTTP transport, and the property/roundtrip/security/session-storage test suites. The additions are equally legible: seven host ports, a port registry, an extension seam, a pi construction adapter, a runtime factory and facade, a scaffolded `PackageModule`, and a forbidden-import guard test.

Sources: [CHANGELOG.md](CHANGELOG.md#L1-L3), [pubspec.yaml](pubspec.yaml#L1-L15), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L11)

The release note compresses the whole transition into one sentence: the package "no longer ships its own agent runtime — pi alone owns every agent loop, provider/model call, transcript/session format, compaction and durable scheduler." The dependency graph was rewritten to match: `pi: ^0.2.0` was added as the runtime dependency, the SDK floor moved to `^3.11.0`, and the version was reset to `8.0.0` to signal the intentional break.

Sources: [CHANGELOG.md](CHANGELOG.md#L1-L3), [pubspec.yaml](pubspec.yaml#L27-L36)

## Wrapper Anatomy

The wrapper is a five-layer stack with a single construction chokepoint. The public barrel `lib/zuraffa_agent.dart` exports the runtime facade and factory, the configuration and the seven ports, the extension seam, the pi adapter, the governance/observability/approval/artifact/MCP/eval slices, the Zorphy-generated entities — and, critically, `package:pi/pi.dart` itself, so hosts never need a direct pi dependency to read pi types. Beneath the barrel, `ZuraffaAgent` is a thin facade over `AgentRuntimeFactory`, which validates configuration, composes extensions into hooks, drives the lifecycle port, and delegates construction to `PiRuntimeAdapter`. Only that adapter calls `Conversation.create`; every other file merely references pi types.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L77), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L17-L36), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L73)

```mermaid
flowchart LR
    HOST["Host application"] -->|injects| PORTS["AgentPortRegistry\n7 required ports"]
    HOST -->|config| CFG["AgentRuntimeConfig"]
    HOST -->|extensions| EXT["List&lt;ZuraffaExtension&gt;"]
    FACADE["ZuraffaAgent"] --> FACT["AgentRuntimeFactory"]
    FACT -->|validate| CFG
    FACT -->|compose| BOOT["ExtensionBootstrap"]
    BOOT --> HOOKS["AgentExtensionHooks\n4 nullable pi hooks"]
    FACT -->|lifecycle| PORTS
    FACT -->|open| ADAPTER["PiRuntimeAdapter\n(only construction site)"]
    ADAPTER -->|Conversation.create| PI["pi Conversation"]
    PI -->|re-exported| HOST
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L10-L38)

The host-injection surface is deliberately total. `AgentPortRegistry` declares seven ports — credentials, storage, egress, telemetry, artifacts, approvals, lifecycle — as required non-nullable constructor arguments, so a host that omits one fails to compile rather than failing at runtime. There is no `missingPort` outcome and no `GetIt.instance` fallback: the type system already proves the check unreachable, and the guard test enforces the absence of global service-locator reads in `lib/`.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L50-L59)

| Port | Responsibility | Notable design detail |
|---|---|---|
| `AgentCredentialPort` | API-key resolution | `resolveApiKey` is handed directly to pi's `getApiKey` |
| `AgentStoragePort` | Transcript/session persistence | Returns pi's own `SessionStorage`; wrapper defines no storage handle |
| `AgentEgressPort` | HTTP egress | Keeps network policy at the host boundary |
| `AgentTelemetryPort` | Audit/metrics/health sink | Receives redacted `AgentTelemetryEvent`s only |
| `AgentArtifactPort` | Oversized-result storage | `store(kind, bytes)` returns a descriptor the host persists |
| `AgentApprovalPort` | High-tier approval presentation | Host presents UI; wrapper never does |
| `AgentLifecyclePort` | Open/close lifecycle | `onOpening` → `onOpened`, with `onClosed` on failure |

Sources: [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L17), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L36), [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L26-L41)

The pi construction boundary deserves emphasis because it is the wrapper's shock absorber. `DefaultPiRuntimeAdapter` builds the pi `Conversation` from wrapper config — mapping `modelProvider`/`modelId` into pi's `Model`, stamping a default 128k context window, parsing the thinking level by name, and installing the four composed hooks through the `conversation.agent` setters. A pi signature change touches this one file, not every host; and because the package re-exports pi's types rather than aliasing them, a pi *type* change surfaces at analyze time instead of being silently masked.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L12), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L33-L83), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L5-L12)

## The Extension Seam

Because pi's only configuration surface is `AgentOptions` — there is no extension registry and no provider-request hook in the Dart port — the wrapper's extension mechanism is a *composition step*, not an installation protocol. A `ZuraffaExtension` is a value object carrying up to four nullable hook bodies typed with pi's own function types; `ExtensionBootstrap.compose` folds the installed extensions into one `AgentExtensionHooks` value whose fields are handed straight to pi. The composition rules are minimal and total: zero extensions yields all-null hooks and the runtime behaves exactly as pi; hooks compose in installation order; a non-null result short-circuits the chain for that hook, which is pi's own contract for `BeforeToolCallResult`.

Sources: [research.md](specs/176-zuraffa-runtime-wrapper/research.md#L63-L70), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L33)

| Hook surface | pi type | Composition rule | Fail-closed move |
|---|---|---|---|
| `beforeToolCall` | `BeforeToolCallHook` | First non-null result wins (denial replaces the call) | Return a rejection result |
| `afterToolCall` | `AfterToolCallHook` | First non-null result wins (replaces tool output) | Return an error result with `terminate` |
| `transformContext` | message-list transform | Sequential fold; each hook receives the prior output | Throw — no egress request is sent |
| `convertToLlm` | message→JSON map | First non-null hook wins (chaining maps is not meaningful) | Not used for scrubbing |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L99), [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L11-L26)

The choice of `transformContext` as the egress-scrubbing seam is load-bearing and worth internalizing: `afterToolCall` only ever sees *tool results*, so model-generated content and content already sitting in the transcript from a previous turn never pass through it. `transformContext` is the last thing to touch `List<AgentMessage>` before the provider call, which is the only place where "the model never receives unredacted content" is actually enforceable.

Sources: [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L53-L73)

## Governance as an Extension, Not an Engine

Issue #205 is the proof that the seam carries real weight without becoming a second policy engine. `GovernanceExtension.create` takes a `GovernancePolicy` plus the host's telemetry, artifact, and approval ports and returns a single `ZuraffaExtension` whose three hook bodies ride pi's surfaces: `beforeToolCall` performs default-deny, deny-list, risk-tier, and approval-gate checks *before* execution; `afterToolCall` scrubs PII, fails closed on sanitizer errors, and routes oversized results to artifacts; `transformContext` scrubs the outgoing message list and rethrows on failure so no egress is sent. The extension ships no policy engine, no approval dispatcher, and no provider transport — pi owns execution, and the extension supplies only hook bodies.

Sources: [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L17-L33), [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L18), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67)

```mermaid
sequenceDiagram
    participant PI as pi runtime
    participant G as GovernanceExtension
    participant R as PolicyResolver
    participant A as ApprovalGate
    participant T as AgentTelemetryPort
    participant H as AgentArtifactPort

    PI->>G: beforeToolCall(ctx)
    G->>R: isDenied(merged, tool)
    alt denied or unregistered
        R-->>G: true (default-deny)
        G->>T: audit deny
        G-->>PI: BeforeToolCallResult(block)
    else requires approval
        G->>A: request(tier, deadline)
        A-->>G: Granted / Denied / Expired / MissingPort
        G->>T: audit outcome
        G-->>PI: result or null
    else allowed
        G->>T: audit allow
        G-->>PI: null (proceed)
    end
    PI->>G: afterToolCall(ctx)
    G->>G: scrub PII (fail closed on error)
    G->>H: store oversized bytes
    G->>T: audit redact / artifactRef
    G-->>PI: AfterToolCallResult(scrubbed or ref)
    PI->>G: transformContext(messages)
    G->>G: scrub egress (throw on failure)
    G-->>PI: sanitized messages
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L97), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L197), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L87)

Determinism is preserved where the old engine had configuration merging. `PolicyResolver.merge` unions allow/deny lists, keeps the stricter risk tier on ties, unions redaction rules by name with first-wins, and keeps the smallest oversized-result threshold; `isDenied` encodes default-deny so a tool in neither list is rejected, and an unregistered tool defaults to `RiskTier.critical`. The approval gate returns a sealed outcome set — granted, denied, expired, `MissingApprovalPort`, `DurableUnavailable` — with a timeout past the memoized deadline denying by default and a missing port never falling back to a global locator.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L34-L100)

The remaining capability slices follow the same delegation discipline. `McpAdapter` routes listing and calls through an injected `McpDelegate` (pi-mcp in production), contributing only name prefixing, risk-tier wiring, and telemetry taps, and throwing a typed `McpUnavailableException` when pi-mcp is absent rather than shipping a second client. `EvalAdapter` delegates replay to pi-evals and records one `AgentEvaluationReport` row per case through the telemetry port, with references only and never raw payloads. `ArtifactRouter` persists over-threshold bytes via `AgentArtifactPort` and returns a summary plus reference, never truncating into the model. `AuditRecorder` writes every hook outcome as an `agent.audit` telemetry event carrying no raw payload.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L1-L7), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L115), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L9), [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L50-L72), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L9)

## The pi#12 Durable Boundary

The wrapper's most unusual property is what it *refuses* to contain. The durable surface — submissions, watches, tasks, outcomes, scheduler, signals, memoized values, parked tools, durable approvals — does not exist in the published pi, and the wrapper declares no stand-in for any of it. `PiRuntimeAdapter.open` returns pi's `Conversation` and no durable verb is stubbed; the approval gate's `durable: true` path returns `DurableUnavailable`; and the contracts state plainly that when pi#12 lands, the facade returns those pi types directly and the adapter implements its methods to return them — at that point, not before.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L10-L12), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L33-L42), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L59-L76)

| Deferred capability | Wrapper behavior until pi#12 | Governing rule |
|---|---|---|
| Submissions / watches / tasks / outcomes | Absent from the API; no stub | FR-010, FR-003 |
| Durable approvals + signals | `DurableUnavailable` outcome | FR-011, SC-011 |
| Durable scheduler / checkpoints | Not claimed anywhere | FR-010 |
| Extension registry / provider-request hook | Not invented; seam is `AgentOptions` composition | FR-005 |

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L172-L181), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L283-L288)

## Invariants That Survived the Rewrite

Three guarantees were carried across the break and are now mechanically enforced. The first is the **no-parallel-runtime guard**: `test/no_forbidden_imports_test.dart` scans every Dart file under `lib/` and fails if any contains `LlmToolLoop`, `MissionRunner`, `package:zuraffa_browser`, or `GetIt.instance`. The second is **contract parity**: pure-Dart in-memory adapters run the same contract suite as production adapters, with no per-adapter branching, so the wrapper's behavior is provable without live providers. The third is **engine purity**: the package remains pure Dart with no Flutter dependency and `dart:io`-free runtime paths, with `dart:io` confined to the test guard itself.

Sources: [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L11-L59), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L227-L237), [plan.md](specs/176-zuraffa-runtime-wrapper/plan.md#L44-L45)

The lifecycle contract also survived, re-expressed over the host's `AgentLifecyclePort` rather than an internal state machine: `unopened → opening → open → closing → closed`, where a failed open yields `closed` with the pi error surfaced as-is — no wrapper-authored outcome type translates a pi failure into a Zuraffa taxonomy.

Sources: [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L72-L79), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L71)

## Migration Implications for Hosts

For a host upgrading from 7.x, the migration is a rewrite of the composition root, not a parameter change. The host now builds an `AgentRuntimeConfig` and an `AgentPortRegistry` with all seven ports, opens a runtime through `ZuraffaAgent` or `AgentRuntimeFactory`, and reads pi's `Conversation` and `AgentEvent` stream back. A missing port is a compile error by construction; a missing pi-mcp or pi-evals delegate is a typed runtime outcome; and governance is installed as one `ZuraffaExtension` rather than configured on an engine. The quickstart's negative-compile scenario makes the contract concrete: omitting `credentials` from the registry fails with "The named parameter 'credentials' is required but wasn't provided," and there is no runtime `missingPort` outcome to assert and no service locator to escape through.

Sources: [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L20-L75), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L23-L35), [README.md](README.md#L14-L34)

## Where to Go Next

Having established the historical arc, the mechanical detail of each layer is documented separately. Continue with [Architecture & Runtime Design](10-architecture-and-runtime-design) for the system-level view, then [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration) and [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model) for the composition root, [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports) for the adapter's shock-absorber role, and [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics) for the seam's algebra. The governance slice that rides the seam is covered by [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification), [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction), [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling), [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references), and [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing), with delegation covered by [MCP Tool Delegation and Governance Taps](21-mcp-tool-delegation-and-governance-taps) and [Evaluation and Cassette Replay Delegation](22-evaluation-and-cassette-replay-delegation). For the security posture that the governance extension enforces, see [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls); to run the wrapper end to end, start at [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations).