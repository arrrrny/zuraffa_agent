This page is the operational core of the package: how a host turns injected configuration into an **open pi runtime**, and what to do with the `Conversation` that comes back. The wrapper deliberately owns almost nothing here — it validates two strings, composes extensions, drives a lifecycle port, and hands you pi's own object. Everything conversational (the agent loop, provider calls, transcript, compaction) belongs to `pi`, so this page teaches you the *seam*, not a wrapper API. Adapter override mechanics live in [Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options); extension bodies live in [Composing Extensions and Governance Policies](5-composing-extensions-and-governance-policies).

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L8)

## The Mental Model: One Door, Two Injections

Opening a runtime is a single `Future<Conversation> open()` call on either `ZuraffaAgent` (the ergonomic facade) or `AgentRuntimeFactory` (the same thing without the wrapper). Both require exactly two inputs — an `AgentRuntimeConfig` describing the model, and an `AgentPortRegistry` bundling seven host adapters — and both return pi's `Conversation` unchanged, with no wrapper result type in the signature. The facade is a thin constructor over the factory, so choosing between them is a style decision, not a capability one.

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72)

The diagram below traces one successful `open()`. Note where the wrapper's responsibility ends: the factory composes hooks and drives lifecycle callbacks, the adapter touches storage and credentials, and pi constructs the conversation itself.

```mermaid
sequenceDiagram
    participant Host
    participant Facade as ZuraffaAgent
    participant Factory as AgentRuntimeFactory
    participant Bootstrap as ExtensionBootstrap
    participant Adapter as PiRuntimeAdapter
    participant Ports as Host Ports
    participant Pi as pi Conversation

    Host->>Facade: open(extensions: [...])
    Facade->>Factory: open(extensions)
    Factory->>Factory: validate modelProvider / modelId
    Factory->>Bootstrap: compose(extensions)
    Bootstrap-->>Factory: AgentExtensionHooks
    Factory->>Ports: lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Ports: storage.open()
    Ports-->>Adapter: SessionStorage
    Adapter->>Pi: Conversation.create(storage, model, hooks)
    Pi-->>Adapter: Conversation
    Adapter->>Ports: credentials.resolveApiKey (wired as getApiKey)
    Adapter-->>Factory: Conversation
    Factory->>Ports: lifecycle.onOpened()
    Factory-->>Host: pi Conversation
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L22-L33)

## Step 1 — Describe the Model with `AgentRuntimeConfig`

`AgentRuntimeConfig` is a generated value object with five fields, two of which the factory refuses to accept empty. `modelProvider` and `modelId` are validated **at construction time** of the factory, so a typo fails before any I/O happens; `systemPrompt` and `thinkingLevel` are optional and passed straight through to pi; `toolNames` is carried but not consumed by the open path, because pi owns the tool registry and this package has no catalog to check names against.

| Field | Type | Required | Effect at `open()` |
| --- | --- | --- | --- |
| `modelProvider` | `String` | yes, non-empty | becomes pi `Model.provider` |
| `modelId` | `String` | yes, non-empty | becomes pi `Model.modelId` |
| `systemPrompt` | `String?` | no | pi `Conversation.create(systemPrompt:)` |
| `thinkingLevel` | `String?` | no | parsed to pi `ThinkingLevel` by name |
| `toolNames` | `List<String>` | yes (may be empty) | carried only; pi resolves tools |

Sources: [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L12-L19), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L50-L58)

`thinkingLevel` is a **string in the config and an enum in pi**, and the adapter is the only place that translation happens. The accepted names are pi's `ThinkingLevel` values — `off`, `minimal`, `low`, `medium`, `high` — and anything else throws `ArgumentError` naming the offending value. Passing `null` means "let pi decide", which is pi's own default rather than a wrapper default.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L9-L17)

## Step 2 — Supply All Seven Ports (the Compiler Enforces It)

`AgentPortRegistry` declares seven required, non-nullable constructor arguments. This is the practical meaning of "no global service-locator fallback": omitting a port is a **compile error at your composition root**, not a runtime outcome the package could report. There is no `missingPort` result to catch and no `GetIt.instance` path to escape through.

| Port | In-memory adapter | Read during `open()`? |
| --- | --- | --- |
| `AgentStoragePort` | `InMemoryAgentStoragePort` | yes — `open()` yields pi's `SessionStorage` |
| `AgentCredentialPort` | `InMemoryAgentCredentialPort` | yes — `resolveApiKey` becomes pi's `getApiKey` |
| `AgentLifecyclePort` | `InMemoryAgentLifecyclePort` | yes — `onOpening` / `onOpened` / `onClosed` |
| `AgentEgressPort` | `InMemoryAgentEgressPort` | no (available to wrapper-initiated traffic) |
| `AgentTelemetryPort` | `InMemoryAgentTelemetryPort` | no |
| `AgentArtifactPort` | `InMemoryAgentArtifactPort` | no |
| `AgentApprovalPort` | `InMemoryAgentApprovalPort` | no |

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L10-L11), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L47-L57)

The four ports not read by the open path are still mandatory, and that is intentional: they are the injection surface that capability extensions (governance, artifacts, approvals) consume once installed. Each port ships a pure-Dart in-memory adapter beside its interface, and the same contract suite runs against in-memory and production adapters with no branching — which is why the in-memory path is a legitimate way to boot the whole package, not a stub.

Sources: [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L95-L101), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L19-L37), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L20-L33)

## Step 3 — Open the Runtime

Putting the two injections together yields the canonical open sequence. Every port literal must be present or the file will not compile; the `extensions` list is optional and defaults to empty, in which case the wrapper installs no hooks at all and the runtime behaves exactly as pi does.

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';

final config = AgentRuntimeConfig(
  modelProvider: 'openai',
  modelId: 'gpt-4o',
  systemPrompt: 'You are a helpful assistant.',
  thinkingLevel: 'off',
  toolNames: const [],
);

final ports = AgentPortRegistry(
  credentials: InMemoryAgentCredentialPort(),
  storage: InMemoryAgentStoragePort(),
  egress: InMemoryAgentEgressPort(),
  telemetry: InMemoryAgentTelemetryPort(),
  artifacts: InMemoryAgentArtifactPort(),
  approvals: InMemoryAgentApprovalPort(),
  lifecycle: InMemoryAgentLifecyclePort(),
);

final agent = ZuraffaAgent(config: config, ports: ports);
final conversation = await agent.open();   // pi's Conversation
```

Sources: [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L20-L44), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L23-L35), [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L13-L19)

Lifecycle is reported through the port, not returned as a value. The state machine is `unopened → opening → open → closing → closed`, and a **failed** open still terminates in `closed` with pi's error rethrown untouched — the wrapper authors no outcome type and translates no pi failure into its own taxonomy.

```mermaid
stateDiagram-v2
    [*] --> unopened
    unopened --> opening: open() called
    opening --> open: adapter returns Conversation
    opening --> closed: any error (rethrown as-is)
    open --> closing: host closes
    closing --> closed
    closed --> [*]
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L60-L71), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L8-L14), [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L72-L76)

Two behaviours are worth internalising before you write your first integration. First, validation is eager: an empty `modelProvider` or `modelId` throws `ArgumentError` from the factory constructor, before `open()` is ever called. Second, `open()` is not idempotent with respect to lifecycle — each call fires `onOpening` then `onOpened`, so a host that opens twice sees the callback sequence twice.

Sources: [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L26-L44), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L33)

## Step 4 — Run a Conversation

The returned object is pi's `Conversation`, and the wrapper re-exports pi's types so you never need a direct `pi` dependency to use it. A conversation turn is one call to `prompt()`, which accepts a `String`, a `List<ContentBlock>`, an `AgentMessage`, or a `List<AgentMessage>`; it persists your input, runs the agent to completion, persists every message the agent produces, and resolves with the live transcript.

| Member | Kind | What it does |
| --- | --- | --- |
| `prompt(input)` | `Future<List<AgentMessage>>` | append input, run to completion, return transcript |
| `messages` | `List<AgentMessage>` | current in-memory transcript |
| `events` | `Stream<AgentEvent>` | broadcast stream for this run |
| `isRunning` | `bool` | whether a run is in flight |
| `agent` / `session` | pi objects | escape hatches to pi's agent and session |
| `fork(atEntryId, summary:)` | `Future<String?>` | branch the session tree |
| `compact(...)` | `Future<bool>` | summarise old entries when over the context window |
| `resumeInterruptedTurn()` | `Future<bool>` | finish a turn interrupted mid-run |
| `hasPendingTurn` | `bool` | transcript ends on an unanswered user message |
| `close()` | `Future<void>` | release the event stream, keep storage resumable |

Sources: [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L14-L31), [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L46-L55)

Because `prompt()` runs to completion, progress reporting is done by **subscribing to the event stream**, not by awaiting intermediate values. `AgentEvent` is a sealed class, so a `switch` over it is exhaustive by construction — the compiler tells you when pi adds a variant.

```mermaid
flowchart TD
    A["conversation.prompt('hi')"] --> B["session.appendMessage(input)"]
    B --> C["agent.prompt(input)"]
    C --> D["events: AgentStart / TurnStart"]
    D --> E["events: MessageUpdate (streaming)"]
    E --> F["events: MessageEnd → persisted"]
    F --> G{"tool calls?"}
    G -- yes --> H["ToolExecutionStart / End"]
    H --> C
    G -- no --> I["TurnEnd → AgentEnd"]
    I --> J["prompt() returns List<AgentMessage>"]
```

Sources: [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L46-L51), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L19-L24)

| Event | Payload you care about |
| --- | --- |
| `AgentStart` / `AgentEnd` | `sessionId?` / all messages produced this run |
| `TurnStart` / `TurnEnd` | — / assistant message plus that turn's tool results |
| `MessageStart` / `MessageUpdate` / `MessageEnd` | the message being streamed or completed |
| `ToolExecutionStart` / `Update` / `End` | `toolCallId`, `toolName`, `args`, partial or final result, `isError` |

Sources: [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L22-L24), [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L48-L51)

Steering and interruption are pi's, reached through `conversation.agent`: queue a message for the next turn, abort the current run, or wait for idle. The wrapper adds no steering queue, no run token, and no cancellation layer of its own — a design consequence of the rule that pi owns every agent loop.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L8), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L64-L69)

## Troubleshooting the Open Path

| Symptom | Cause | Resolution |
| --- | --- | --- |
| `The named parameter 'credentials' is required` | a port omitted from `AgentPortRegistry` | supply all seven; there is no runtime fallback |
| `ArgumentError` on `config.modelProvider` / `config.modelId` | empty string in config | set non-empty values before constructing the factory |
| `ArgumentError` on `thinkingLevel` | name is not a pi `ThinkingLevel` | use `off`, `minimal`, `low`, `medium`, `high`, or omit |
| lifecycle records `opening, closed` | construction threw | read the rethrown pi error; the wrapper adds no wrapper-level cause |
| lifecycle records `opening, opened` | success | proceed to `prompt()` |
| provider rejects the call | `resolveApiKey` returned `null` for the provider | store the key through the credential port |

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L17-L31), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L8-L18)

## Where to Go Next

You now have an open `Conversation`. To make the runtime production-shaped, continue with [Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options) for real storage, credentials, and adapter overrides; then [Composing Extensions and Governance Policies](5-composing-extensions-and-governance-policies) to pass extensions into `open(extensions: [...])`. For the internal ordering of validation, composition, and lifecycle, read [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration) and [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports).