This page reconstructs the architecture of `zuraffa_agent` v8 from its sources: the design thesis that governs every module boundary, the dependency direction that the directory layout encodes, the runtime composition graph that a host triggers on `open()`, and the structural invariants the test suite mechanically enforces. It is the map, not the territory — each subsystem it names is expanded in a dedicated page under Deep Dive, and this page's job is to establish *why* the boundaries fall where they do before those pages descend into mechanism.

## Design Thesis: Composition Without Ownership

The package is a **wrapper, not an engine**. Its own library doc states the contract in negative terms: pi owns every agent loop, provider call, transcript, compaction, and durable scheduler, and "this package carries none of them." That single subtraction determines the entire architecture. There is no result model to translate into, no failure taxonomy to map pi errors onto, and no policy engine of the package's own — the factory "carries no parallel result model and translates no pi failure into a wrapper taxonomy," and a failed open simply rethrows the pi error after driving the lifecycle port to `closed`. What remains after the subtraction is the positive contribution: **dependency injection, lifecycle orchestration, host-injection ports, and one extension-installation seam** composed into pi's real `AgentOptions` hooks.

The dependency graph is correspondingly shallow and pinned. Three runtime dependencies carry the whole package — `pi` for the agent runtime, `zuraffa` for the DI/module framework, and `zorphy` for generated data entities — with `json_annotation` alongside them; nothing else is admitted. The public surface re-exports `package:pi/pi.dart` in full so that a host never needs a direct pi dependency to name a `Conversation`, a `BeforeToolCallResult`, or a `SessionStorage`. **The wrapper's API is pi's API plus injection**, and the re-export block is the mechanical expression of that claim.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L8), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L1-L7), [pubspec.yaml](pubspec.yaml#L1-L15), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L76)

## Layer Map and Dependency Direction

The `lib/src` tree is organized as **inside-out slices over typed ports**, and the directory names are the architecture: `ports/` and `domain/` at the inner ring depend on nothing local, `config/` bundles the ports, `runtime/` composes everything outward, and the capability slices (`governance/`, `approvals/`, `artifacts/`, `observability/`, `mcp/`, `eval/`) hang off the inner ring and are reached only through the extension seam. `pi/` is a single-file boundary that absorbs construction drift so a pi signature change touches one adapter rather than every host.

| Layer | Directory | Responsibility | Explicitly does not own |
|---|---|---|---|
| Facade | `runtime/zuraffa_agent.dart` | Ergonomic entry holding config + ports | Any loop, result, or policy |
| Composition | `runtime/agent_runtime_factory.dart` | Config validation, hook composition, lifecycle driving | Error translation, tool catalog |
| Construction boundary | `pi/pi_runtime_adapter.dart` | The only file that constructs pi | Type aliasing; durable verbs |
| Seam | `extensions/` | `ZuraffaExtension` in, composed pi hooks out | Policy bodies |
| Inner contracts | `ports/`, `config/` | Seven required host ports, bundled non-nullable | Service location |
| Capability slices | `governance/`, `approvals/`, `artifacts/`, `observability/`, `mcp/`, `eval/` | Hook bodies and adapters over host ports | A second engine of any kind |
| Generated data | `domain/entities/`, `governance/entities/` | Zorphy-emitted value entities | Hand-edited logic |

Two properties of this layout are load-bearing rather than cosmetic. First, **the port bundle is non-nullable by construction**: all seven ports are `required` constructor arguments, so a missing port is a compile error at the composition root, and the file's doc notes there is deliberately no `missingPort` check because "the type system already proves it unreachable." Second, **the inner ring is pure Dart**: `risk_tier.dart` is declared by hand precisely because it is a plain value enum with no generated boilerplate, and the scrubber is documented as pure Dart with no pi dependency, which is what lets the governance slice be reasoned about without a runtime.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L8), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L1-L22), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L1-L9)

## Runtime Composition Graph

The composition is a one-directional funnel. A host builds an `AgentRuntimeConfig` and an `AgentPortRegistry`, optionally wraps them in the `ZuraffaAgent` facade, and passes a list of extensions to `open()`. The facade holds the factory rather than reimplementing it; the factory composes hooks, drives lifecycle, and delegates construction; the adapter is the only node that touches pi's constructors. **Every arrow points inward-to-outward, and no outer node is visible to an inner one** — the capability slices never see the factory, and the adapter never sees an extension list, only the already-composed hook value.

```mermaid
graph TB
    subgraph ROOT["Composition root (host)"]
        CFG["AgentRuntimeConfig<br/>provider · model · prompt · tools"]
        REG["AgentPortRegistry<br/>7 required ports"]
        EXTS["List&lt;ZuraffaExtension&gt;<br/>governance, capability slices"]
    end

    FACADE["ZuraffaAgent<br/>thin facade"]
    FACT["AgentRuntimeFactory<br/>validate · compose · lifecycle"]
    BOOT["ExtensionBootstrap<br/>hook algebra"]
    HOOKS["AgentExtensionHooks<br/>4 nullable pi hooks"]
    ADP["PiRuntimeAdapter<br/>sole construction boundary"]
    PI["pi Conversation / Agent<br/>loop · provider · transcript · compaction"]

    subgraph PORTS["Host ports (technology-agnostic)"]
        P1["credentials · storage · egress"]
        P2["telemetry · artifacts · approvals · lifecycle"]
    end

    CFG --> FACADE
    REG --> FACADE
    FACADE --> FACT
    EXTS --> FACT
    FACT --> BOOT
    BOOT --> HOOKS
    FACT --> ADP
    HOOKS --> ADP
    ADP --> PI
    REG -.-> FACT
    REG -.-> ADP
    ADP -.-> P1
    FACT -.-> P2
```

The **facade is a pass-through, not a state holder**: `ZuraffaAgent` stores only the factory and forwards `open()` with its default empty extension list, which is what makes the seam optional rather than mandatory. The factory's constructor is where the only eager validation lives — non-empty `modelProvider` and `modelId` throw `ArgumentError.value` at construction time, not at open — and it deliberately does *not* validate `toolNames` against a known set, because "pi owns the tool registry and this package has no tool catalog to check against." That asymmetry is the architecture in miniature: **validate only what composition can leave wrong, delegate everything that pi owns.**

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L19-L50), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L56), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L9)

## The Open Sequence and Its Failure Discipline

`open()` is a five-step pipeline with a strict ordering contract: compose hooks *before* announcing the open, announce `opening`, construct, announce `opened`, return pi's own `Conversation`. The ordering matters because a hook-composition failure must not leave the host's lifecycle port mid-transition, and the `try` block begins only after `onOpening()` has fired. On any construction error the factory calls `onClosed()` and rethrows the original error untouched — the lifecycle trace for a failed open is `['opening', 'closed']`, never `['opening', 'opened', 'closed']`, which the factory test asserts directly against a throwing adapter.

```mermaid
sequenceDiagram
    participant H as Host
    participant F as AgentRuntimeFactory
    participant B as ExtensionBootstrap
    participant L as AgentLifecyclePort
    participant A as PiRuntimeAdapter
    participant S as AgentStoragePort
    participant P as pi Conversation

    H->>F: open(extensions)
    F->>B: compose(extensions)
    B-->>F: AgentExtensionHooks (all-null if none)
    F->>L: onOpening()
    F->>A: open(config, ports, hooks)
    A->>S: open() → pi SessionStorage
    A->>P: Conversation.create(storage, model, prompt, keyResolver)
    A->>P: agent.convertToLlm / transformContext<br/>beforeToolCall / afterToolCall
    P-->>A: Conversation
    A-->>F: Conversation
    F->>L: onOpened()
    F-->>H: pi Conversation
    Note over F,L: on adapter error → onClosed() then rethrow as-is
```

Inside the boundary, the adapter performs four distinct absorptions so that pi's construction details never leak outward: it opens storage through the host port, stamps a **context window of 128 000 tokens** because the wrapper's config carries no such field, resolves the API key by handing pi the credential port's method as a callback, and parses `thinkingLevel` by name against `ThinkingLevel.values`, throwing `ArgumentError.value` on an unknown name. The hook installation itself is done through the `conversation.agent` setters rather than `Conversation.create` parameters, with the reason recorded in a comment: `create` exposes only three of the four seams, so the `Agent` setters cover all four uniformly through one code path.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L46-L55), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L33-L70), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82)

## The Extension Seam: An Algebra, Not a Registry

The seam is the architectural keystone, and its semantics differ per hook because pi's four surfaces have different shapes. `ZuraffaExtension` carries four nullable function fields typed with pi's own signatures — the wrapper aliases nothing — so an extension contributes exactly the hooks it sets and the composed result for zero extensions is the all-null `AgentExtensionHooks.none`, at which point "the runtime behaves exactly as pi." Composition runs in installation order, and each surface has its own rule for what a non-null return means.

| Hook surface | Composition rule | Rationale recorded in source |
|---|---|---|
| `beforeToolCall` | Chain in order; first non-null short-circuits | pi's contract: a non-null `BeforeToolCallResult` replaces the tool call |
| `afterToolCall` | Chain in order; first non-null short-circuits | Same replacement semantics on the result side |
| `transformContext` | Thread: each hook receives the previous hook's output | A message pipeline is composable; short-circuiting would drop later scrubbers |
| `convertToLlm` | First non-null wins; no chaining | Chaining a map output back through another converter "is not meaningful" |

The asymmetry between `transformContext` (threading) and `convertToLlm` (first-wins) is the most easily misread part of the design, and the source is explicit that governance PII scrubbing rides `transformContext` *because* it threads — a fail-closed egress scrubber must not be short-circuited by an earlier extension. The seam test pins both the short-circuit (a third hook never runs after a second returns non-null) and the threading behaviour, and separately asserts that composed hooks actually reach the adapter while an extension-less open hands it `AgentExtensionHooks.none`.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L47), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L33), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L65-L99), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L33-L90), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L93-L121)

## Governance as a Hook-Borne Cross-Cutting Layer

Governance is not a subsystem pi calls into; it is **one `ZuraffaExtension` whose three hook bodies happen to enforce policy**. `GovernanceExtension.create` takes a `GovernancePolicy` plus the host's telemetry, artifact, and approval ports and returns an extension with `id: 'zuraffa-governance'`, mapping each enforcement point onto the pi surface where it is actually enforceable: denial and approval on `beforeToolCall` (before execution), minimization and oversized routing on `afterToolCall`, and provider-egress scrubbing on `transformContext` — the last described in the source as "where 'the model never receives unredacted content' is actually enforceable."

Two structural consequences follow. First, **policy resolution is separated from policy enforcement**: a deterministic `PolicyResolver` merges any number of installed policies (deny wins over allow, stricter risk tier wins, redaction rules union first-wins, smallest oversized threshold wins) and answers the four queries the hook bodies need, so the hook bodies contain no merge logic. Second, **every hook outcome is a typed value, never a silent pass**: a missing artifact or approval port produces a distinct outcome class rather than a fallback, and the audit row is written before the value is returned. The default-deny rule lives in one predicate — a tool on neither list is denied — and an unregistered tool defaults to `RiskTier.critical`, the strictest of the four tiers.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L94), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L1-L22), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L85), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L10-L22)

## Fail-Closed Outcomes and the Typed-Unavailable Pattern

The architecture's error discipline is **typed unavailability over degradation**. Because the wrapper refuses to ship a second implementation of anything, an absent delegate becomes a named outcome rather than a silent no-op: `MissingApprovalPort` and `DurableUnavailable` in the approval path, `MissingArtifactPortOutcome` in the routing path, `McpUnavailableException` when pi-mcp is absent, `EvalUnavailableException` and `CassetteException` when pi-evals is absent or a replay fails. In every case the outcome is recorded as telemetry *and* returned or thrown — never swallowed.

| Path | Absent dependency yields | Model-visible effect |
|---|---|---|
| Approval | `MissingApprovalPort` / `DurableUnavailable` | Tool blocked with a typed reason |
| Approval timeout | `ApprovalExpired` past the memoized deadline | Deny by default |
| Oversized result | `MissingArtifactPortOutcome` | Result withheld, never truncated into the model |
| Redaction failure | `SecretScrubberError` → fail-closed block, or rethrow on egress | No unredacted or oversized bytes reach the model |
| MCP | `McpUnavailableException` + `mcpUnavailable` event | Typed throw; no second MCP client |
| Eval | `EvalUnavailableException` / `CassetteException` + report row | Typed throw; report still recorded |

The `afterToolCall` body is the clearest illustration: it scrubs first, and only a successful scrub proceeds to byte measurement and routing, so an oversized-but-unredacted result cannot exist. The router itself never truncates — over-threshold bytes are persisted through the host port and the model receives an `AgentArtifactRef` summary, with the stored bytes being the raw UTF-8 (or decoded base64) so a resolved artifact round-trips to the original content rather than to a `TextBlock(...)` debug string.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L34-L62), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L74-L100), [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L28-L72), [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L329-L340), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L1-L8), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L1-L10)

## Delegation Depth: Metadata-Only Adapters

MCP and evaluation are **delegation layers with governance taps**, and their thinness is a measured architectural choice rather than incompleteness. `McpAdapter` holds an optional `McpDelegate` plus a telemetry port and contributes exactly three things: the `mcp__<server>__<tool>` name prefix that makes a remote tool addressable by the governance lookup, risk-tier wiring via `GovernancePolicy`, and a telemetry event per list/call. `EvalAdapter` holds an optional `EvalDelegate` and adds one `AgentEvaluationReport` row per case, carrying a redacted transcript *reference* and never a raw payload. Neither ships a transport, a cassette store, or a replay engine; both expose an in-memory delegate so the contract is testable in pure Dart.

This is the same shape as the platform bridge and the DI seam: **capability without ownership**. The `PackageModule` declares a `zuraffaSdkConstraint` of `^7.6.1` that the engine validates against the running version, registers dependencies through a generated registrar that currently registers nothing because no entities have been generated, and exposes empty `routes`, `onReady`, and `onDispose` — a valid module-only package. The registrar is explicitly import-scoped and regenerated by `zfa make`, so registration is additive and never global.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L114), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L72-L126), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L12-L40), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L1-L17)

## Structural Invariants, Mechanically Enforced

The architecture is unusual in that its central claim — *there is no second engine here* — is asserted by tests that read the package's own sources rather than by convention. `no_forbidden_imports_test.dart` scans all of `lib` and fails on `LlmToolLoop`, `MissionRunner`, `GetIt.instance`, or any `package:zuraffa_browser` import; `governance_slice_guard_test.dart` narrows the same scan to the six capability directories and additionally forbids generated pi duplicates (`PiMessage`, `AgentSubmission`, `PiSession`, `PiTask`) and any Flutter import. Both suites first assert that the scanned source set is non-empty, so the guard cannot pass vacuously.

| Invariant | Enforced by | Mechanism |
|---|---|---|
| No parallel runtime | `no_forbidden_imports_test.dart` | Source scan of `lib/` for loop/runner symbols |
| No global service locator | `no_forbidden_imports_test.dart` | Source scan for `GetIt.instance` |
| No browser / Flutter dependency | both guard suites | Source scan for package imports |
| No duplicated pi models | `governance_slice_guard_test.dart` | Source scan for generated pi class declarations |
| Every port satisfies one contract | `ports_contract_test.dart` | One suite run against in-memory adapters, no per-adapter branching |
| Lifecycle ordering on failure | `zuraffa_agent_test.dart` | Throwing adapter asserts `['opening', 'closed']` |
| Hook algebra | `extension_seam_test.dart` | Short-circuit and threading assertions |

One caution for readers navigating the repository: `ARCHITECTURE.md` still documents the pre-wrapper engine — a `SessionStorage` port at `lib/src/session_storage.dart`, JSONL and Hive backends, `SessionMigrator`, and an `AgentLog` facade — none of which exist under `lib/` in this tree. It is historical context for the standalone design, not a description of v8, and the pages in this wiki that cover storage and logging belong to that earlier lineage.

Sources: [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L59), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L32), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L54-L90), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L7), [ARCHITECTURE.md](ARCHITECTURE.md#L1-L18)

## Where to Go Next

The composition root and the two seams are the natural next reads: [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration) expands the open sequence and its validation contract, and [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model) details each port's contract and its in-memory reference adapter. [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports) covers what the single adapter absorbs, while [Zuraffa PackageModule and DI Registrar Seam](14-zuraffa-packagemodule-and-di-registrar-seam) covers the additive registration path.

For the governance layer introduced here, continue with [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics), [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification), and [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction); the typed-unavailable paths are detailed in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling) and [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references). Delegated capabilities are covered in [MCP Tool Delegation and Governance Taps](21-mcp-tool-delegation-and-governance-taps) and [Evaluation and Cassette Replay Delegation](22-evaluation-and-cassette-replay-delegation), and the historical path that produced this design in [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper).