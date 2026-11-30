The single most important thing to understand about `zuraffa_agent` is that it is **not an agent runtime**. It is a thin, zfa-native *wrapper* that opens somebody else's agent runtime — `pi` — from injected host configuration, and hands that runtime straight back to you. Every loop, every provider call, every transcript byte, and every compaction decision belongs to `pi`. This page draws the ownership line precisely: what this package contributes, what it deliberately refuses to re-implement, and the one construction seam where the two meet. Understanding this boundary is the prerequisite for reading anything else in the Deep Dive, because it explains why the package is small, why its public API returns `pi` types directly, and why "adding a feature" here almost always means *installing an extension*, not *writing an engine*.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L14-L39)

## The Core Principle: pi Owns the Engine, the Wrapper Owns the Integration
The architecture rests on a clean separation of concerns that the feature specification states as a first-principles rule: `pi` alone owns agent loops, provider/model calls, transcript/session format, compaction, and durable execution, while the wrapper contributes *only* the generic Zuraffa ecosystem integration that is **not policy** — dependency injection, lifecycle, host-injection ports, and the single extension-installation seam. The historical motivation is consolidation: the package previously shipped its own agent loop (`LlmToolLoop`, `MissionRunner`), its own session/message models, and its own provider loop — a second runtime that duplicated `pi` and drifted semantically from it. The next-major rebuild (version 8.0.0) deletes all of that and keeps only the integration layer.

The diagram below shows the dependency direction. The wrapper sits *above* `pi` and depends on it; the host sits *above* the wrapper and depends on it. Nothing flows the other way — the wrapper never reaches down into host application code, and `pi` never knows the wrapper exists.

```mermaid
graph TD
    Host["Host Application<br/>(credentials, storage, lifecycle)"]
    Wrapper["zuraffa_agent (the wrapper)<br/>DI · Ports · Extension Seam · Lifecycle"]
    Pi["pi Runtime<br/>Conversation · Agent · AgentEvent"]
    Ext["Zuraffa Capability Extensions<br/>(governance #205, observability, MCP, eval)"]

    Host -->|"injects AgentPortRegistry + AgentRuntimeConfig"| Wrapper
    Wrapper -->|"constructs & opens"| Pi
    Ext -->|"installs through one seam"| Wrapper
    Wrapper -->|"returns pi's own Conversation"| Host
    Pi -.->|"types re-exported through wrapper"| Host
```

The critical asymmetry is the return path: the wrapper *constructs* the `pi` runtime but does not *own* its types. It returns `pi`'s own `Conversation` object, and re-exports `pi`'s public types so a host never needs to declare a direct `pi` dependency of its own. This is a **construction boundary, not a type boundary** — a distinction the rest of this page makes concrete.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L14-L39), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L1-L12), [pubspec.yaml](pubspec.yaml#L1-L15)

## What pi Owns (and This Package Refuses to Re-implement)
The specification is emphatic about the negative space — what must *not* exist in this package — because the entire value proposition is the absence of a duplicate engine. The table below enumerates each capability, its owner, and the concrete evidence that the wrapper stays out of it. The strongest guarantee is structural: success criterion SC-003 is verified by the *absence* of `LlmToolLoop`, `MissionRunner`, and duplicate session models, confirmed through import and dependency analysis rather than mere convention.

| Capability | Owner | How the wrapper stays out |
|---|---|---|
| Agent loop (turn execution, tool-call cycle) | `pi` | No loop class exists; the factory only calls `Conversation.create` and returns it |
| Provider / model calls | `pi` | The wrapper passes `Model(provider, modelId)` to `pi`; it makes no HTTP or SDK call |
| Transcript / session format | `pi` | `AgentStoragePort.open()` returns `pi`'s own `SessionStorage` directly |
| Context compaction | `pi` | `CompactionSettings`/`CompactionResult` are `pi` types; no wrapper compaction exists |
| Tool registry | `pi` | Tool names in config are *not* validated — `pi` is the registry |
| Durable scheduler / submissions / watches (pi#12) | `pi` (future) | No stand-in, no stub, no emulated durable verb is defined |

The tool-registry point deserves emphasis because it is counterintuitive: `AgentRuntimeConfig` carries a `toolNames` list, yet the factory explicitly does **not** check those names against any known set. The reasoning is that the wrapper has no tool catalog to check against — a name that resolves to nothing is `pi`'s diagnostic to raise, not the wrapper's to pre-empt. Likewise, a failed `open` surfaces the `pi` error *as-is*; the wrapper authors no parallel failure taxonomy and no wrapper-owned outcome type.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L168-L181), [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L14-L24), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L33-L42)

## What the Wrapper Owns: Four Integration Responsibilities
Against that negative space, the wrapper contributes exactly four things — and nothing that could be mistaken for an engine. These are the "generic Zuraffa integration that is not policy." Each maps to a functional requirement and to concrete source files, and together they form the entire public surface of the package.

| Responsibility | What it provides | Key types / files |
|---|---|---|
| **Runtime construction** | A thin facade + factory that validates config and opens `pi` | `ZuraffaAgent`, `AgentRuntimeFactory`, `PiRuntimeAdapter` |
| **Host injection** | Seven required, technology-agnostic ports | `AgentPortRegistry` + `Agent*Port` interfaces |
| **Extension seam** | One composition point into `pi`'s real hooks | `ZuraffaExtension`, `ExtensionBootstrap`, `AgentExtensionHooks` |
| **DI / lifecycle** | The scaffolded `PackageModule` registration seam | `ZuraffaAgentPackageModule`, registrar |

The **host-injection** responsibility is deliberately strict: all seven ports (credentials, storage, egress, telemetry, artifacts, approvals, lifecycle) are *required, non-nullable* constructor arguments. This means a host that forgets a port gets a **compile error at the composition root**, not a runtime surprise — which is the practical meaning of the "no global `GetIt.instance` fallback" rule. There is no service-locator safety net and, by design, no `missingPort` check, because the type system already proves that state unreachable.

The **DI/lifecycle** responsibility is intentionally minimal: the `PackageModule` is the *generated* registration seam (`registerDependencies` → `onInit` → `onReady` → `onDispose`), and until entities are generated the registrar registers nothing — a module-only package is a valid state. This is the scaffolded `zfa package create` seam, not an alternative module framework or a second agent system.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L182-L200), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L40), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L1-L18)

## The Construction-Only Boundary: One File Builds pi
If the wrapper "wraps" `pi`, the natural question is *where* the wrapping happens. The answer is a single file: `PiRuntimeAdapter`. This is the **only** place in the entire package that *constructs* `pi`'s runtime, and its purpose is to absorb construction and lifecycle drift in `pi`'s API — so that a `pi` signature change touches this one adapter rather than every host. The adapter takes the wrapper's config, ports, and composed hooks, calls `Conversation.create(...)`, installs the hooks onto `conversation.agent`, and returns the `pi` `Conversation`.

What the adapter absorbs is telling: the wrapper's `AgentRuntimeConfig` carries no context window, so the adapter picks `pi`'s own default (`128000` tokens) as a construction detail this boundary hides. It also maps the wrapper's string `thinkingLevel` onto `pi`'s `ThinkingLevel` enum, throwing on an unknown name. These are exactly the kind of `pi`-specific construction concerns that would leak everywhere if not quarantined here.

Crucially, the boundary is confined to *construction* — not to *types*. Any file that names a `pi` type declares the `pi` dependency itself and references the type directly; nothing aliases a `pi` type into a wrapper-owned stand-in. This is why a `pi` *type* change surfaces loudly at `dart analyze` time instead of being silently masked by a wrapper alias, while a `pi` *construction* change is quietly absorbed by the adapter.

```mermaid
sequenceDiagram
    participant Host
    participant Factory as AgentRuntimeFactory
    participant Bootstrap as ExtensionBootstrap
    participant Adapter as PiRuntimeAdapter
    participant Pi as pi Conversation

    Host->>Factory: open(extensions)
    Factory->>Factory: validateConfig(provider, modelId)
    Factory->>Bootstrap: compose(extensions)
    Bootstrap-->>Factory: AgentExtensionHooks (4 hooks)
    Factory->>Host: ports.lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Pi: Conversation.create(storage, model, ...)
    Adapter->>Pi: agent hooks = composed hooks
    Pi-->>Adapter: Conversation
    Adapter-->>Factory: Conversation
    Factory->>Host: ports.lifecycle.onOpened()
    Factory-->>Host: pi Conversation
```

Note the lifecycle bracket in the sequence: the factory drives `onOpening` → `onOpened` around the adapter call, and on any failure drives `onClosed` and rethrows the `pi` error unchanged. The factory validates only what composition can leave wrong (empty provider/model) and translates no `pi` failure into a wrapper taxonomy — it is a thin coordinator, not a controller.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L83), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L73), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L44-L70)

## The Collaboration Point: One Seam, Four Real pi Hooks
The wrapper's most consequential contribution is the **extension-installation seam** — the single generic value it adds on top of `pi`. A `ZuraffaExtension` is a wrapper-owned value object that carries *hook bodies, never policy*. Every field is nullable, so an extension contributes only the hooks it needs. The `ExtensionBootstrap` composes the non-null hooks of all installed extensions, in installation order, into one `AgentExtensionHooks` value, which the adapter then hands straight to `pi`'s `AgentOptions`.

The seam maps onto exactly four `pi` hook surfaces, and the composition semantics follow `pi`'s own contracts. `beforeToolCall` and `afterToolCall` short-circuit on the first non-null result (a non-null `BeforeToolCallResult` replaces the tool call — `pi`'s rule, not the wrapper's). `transformContext` chains, threading each hook's output into the next. `convertToLlm` takes the first non-null hook, because chaining provider-JSON mappers is not meaningful.

| Hook surface | Composition rule | `pi` contract honored |
|---|---|---|
| `beforeToolCall` | First non-null result short-circuits | Non-null result replaces the tool call |
| `afterToolCall` | First non-null result short-circuits | Sees tool results, may replace them |
| `transformContext` | Sequential chaining (output → input) | Last touch before the provider call |
| `convertToLlm` | First non-null hook wins | Message → provider-JSON mapping |

The defining property of this seam is the **zero-extension case**: with no extension installed, every hook is `null` (`AgentExtensionHooks.none`), and the runtime behaves *exactly* as `pi` does. The seam adds wiring, not policy — success criterion SC-005 verifies both halves (one extension reaches `AgentOptions`; zero extensions contribute zero hooks). Governance policy — allowlists, argument guards, risk tiers, PII scrubbing, audit — is explicitly *not* here; it is issue #205, which arrives as one such extension installed through this unchanged seam. The wrapper defines none of it.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L48), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L101), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L39), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L195-L204)

## Type Transparency: Why the Public API Returns pi Types
A final piece completes the ownership picture: the wrapper's public API returns and re-exports `pi`'s own types rather than wrapping them. `ZuraffaAgent.open()` returns a `Future<Conversation>` — `pi`'s `Conversation`, not a wrapper facade over it. The library barrel file re-exports `package:pi/pi.dart` in full, so a host can consume `Conversation`, `AgentEvent`, `SessionStorage`, `Model`, and the rest without declaring its own `pi` dependency.

This design choice has a direct maintenance consequence that ties back to the construction boundary. Because the wrapper does not alias `pi` types, a breaking change to a `pi` *type* propagates as a compile error in whichever wrapper file names that type — the failure is loud and local. Meanwhile a breaking change to `pi`'s *construction* API is absorbed silently by `PiRuntimeAdapter`. The two failure modes are deliberately routed to two different places, which is the entire point of separating the construction boundary from the type surface. The one honest limitation, stated plainly in the spec, is that this package is born locked on `arrrrny/pi#12`: the durable surface (submissions, watches, tasks, outcomes, scheduler) is *absent*, not stubbed, and `open` returns only `Conversation` until that dependency lands.

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L17-L36), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L77), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L10-L12), [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L201-L204)

## Where to Go Next
Now that the ownership line is clear, follow the construction path inward. [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root) details the seven required ports and how a host assembles them. [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter) walks the `open` path line by line. [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions) covers the composition rules in depth, and [Package Module and DI Registration in the zuraffa Ecosystem](9-package-module-and-di-registration-in-the-zuraffa-ecosystem) explains the generated `PackageModule` seam. For the policy that installs *through* the seam rather than being owned by the wrapper, continue to [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging).