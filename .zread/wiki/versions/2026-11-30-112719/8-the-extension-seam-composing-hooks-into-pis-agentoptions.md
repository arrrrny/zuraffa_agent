`zuraffa_agent` owns exactly one extension point. Everything the package can contribute to a running agent — governance gating, redaction, artifact routing, audit — arrives as a `ZuraffaExtension` and reaches pi through a single composition step that produces four nullable callbacks. This page documents that seam: its type factoring, its per-hook composition algebra, the path a hook travels from `ZuraffaAgent.open` to pi's `AgentOptions`, and the invariants that make "no extension installed" indistinguishable from raw pi.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L48), [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L1-L26)

## One Seam, Three Types, Zero Policy

The architectural constraint is stated as a requirement, not a preference: the package **must** expose exactly one extension-installation seam that composes into pi's real hook surfaces, and **must not** define a policy engine. Allowlists, argument guards, risk classification, minimization, PII scrubbing and audit are all deferred to a downstream issue that installs *through* this seam as one extension among possible many. The seam therefore has to be policy-agnostic by construction — it knows about callbacks, never about rules.

Sources: [spec.md](specs/176-zuraffa-runtime-wrapper/spec.md#L195-L200), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L10)

That constraint produces a deliberate three-type factoring. `ZuraffaExtension` is the **authoring** type: an `id` plus four nullable hook fields, where every field is optional so an extension contributes only what it needs. `AgentExtensionHooks` is the **composed** type: the same four fields *minus* the `id`, because identity is a diagnostic concern of the authoring side and meaningless to pi. `AgentOptions` is pi's type, which the wrapper never aliases or wraps — the adapter hands the composed fields straight to pi's own setters. The bootstrap is the only component that reads one type and writes the other; the adapter is the only component that reads the composed type at all.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L10-L38), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13)

The following diagram shows the data path. Read it left to right: a host builds a list of extensions, the factory asks the bootstrap to compose them once per `open()`, and the adapter installs the result on the live pi `Agent` before the conversation is returned.

```mermaid
flowchart LR
    A["Host code<br/>List&lt;ZuraffaExtension&gt;"] --> B["AgentRuntimeFactory.open<br/>validate config"]
    B --> C["ExtensionBootstrap.compose<br/>(pure, const, stateless)"]
    C --> D["AgentExtensionHooks<br/>4 nullable composed hooks"]
    D --> E["DefaultPiRuntimeAdapter.open<br/>Conversation.create + Agent setters"]
    E --> F["pi AgentOptions fields<br/>convertToLlm / transformContext<br/>beforeToolCall / afterToolCall"]
    F --> G["pi Conversation<br/>(returned to host, unwrapped)"]
```

Two properties of this path deserve emphasis because they are easy to lose in a diagram. Composition is **per-open, not process-global**: `compose` runs inside `open()`, so two runtimes opened with different extension lists carry different hook sets, and no extension is installed into a shared container. And the bootstrap is a `const`, stateless class injected optionally into the factory, which means the composition step can be replaced in tests without touching pi.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L19-L33), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L33)

## The Four Surfaces pi Actually Has

The seam's shape is dictated by pi, not by taste. pi's only configuration surface is `AgentOptions`, and the wrapper verified the field set on the pinned dependency rather than assuming it: `convertToLlm`, `transformContext`, `beforeToolCall`, `afterToolCall`. There is **no** provider-request hook — no `onProviderRequest`, no `beforeProvider` — so any design that promised one would be describing a pi that does not exist. The consequence is architecturally load-bearing: the "last touch before the provider call" that governance needs is `transformContext`, and the seam exposes precisely that.

Sources: [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L11-L26), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L9)

| Composed field | pi signature (abridged) | Fires | Wrapper-side fail-closed move |
| --- | --- | --- | --- |
| `beforeToolCall` | `Future<BeforeToolCallResult?> Function(BeforeToolCallContext, {isAborted})` | after a tool call is parsed, before execution | return a non-null result with a `block` |
| `afterToolCall` | `Future<AfterToolCallResult?> Function(AfterToolCallContext, {isAborted})` | after execution, before the result enters the transcript | return a result with `isError`/`terminate` |
| `transformContext` | `Future<List<AgentMessage>> Function(List<AgentMessage>, {isAborted})` | immediately before each provider call | throw — the only option, since the return type is a message list |
| `convertToLlm` | `Future<List<Map<String, dynamic>>> Function(List<AgentMessage>)` | message → provider JSON conversion | not a governance surface; replacement, not filtering |

Sources: [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L16-L21), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L21-L38)

The asymmetry in that last column is not an inconsistency in the wrapper; it is a property of pi's return types that the seam refuses to hide. `beforeToolCall` and `afterToolCall` return result objects, so a broken extension can express denial. `transformContext` returns a message list, so its only fail-closed expression is an exception that the runtime's error boundary surfaces. Because `afterToolCall` sees **only tool results**, content the model itself generated, or content already sitting in the transcript from an earlier turn, never passes through it — which is exactly why egress scrubbing has to ride `transformContext`.

Sources: [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L53-L73), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189)

## The Composition Algebra

Composition is per-hook, and each of the four hooks has its own rule. This is the part of the seam most worth reading closely, because the four rules are genuinely different and the differences are semantic, not incidental.

| Hook | Rule | Rationale |
| --- | --- | --- |
| `beforeToolCall` | fold in installation order; first non-null result short-circuits | pi's own contract — a non-null `BeforeToolCallResult` replaces the tool call, so continuing would be meaningless |
| `afterToolCall` | fold in installation order; first non-null result short-circuits | same shape; only one extension's replacement result can apply |
| `transformContext` | pipeline — each hook receives the previous hook's output | message lists compose by threading, so every extension sees the whole post-previous state |
| `convertToLlm` | first non-null wins; no chaining | chaining a provider-JSON map back through another converter is not meaningful |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L10), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L99)

The `convertToLlm` rule is the one place the bootstrap deliberately declines to compose, and the code says why: a converter maps `List<AgentMessage>` to provider JSON, and feeding that JSON into a second converter is a category error rather than a pipeline. Governance PII scrubbing therefore rides `transformContext`, not this seam. The practical consequence for an extension author is that `convertToLlm` is an *override* slot — if two installed extensions both set it, the earlier one in the list silently wins.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L89-L99), [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L61-L67)

Ordering is installation order, defined as list order, with no priority field and no dependency resolution. That simplicity is a design decision with a cost: an extension cannot declare "run after the governance extension," so a host that needs a specific sequence must control the list order itself. The seam's contract is that the order you pass is the order that runs.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L4-L9), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L33-L66)

Two subtleties follow from the fold implementations and are worth stating because neither is visible from the type signatures. First, **exceptions propagate**: the composed closures do not catch, so a throwing extension aborts the chain and the error surfaces through pi's per-hook error handling — an immediate error result for the tool hooks, an escaped exception for `transformContext`. Second, `beforeToolCall`'s `overrideArgs` callback does **not** re-thread between extensions: pi builds one `BeforeToolCallContext` whose `overrideArgs` writes into a captured variable that pi reads only after the hook returns, and the composed chain passes that same context object to every extension. An argument override from the first extension is therefore invisible in the second extension's `ctx.args`.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L41-L63), [agent_loop.dart](~/.pub-cache/hosted/pub.dev/pi-0.2.0/lib/src/agent_loop.dart#L456-L484)

## Installation: Factory to Bootstrap to Adapter

The runtime factory is the composition driver. Its `open` method validates only what composition can leave wrong — a non-empty provider and model id — then composes, drives the lifecycle port, and constructs through the adapter. Tool names are explicitly *not* validated, because pi owns the tool registry and the wrapper has no catalog to check against. The ordering matters: composition happens before `onOpening`, so a hook-construction failure never leaves the lifecycle port in an opened state, and a failed adapter call drives `onClosed` and rethrows pi's error unchanged rather than translating it into a wrapper taxonomy.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72)

The adapter is the only file that constructs pi's runtime, and it absorbs construction drift so a pi signature change touches one file instead of every host. It builds the `Conversation` from injected config, ports and credentials, then installs all four composed hooks through one code path — the cascade on `conversation.agent` — rather than mixing constructor arguments with setters. The comment in the code records the reason: `Conversation.create` exposes `convertToLlm`, `beforeToolCall` and `afterToolCall` but **not** `transformContext`, so the `Agent` setters are the only uniform way to install all four.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [harness.dart](~/.pub-cache/hosted/pub.dev/pi-0.2.0/lib/src/harness.dart#L48-L79)

The "zero extensions behaves exactly as pi" guarantee survives this unconditional assignment because of how pi resolves a null converter: the agent stores `_convertToLlm`, and when it builds the loop config it substitutes `_convertToLlm ?? _defaultConvertToLlm`. Writing null over an unset field is therefore a no-op in behavior, not a regression. `AgentExtensionHooks.none` names that zero value explicitly, and `isEmpty` gives the seam a single predicate for "the wrapper contributed nothing."

Sources: [agent.dart](~/.pub-cache/hosted/pub.dev/pi-0.2.0/lib/src/agent.dart#L405-L415), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L29-L37)

```mermaid
sequenceDiagram
    participant Host
    participant Factory as AgentRuntimeFactory
    participant Boot as ExtensionBootstrap
    participant Adapter as PiRuntimeAdapter
    participant Pi as pi Agent / Conversation

    Host->>Factory: open(extensions: [...])
    Factory->>Factory: validate provider + modelId
    Factory->>Boot: compose(extensions)
    Boot-->>Factory: AgentExtensionHooks (4 nullable)
    Factory->>Host: lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Pi: Conversation.create(storage, model, ...)
    Adapter->>Pi: agent..convertToLlm/transformContext/beforeToolCall/afterToolCall
    Pi-->>Adapter: Conversation
    Adapter-->>Factory: Conversation
    Factory->>Host: lifecycle.onOpened()
    Factory-->>Host: pi Conversation (unwrapped)
```

The public facade adds nothing to this path. `ZuraffaAgent` holds the config and ports, forwards `open({extensions})` to the factory, and returns pi's `Conversation`. It owns no agent loop, no result model and no policy — which is the same statement as "the seam is the only way in."

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L1-L36), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L12)

## Authoring an Extension

An extension is a value, not a service. The minimal useful shape sets one field and leaves the rest null; the bootstrap's `whereType` filters mean an unset field simply does not participate in that hook's chain, so there is no registration call and no ordering side effect from being installed.

```dart
final extension = ZuraffaExtension(
  id: 'test-extension',
  beforeToolCall: (ctx, {isAborted}) async =>
      const BeforeToolCallResult(reason: 'denied by test extension'),
);

final conversation = await factory.open(extensions: [extension]);
```

Sources: [quickstart.md](specs/176-zuraffa-runtime-wrapper/quickstart.md#L77-L100), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L20-L31)

The reference implementation of a real extension is the governance slice, and it is instructive precisely because it uses three of the four fields and not the fourth. `GovernanceExtension.create` takes a policy plus optional telemetry, artifact and approval ports and returns a `ZuraffaExtension` with `id: 'zuraffa-governance'`: `beforeToolCall` performs deny-list checks, risk-tier resolution and the approval gate; `afterToolCall` scrubs, applies the fail-closed sanitizer and routes oversized results to artifacts; `transformContext` scrubs the outgoing message list and rethrows on scrubber failure so no egress request is sent. `convertToLlm` is left null, consistent with the first-wins rule. An extension author should read that file as the canonical demonstration that the seam carries hook bodies and never a second policy engine.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67), [governance_extension.dart](lib/src/governance/governance_extension.dart#L191-L197)

## Invariants and Failure Modes

| Invariant | Enforced by | Breaks if |
| --- | --- | --- |
| Exactly one installation seam | only `ExtensionBootstrap.compose` produces `AgentExtensionHooks` | a second path writes `agent.beforeToolCall` directly, bypassing ordering |
| Zero extensions ⇒ pi behavior | all-null composition plus pi's `?? _defaultConvertToLlm` | a hook is given a non-null default in `AgentExtensionHooks` |
| Installation order is execution order | list-order folds in the bootstrap | an extension reorders or filters the list before composing |
| Non-null short-circuits | explicit `if (result != null) return result` | a composed hook merges results instead of returning the first |
| Adapter absorbs pi drift | hooks installed via `Agent` setters in one place | a host passes hooks to `Conversation.create` and loses `transformContext` |
| Wrapper defines no policy | `ZuraffaExtension` has no rule fields | policy types leak into `lib/src/extensions/` |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L22-L48), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L60-L67), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L3-L9)

## What the Tests Pin

The seam's contract is verified at two levels, and the split mirrors the type factoring. `ExtensionBootstrap.compose` is tested in isolation: zero extensions yields `isEmpty`, a single extension populates only the field it sets, three `beforeToolCall` hooks run in order with the third never invoked after a non-null short-circuit, and two `transformContext` hooks thread their outputs. A second group asserts the wiring with a capturing fake adapter — composed hooks reach the construction boundary, and no extension means the adapter receives `AgentExtensionHooks.none`.

Sources: [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L8-L121), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L150-L166)

The absence of a test is as meaningful as the presence: nothing asserts a policy outcome here, because policy is not this layer's behavior. Governance's own gating, redaction and routing assertions live with the governance slice.

Sources: [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L1-L3), [governance-hooks.md](specs/176-zuraffa-runtime-wrapper/contracts/governance-hooks.md#L53-L56)

## Where to Go Next

The seam is the last of the runtime-construction pages; the surrounding context is in [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns) for the ownership split, [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter) for the construction path this page zooms into, and [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root) for the ports the adapter consumes. For what actually rides these hooks, continue to [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation) and its supporting pages on [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate) and [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction). The DI-side registration of the package that hosts this seam is covered in [Package Module and DI Registration in the zuraffa Ecosystem](9-package-module-and-di-registration-in-the-zuraffa-ecosystem), and the guardrails that keep the seam singular are described in [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails).