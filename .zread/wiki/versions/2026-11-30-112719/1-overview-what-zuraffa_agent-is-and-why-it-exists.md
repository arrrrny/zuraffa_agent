This page is the entry point to the wiki. It answers three questions in order: what `zuraffa_agent` *is* as of version 8.0.0, what problem forced it into that shape, and how its few moving parts fit together. Everything here is verified against the source in this repository; deeper treatment of each subsystem lives on the pages linked at the end.

## The One-Sentence Definition

`zuraffa_agent` is a **thin, zfa-native Zuraffa wrapper around the [`pi`](https://pub.dev/packages/pi) agent runtime**. It opens a pi runtime from host-injected configuration, installs Zuraffa capability extensions through a single seam composed into pi's real `AgentOptions` hooks, and hands pi's own `Conversation` back to the caller. That sentence is repeated almost verbatim in three places — the package description, the library doc comment, and the README — which is a reliable signal that it is the project's contract rather than marketing copy.

Sources: [pubspec.yaml](pubspec.yaml#L1-L19), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [README.md](README.md#L14-L29)

## Why It Exists: The Duplication Problem

Before 8.0.0 this package shipped its **own** agent engine — `LlmToolLoop`, `MissionRunner`, its own session and message models, its own provider loop, its own compaction. The specification that authorized the rebuild states the diagnosis plainly: that was "a second agent runtime that duplicates what pi already owns and drifts semantically from it." Two implementations of the same loop do not merely cost maintenance; they diverge in behaviour, so a host that believes it is running pi semantics is running something subtly different.

Version 8.0.0 is therefore a **deliberate clean break**, not a deprecation cycle. The changelog records it as a "clean-break rebuild," the README warns that "the public API is intentionally not backward-compatible," and the repository and history were preserved while the engine was removed. For a beginner the practical consequence is simple: do not look for a loop, a provider client, or a transcript store in this package — they are gone on purpose.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L16-L39), [CHANGELOG.md](CHANGELOG.md#L1-L3), [README.md](README.md#L31-L34)

## The Ownership Boundary

The whole architecture reduces to one boundary: **pi owns the runtime; this package owns the Zuraffa integration.** The diagram below is a map of that boundary — read it as "left of the arrow is pi's, right of the arrow is ours." Boxes on the pi side are things you will search for in this repository and never find; boxes on our side are the entire contents of `lib/src`.

```mermaid
graph LR
    subgraph PI["pi owns (package:pi ^0.2.0)"]
        A1["Agent loop"]
        A2["Provider / model calls"]
        A3["Transcript + SessionStorage"]
        A4["Compaction"]
        A5["Durable scheduler (pi#12)"]
    end
    subgraph ZFA["zuraffa_agent owns"]
        B1["7 host-injection ports"]
        B2["AgentRuntimeConfig entity"]
        B3["Extension seam + bootstrap"]
        B4["PiRuntimeAdapter (construction only)"]
        B5["Governance extension (#205)"]
        B6["PackageModule + DI registrar"]
    end
    ZFA -->|"constructs, then returns"| PI
```

The normative statement of this split is requirement FR-004: pi must own every agent loop, provider call, transcript format, compaction and durable scheduler, and `LlmToolLoop` / `MissionRunner` / duplicate session models "MUST NOT be carried into the new runtime." That requirement is not aspirational prose — it is executable. A test scans every Dart file under `lib/` and fails if the strings `LlmToolLoop`, `MissionRunner`, `GetIt.instance`, or `package:zuraffa_browser` appear anywhere.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L168-L181), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L60)

## What the Package Actually Contains

Fourteen directories under `lib/src`, and each one maps to a single sentence of the definition:

| Directory | Role | Key file |
|---|---|---|
| `runtime/` | Public facade (`ZuraffaAgent`) + factory (`AgentRuntimeFactory`) | [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L1-L37) |
| `pi/` | The **only** file that constructs pi | [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L84) |
| `ports/` | The seven technology-agnostic host ports | [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L38) |
| `config/` | `AgentPortRegistry` — the bundle of all seven ports | [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L38) |
| `extensions/` | The one installation seam + its composer | [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L101) |
| `governance/` | Policy model, deterministic merge, governance extension | [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L197) |
| `approvals/`, `artifacts/`, `observability/` | Approval gate, oversized-result routing, secret scrubbing, audit | [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L1-L74) |
| `mcp/`, `eval/` | Delegation to pi-mcp and pi-evals — never a second client | [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L1-L116) |
| `domain/entities/` | Zorphy-generated value entities | [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L1-L18) |
| `di/`, `module/` | The optional `PackageModule` registration seam | [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L41) |

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L14-L76), [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L1-L18)

## Opening a Runtime: The Whole Path

`open()` is short enough to read end to end, and reading it is the fastest way to understand the package. The sequence below traces one call from the facade to pi and back. Note the two things that do *not* happen: no policy is applied unless an extension supplies it, and no pi result is translated into a wrapper-owned type.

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
    Factory->>Factory: _validateConfig() — provider/model non-empty
    Factory->>Boot: compose(extensions)
    Boot-->>Factory: AgentExtensionHooks (all-null if none)
    Factory->>Host: ports.lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Host: ports.storage.open() → pi SessionStorage
    Adapter->>Pi: Conversation.create(storage, model, getApiKey)
    Adapter->>Pi: agent..beforeToolCall/afterToolCall/transformContext/convertToLlm
    Pi-->>Host: Conversation (pi's own type)
    Factory->>Host: ports.lifecycle.onOpened()
```

Three details in that trace carry the design. Configuration validation happens **in the constructor**, so an empty `modelProvider` or `modelId` fails before any runtime exists. The lifecycle port is driven by the factory, and a failed open produces `onClosed()` with the original pi error rethrown unchanged — "no wrapper-authored outcome type." And pi runtime *construction* is confined to the adapter, so a change in pi's constructor signature touches one file instead of every host; pi *type* references elsewhere are direct, so a type change still surfaces at analyze time.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L73), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L22-L36)

## The Seven Host Ports

A host never configures the engine through a global locator. It injects seven ports, and the type system enforces completeness: every field of `AgentPortRegistry` is a **required, non-nullable** constructor argument, so forgetting one is a compile error at the composition root rather than a runtime surprise. The doc comment makes the intent explicit — "There is no `missingPort` check: the type system already proves it unreachable."

| Port | What the host supplies | In-memory adapter for tests |
|---|---|---|
| `AgentCredentialPort` | API-key resolution and storage | `InMemoryAgentCredentialPort` |
| `AgentStoragePort` | A pi `SessionStorage` (JSONL, Hive, remote) | `InMemoryAgentStoragePort` |
| `AgentEgressPort` | HTTP egress for wrapper-initiated traffic | `InMemoryAgentEgressPort` |
| `AgentTelemetryPort` | Spans, events, errors | `InMemoryAgentTelemetryPort` |
| `AgentArtifactPort` | Byte storage for oversized results | `InMemoryAgentArtifactPort` |
| `AgentApprovalPort` | Approval presentation for high-tier tools | `InMemoryAgentApprovalPort` |
| `AgentLifecyclePort` | `onOpening` / `onOpened` / `onClosing` / `onClosed` | `InMemoryAgentLifecyclePort` |

Every port ships a pure-Dart in-memory adapter, and the contract suite runs against those adapters — which is why the test suite can open a real pi `Conversation` with no network, no keychain, and no disk.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L38), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L34), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L58), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L1-L32), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L59-L87)

## One Seam, Four Hooks

Capabilities plug in through exactly one seam. A `ZuraffaExtension` is a bag of nullable hook bodies — never policy — using pi's own function types. The bootstrap composes the non-null hooks of every installed extension in installation order into one `AgentExtensionHooks` value, which the adapter assigns onto pi's agent. With zero extensions every field is `null` and "the runtime behaves exactly as pi."

| Hook | pi surface | Composition rule |
|---|---|---|
| `beforeToolCall` | denial before execution | first non-null result short-circuits |
| `afterToolCall` | sees tool results | first non-null result short-circuits |
| `transformContext` | last touch before the provider call | chained, each receives the previous output |
| `convertToLlm` | messages → provider JSON | first non-null wins (chaining maps is meaningless) |

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L21-L99), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L10-L38)

## Governance Is the First Extension, Not the Core

The safety story is worth understanding early because it explains why the seam exists at all. `GovernanceExtension.create` takes a `GovernancePolicy` plus the host's telemetry, artifact and approval ports and returns one ordinary `ZuraffaExtension`. Its `beforeToolCall` denies by default — a tool in neither the allow nor the deny list is denied — and escalates `high`/`critical` tiers to the approval gate. Its `afterToolCall` scrubs PII and routes oversized results to an artifact reference instead of inline bytes. Its `transformContext` scrubs the outgoing provider request and **rethrows on scrubber failure**, so a redaction failure means no egress rather than a leak.

Two consequences follow. First, the wrapper still owns no policy engine: it supplies hook bodies, and pi owns execution. Second, when several policies are installed the merge is deterministic — deny beats allow, the stricter `RiskTier` wins, redaction rules union by name with first-wins, and the smallest oversized threshold wins — so the effective policy never depends on list ordering accident.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L44-L115), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L197), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L72), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

## Delegation Instead of Reimplementation

The same rule — delegate, never duplicate — governs the two capability adapters. `McpAdapter` routes listing and calls to an injected `McpDelegate` (pi-mcp in production) and contributes only a governance lookup name, `mcp__<server>__<tool>`, plus a telemetry tap; with no delegate it throws a typed `McpUnavailableException`. `EvalAdapter` delegates cassette replay to pi-evals and records one `AgentEvaluationReport` row per case through the telemetry port, referencing transcripts rather than storing payloads. Neither ships a second engine, and both fail with a typed error rather than a silent no-op.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L115), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L72-L126)

## Repository Shape

```
zuraffa_agent/
├── lib/
│   ├── zuraffa_agent.dart          # public exports (incl. `export 'package:pi/pi.dart'`)
│   └── src/                        # 14 dirs: runtime, pi, ports, config,
│                                   # extensions, governance, approvals, artifacts,
│                                   # observability, mcp, eval, domain, di, module
├── packages/                       # federated platform packages (spec 115)
│   ├── zuraffa_agent_platform_interface/
│   ├── zuraffa_agent_android/      # filesDir + Android Keystore
│   ├── zuraffa_agent_ios/          # App Support + Keychain
│   └── zuraffa_agent_macos/        # App Support + Keychain
├── specs/                          # ~120 numbered spec folders (spec-driven delivery)
├── test/                           # contract + architecture-guard tests
├── .agents/skills/                 # 42 speckit-* workflow skills
├── .workflow/WORKFLOW.md            # the spec → PR delivery chain
└── pubspec.yaml                    # pi ^0.2.0, zuraffa ^7.6.1, zorphy ^2.5.1
```

Note that the library re-exports pi itself (`export 'package:pi/pi.dart';`), so a host depends on `zuraffa_agent` alone and never needs a direct `pi` dependency to name the returned types. The four platform packages resolve the agent home and secure store per OS — Application Support on Apple platforms, `filesDir` on Android.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L77), [pubspec.yaml](pubspec.yaml#L27-L43), [zuraffa_agent_android/README.md](packages/zuraffa_agent_android/README.md#L1-L7), [zuraffa_agent_ios/README.md](packages/zuraffa_agent_ios/README.md#L1-L8), [zuraffa_agent_platform_interface/README.md](packages/zuraffa_agent_platform_interface/README.md#L1-L11)

## Reading the README With One Caveat

The README is a long document and parts of it still describe the pre-8.0 engine — `MissionRunner`, `ZuraffaConfig`, `RetentionCoordinator`, the three provider clients, pre-flight compaction. Those sections document code that the clean break removed; the architecture-guard test actively forbids `MissionRunner` from existing in `lib/`. Treat the README's opening definition and its publishing/security/privacy sections as current, and treat any section naming `MissionRunner` as historical. When in doubt, this wiki and the source are the authority.

Sources: [README.md](README.md#L14-L34), [README.md](README.md#L218-L241), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L34-L48)

## Where to Go Next

The catalog is ordered so each page depends only on the ones before it. The natural progression from here:

1. **[Quick Start: Opening Your First pi Runtime](2-quick-start-opening-your-first-pi-runtime)** — the smallest program that compiles: in-memory ports, a config, `open()`, and what you get back.
2. **[Setting Up the Development Environment](3-setting-up-the-development-environment)** — Dart SDK, `build_runner`, the two test lanes, and running CI locally.
3. **[The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns)** — the ownership boundary in full, requirement by requirement.
4. **[Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root)** — all seven ports, their contracts, and the in-memory adapters.
5. **[The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions)** — composition order, short-circuiting, and the all-null case.

If your interest is safety rather than structure, jump to **[Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging)** and **[Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate)**; if it is delivery process, **[The Spec-Driven Delivery Pipeline](19-the-spec-driven-delivery-pipeline)** explains how the `specs/` tree and `.workflow/` chain produce every change in this repository.