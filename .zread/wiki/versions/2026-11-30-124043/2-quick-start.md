This page takes you from zero to a running `zuraffa_agent` runtime in under five minutes. You will install the package, compose the seven host-injection ports (using the bundled in-memory adapters), open a pi `Conversation`, and optionally layer governance on top. No prior knowledge of the internal architecture is required — every concept is introduced at the moment you need it.

Sources: [pubspec.yaml](pubspec.yaml#L1-L43), [README.md](README.md#L14-L34)

## Prerequisites

Before you begin, ensure your development environment meets the following requirements. The package is a pure Dart library — no Flutter, no native toolchain, and no platform channel is needed for the core runtime.

| Requirement | Version | Verification |
|---|---|---|
| Dart SDK | `^3.11.0` | `dart --version` |
| `pi` package | `^0.2.0` (transitive) | resolved automatically |
| `zuraffa` package | `^7.6.1` (transitive) | resolved automatically |

The package declares `pi` as its only runtime dependency for the agent loop, and `zuraffa` / `zorphy` for the DI and entity-generation foundations. You never import `pi` directly — the wrapper re-exports every pi type you need through its own library entry point.

Sources: [pubspec.yaml](pubspec.yaml#L27-L36), [lib/zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L76)

## Step 1 — Add the Dependency

Add `zuraffa_agent` to your Dart project's `pubspec.yaml`. The current major version is `8.0.0`, which is a clean break from the pre-v8 standalone engine — the public API is intentionally not backward-compatible.

```yaml
# pubspec.yaml
dependencies:
  zuraffa_agent: ^8.0.0
```

Then resolve dependencies and run the code generator (the package ships Zorphy-generated entities that need `build_runner`):

```bash
dart pub get
dart run build_runner build --delete-conflicting-outputs
```

The `build_runner` step generates JSON serialization and `copyWith` / `==` / `hashCode` for the Zorphy-annotated entities (`AgentRuntimeConfig`, `GovernancePolicy`, `AgentArtifactDescriptor`). Without it, the package will not compile.

Sources: [pubspec.yaml](pubspec.yaml#L8-L43), [README.md](README.md#L73-L80)

## Step 2 — Import the Library

The single library entry point re-exports everything: the runtime facade, the factory, all seven ports with their in-memory adapters, the extension seam, the governance subsystem, and every pi type the wrapper hands back.

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';
```

You do **not** need to add `package:pi/pi.dart` to your imports — the wrapper re-exports pi's public surface so hosts never depend on pi directly.

Sources: [lib/zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L77)

## Step 3 — Understand the Composition Model

`zuraffa_agent` is built on a single architectural principle: **the host injects everything, the wrapper owns nothing**. The runtime is opened by composing two values — an `AgentRuntimeConfig` (what model to use) and an `AgentPortRegistry` (how to reach the outside world) — into a `ZuraffaAgent` facade.

The diagram below shows the full composition path from your code to a live pi `Conversation`:

```mermaid
flowchart LR
    subgraph YourCode["Your Application"]
        CFG["AgentRuntimeConfig\n(modelProvider, modelId,\nsystemPrompt, toolNames)"]
        PRT["AgentPortRegistry\n(7 required ports)"]
        EXT["List&lt;ZuraffaExtension&gt;\n(optional governance)"]
    end

    subgraph Wrapper["zuraffa_agent Package"]
        FACADE["ZuraffaAgent\n(public facade)"]
        FACT["AgentRuntimeFactory\n(validates config,\ndrives lifecycle)"]
        BOOT["ExtensionBootstrap\n(composes hooks)"]
        ADAPT["DefaultPiRuntimeAdapter\n(the only file that\nconstructs pi)"]
    end

    subgraph Pi["pi Package (external)"]
        CONV["Conversation\n(agent loop, provider\ncalls, transcript)"]
    end

    CFG --> FACADE
    PRT --> FACADE
    FACADE --> FACT
    EXT --> BOOT
    BOOT --> ADAPT
    FACT --> ADAPT
    ADAPT --> CONV
```

The `AgentRuntimeFactory` validates that `modelProvider` and `modelId` are non-empty (a misconfiguration caught at construction, not at runtime), composes the installed extensions into pi's hook surfaces, drives the lifecycle port (`onOpening` → `onOpened`), and delegates the actual pi construction to `DefaultPiRuntimeAdapter`. The adapter is the **only** file in the package that calls `Conversation.create` — a pi API change touches this one file, not every host.

Sources: [lib/src/runtime/agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L73), [lib/src/pi/pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L31-L83)

## Step 4 — Compose the Seven Ports

The `AgentPortRegistry` requires **all seven ports** as non-nullable constructor arguments. This is a compile-time guarantee: if you forget a port, your code does not build. There is no global service-locator fallback — the type system itself enforces completeness.

| Port | Responsibility | In-Memory Adapter |
|---|---|---|
| `AgentCredentialPort` | Resolve/store provider API keys | `InMemoryAgentCredentialPort` |
| `AgentStoragePort` | Open pi `SessionStorage` (transcript persistence) | `InMemoryAgentStoragePort` |
| `AgentEgressPort` | Route wrapper-initiated HTTP traffic | `InMemoryAgentEgressPort` |
| `AgentTelemetryPort` | Record spans, events, errors | `InMemoryAgentTelemetryPort` |
| `AgentArtifactPort` | Persist/resolve binary artifacts (oversized results) | `InMemoryAgentArtifactPort` |
| `AgentApprovalPort` | Present high-risk tool approvals to a human | `InMemoryAgentApprovalPort` |
| `AgentLifecyclePort` | Receive open/close lifecycle callbacks | `InMemoryAgentLifecyclePort` |

Every port ships with a pure-Dart in-memory adapter for tests and local development. In production, you implement the interface with your host's real backend (keychain, JSONL file, proxy, OpenTelemetry, S3, Slack, etc.).

Sources: [lib/src/config/agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [lib/src/ports/agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L20-L33), [lib/src/ports/agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L19-L37)

## Step 5 — Write Your First Runtime

Here is the complete minimal example — it compiles, runs, and returns a live pi `Conversation` using only in-memory adapters:

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';

Future<void> main() async {
  // 1. Describe which model to use.
  final config = AgentRuntimeConfig(
    modelProvider: 'openai',          // must be non-empty
    modelId: 'gpt-4o',                // must be non-empty
    systemPrompt: 'You are a helpful assistant.',
    toolNames: const [],              // pi owns the tool registry
  );

  // 2. Inject all seven ports (in-memory for local dev).
  final ports = AgentPortRegistry(
    credentials: InMemoryAgentCredentialPort(),
    storage: InMemoryAgentStoragePort(),
    egress: InMemoryAgentEgressPort(),
    telemetry: InMemoryAgentTelemetryPort(),
    artifacts: InMemoryAgentArtifactPort(),
    approvals: InMemoryAgentApprovalPort(),
    lifecycle: InMemoryAgentLifecyclePort(),
  );

  // 3. Open the runtime — returns pi's own Conversation.
  final agent = ZuraffaAgent(config: config, ports: ports);
  final conversation = await agent.open();

  // 4. Use the conversation (pi's API — send messages, run the agent loop).
  //    See the pi package documentation for Conversation methods.
}
```

The `open()` call drives the lifecycle port in order (`onOpening` → `onOpened`), constructs the pi `Conversation` through the adapter, and returns it. If construction fails, the lifecycle port receives `onClosed` and the pi error is surfaced as-is — the wrapper defines no parallel error taxonomy.

Sources: [test/zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L1-L87), [lib/src/runtime/zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36)

## Step 6 — Add Governance (Optional)

The governance subsystem (issue #205) installs as a `ZuraffaExtension` — it rides pi's real hook surfaces without introducing a second policy engine. Create a `GovernancePolicy` that declares which tools are allowed, which are denied, their risk tiers, and redaction rules, then pass `GovernanceExtension.create(...)` to `open()`.

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';

final policy = GovernancePolicy(
  id: 'my-policy',
  toolAllowList: ['read_file', 'write_file'],
  toolDenyList: ['shell_exec'],
  riskTiers: {
    'write_file': RiskTier.high,
  },
  redactionRules: const [],
  requireApprovalForTiers: [RiskTier.high, RiskTier.critical],
  oversizedResultThreshold: 50000,
);

final governance = GovernanceExtension.create(
  policy,
  telemetry: ports.telemetry,
  artifacts: ports.artifacts,
  approvals: ports.approvals,
);

final conversation = await agent.open(extensions: [governance]);
```

The governance extension installs three hooks into pi's `AgentOptions`:

| Hook | When It Fires | What It Does |
|---|---|---|
| `beforeToolCall` | Before a tool executes | Default-deny check, deny-list, risk-tier classification, approval gate |
| `afterToolCall` | After a tool returns | PII scrubbing, fail-closed sanitizer, oversized-result artifact routing |
| `transformContext` | Before the provider call | Scrubs outgoing messages; a scrubber failure throws (no egress sent) |

The **default-deny** principle is central: a tool in neither the allow list nor the deny list is denied. High-risk tools (`RiskTier.high` / `RiskTier.critical`) are gated through the `AgentApprovalPort` with a 5-minute deadline.

Sources: [lib/src/governance/governance_extension.dart](lib/src/governance/governance_extension.dart#L37-L197), [lib/src/governance/entities/governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L12-L27), [lib/src/governance/entities/risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

## Step 7 — Extension Composition Semantics

When you pass multiple extensions, the `ExtensionBootstrap` composes them in installation order with well-defined short-circuit rules. Understanding these rules is essential for building non-trivial extension chains.

| Hook | Composition Rule | Short-Circuit Condition |
|---|---|---|
| `beforeToolCall` | Chain in order | First non-null `BeforeToolCallResult` replaces the tool call |
| `afterToolCall` | Chain in order | First non-null `AfterToolCallResult` replaces the result |
| `transformContext` | Pipeline (each receives prior output) | No short-circuit — all run in sequence |
| `convertToLlm` | First non-null wins | First extension with a converter is used |

Zero extensions means all hooks are null — the runtime behaves exactly as pi, with no wrapper interference.

Sources: [lib/src/extensions/extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L100), [lib/src/extensions/zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47)

## Project Structure at a Glance

The package follows an inside-out architecture. The diagram below maps the top-level directories under `lib/src/` to their roles:

```mermaid
flowchart TD
    subgraph lib["lib/src/"]
        CFG["config/\nAgentPortRegistry\n(7-port bundle)"]
        RT["runtime/\nZuraffaAgent facade +\nAgentRuntimeFactory"]
        PI["pi/\nPiRuntimeAdapter\n(the only pi constructor)"]
        EXT["extensions/\nZuraffaExtension +\nExtensionBootstrap"]
        GOV["governance/\nPolicy, hooks,\nresolver, risk tiers"]
        POR["ports/\n7 abstract interfaces +\nin-memory adapters"]
        DOM["domain/entities/\nZorphy-generated\nconfig + descriptors"]
        OBS["observability/\nAuditRecorder,\nSecretScrubber"]
        APP["approvals/\nApprovalGate"]
        ART["artifacts/\nArtifactRouter"]
        MCP["mcp/\nMcpAdapter (pi-mcp bridge)"]
        EVL["eval/\nEvalAdapter (pi-evals bridge)"]
        MOD["module/\nZuraffaAgentPackageModule\n(zuraffa DI seam)"]
        DI["di/\nPackage registrar"]
    end

    RT --> CFG
    RT --> PI
    RT --> EXT
    PI --> POR
    PI --> DOM
    EXT --> PI
    GOV --> EXT
    GOV --> OBS
    GOV --> APP
    GOV --> ART
    MOD --> DI
```

The `module/` and `di/` directories form the optional `PackageModule` seam — a consuming zuraffa application activates `ZuraffaAgentPackageModule` to register the package's contributed datasources into its DI container with zero manual registration.

Sources: [lib/zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L72), [lib/src/module/zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L41)

## Configuration Reference

The `AgentRuntimeConfig` entity is Zorphy-generated and carries five fields:

| Field | Type | Required | Purpose |
|---|---|---|---|
| `modelProvider` | `String` | Yes (non-empty) | Provider identifier (e.g. `'openai'`, `'anthropic'`, `'gemini'`) |
| `modelId` | `String` | Yes (non-empty) | Model identifier (e.g. `'gpt-4o'`, `'claude-3-5-sonnet'`) |
| `systemPrompt` | `String?` | No | System prompt prepended to the conversation |
| `thinkingLevel` | `String?` | No | pi `ThinkingLevel` name (parsed by the adapter; unknown values throw) |
| `toolNames` | `List<String>` | Yes (default `[]`) | Tool names — pi owns the registry, the wrapper does not validate against a catalog |

An empty `modelProvider` or `modelId` throws `ArgumentError` at `AgentRuntimeFactory` construction — before any pi object is created.

Sources: [lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L9-L17), [lib/src/runtime/agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50)

## Verifying Your Setup

Run the package's own test suite and static analysis to confirm your environment is correct:

```bash
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart test
dart analyze
```

For a full local CI run that mirrors the GitHub Actions pipeline (parsing `.github/workflows/*` at runtime rather than duplicating steps), use the provided script:

```bash
./scripts/local_ci.sh
```

Sources: [README.md](README.md#L73-L80), [scripts/local_ci.sh](scripts/local_ci.sh#L1-L57)

## Troubleshooting

| Symptom | Likely Cause | Fix |
|---|---|---|
| `ArgumentError` on `modelProvider` | Empty string passed | Provide a non-empty provider name |
| `ArgumentError` on `modelId` | Empty string passed | Provide a non-empty model identifier |
| `ArgumentError` on `thinkingLevel` | Unknown level name | Use a valid pi `ThinkingLevel` enum name |
| Missing `AgentPortRegistry` field | A port omitted | All seven are required — add the missing one |
| `SecretScrubberError` at runtime | Redaction failed on tool output | The governance extension fails closed (no egress); fix the scrubber or content |
| Build fails after `pub get` | `build_runner` not run | Run `dart run build_runner build --delete-conflicting-outputs` |

Sources: [lib/src/runtime/agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [lib/src/pi/pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [lib/src/governance/governance_extension.dart](lib/src/governance/governance_extension.dart#L100-L115)

## Where to Go Next

You now have a running `zuraffa_agent` runtime. The catalog progresses from here in two directions:

**Core Usage & Integration** — deepen your understanding of the runtime composition:
- [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations) — the full lifecycle from `open()` to conversation interaction
- [Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options) — replacing in-memory ports with production adapters
- [Composing Extensions and Governance Policies](5-composing-extensions-and-governance-policies) — advanced extension chains and policy resolution
- [Integrating Federated Platform Packages](6-integrating-federated-platform-packages) — the Android, iOS, and macOS method-channel bridges

**Development & Release Lifecycle** — contributing to the package itself:
- [Local Development and CI Verification](7-local-development-and-ci-verification) — the `local_ci.sh` gate and workflow parsing
- [Spec-Driven Delivery and Agent Workflow](8-spec-driven-delivery-and-agent-workflow) — the `specs/` directory and TDD receipt system
- [Publishing and Dependency Integrity](9-publishing-and-dependency-integrity) — the five-package fleet publish flow

For a deeper architectural understanding, continue to [Architecture & Runtime Design](10-architecture-and-runtime-design).