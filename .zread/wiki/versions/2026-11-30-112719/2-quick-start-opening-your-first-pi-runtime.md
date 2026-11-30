This page walks you through opening your first pi runtime using `zuraffa_agent` — from installing the package to receiving a live `Conversation` object from pi. By the end, you will have a working runtime running entirely on in-memory adapters, with a clear mental model of the three-layer construction pipeline and the seven ports you must supply.

## Prerequisites

Before you begin, ensure your environment meets these requirements:

| Requirement | Value |
|---|---|
| Dart SDK | `^3.11.0` |
| `zuraffa_agent` version | `8.0.0` (next-major clean break) |
| `pi` dependency | `^0.2.0` (resolved transitively) |

Add the dependency to your `pubspec.yaml`:

```yaml
dependencies:
  zuraffa_agent: ^8.0.0
```

Then import the single library file — every type you need is re-exported from one entry point, including pi's own types:

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';
```

The package re-exports `package:pi/pi.dart` so you never need a direct `pi` dependency in your host code.

Sources: [pubspec.yaml](pubspec.yaml#L1-L43), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L77)

## The Construction Pipeline at a Glance

Opening a pi runtime is a three-stage pipeline. The `ZuraffaAgent` facade (or the lower-level `AgentRuntimeFactory`) orchestrates all three stages in a single `open()` call:

```mermaid
flowchart LR
    A["AgentRuntimeConfig\n(provider, model, prompt)"] --> C
    B["AgentPortRegistry\n(7 host ports)"] --> C
    C["AgentRuntimeFactory.open()"] --> D["ExtensionBootstrap\n.compose(extensions)"]
    D --> E["PiRuntimeAdapter\n.open(config, ports, hooks)"]
    E --> F["pi Conversation\n(ready for prompts)"]
```

The **factory** validates configuration, composes extension hooks, drives the lifecycle port, and delegates the actual pi construction to the **adapter**. The adapter is the single file that calls `Conversation.create(...)` from pi — pi signature changes are absorbed there, not in your host code.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L74), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L84)

## Step 1 — Build the Runtime Configuration

`AgentRuntimeConfig` is a Zorphy-generated value object carrying the model selection and optional system prompt. Two fields are validated as non-empty at factory construction time — an empty `modelProvider` or `modelId` throws an `ArgumentError` immediately:

```dart
final config = AgentRuntimeConfig(
  modelProvider: 'openai',          // required, non-empty
  modelId: 'gpt-4o',               // required, non-empty
  systemPrompt: 'You are a helpful assistant.',  // optional
  thinkingLevel: null,              // optional pi ThinkingLevel name
  toolNames: const [],              // host-contributed tool names
);
```

| Field | Type | Required | Purpose |
|---|---|---|---|
| `modelProvider` | `String` | Yes (non-empty) | pi model/provider selector |
| `modelId` | `String` | Yes (non-empty) | Model identifier passed to pi `Model` |
| `systemPrompt` | `String?` | No | System prompt for the conversation |
| `thinkingLevel` | `String?` | No | pi `ThinkingLevel` enum name (e.g. `"high"`) |
| `toolNames` | `List<String>` | No (defaults `[]`) | Tool names; pi owns the registry |

Sources: [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L1-L18), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50)

## Step 2 — Supply the Seven Host Ports

`AgentPortRegistry` bundles seven technology-agnostic ports. **Every port is a required, non-nullable constructor argument** — if you omit one, your code does not compile. There is no global service-locator fallback; the type system itself enforces completeness.

```dart
final ports = AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort(),
  storage:     InMemoryAgentStoragePort(),
  egress:      InMemoryAgentEgressPort(),
  telemetry:   InMemoryAgentTelemetryPort(),
  artifacts:   InMemoryAgentArtifactPort(),
  approvals:   InMemoryAgentApprovalPort(),
  lifecycle:   InMemoryAgentLifecyclePort(),
);
```

| Port | Interface | In-Memory Adapter | Responsibility |
|---|---|---|---|
| `credentials` | `AgentCredentialPort` | `InMemoryAgentCredentialPort` | Resolve/store provider API keys |
| `storage` | `AgentStoragePort` | `InMemoryAgentStoragePort` | Open pi `SessionStorage` (transcript store) |
| `egress` | `AgentEgressPort` | `InMemoryAgentEgressPort` | Route wrapper-initiated HTTP traffic |
| `telemetry` | `AgentTelemetryPort` | `InMemoryAgentTelemetryPort` | Record spans, events, errors |
| `artifacts` | `AgentArtifactPort` | `InMemoryAgentArtifactPort` | Persist/resolve oversized binary results |
| `approvals` | `AgentApprovalPort` | `InMemoryAgentApprovalPort` | Present approval requests to a human |
| `lifecycle` | `AgentLifecyclePort` | `InMemoryAgentLifecyclePort` | Receive `onOpening`/`onOpened`/`onClosing`/`onClosed` |

The in-memory adapters are **pure Dart** (no `dart:io`, no platform channels) and pass the same contract tests as production adapters. You can mix and match: use a production keychain adapter for `credentials` and an in-memory store for `storage`.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L38), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L34), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L38), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L1-L32), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L58), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L1-L46), [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L1-L31), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L1-L44)

## Step 3 — Open the Runtime

Choose either the `ZuraffaAgent` facade (recommended for hosts) or the `AgentRuntimeFactory` directly (useful in tests that need to inject a fake adapter):

```dart
// Option A — Facade (recommended)
final agent = ZuraffaAgent(config: config, ports: ports);
final conversation = await agent.open();

// Option B — Factory directly
final factory = AgentRuntimeFactory(config: config, ports: ports);
final conversation = await factory.open();
```

Both return pi's own `Conversation` object. The `open()` call drives the lifecycle port in order — `onOpening()` fires before construction, `onOpened()` fires on success, and `onClosed()` fires if construction throws (the pi error is re-thrown as-is, with no wrapper-authored outcome type).

```mermaid
sequenceDiagram
    participant Host
    participant Factory
    participant Lifecycle
    participant Adapter
    participant Pi

    Host->>Factory: open()
    Factory->>Factory: validate config (provider, modelId)
    Factory->>Factory: compose extensions → hooks
    Factory->>Lifecycle: onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Pi: Conversation.create(storage, model, ...)
    Pi-->>Adapter: Conversation
    Adapter->>Adapter: install hooks on conversation.agent
    Adapter-->>Factory: Conversation
    Factory->>Lifecycle: onOpened()
    Factory-->>Host: Conversation
```

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L1-L37), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L73), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70)

## Step 4 — Use the Conversation

The returned `Conversation` is pi's own type. You interact with it using pi's API — submit prompts, read the event stream, and access the agent:

```dart
await conversation.prompt('Hello, world!');
final events = conversation.events;  // pi Stream<AgentEvent>
```

The wrapper defines no parallel result model. Every object you read off the conversation — messages, events, tool results — is a pi type.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L8), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13)

## Optional — Install Extensions Through the Seam

The `open()` method accepts an optional list of `ZuraffaExtension` objects. Extensions carry hook bodies (not policy) that compose into pi's four hook surfaces. With **zero extensions**, every hook is `null` and the runtime behaves exactly as pi does.

```dart
final extension = ZuraffaExtension(
  id: 'my-extension',
  beforeToolCall: (ctx, {isAborted}) async {
    // Return null to allow; return a BeforeToolCallResult to deny.
    return null;
  },
);

final conversation = await agent.open(extensions: [extension]);
```

| Hook | pi Surface | Composition Rule |
|---|---|---|
| `beforeToolCall` | `AgentOptions.beforeToolCall` | Chains in order; first non-null result short-circuits |
| `afterToolCall` | `AgentOptions.afterToolCall` | Chains in order; first non-null result short-circuits |
| `transformContext` | `AgentOptions.transformContext` | Threads output of each hook into the next |
| `convertToLlm` | `AgentOptions.convertToLlm` | First non-null hook wins (no chaining) |

The governance capability (allowlists, risk tiers, PII scrubbing, audit) ships as one such `ZuraffaExtension` via `GovernanceExtension.create(...)`. You will explore that in the [Governance and Safety](10-governance-policy-model-and-deterministic-policy-merging) section.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L48), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L101), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L39)

## Complete Working Example

Here is a self-contained script that opens a runtime, submits a prompt, and reads the event stream — all on in-memory adapters:

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';

Future<void> main() async {
  final config = AgentRuntimeConfig(
    modelProvider: 'scripted',
    modelId: 'scripted-model',
    systemPrompt: 'You are a helpful assistant.',
    toolNames: const [],
  );

  final ports = AgentPortRegistry(
    credentials: InMemoryAgentCredentialPort(),
    storage:     InMemoryAgentStoragePort(),
    egress:      InMemoryAgentEgressPort(),
    telemetry:   InMemoryAgentTelemetryPort(),
    artifacts:   InMemoryAgentArtifactPort(),
    approvals:   InMemoryAgentApprovalPort(),
    lifecycle:   InMemoryAgentLifecyclePort(),
  );

  final agent = ZuraffaAgent(config: config, ports: ports);
  final conversation = await agent.open();

  await conversation.prompt('Hello, world!');
  // conversation.events is a pi Stream<AgentEvent>
}
```

Sources: [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L1-L87), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L1-L167)

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Compile error: `The named parameter 'credentials' is required` | A port is missing from `AgentPortRegistry` | Supply all seven ports — the type system enforces this |
| `ArgumentError` at construction | `modelProvider` or `modelId` is empty | Provide non-empty strings for both |
| `ArgumentError: unknown pi ThinkingLevel` | `thinkingLevel` string does not match any pi enum name | Use a valid `ThinkingLevel` name (e.g. `"low"`, `"medium"`, `"high"`) or omit the field |
| Lifecycle calls show `['opening', 'closed']` | The adapter threw during construction | Check the re-thrown pi error — the wrapper surfaces it as-is |
| Hooks are all null at runtime | No extensions passed to `open()` | Pass `extensions: [yourExtension]` to `open()` |

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L60-L71)

## Where to Go Next

You now have a running pi runtime. The catalog progresses from here in two directions:

- **Understand the architecture** — read [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns) to understand the boundary between this package and pi, then [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root) for a deeper look at the seven ports.
- **Add governance** — proceed to [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging) to install the governance extension through the seam you just used.
- **Set up your full environment** — visit [Setting Up the Development Environment](3-setting-up-the-development-environment) for build_runner, linting, and the full CI pipeline.