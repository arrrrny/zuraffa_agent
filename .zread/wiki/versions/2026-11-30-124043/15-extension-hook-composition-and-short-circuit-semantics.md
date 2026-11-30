The extension seam is the single point at which host-supplied capability code is folded into a running pi runtime. This page documents the mechanics of that seam: how a list of `ZuraffaExtension` values becomes one composed `AgentExtensionHooks` value, how each of the four hook surfaces chains (or refuses to chain), and precisely where short-circuit evaluation applies. It is deliberately narrow — the *policy* that rides these hooks (allowlists, risk tiers, PII scrubbing) belongs to [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification) and [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction); this page covers only the composition algebra and the delivery path into pi.

## The Three Artifacts of the Seam

The seam is defined by exactly three files, each with a single responsibility. A **`ZuraffaExtension`** is the authoring surface: a bag of nullable hook bodies plus a diagnostic `id`. An **`AgentExtensionHooks`** is the composed output: the same four surfaces, all nullable, handed verbatim to pi. The **`ExtensionBootstrap`** is the pure function that maps the former list onto the latter. The critical design invariant, stated at the top of the extension file, is that an extension *carries hook bodies, never policy*, and that the function types are pi's own (`package:pi`) — the wrapper aliases nothing.

| Artifact | Role | Cardinality | Mutability |
|---|---|---|---|
| `ZuraffaExtension` | Authoring input; one per installed capability | N (input list) | Immutable (`const` constructible) |
| `ExtensionBootstrap` | Pure composer; `compose(List) → AgentExtensionHooks` | 1 (stateless, `const`) | Immutable |
| `AgentExtensionHooks` | Composed output installed into pi | 1 (per `open`) | Immutable value object |

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L47), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L38), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L33)

The output value object is intentionally degenerate when empty. `AgentExtensionHooks.none` is the all-null constant, and `isEmpty` reports whether the wrapper contributed nothing — the property that lets the runtime "behave exactly as pi does" when no extension is installed. This zero-extension path is not an edge case but a first-class contract, verified directly by the seam tests.

Sources: [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L29-L37), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L11-L18)

## Composition Pipeline and Delivery Path

Composition is a pure, side-effect-free transform invoked once per runtime open. The `AgentRuntimeFactory.open` method calls `_bootstrap.compose(extensions)` and passes the resulting hooks to the `PiRuntimeAdapter`, which installs all four surfaces onto pi's `Agent` through a single cascade. The factory itself decides nothing about the hooks — it composes and forwards; the adapter constructs and installs. This separation is what confines pi API drift to the adapter.

```mermaid
flowchart LR
    subgraph Authoring
        E1["ZuraffaExtension A"]
        E2["ZuraffaExtension B"]
        E3["ZuraffaExtension C"]
    end
    E1 --> BOOT
    E2 --> BOOT
    E3 --> BOOT
    BOOT["ExtensionBootstrap.compose<br/>(pure, installation order)"]
    BOOT --> HOOKS["AgentExtensionHooks<br/>4 nullable fields"]
    HOOKS --> FAC["AgentRuntimeFactory.open"]
    FAC --> ADP["DefaultPiRuntimeAdapter.open"]
    ADP --> AGENT["pi conversation.agent<br/>convertToLlm / transformContext<br/>beforeToolCall / afterToolCall"]
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70)

The adapter's comment records a concrete pi constraint that shaped the delivery path: `Conversation.create` exposes `convertToLlm`, `beforeToolCall`, and `afterToolCall` but not `transformContext`, so the adapter installs all four uniformly through the `conversation.agent` setters rather than mixing two code paths. This is the "one code path" guarantee — the composed seam is installed identically regardless of which hooks are non-null.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L60-L67)

## The Four Composition Rules

The heart of the seam is that the four hook surfaces do **not** share a single composition strategy. `compose` delegates to four private helpers, and each helper implements a different chaining discipline dictated by the semantics of the underlying pi hook. This asymmetry is the most important thing to internalize about the seam.

| Hook surface | Strategy | Ordering | Runs after a non-null result? | Rationale |
|---|---|---|---|---|
| `beforeToolCall` | Chain + short-circuit | Installation order | No — first non-null wins | A non-null result replaces the tool call |
| `afterToolCall` | Chain + short-circuit | Installation order | No — first non-null wins | A non-null result overrides the tool result |
| `transformContext` | Pipeline (thread) | Installation order | Yes — every hook runs | Each hook transforms the prior output |
| `convertToLlm` | First-non-null wins | Installation order | No — only one hook ever runs | Output is provider JSON; re-chaining is meaningless |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L22-L99)

### beforeToolCall and afterToolCall: ordered short-circuit

Both tool hooks use an identical loop: filter the extensions to those that set the hook (`whereType`), return `null` if none do, otherwise iterate in installation order and return the first non-null result immediately. The short-circuit is explicit — `if (result != null) return result;` — so any extension later in the list is never invoked once a prior extension produces a result. This mirrors pi's own contract, where a non-null `BeforeToolCallResult` (with a `block`) replaces the tool call, and a non-null `AfterToolCallResult` overrides the executed result's content, details, error flag, and terminate hint.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L63)

### transformContext: threading, never short-circuits

`transformContext` is the deliberate exception. It seeds `current` with the incoming messages and reassigns `current = await hook(current, ...)` for every hook, so each transformation is applied to the accumulated output of the previous one. There is no short-circuit branch: even if an earlier hook returns a non-empty list, later hooks still run. This is the correct algebra for a context pipeline, and it is the seam through which "the model never receives unredacted content" is enforceable — because it is the last touch before the provider call.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L65-L87), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L27-L34)

### convertToLlm: first non-null wins

`convertToLlm` is the second exception, and the code documents why: it maps agent messages to provider JSON, so chaining one converter's `List<Map>` output back through another converter is not meaningful. The helper therefore returns the first non-null `convertToLlm` it encounters and ignores the rest. Only one converter ever runs; there is no threading and no short-circuit-chaining — just selection. The comment also notes that governance PII scrubbing rides `transformContext`, not this seam, keeping the two concerns cleanly separated.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L89-L99)

## Short-Circuit Semantics Visualized

The following decision flow makes the asymmetry concrete. The key branch is the per-hook strategy: tool hooks and the converter terminate the chain on the first productive result, while the context transformer always runs to completion.

```mermaid
flowchart TD
    START["compose(extensions)"] --> FILT{"Any extension<br/>sets this hook?"}
    FILT -- No --> NULL["field = null<br/>(contributes nothing)"]
    FILT -- Yes --> KIND{"Which surface?"}
    KIND -- beforeToolCall / afterToolCall --> LOOP["Iterate in order"]
    LOOP --> R1{"result != null?"}
    R1 -- Yes --> RET["return result<br/>(short-circuit)"]
    R1 -- No --> LOOP
    LOOP -- exhausted --> NULLRES["return null"]
    KIND -- transformContext --> THREAD["current = hook(current)<br/>for every hook"]
    THREAD --> LAST["return final current<br/>(no short-circuit)"]
    KIND -- convertToLlm --> PICK["return first non-null hook<br/>(single selection)"]
```

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L22-L99)

## Verification of the Contract

The seam's behavior is pinned by a focused test group that exercises each rule directly. The zero-extension case asserts every field is null and `isEmpty` is true. The single-extension case asserts an extension contributes *only* the hooks it sets — the other three remain null. The short-circuit test installs three `beforeToolCall` extensions where the second returns a non-null result and asserts the execution trace is exactly `['first', 'second']` — the third never runs — while the returned result carries the second's reason. The transform test asserts two context hooks both run and thread their output. A separate group verifies the factory-to-adapter wiring: composed hooks reach the pi construction boundary, and with no extension the adapter receives an all-null hook set.

Sources: [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L20-L121)

## Extension vs. Governance: A Boundary, Not an Overlap

It is worth stating the boundary explicitly because it is easy to conflate the two. The extension seam is a *mechanism* — a typed, ordered, short-circuiting delivery path with no opinions about what the hooks do. Governance is a *consumer* of that mechanism: it is delivered as one such extension whose `beforeToolCall`, `afterToolCall`, and `transformContext` bodies enforce policy. The extension files define none of that policy; they only guarantee the composition algebra and the pi delivery path. For how a governance extension populates these hooks, continue to [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) and [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification).

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L10), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L10)

## Next Steps

With the composition algebra understood, the natural progression is to see how the composed hooks are consumed and enforced. Read [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification) for the policy layer that rides `beforeToolCall`, then [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) for the `afterToolCall` and `transformContext` enforcement points. To understand where the composed hooks are physically installed and how pi API drift is absorbed, see [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports) and [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration).