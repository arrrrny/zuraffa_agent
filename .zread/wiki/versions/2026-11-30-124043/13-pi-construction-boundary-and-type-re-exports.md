The `zuraffa_agent` package is a thin wrapper over `pi`, and its entire relationship with that dependency is governed by one architectural decision: **pi runtime construction is confined to a single file, while pi types flow freely everywhere else**. This page documents that boundary — the `PiRuntimeAdapter` construction seam, the `DefaultPiRuntimeAdapter` implementation that builds pi's `Conversation`, and the barrel re-export of `package:pi/pi.dart` that lets hosts consume pi types without depending on pi directly. Understanding this split is what separates a correct extension or host integration from one that accidentally forks pi's type surface.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13)

## The Two Halves of FR-005: Construction vs. Type Flow

FR-005 draws a precise line that the codebase enforces structurally. On one side, **only runtime construction** is confined to the adapter layer — the act of calling `Conversation.create` and wiring hooks into pi's `Agent`. On the other side, **pi type references and re-exports are expected and allowed everywhere**, because the facade's return types *are* pi's types. The spec is explicit that nothing aliases a pi type into a wrapper-owned one, and the barrel file at the package root re-exports `package:pi/pi.dart` in full so that hosts never need a direct pi dependency to name a `Conversation`.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L172-L181), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L5-L12), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L76)

```mermaid
graph TD
    Host["Host application"] -->|imports| Barrel["lib/zuraffa_agent.dart"]
    Barrel -->|export package:pi/pi.dart| PiTypes["pi types: Conversation, Model, AgentEvent..."]
    Barrel -->|export| Factory["AgentRuntimeFactory / ZuraffaAgent"]
    Factory -->|delegates open| Adapter["PiRuntimeAdapter (interface)"]
    Adapter -->|implemented by| Default["DefaultPiRuntimeAdapter"]
    Default -->|Conversation.create| PiRuntime["pi runtime"]
    Factory -.->|returns| PiTypes
    Default -.->|returns| PiTypes
```

The diagram shows the asymmetry: the construction path (factory → adapter → `Conversation.create`) is narrow and funneled, while the type path (barrel → pi types) is broad and shared by every consumer.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L33), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L76)

## The PiRuntimeAdapter Interface

`PiRuntimeAdapter` is an abstract class with a single method, `open`, that accepts the wrapper's three composition inputs — `AgentRuntimeConfig`, `AgentPortRegistry`, and `AgentExtensionHooks` — and returns pi's own `Conversation`. The interface deliberately returns no durable verb (submissions, watches, tasks) because the published pi this builds against does not yet expose them; the contract states these are **absent, not stubbed**, until pi#12 lands.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L21-L29), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L44-L62)

| Aspect | Behavior |
|---|---|
| Method surface | `Future<Conversation> open(config, ports, hooks)` only |
| Return type | pi's `Conversation` — never a wrapper alias |
| Durable verbs | Absent (no stand-ins before pi#12) |
| Drift absorption | A pi signature change touches this adapter, not every host |

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L21-L29), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L33-L42)

## DefaultPiRuntimeAdapter: The Construction Detail

`DefaultPiRuntimeAdapter` is where pi is actually built. It opens the injected storage port, calls `Conversation.create` with a `Model` stamped from config (provider, model ID, and a `defaultContextWindow` of 128000 tokens that the wrapper config does not carry — a construction detail this boundary absorbs), the system prompt, a parsed `ThinkingLevel`, and the credentials port's `resolveApiKey`. It then installs the composed hooks through the `conversation.agent` setters, using one code path for all four hooks (`convertToLlm`, `transformContext`, `beforeToolCall`, `afterToolCall`) because `Conversation.create` does not expose `transformContext` directly.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L33-L70)

The `_parseThinkingLevel` helper resolves a string name against pi's `ThinkingLevel.values` enum and throws `ArgumentError.value` on an unknown name — again, pi's type vocabulary is used directly rather than mirrored. This is the type-flow half of FR-005 in action inside the construction file itself.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82)

## How the Factory and Facade Reach the Boundary

`AgentRuntimeFactory` holds a `PiRuntimeAdapter` (defaulting to `const DefaultPiRuntimeAdapter()`), validates that provider and model ID are non-empty, composes extensions into hooks via `ExtensionBootstrap`, drives the lifecycle port (`onOpening` → `onOpened`, or `onClosed` on failure), and returns the adapter's `Conversation` unchanged. `ZuraffaAgent` is the ergonomic facade over the factory and accepts an optional `adapter` override — the seam tests inject a fake here, hosts take the default. Neither the factory nor the facade ever constructs pi; they only delegate.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L72), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36)

| Layer | Constructs pi? | Role |
|---|---|---|
| `ZuraffaAgent` | No | Facade; optional adapter override |
| `AgentRuntimeFactory` | No | Validates config, composes hooks, drives lifecycle, delegates |
| `PiRuntimeAdapter` | Interface only | Construction contract |
| `DefaultPiRuntimeAdapter` | **Yes** | The single construction site |

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L33), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L33-L39)

## The Hooks Payload Crossing the Boundary

The third argument to `open` is `AgentExtensionHooks` — a plain value object of four nullable fields typed directly with pi's `BeforeToolCallHook`, `AfterToolCallHook`, and function signatures over pi's `AgentMessage`. The bootstrap composes installed extensions into this value (zero extensions yields the all-null `AgentExtensionHooks.none`), and the adapter hands each field straight to pi's agent setters without deciding anything. This is the cleanest illustration of the boundary's rule: the adapter **composes, it does not decide**, and every type in the payload is pi's own.

Sources: [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L10-L38), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L33), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L60-L67)

## Type Re-Exports at the Barrel

The package root file `lib/zuraffa_agent.dart` is the public barrel. Alongside exporting the factory, facade, ports, config, extension seam, and governance surface, it ends with `export 'package:pi/pi.dart';`. The accompanying comment states the intent directly: pi's own types the wrapper hands back are re-exported so hosts need not depend on pi directly. This single line is what makes the type-flow half of FR-005 real — a host imports `package:zuraffa_agent/zuraffa_agent.dart` and can name `Conversation`, `Model`, or `AgentEvent` without adding `pi` to its own pubspec.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L76)

## Verification: Tests Exercise Both Halves

The test suite confirms the boundary behaviorally. `zuraffa_agent_test.dart` asserts that `open` returns something that `isA<Conversation>()` (a pi type), that the lifecycle port transitions `opening → opened`, that empty provider/model are rejected at construction, and that a `_ThrowingAdapter` (a test double implementing `PiRuntimeAdapter`) surfaces the pi error as-is while driving `opening → closed`. The extension seam test uses a `_CapturingAdapter` that records the hooks it was handed and returns a real in-memory `Conversation.create(storage)` — proving the wiring is asserted without a provider call. Both doubles implement the same `PiRuntimeAdapter` interface, demonstrating that the construction seam is the substitution point.

Sources: [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L1-L86), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L150-L166)

## What This Boundary Deliberately Excludes

The contract is explicit about what does **not** cross the boundary. There is no extension registry and no provider-request hook in the Dart pi port, so the wrapper invents neither. The pi#12 durable surface — submissions, watches, tasks, scheduler, signals, parked tools, approval gates — is declared nowhere as a stand-in; when pi#12 lands, the facade returns those pi types directly and the adapter implements methods to return them. Any file that names a pi type declares the `pi` dependency itself rather than relying on transitive visibility, keeping the dependency graph honest.

Sources: [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L30-L42), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L64-L69)

## Where to Go Next

Having established how pi is constructed and re-exported, continue with [Zuraffa PackageModule and DI Registrar Seam](14-zuraffa-packagemodule-and-di-registrar-seam) to see how the package registers additively into a host's dependency container, or return to [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration) for the lifecycle-port transitions that wrap every `open` call. For the hook payload's composition rules in depth, see [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics).