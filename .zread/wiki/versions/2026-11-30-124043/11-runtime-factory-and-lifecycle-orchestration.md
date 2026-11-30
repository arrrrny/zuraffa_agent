Opening a runtime in this package is a single `await` at the call site, but behind it sits a deliberately short chain of three collaborators: a **factory** that validates and sequences, a **bootstrap** that folds extensions into one hook set, and an **adapter** that is the only place pi is ever constructed. This page dissects that chain — what the factory checks, the exact order in which lifecycle callbacks fire, what the construction boundary absorbs, and what happens when construction fails. It is the mechanical companion to [Architecture & Runtime Design](10-architecture-and-runtime-design), which explains why the boundary exists at all.

## The Three-Stage Open Path

`AgentRuntimeFactory` is the orchestrator; it owns no runtime behaviour of its own. Its constructor takes the injected `AgentRuntimeConfig` and `AgentPortRegistry`, plus two optional overrides — a `PiRuntimeAdapter` and an `ExtensionBootstrap` — both defaulting to the production implementations, which is the seam tests use to substitute a fake without touching the host's composition root. Validation runs **in the constructor body**, not in `open`, so a misconfigured factory can never exist as an object.

The sequence below is the whole of `open`. Read it as the authoritative ordering contract: compose first, then announce `opening`, then construct, then announce `opened`.

```mermaid
sequenceDiagram
    participant Host
    participant Factory as AgentRuntimeFactory
    participant Boot as ExtensionBootstrap
    participant Port as AgentLifecyclePort
    participant Adapter as PiRuntimeAdapter
    participant Pi as pi Conversation

    Host->>Factory: open(extensions: [...])
    Factory->>Boot: compose(extensions)
    Boot-->>Factory: AgentExtensionHooks
    Factory->>Port: onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Port: storage.open()
    Adapter->>Port: credentials.resolveApiKey()
    Adapter->>Pi: Conversation.create(...)
    Pi-->>Adapter: Conversation
    Adapter-->>Factory: Conversation
    Factory->>Port: onOpened()
    Factory-->>Host: pi Conversation
```

Two ordering details are load-bearing and easy to miss. Extension composition happens **before** `onOpening()`, so a host that inspects state in `onOpening` already sees the fully composed hook set as a local value of the in-flight call; and the returned object is pi's own `Conversation`, passed through untouched — the factory holds no wrapper result type and performs no translation in either direction.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L19-L33), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L22-L33)

## What Composition Can Leave Wrong

The factory's validation surface is intentionally narrow, and the narrowness is the design statement. Only two invariants are checked, both because they are properties of injected data that the type system cannot express: `modelProvider` and `modelId` must be non-empty strings. Everything else is either proven by the compiler or owned by pi.

| Concern | Handling | Mechanism |
|---|---|---|
| `modelProvider` empty | `ArgumentError.value` at construction | Runtime check in the factory constructor |
| `modelId` empty | `ArgumentError.value` at construction | Runtime check in the factory constructor |
| A missing host port | Compile error at the composition root | All seven registry fields are required and non-nullable |
| Unknown tool name | Not checked — pi's diagnostic | The wrapper has no tool catalog to check against |
| Unknown `thinkingLevel` string | `ArgumentError.value` | Raised later, inside the adapter's enum parse |
| Invalid provider / construction failure | pi's error, surfaced as-is | No wrapper error taxonomy exists |

The second row is the subtle one. `AgentPortRegistry` declares `credentials`, `storage`, `egress`, `telemetry`, `artifacts`, `approvals`, and `lifecycle` as required non-nullable constructor arguments, which is what "no global service-locator fallback" reduces to in practice: there is no `missingPort` outcome to return because the type system already proves that state unreachable. The contract is explicit that the factory does not advertise a check it cannot perform.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L19-L37), [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L24-L37)

## Lifecycle Callback Orchestration

The lifecycle port is the host's only observation point during `open`, and the factory drives exactly three of its four callbacks. `AgentLifecyclePort` declares `onOpening`, `onOpened`, `onClosing`, and `onClosed`; the documented state model is a linear `unopened → opening → open → closing → closed`.

```mermaid
stateDiagram-v2
    [*] --> unopened
    unopened --> opening: onOpening()
    opening --> open: onOpened()
    opening --> closed: onClosed() (failure)
    open --> closing: onClosing()
    closing --> closed: onClosed()
    closed --> [*]
```

The **failure branch is the asymmetric one**. When the adapter throws, the factory calls `onClosed()` — not `onClosing()` — and rethrows the original error, so the observed callback sequence for a failed open is `['opening', 'closed']`. This is asserted directly in the test suite alongside the success sequence `['opening', 'opened']`. Note also what is absent: nothing in `lib/` ever invokes `onClosing()`. The factory returns pi's `Conversation` and the wrapper owns no close verb, so the closing half of the state machine is driven by whoever holds the conversation, not by the factory. `InMemoryAgentLifecyclePort` exists to make these orderings assertable, recording each callback name into a plain list.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L61-L71), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L9-L31), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L9-L18), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L46-L55)

## Inside the Construction Boundary

`PiRuntimeAdapter` is a one-method interface, and `DefaultPiRuntimeAdapter` is the production implementation. Its job is to translate wrapper-shaped configuration into pi-shaped construction arguments and to absorb drift in pi's API so that a signature change touches one file rather than every host.

| Wrapper input | pi construction argument | Notes |
|---|---|---|
| `ports.storage.open()` | `SessionStorage` | The port returns pi's own `SessionStorage` directly |
| `config.modelProvider` + `config.modelId` | `Model(provider, modelId)` | Context window is **not** in the wrapper config |
| `defaultContextWindow` = 128000 | `Model.contextWindow` | A construction detail the boundary absorbs |
| `config.systemPrompt` | `systemPrompt` | Nullable, passed through |
| `config.thinkingLevel` | `ThinkingLevel?` | Parsed by name against `ThinkingLevel.values` |
| `ports.credentials.resolveApiKey` | `getApiKey` | Method reference handed to pi, resolved lazily |
| `AgentExtensionHooks` (4 fields) | `conversation.agent` setters | Installed after `Conversation.create` |

The context window row is worth internalising: the wrapper's `AgentRuntimeConfig` carries only `modelProvider`, `modelId`, `systemPrompt`, `thinkingLevel`, and `toolNames`, so the 128k default is chosen here rather than leaking into host configuration. Hook installation goes through the `conversation.agent` cascade setters rather than `Conversation.create` parameters because `create` exposes `convertToLlm`, `beforeToolCall`, and `afterToolCall` but not `transformContext`; the setters cover all four uniformly through one code path.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L22-L39), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L42-L70), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L11-L18)

## Composition as a Lifecycle Input

The `extensions` argument to `open` is folded into a single `AgentExtensionHooks` value before construction, and the composition rules differ per seam — a distinction that matters when reasoning about ordering guarantees. `beforeToolCall` and `afterToolCall` chain in installation order and **short-circuit on the first non-null result**, which is pi's own semantics rather than a wrapper invention. `transformContext` also chains in order, but threads each hook over the previous hook's output, so effects accumulate. `convertToLlm` is the outlier: the **first** non-null hook wins outright, because chaining a provider-JSON map back through another converter is not meaningful.

With zero extensions the bootstrap returns the all-null hook set, and `AgentExtensionHooks.isEmpty` reports it — the runtime then behaves exactly as pi does, which the seam tests assert both at the bootstrap level and at the factory-to-adapter wiring level via a capturing fake adapter.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L48), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L65-L99), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L29-L37), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L93-L121)

## Failure Semantics

The wrapper's contract with failure is subtractive: it removes failure modes rather than adding them. A required port omitted is a compile error. An invalid model, a provider outage, or a construction failure surfaces whatever pi throws, unchanged — there is no wrapper-authored outcome type and no `durableUnavailable()`-style stand-in. The single teardown obligation the factory does own is calling `onClosed()` on the failure path before rethrowing, so a host's lifecycle bookkeeping cannot be left mid-transition. No failure path reads a global service locator.

Sources: [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L46-L53), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L66-L71)

## Choosing a Composition Root

Three entry points reach the same open path, and the choice is about host ergonomics rather than capability.

| Entry point | Shape | Use when |
|---|---|---|
| `AgentRuntimeFactory` | Explicit `config` + `ports`, optional `adapter` / `bootstrap` | You want the seams visible, or you are testing lifecycle order |
| `ZuraffaAgent` | Thin facade holding a private factory | You want the shortest call site; `open` forwards verbatim |
| `ZuraffaAgentPackageModule` | `PackageModule` with `zuraffaSdkConstraint` `^7.6.1` | You are consumed by a Zuraffa engine and want additive registration |

`ZuraffaAgent` adds no behaviour whatsoever — its constructor forwards `config`, `ports`, and `adapter` into an `AgentRuntimeFactory` and its `open` is a one-line delegation, which is why the facade test and the factory test assert the same `Conversation` type. The package module participates in the engine's `registerDependencies → onInit → onReady → onDispose` lifecycle and currently delegates to a registrar that registers nothing, which is valid for a module-only package.

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L12-L40), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L9-L17)

## Where to Go Next

The factory is the narrowest part of the system, so the productive next reads fan outward from it. For the shape of the seven injected ports and why they are non-nullable, continue to [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model). To see what the `export 'package:pi/pi.dart'` re-export implies for host dependencies, read [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports). For the engine-side registration lifecycle that wraps this factory, see [Zuraffa PackageModule and DI Registrar Seam](14-zuraffa-packagemodule-and-di-registrar-seam), and for the internal mechanics of the composed hook set, [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics). If you have not yet opened a runtime, start from [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations).