Zuraffa Agent holds no capability of its own. Every effectful operation a host might need to control — reading a secret, writing a transcript, sending bytes over a network, asking a human — crosses a named interface before it reaches the outside world. This page documents those seven interfaces, the aggregate that binds them, and the single contract suite that keeps the test doubles and the production adapters behaviourally indistinguishable. The scope stops at the port layer: how the ports are threaded into pi construction belongs to [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports), and how the registry reaches the composition root belongs to [Zuraffa PackageModule and DI Registrar Seam](14-zuraffa-packagemodule-and-di-registrar-seam).

## First Principles: Why Ports Instead of a Service Locator

The design constraint is stated as a requirement rather than a preference: business logic **MUST NOT** read a global `GetIt.instance`; it depends on the injected contracts, and every port **MUST** be a required non-nullable constructor argument so that a missing port is a compile error rather than a runtime outcome. That single decision eliminates an entire class of defect. There is no `missingPort` check anywhere in the registry because the type system already proves that branch unreachable — the absence of defensive code is itself the evidence that the invariant holds structurally rather than procedurally.

The second constraint is technological agnosticism. A port signature names no concrete WebView, no MCP socket, no provider SDK, and no browser package; the package is forbidden from importing any browser package or host application. This is what makes the same binary usable from a CLI, a mobile shell, and a test runner without conditional compilation. The contract document restates the rule in its negative form: business logic depends on these interfaces, never on `GetIt.instance`, a concrete WebView, an MCP socket, or a provider SDK.
Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L8), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L182-L187), [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L5-L11)

## The Registry as a Compile-Time Proof

All seven ports are collected into one immutable value object. Because every field is `required` and non-nullable in a `const` constructor, the compiler rejects any composition root that omits one — the failure surfaces at the call site that builds the registry, not inside a running agent loop.

```mermaid
classDiagram
    class AgentPortRegistry {
        +AgentCredentialPort credentials
        +AgentStoragePort storage
        +AgentEgressPort egress
        +AgentTelemetryPort telemetry
        +AgentArtifactPort artifacts
        +AgentApprovalPort approvals
        +AgentLifecyclePort lifecycle
    }
    class AgentCredentialPort {
        <<interface>>
        +resolveApiKey(provider) Future~String?~
        +storeApiKey(provider, key) Future~void~
        +clearApiKey(provider) Future~void~
    }
    class AgentStoragePort {
        <<interface>>
        +open() Future~SessionStorage~
        +close() Future~void~
    }
    class AgentEgressPort {
        <<interface>>
        +send(request) Future~AgentHttpResponse~
    }
    class AgentTelemetryPort {
        <<interface>>
        +recordSpan(span) void
        +recordEvent(event) void
        +recordError(error, trace) void
    }
    class AgentArtifactPort {
        <<interface>>
        +store(kind, bytes) Future~AgentArtifactDescriptor~
        +resolve(id) Future~List~int~?~
    }
    class AgentApprovalPort {
        <<interface>>
        +request(request) Future~ApprovalDecision~
    }
    class AgentLifecyclePort {
        <<interface>>
        +onOpening() Future~void~
        +onOpened() Future~void~
        +onClosing() Future~void~
        +onClosed() Future~void~
    }
    AgentPortRegistry *-- AgentCredentialPort
    AgentPortRegistry *-- AgentStoragePort
    AgentPortRegistry *-- AgentEgressPort
    AgentPortRegistry *-- AgentTelemetryPort
    AgentPortRegistry *-- AgentArtifactPort
    AgentPortRegistry *-- AgentApprovalPort
    AgentPortRegistry *-- AgentLifecyclePort
```

The composition is **total and non-optional**: there is no nullable field, no default adapter, and no lazy lookup. A host that wants in-memory behaviour for local runs must still say so explicitly by passing the in-memory adapters, which keeps the dependency direction honest in both directions.
Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L10-L37)

## The Seven Ports in Detail

Each port file follows the same internal shape: a `library` doc comment naming the requirement it satisfies, the abstract interface, any value types the interface needs, and a pure-Dart in-memory implementation colocated in the same file. Colocation matters — the contract rule requires the in-memory adapter to live under `lib/src/ports/` alongside its interface, so a reader never has to hunt across directories to learn how a port behaves in tests.

| Port | Operations | Return / Value Types | Production Adapter Supplied By |
|---|---|---|---|
| `AgentCredentialPort` | `resolveApiKey`, `storeApiKey`, `clearApiKey` | `Future<String?>`, `Future<void>` | Keychain, secret manager, encrypted store |
| `AgentStoragePort` | `open`, `close` | pi's own `SessionStorage` | JSONL, Hive, remote store |
| `AgentEgressPort` | `send` | `AgentHttpResponse` over `AgentHttpRequest` | Proxy, allowlist, audited HTTP client |
| `AgentTelemetryPort` | `recordSpan`, `recordEvent`, `recordError` | `void` (synchronous) | Host telemetry backend |
| `AgentArtifactPort` | `store`, `resolve` | `AgentArtifactDescriptor`, `List<int>?` | Blob store, filesystem, remote bucket |
| `AgentApprovalPort` | `request` | `ApprovalDecision` over `AgentApprovalRequest` | Human notification / UI prompt |
| `AgentLifecyclePort` | `onOpening`, `onOpened`, `onClosing`, `onClosed` | `Future<void>` | Host setup/teardown |

Two ports deliberately borrow pi's types rather than declaring their own. `AgentStoragePort.open` returns pi's `SessionStorage` directly because the wrapper defines no storage handle of its own — an architectural decision to avoid a second storage abstraction that would need translating. `AgentEgressPort`, by contrast, declares `AgentHttpRequest` and `AgentHttpResponse` in its own file precisely because pi has no HTTP seam to borrow: pi's provider transport is pi's, and this port exists so a host can route *wrapper-initiated* traffic through its own egress.
Sources: [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L18), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L17), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L40)

### Nullability as a Semantic Signal

Three ports encode "absent" as `null` rather than as a sentinel type, and the contract document is explicit that this is intentional. `resolveApiKey` returns `null` when a provider is not configured; `AgentArtifactPort.resolve` returns `null` for an unknown id, and there is deliberately **no** `AgentArtifactRef` wrapper type — callers who need to distinguish "missing" from "empty" inspect the descriptor they already hold from `store`. This keeps the surface minimal at the cost of pushing one branch to the caller, a trade the design accepts in exchange for not inventing a value object per absence case.
Sources: [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L8-L12), [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L58-L70)

### Synchronous Versus Asynchronous Telemetry

`AgentTelemetryPort` is the only port whose methods return `void` rather than a `Future`. Recording a span, event, or error must never become an await point in an agent loop, so the interface makes backpressure structurally impossible: an implementation cannot block the caller even if it wanted to. The in-memory adapter reflects this by collecting into three plain lists.
Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L24-L45)

### The Provisional Approval Shape

`AgentApprovalPort` carries an explicit caveat in its documentation: `AgentApprovalRequest` and `ApprovalDecision` are the port's own minimal shape until pi#12's durable signals land, at which point governance work bridges the two. The wrapper does not claim a durable approval gate. This is a documented seam of incompleteness rather than an oversight — the type is small enough that a future bridge is a local change.
Sources: [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L1-L28)

## The Contract Model: One Suite, No Branching

The contract model is the mechanism that prevents the in-memory adapters from drifting away from what a production adapter must satisfy. The suite in `test/ports/` runs against the in-memory adapters with **no per-adapter branching**, and a host's production adapter runs the identical assertions. Concretely, each group constructs the in-memory port, exercises the full operation set, and asserts both the returned value and the recorded side effect.

```mermaid
flowchart TD
    A["Contract suite<br/>test/ports/ports_contract_test.dart"] --> B["In-memory adapter<br/>lib/src/ports/*.dart"]
    A -. "identical assertions,<br/>no branching" .-> C["Host production adapter<br/>(keychain, JSONL, proxy...)"]
    B --> D{"FR-008 / SC-002<br/>satisfied"}
    C --> D
    D --> E["Host injects<br/>AgentPortRegistry"]
    E --> F["AgentRuntimeFactory.open"]
```

The assertions are behavioural, not structural. The credential group asserts a `resolve → store → resolve → clear → resolve` round-trip ending back at `null`. The storage group asserts that `open` yields something that `isA<SessionStorage>()` and that `close` releases it. The egress group asserts the scripted status code is returned *and* that the request was recorded, checking `port.requests.single.url`. The artifact group asserts the descriptor's `kind` and `byteCount`, that `resolve` round-trips the bytes, and that an unknown id yields `null`. The approval group asserts the scripted decision is returned and the request recorded. The lifecycle group asserts exact callback ordering: `['opening', 'opened', 'closing', 'closed']`.
Sources: [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L95), [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L95-L101)

## How the Runtime Actually Consumes the Ports

Only three of the seven ports are touched by the runtime's own code paths today, and knowing which ones is the fastest way to understand the wrapper's actual dependency surface. The lifecycle port is driven by the factory around construction; storage and credentials are consumed inside the pi construction boundary.

```mermaid
sequenceDiagram
    participant Host
    participant Factory as AgentRuntimeFactory
    participant Lifecycle as AgentLifecyclePort
    participant Adapter as PiRuntimeAdapter
    participant Storage as AgentStoragePort
    participant Creds as AgentCredentialPort
    Host->>Factory: open(extensions)
    Factory->>Factory: compose extensions into hooks
    Factory->>Lifecycle: onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Storage: open()
    Storage-->>Adapter: SessionStorage
    Adapter->>Creds: resolveApiKey as getApiKey
    Adapter-->>Factory: Conversation
    Factory->>Lifecycle: onOpened()
    Factory-->>Host: pi Conversation
    Note over Factory,Lifecycle: on failure: onClosed() then rethrow
```

The factory calls `onOpening`, delegates to the adapter, then calls `onOpened` on success. On failure it calls `onClosed` and rethrows the original pi error as-is — there is no wrapper-authored outcome type and no translation of pi failures into a wrapper taxonomy. Note the asymmetry the code makes visible: a failed open produces `closed` without a preceding `closing`, which matches the documented state transitions rather than a symmetric teardown.

Inside the adapter, `ports.storage.open()` supplies the `SessionStorage` handed to `Conversation.create`, and `ports.credentials.resolveApiKey` is passed as the `getApiKey` callback — a method tear-off, so pi calls back into the host's credential adapter on demand rather than receiving a resolved key up front. The remaining four ports — egress, telemetry, artifacts, approvals — are injected and contract-verified but not yet consumed by the runtime's own paths; they are the seams that governance and host integrations plug into.
Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L58)

## In-Memory Adapters as the Default Test Substrate

Every port ships an in-memory implementation with a scriptable surface, which is what makes the contract suite runnable with no external dependencies. The table below records what each double exposes for assertion, since that surface is the practical difference between the seven when writing tests.

| In-Memory Adapter | Recording Surface | Scriptable Input |
|---|---|---|
| `InMemoryAgentCredentialPort` | private key map | constructor-free; mutate via `storeApiKey` |
| `InMemoryAgentStoragePort` | private `SessionStorage?` | none; backed by pi's `InMemorySessionStorage` |
| `InMemoryAgentEgressPort` | `List<AgentHttpRequest> requests` | `response` field / constructor |
| `InMemoryAgentTelemetryPort` | `spans`, `events`, `errors` lists | none |
| `InMemoryAgentArtifactPort` | private byte map + sequence counter | `store(kind, bytes)` |
| `InMemoryAgentApprovalPort` | `List<AgentApprovalRequest> requests` | `decision` field / constructor |
| `InMemoryAgentLifecyclePort` | `List<String> calls` | none; records order |

Two implementation details are worth noting because they affect test determinism. `InMemoryAgentArtifactPort` generates ids from a monotonic `_seq` counter (`artifact-0`, `artifact-1`, …) and stores `List.unmodifiable(bytes)`, so a caller mutating the input list after `store` cannot corrupt the recorded artifact. `InMemoryAgentStoragePort` awaits `init()` on the underlying pi storage before returning it, so the handle a test receives is already usable rather than lazily initialised.
Sources: [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L16-L30), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L19-L37)

## What This Page Does Not Cover

The ports are the input side of the runtime; three adjacent concerns are documented separately. The lifecycle ordering shown above is only half the story — the full state machine and factory responsibilities are in [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration). The fact that `AgentStoragePort` returns pi's `SessionStorage` and that the package re-exports `package:pi/pi.dart` so hosts need not depend on pi directly is a type-boundary decision covered in [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports). And the approval port's provisional shape is the seam that high-risk tool approvals build on, which is the subject of [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling).

For the security rationale behind routing egress and credentials through host-controlled adapters rather than the agent itself, continue to [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls).