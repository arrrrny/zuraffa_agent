Every agent runtime needs the same handful of external capabilities — credentials, storage, network egress, telemetry, artifact persistence, human approval, and lifecycle signalling — yet a portable agent package must not hard-wire any single technology to them. This page documents how `zuraffa_agent` expresses those capabilities as **seven technology-agnostic ports**, how it bundles them into a single **injected registry**, and how the **composition root** wires that registry (plus configuration) into a live pi runtime. The governing rule is simple and enforced by the type system: business logic depends on injected contracts, never on a global service locator.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L8), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L182-L187)

## The Port Model: Capabilities as Contracts

A *port* in this package is an abstract Dart interface that names one host capability without prescribing how the host implements it. Each port lives in its own file under `lib/src/ports/`, is exported from the package barrel, and ships with a pure-Dart `InMemory…` adapter used by tests and local runs. The host supplies the production adapter (keychain, JSONL/Hive store, proxy egress, a telemetry backend); the package ships only the contract and an in-memory reference implementation. This mirrors the `zuraffa_permissions` / `zuraffa_notifications` pattern the wrapper was generated against, keeping business logic free of any global `GetIt.instance` read.

Sources: [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L18), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L104-L119)

The seven ports divide cleanly by responsibility. The table below summarizes each port's single method surface and the value types it owns — several ports define their own minimal request/response shapes precisely because pi exposes no seam to borrow for them.

| Port | Responsibility | Key surface | Owns value types? |
|------|----------------|-------------|-------------------|
| `AgentCredentialPort` | Resolve/store/clear provider API keys | `resolveApiKey`, `storeApiKey`, `clearApiKey` | No |
| `AgentStoragePort` | Open/close the pi `SessionStorage` | `open`, `close` | No (returns pi's `SessionStorage`) |
| `AgentEgressPort` | Route wrapper-initiated HTTP through host egress | `send` | Yes (`AgentHttpRequest`/`Response`) |
| `AgentTelemetryPort` | Record spans, events, errors | `recordSpan`, `recordEvent`, `recordError` | Yes (`AgentSpan`, `AgentTelemetryEvent`) |
| `AgentArtifactPort` | Persist/resolve binary artifacts | `store`, `resolve` | No (returns Zorphy `AgentArtifactDescriptor`) |
| `AgentApprovalPort` | Present approvals to a human | `request` | Yes (`AgentApprovalRequest`, `ApprovalDecision`) |
| `AgentLifecyclePort` | Signal open/close lifecycle | `onOpening`, `onOpened`, `onClosing`, `onClosed` | No |

Sources: [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L8-L17), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L9-L40), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L8-L29), [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L10-L14), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L9-L28), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L8-L14)

Two design decisions stand out. First, `AgentStoragePort` deliberately returns **pi's own `SessionStorage`** rather than a wrapper-defined handle — the wrapper defines no storage abstraction of its own, so the host's production adapter is the only thing between the package and the concrete store. Second, `AgentEgressPort` and `AgentApprovalPort` carry their own value types (`AgentHttpRequest`/`AgentHttpResponse`, `AgentApprovalRequest`/`ApprovalDecision`) explicitly because pi has no HTTP or durable-approval seam to reuse; these are the port's own minimal shapes until pi#12's durable signals land.

Sources: [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L6), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L7), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L1-L7)

## The Registry: Compile-Time Completeness

The seven ports are not passed individually — they are bundled into a single `AgentPortRegistry` whose constructor marks **all seven fields `required` and non-nullable**. This is the concrete meaning of FR-006's "no global service-locator fallback": there is no `missingPort` runtime check because the type system already proves a missing port unreachable. A host that forgets a port fails to compile at the composition root, not at runtime in production. The registry is a `const`-constructible value object, so a fully-composed set of in-memory adapters is itself a compile-time constant.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L182-L187)

```mermaid
graph TD
    subgraph Host["Host Composition"]
        C["AgentRuntimeConfig<br/>(provider, model, prompt, tools)"]
        R["AgentPortRegistry<br/>(7 required ports)"]
    end
    subgraph Ports["Injected Ports"]
        P1["credentials"]
        P2["storage"]
        P3["egress"]
        P4["telemetry"]
        P5["artifacts"]
        P6["approvals"]
        P7["lifecycle"]
    end
    R --> P1 & P2 & P3 & P4 & P5 & P6 & P7
    C --> FAC["AgentRuntimeFactory<br/>(composition root)"]
    R --> FAC
    FAC --> OUT["pi Conversation"]
```

The diagram above shows the two inputs the composition root consumes — configuration and the port registry — and the single output it produces. Each port is independently injectable, so a host may mix a production adapter for one capability with an in-memory adapter for another; the contract suite runs per-adapter without branching.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L33), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L140-L142)

## The Composition Root: Where Injection Becomes a Runtime

The composition root is `AgentRuntimeFactory`. It holds the injected `AgentRuntimeConfig` and `AgentPortRegistry`, validates what composition can leave wrong (a non-empty `modelProvider` and `modelId`), composes installed extensions into pi hooks, drives the lifecycle port, and constructs the runtime through the `PiRuntimeAdapter`. The `ZuraffaAgent` facade is a thin ergonomic wrapper that simply forwards to a factory it builds from the same `config` + `ports` pair — it owns no loop, no result model, and no policy of its own.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L50), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L17-L36)

The `open` method makes the lifecycle port's state machine concrete. It fires `onOpening`, attempts construction, fires `onOpened` on success, and — critically — fires `onClosed` and rethrows the pi error *as-is* on failure. There is no wrapper-authored outcome type translating pi's failure into a taxonomy; the composition root surfaces exactly what pi raised.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L46-L55)

```mermaid
sequenceDiagram
    participant Host
    participant Factory as AgentRuntimeFactory
    participant Life as AgentLifecyclePort
    participant Adapter as PiRuntimeAdapter
    participant Pi as pi Conversation
    Host->>Factory: open(extensions)
    Factory->>Factory: _validateConfig()
    Factory->>Life: onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Pi: Conversation.create(storage, model, getApiKey)
    Pi-->>Adapter: Conversation
    Adapter-->>Factory: Conversation
    Factory->>Life: onOpened()
    Factory-->>Host: Conversation
    Note over Factory,Life: on failure: onClosed() then rethrow pi error
```

The actual construction is confined to `PiRuntimeAdapter`, the only file that builds pi's runtime. It opens the injected storage, calls `Conversation.create` with the config's provider/model and `ports.credentials.resolveApiKey` as the key resolver, and installs the composed extension hooks onto the agent. This boundary absorbs pi construction/lifecycle drift so a pi signature change touches the adapter, not every host — a topic expanded in [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter).

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L10-L16)

## Two Registration Seams: Explicit DI vs. PackageModule

The package offers two ways for a host to wire it in, and they are complementary rather than competing. The **explicit composition root** (`AgentPortRegistry` + `AgentRuntimeConfig` → `ZuraffaAgent`/`AgentRuntimeFactory`) is the primary path and the one the type system guards. The **optional `PackageModule` seam** (`ZuraffaAgentPackageModule`) lets a consuming zuraffa app activate the package additively: the module's `registerDependencies` delegates to a generated `registerZuraffaAgentPackage(di)` registrar, participating in the engine lifecycle (`registerDependencies → onInit → onReady → onDispose`) with zero manual registration. The registrar is currently empty because no entities have been generated yet — a module-only package is a valid edge case.

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L6-L40), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L9-L17), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L10-L17)

| Aspect | Explicit composition root | PackageModule seam |
|--------|---------------------------|--------------------|
| Entry type | `ZuraffaAgent` / `AgentRuntimeFactory` | `ZuraffaAgentPackageModule` |
| Input | `AgentRuntimeConfig` + `AgentPortRegistry` | zuraffa `ZuraffaDIContainer` |
| Completeness guarantee | Compile-time (required ports) | Additive registration (may be empty) |
| Lifecycle | `open`/`onClosed` via `AgentLifecyclePort` | `registerDependencies → onReady → onDispose` |
| Generated by | Hand-composed by host | `zfa package create` (spec 025) |

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L28), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72)

The `PackageModule` also pins a `zuraffaSdkConstraint` (`^7.6.1`) that `ZuraffaEngine.registerPackage` validates against the running version, rejecting major mismatches with a clear error — the module is a first-class zuraffa citizen, not a parallel agent framework. The full DI-registration lifecycle is covered in [Package Module and DI Registration in the zuraffa Ecosystem](9-package-module-and-di-registration-in-the-zuraffa-ecosystem).

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L13-L23)

## Why Injection, Not a Service Locator

The architectural payoff of this design is enforced, not merely documented. Two guardrails make the port model trustworthy. The **per-port contract suite** runs identical assertions against the in-memory adapters that a production adapter must also pass — a credential round-trip, a storage open/close, an egress send, and so on — with no per-adapter branching. The **forbidden-import guard** scans every `lib/` source and fails the build if any file reads `GetIt.instance`, imports a browser package, or carries a parallel runtime (`LlmToolLoop`/`MissionRunner`). Together they guarantee that a host can boot the entire package from pure-Dart in-memory adapters and that no business-logic path ever reaches for a global.

Sources: [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L30), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L50-L59), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L117-L119)

This is the structural contract every host depends on: technology-agnostic ports, in-memory reference adapters, and explicit injectable DI keep the package portable and testable. The guardrail mechanics are detailed further in [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails).

Sources: [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L10), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L113-L119)

## Where to Go Next

Having seen how capabilities are injected and composed, follow the construction path inward: [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter) traces exactly how `PiRuntimeAdapter` builds pi's `Conversation`, and [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions) shows how `ExtensionBootstrap` turns installed extensions into the four composed hooks the adapter installs. For the broader ownership boundary that motivates all of this, return to [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns).