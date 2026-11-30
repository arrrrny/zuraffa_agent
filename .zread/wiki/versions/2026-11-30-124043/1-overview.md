This page is the entry point to the `zuraffa_agent` wiki. It answers three questions in the order a newcomer needs them: **what this package is** at version 8.0.0, **why it is shaped this way**, and **how its handful of moving parts fit together**. Every claim below is verified against the source in this repository, and each section ends with the files it came from so you can read the code alongside the prose. Deeper treatment of any single mechanism lives on its own catalog page, linked at the end.

Sources: [pubspec.yaml](pubspec.yaml#L1-L19), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13)

## What This Package Is

`zuraffa_agent` is a **thin, zfa-native Zuraffa wrapper around the [`pi`](https://pub.dev/packages/pi) agent runtime**. It opens a pi runtime from host-injected configuration, installs Zuraffa capability extensions through one seam composed into pi's real `AgentOptions` hooks, and returns pi's own `Conversation` objects. The package declares `pi: ^0.2.0` as its only runtime dependency and re-exports `package:pi/pi.dart`, so a consuming application never needs a direct `pi` dependency just to name the types it receives.

The one-sentence version, from the package's own library doc: pi owns every agent loop, provider call, transcript, compaction, and durable scheduler; **this package carries none of them**. What it contributes is the generic Zuraffa integration — technology-agnostic host-injection ports with pure-Dart in-memory adapters, explicit injectable dependency injection, the optional `PackageModule` registration seam, and the extension-installation point that capability code plugs into.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L77), [pubspec.yaml](pubspec.yaml#L27-L36)

## Why It Exists: A Deliberate Clean Break

Before 8.0.0 this package shipped its **own** agent engine — an `LlmToolLoop`, a `MissionRunner`, its own session and message models, its own provider clients, its own compaction. The authorizing specification states the diagnosis plainly: that was "a second agent runtime that duplicates what pi already owns and drifts semantically from it." Version 8.0.0 is therefore a clean break rather than a deprecation cycle: the changelog calls it a "clean-break rebuild," the README warns that "the public API is intentionally not backward-compatible," and the old engine directories were deleted rather than retired.

This matters practically for a beginner reading the repository: **the constraint is enforced by tests, not by convention.** `test/no_forbidden_imports_test.dart` scans every Dart file under `lib/` and fails if it finds `LlmToolLoop`, `MissionRunner`, a browser package import, or a `GetIt.instance` service-locator read. If you are looking for the agent loop and cannot find it, that is the design working as intended.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L16-L39), [CHANGELOG.md](CHANGELOG.md#L1-L3), [README.md](README.md#L14-L34), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L34-L59)

## The Ownership Boundary

The entire architecture reduces to one boundary. The diagram below is a map of it — read left-to-right as "pi's side" versus "our side." Boxes on the pi side are things you will search this repository for and **not** find; boxes on the wrapper side are the complete inventory of what the package actually contains.

```mermaid
graph LR
    subgraph PI["pi owns — package:pi ^0.2.0"]
        A1["Agent loop"]
        A2["Provider / model calls"]
        A3["Transcript + SessionStorage"]
        A4["Compaction"]
        A5["Durable scheduler — pi#12, not yet published"]
    end
    subgraph ZFA["zuraffa_agent owns"]
        B1["7 host-injection ports"]
        B2["AgentRuntimeConfig entity"]
        B3["Extension seam + bootstrap"]
        B4["PiRuntimeAdapter — construction only"]
        B5["Governance extension — issue #205"]
        B6["PackageModule + DI registrar"]
    end
    ZFA -->|"constructs, then returns pi's own types"| PI
```

The normative statement of the split is requirement FR-004: pi must own every agent loop, provider call, transcript format, compaction, and durable scheduler, and the removed engine types "MUST NOT be carried into the new runtime." One consequence is visible in the code today — because pi's durable surface (submissions, watches, tasks, outcomes) is absent from the published `pi`, `open()` returns a `Conversation` and **no durable verb is stubbed**. The package does not invent a substitute.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L16-L39), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L34-L48)

## Repository Shape

Fourteen directories under `lib/src`, and each maps to one sentence of the definition above. The tree is deliberately shallow — there is no deep nesting to navigate, because there is very little machinery.

```
zuraffa_agent/
├── lib/
│   ├── zuraffa_agent.dart          # public exports, incl. `export 'package:pi/pi.dart'`
│   └── src/
│       ├── runtime/                # ZuraffaAgent facade + AgentRuntimeFactory
│       ├── pi/                     # the ONLY file that constructs pi
│       ├── ports/                  # the seven host-injection ports
│       ├── config/                 # AgentPortRegistry — all seven, required
│       ├── extensions/             # the one installation seam + its composer
│       ├── governance/             # policy model, merge, governance extension
│       ├── approvals/              # approval gate
│       ├── artifacts/              # oversized-result routing
│       ├── observability/          # audit recorder + secret scrubber
│       ├── mcp/                    # delegation to pi-mcp, never a 2nd client
│       ├── eval/                   # delegation to pi-evals
│       ├── domain/entities/        # Zorphy-generated value entities
│       ├── di/                     # DI registrar
│       └── module/                 # PackageModule seam
├── packages/                       # 4 federated platform packages (spec 115)
├── specs/                          # 101 numbered spec folders
├── test/                           # contract + architecture-guard tests
├── .agents/skills/                 # 42 speckit-* workflow skills
├── .workflow/WORKFLOW.md           # the spec → PR delivery chain
└── pubspec.yaml                    # pi ^0.2.0, zuraffa ^7.6.1, zorphy ^2.5.1
```

The four federated packages under `packages/` implement an `AgentPlatform` seam per operating system: Android resolves the agent home from `filesDir` with an Android Keystore secure store, while iOS and macOS use Application Support with the Keychain. Host applications normally depend on the root package alone and register the platform adapter for their target OS.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L14-L76), [pubspec.yaml](pubspec.yaml#L27-L43), [zuraffa_agent_android/README.md](packages/zuraffa_agent_android/README.md#L1-L5), [zuraffa_agent_ios/README.md](packages/zuraffa_agent_ios/README.md#L1-L6), [zuraffa_agent_platform_interface/README.md](packages/zuraffa_agent_platform_interface/README.md#L1-L9)

## Opening a Runtime: The Whole Path

`open()` is short enough to read end to end, and reading it is the fastest route into the package. The sequence diagram traces one call from the host to pi and back. Two things conspicuously do **not** happen: no policy is applied unless an extension supplies it, and no pi result is translated into a wrapper-owned outcome type.

```mermaid
sequenceDiagram
    participant Host
    participant Facade as ZuraffaAgent
    participant Factory as AgentRuntimeFactory
    participant Boot as ExtensionBootstrap
    participant Adapter as PiRuntimeAdapter
    participant Pi as pi Conversation

    Host->>Facade: open(extensions: [...])
    Facade->>Factory: open(extensions)
    Factory->>Factory: validate config — provider/model non-empty
    Factory->>Boot: compose(extensions)
    Boot-->>Factory: AgentExtensionHooks — all-null if none
    Factory->>Host: lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Host: storage.open() → pi SessionStorage
    Adapter->>Pi: Conversation.create(storage, model, getApiKey)
    Adapter->>Pi: agent..beforeToolCall / afterToolCall
    Adapter->>Pi: agent..transformContext / convertToLlm
    Pi-->>Host: Conversation — pi's own type
    Factory->>Host: lifecycle.onOpened()
```

Three details in that trace carry the design. **Configuration is validated in the constructor**, so an empty `modelProvider` or `modelId` throws an `ArgumentError` before any runtime exists. **The factory drives the lifecycle port**, and a failed open calls `onClosed()` and rethrows the original pi error unchanged — there is no wrapper-authored failure taxonomy. **Only the adapter touches pi's constructors**, which means a change in pi's API breaks one file instead of every host. Note also that the facade exposes `open()` and nothing else: resource release is the host's concern through its own `AgentStoragePort`.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L73), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L22-L36), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L8-L52)

## The Seven Host-Injection Ports

A host never configures the engine through a global locator. It injects **seven ports**, and completeness is enforced by the type system: every field of `AgentPortRegistry` is a required, non-nullable constructor argument, so forgetting one is a compile error at the composition root rather than a runtime surprise. A "port" here is simply an abstract Dart class declaring what the host must be able to do; the package ships a pure-Dart in-memory implementation of each so tests run with no network, no keychain, and no disk.

| Port | What the host supplies | In-memory adapter |
|---|---|---|
| `AgentCredentialPort` | API-key resolution, storage, clearing | `InMemoryAgentCredentialPort` |
| `AgentStoragePort` | A pi `SessionStorage` (JSONL, Hive, remote) | `InMemoryAgentStoragePort` |
| `AgentEgressPort` | HTTP egress for wrapper-initiated traffic | `InMemoryAgentEgressPort` |
| `AgentTelemetryPort` | Spans, events, errors | `InMemoryAgentTelemetryPort` |
| `AgentArtifactPort` | Byte storage for oversized results | `InMemoryAgentArtifactPort` |
| `AgentApprovalPort` | Approval presentation for high-tier tools | `InMemoryAgentApprovalPort` |
| `AgentLifecyclePort` | `onOpening` / `onOpened` / `onClosing` / `onClosed` | `InMemoryAgentLifecyclePort` |

The contract test suite runs the same assertions against the in-memory adapters that a production adapter must satisfy, with no per-adapter branching — which is why a real pi `Conversation` can be opened in a unit test.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L33), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L37), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L42-L57), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L30)

## One Seam, Four Hooks

Capabilities plug in through exactly one seam. A `ZuraffaExtension` is a bag of nullable hook bodies — **never policy** — typed with pi's own function types. The `ExtensionBootstrap` composes the non-null hooks of every installed extension, in installation order, into a single `AgentExtensionHooks` value that the adapter assigns onto pi's agent. Each hook has its own composition rule, and the differences are intentional.

| Hook | pi surface | Composition rule |
|---|---|---|
| `beforeToolCall` | denial before execution | first non-null result short-circuits |
| `afterToolCall` | sees tool results | first non-null result short-circuits |
| `transformContext` | last touch before the provider call | chained; each hook receives the previous output |
| `convertToLlm` | messages → provider JSON | first non-null wins; chaining maps is meaningless |

With zero extensions installed, every field is `null` and the runtime behaves exactly as pi does. That all-null case is a tested guarantee, not an accident, and it is what makes the seam safe to add incrementally.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L21-L99), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L10-L38), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L8-L30)

## Governance Is the First Extension, Not the Core

The safety story is worth grasping early, because it explains why the seam exists at all. `GovernanceExtension.create` takes a `GovernancePolicy` plus the host's telemetry, artifact, and approval ports and returns one ordinary `ZuraffaExtension`. Its `beforeToolCall` **denies by default** — a tool in neither the allow nor the deny list is denied — then applies risk tiers and the approval gate. Its `afterToolCall` scrubs secrets and PII, fails closed when scrubbing throws, and routes oversized results to the artifact port. Its `transformContext` scrubs the outgoing messages and rethrows on failure so **no provider request is sent** unredacted.

Two consequences follow. The wrapper still owns no policy engine — it supplies hook bodies and pi owns execution. And when several policies are installed the merge is deterministic rather than arbitrary: deny beats allow, the stricter `RiskTier` wins, redaction rules union by name with first-wins, and the smallest oversized-result threshold is chosen.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L44-L115), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L197), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L85), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L10-L21)

## Delegation Instead of Reimplementation

The same rule — delegate, never duplicate — governs the two capability adapters. Neither ships a second engine; both throw a **typed** exception when their upstream is absent, which is a deliberate contrast with the fail-closed *outcomes* used inside the governance hooks.

| Adapter | Delegates to | Contributes only | When upstream is absent |
|---|---|---|---|
| `McpAdapter` | an injected `McpDelegate` (pi-mcp in production) | governance lookup name `mcp__<server>__<tool>` + telemetry tap | throws `McpUnavailableException` |
| `EvalAdapter` | an injected `EvalDelegate` (pi-evals) | one `AgentEvaluationReport` row per case, by reference | throws `EvalUnavailableException` |

Oversized tool results and audit rows follow the same philosophy: the artifact router stores the bytes through the host port and shows the model a short reference summary instead of the payload, and the audit recorder writes `agent.audit` telemetry events that carry no raw content by default.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L79), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L72-L101), [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L50-L73), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L25)

## How the Code Is Verified

The test suite has two distinct characters, and knowing which is which saves time when you modify the package. **Contract tests** exercise behavior against the in-memory adapters. **Architecture-guard tests** read `lib/` as text and assert the *absence* of forbidden constructs — a parallel runtime, a second policy engine, a browser import, a Flutter dependency, a global locator read.

| Test file | What it proves |
|---|---|
| `zuraffa_agent_test.dart` | `open()` returns pi's `Conversation`; config validated; lifecycle driven; errors surface as-is |
| `ports/ports_contract_test.dart` | every in-memory port satisfies its contract |
| `extensions/extension_seam_test.dart` | composition order, short-circuiting, the all-null case |
| `governance/governance_hooks_test.dart` | default-deny, scrubbing, fail-closed paths |
| `no_forbidden_imports_test.dart` | no parallel runtime, no browser import, no service locator |
| `governance/governance_slice_guard_test.dart` | the governance slice adds no second engine |

Sources: [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L1-L52), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L8), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L17), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L22)

## One Caveat Before You Read the README

The README is long, and **sections of it still document the pre-8.0 engine** — `MissionRunner`, `ZuraffaConfig`, `RetentionCoordinator`, the three provider clients, pre-flight compaction. That code was removed by the clean break, and the architecture-guard test actively forbids `MissionRunner` from reappearing in `lib/`. Treat the README's opening definition and its publishing/security sections as current, and treat engine walkthroughs as historical until they are rewritten. When in doubt, `lib/zuraffa_agent.dart` is the authoritative export surface.

Sources: [README.md](README.md#L14-L34), [README.md](README.md#L218-L241), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L34-L48), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L14-L76)

## Where to Go Next

The catalog is ordered so each page depends only on the ones before it. From here, the natural progression is:

1. **[Quick Start](2-quick-start)** — the smallest program that compiles: in-memory ports, a config, `open()`, and what comes back.
2. **[Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations)** — the facade and factory in detail, including lifecycle and failure behavior.
3. **[Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options)** — implementing the seven ports for a real application.
4. **[Composing Extensions and Governance Policies](5-composing-extensions-and-governance-policies)** — hook composition order, short-circuiting, and the governance extension.
5. **[Integrating Federated Platform Packages](6-integrating-federated-platform-packages)** — the per-OS `AgentPlatform` adapters and secure stores.

If your interest is structural rather than practical, go directly to **[Architecture & Runtime Design](10-architecture-and-runtime-design)** and **[The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model)**. If you want the history of *why* the package looks like this, **[Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper)** covers the clean break in full.