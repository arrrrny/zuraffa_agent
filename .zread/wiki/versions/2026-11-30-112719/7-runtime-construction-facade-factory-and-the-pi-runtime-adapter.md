Opening a runtime in `zuraffa_agent` is a three-layer construction path, and every layer exists to keep a different kind of drift out of the host application. The **`ZuraffaAgent` facade** is the ergonomic entry point, the **`AgentRuntimeFactory`** is the only place that validates composition and drives the lifecycle port, and the **`PiRuntimeAdapter`** is the single file in the package permitted to construct pi's runtime. Between them sits the extension bootstrap, which turns installed `ZuraffaExtension` values into one composed hook set. The result handed back to the host is pi's own `Conversation` — never a wrapper-authored stand-in. This page traces that path end to end: what each layer owns, what it deliberately refuses to own, and how the construction contract is pinned by tests.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L1-L8), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13)

## The Three Layers at a Glance

The layering is not decorative: each layer absorbs one category of change. A host-facing ergonomics change touches the facade; a composition or lifecycle change touches the factory; a pi API signature change touches the adapter and nothing else. That containment property is the entire justification for having three objects instead of one constructor.

| Layer | File | Owns | Explicitly does not own |
| --- | --- | --- | --- |
| `ZuraffaAgent` (facade) | `src/runtime/zuraffa_agent.dart` | Holds config + ports, constructs the factory, exposes `open(extensions)` | Validation, lifecycle callbacks, pi construction |
| `AgentRuntimeFactory` | `src/runtime/agent_runtime_factory.dart` | Config validation, extension composition, lifecycle driving, error surfacing | Any pi type construction, any result/outcome model |
| `PiRuntimeAdapter` | `src/pi/pi_runtime_adapter.dart` | Building pi's `Conversation`, `Model`, hook installation, `ThinkingLevel` parsing | Deciding *which* hooks to install (the bootstrap decides) |
| `ExtensionBootstrap` | `src/extensions/extension_bootstrap.dart` | Composing extensions into `AgentExtensionHooks` | Handing hooks to pi |

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L17-L36), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L18-L33), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L21-L39), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L33)

## Construction Flow

The diagram below is the whole of `open()`. Read it as a strict pipeline: configuration and ports enter at the facade, hooks are produced in the middle, and exactly one box at the bottom right is allowed to name pi's constructors.

```mermaid
flowchart TD
    Host["Host composition root"] -->|"AgentRuntimeConfig + AgentPortRegistry"| Facade["ZuraffaAgent (facade)"]
    Facade -->|"config, ports, adapter?"| Factory["AgentRuntimeFactory"]
    Ext["List&lt;ZuraffaExtension&gt;"] --> Factory
    Factory -->|"compose()"| Boot["ExtensionBootstrap"]
    Boot -->|"AgentExtensionHooks (4 nullable hooks)"| Factory
    Factory -->|"onOpening()"| Life["AgentLifecyclePort"]
    Factory -->|"config, ports, hooks"| Adapter["PiRuntimeAdapter.open()"]
    Adapter -->|"storage.open()"| Store["AgentStoragePort → pi SessionStorage"]
    Adapter -->|"resolveApiKey"| Cred["AgentCredentialPort"]
    Adapter -->|"Conversation.create + agent setters"| Pi["pi Conversation"]
    Pi --> Factory
    Factory -->|"onOpened() / onClosed()"| Life
    Factory -->|"pi Conversation (unwrapped)"| Host
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L73), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70)

## The Facade: `ZuraffaAgent`

The facade is deliberately almost empty. It holds the injected `AgentRuntimeConfig` and `AgentPortRegistry`, builds an `AgentRuntimeFactory` from them in its initializer list, and forwards `open()` with the caller's extensions. The optional `adapter` parameter is the test seam: hosts take the default, tests inject a fake that captures the composed hooks or throws on demand. Because the facade owns no loop, no result model, and no policy, adding a capability to the package never means adding a field here — it means adding a `ZuraffaExtension`.

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L1-L7), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L18-L36)

## The Factory: Validation, Composition, Lifecycle

`AgentRuntimeFactory` performs four steps in a fixed order, and the order matters because each step's failure has a defined lifecycle consequence.

**Construction-time validation.** The constructor calls `_validateConfig()` immediately, rejecting an empty `modelProvider` or `modelId` with `ArgumentError.value`. These are the only two checks, because they are the only two things composition can leave wrong that the package has standing to judge. Tool names are explicitly *not* validated: pi owns the tool registry and the wrapper has no catalog to check against, so an unresolvable name is pi's diagnostic to raise.

**Hook composition.** `open()` first calls `_bootstrap.compose(extensions)`, producing an `AgentExtensionHooks` value whose four fields are each nullable. Zero extensions yields the all-null set, and the runtime then behaves exactly as pi does.

**Lifecycle entry.** `ports.lifecycle.onOpening()` is awaited before construction is attempted, moving the runtime from `unopened` into `opening`.

**Construction and exit.** The adapter is invoked; on success `onOpened()` fires and the `Conversation` is returned unchanged. On any error, `onClosed()` fires and the original error is rethrown with no translation — there is no wrapper error taxonomy and no wrapper-authored outcome type standing between the host and pi's failure.

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L50), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L73), [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L24-L53)

### Lifecycle States Around `open()`

```mermaid
stateDiagram-v2
    [*] --> unopened
    unopened --> opening: onOpening()
    opening --> open: adapter returns Conversation → onOpened()
    opening --> closed: any throw → onClosed(), rethrow
    open --> closing: onClosing()
    closing --> closed: onClosed()
```

The `opening → closed` edge is the one most hosts get wrong by accident, and it is asserted directly in the test suite: a throwing adapter produces exactly `['opening', 'closed']` on the lifecycle port. Note that the factory drives only the open-side transitions; `onClosing`/`onClosed` exist on the port for the host's teardown path.

Sources: [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L8-L31), [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L72-L79), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L46-L55)

## The pi Runtime Adapter: The Construction Boundary

`PiRuntimeAdapter` is an interface with one method; `DefaultPiRuntimeAdapter` is the const default the factory falls back to. Its body is the only place in `lib/` that calls pi's constructors, and it does four things worth naming precisely.

It opens storage through the host port, obtaining a pi `SessionStorage` directly — the wrapper defines no storage handle of its own. It then calls `Conversation.create` with a pi `Model` built from `config.modelProvider` and `config.modelId`, plus a `contextWindow` of `128000`. That constant is a documented construction detail: the wrapper's `AgentRuntimeConfig` carries no context window field, so the adapter picks pi's own default rather than widening the wrapper's config surface. `systemPrompt` is passed through, and `thinkingLevel` is resolved by name against pi's `ThinkingLevel` enum, throwing `ArgumentError.value` on an unknown name. The API key is not read from config at all — it is resolved lazily through `ports.credentials.resolveApiKey`, so the credential port is a callback into pi rather than a value the wrapper caches.

Hook installation is the subtle part. `Conversation.create` exposes `convertToLlm`, `beforeToolCall`, and `afterToolCall`, but not `transformContext`; the `conversation.agent` setters cover all four uniformly, so the adapter installs the composed seam through that single code path with a cascade. The comment in the source records the reasoning, and the layering rule is explicit: the bootstrap composes, the adapter does not decide.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L21-L39), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L83), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L44-L69)

### Construction Sequence

```mermaid
sequenceDiagram
    participant Host
    participant Facade as ZuraffaAgent
    participant Factory as AgentRuntimeFactory
    participant Boot as ExtensionBootstrap
    participant Ports as AgentPortRegistry
    participant Adapter as DefaultPiRuntimeAdapter
    participant Pi as pi Conversation

    Host->>Facade: ZuraffaAgent(config, ports)
    Host->>Facade: open(extensions)
    Facade->>Factory: open(extensions)
    Factory->>Boot: compose(extensions)
    Boot-->>Factory: AgentExtensionHooks
    Factory->>Ports: lifecycle.onOpening()
    Factory->>Adapter: open(config, ports, hooks)
    Adapter->>Ports: storage.open()
    Ports-->>Adapter: pi SessionStorage
    Adapter->>Pi: Conversation.create(storage, Model, prompt, getApiKey)
    Pi-->>Adapter: Conversation
    Adapter->>Pi: agent.convertToLlm / transformContext / beforeToolCall / afterToolCall
    Adapter-->>Factory: Conversation
    Factory->>Ports: lifecycle.onOpened()
    Factory-->>Host: pi Conversation
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L46-L69)

## What Construction Refuses to Do

The construction path is defined as much by its omissions as by its behavior, and each omission is enforced somewhere verifiable.

| Omission | Mechanism | Where enforced |
| --- | --- | --- |
| No missing-port runtime outcome | All seven ports are required non-nullable constructor args | `AgentPortRegistry` |
| No global service-locator fallback | No `GetIt.instance` read anywhere in `lib/` | guard test scanning sources |
| No parallel agent runtime | No `LlmToolLoop` / `MissionRunner` in `lib/` | guard test scanning sources |
| No tool-name validation | pi owns the registry; no wrapper catalog exists | factory doc + contract |
| No wrapper outcome/result type | pi errors propagate via `rethrow` | factory `catch` block |
| No durable verbs (submissions, watches, tasks) | Absent, not stubbed, until pi#12 provides the types | adapter library doc |
| No type aliasing of pi types | Package declares `pi: ^0.2.0` and re-exports `package:pi/pi.dart` | library export block |

The "absent, not stubbed" rule deserves emphasis for intermediate readers: the adapter's `open` returns only `Conversation`, and the contract explicitly declares no stand-in for pi#12's durable surface. When those types land, the facade returns them directly and the adapter grows methods — the construction shape does not change.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L34-L59), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L10-L12), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L74-L76), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L33-L42)

## How the Construction Path Is Tested

The suite pins each guarantee at the layer that owns it, using in-memory ports so no provider call is required. `_ThrowingAdapter` and `_CapturingAdapter` are the two fake adapters that make the factory's behavior observable without pi's network surface.

| Guarantee | Test | Assertion |
| --- | --- | --- |
| `open` returns pi's type | `zuraffa_agent_test.dart` | `conversation` is `isA<Conversation>()` |
| Facade and factory agree | `zuraffa_agent_test.dart` | `ZuraffaAgent.open()` yields a `Conversation` |
| Empty provider rejected | `zuraffa_agent_test.dart` | `throwsA(isA<ArgumentError>())` at construction |
| Empty model id rejected | `zuraffa_agent_test.dart` | `throwsA(isA<ArgumentError>())` at construction |
| Failure closes lifecycle | `zuraffa_agent_test.dart` | `lifecycle.calls == ['opening', 'closed']` |
| Composed hooks reach adapter | `extension_seam_test.dart` | `adapter.lastHooks.afterToolCall` non-null, `beforeToolCall` null |
| No extensions → null hooks | `extension_seam_test.dart` | `adapter.lastHooks.isEmpty` |
| Zero-extension bootstrap | `extension_seam_test.dart` | all four hooks null, `hooks.isEmpty` |

Sources: [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L1-L87), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L93-L121), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L150-L166)

## Where to Go Next

Construction is only the first third of the runtime story. The composed hook set that `open()` produces is specified in [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions), and the seven ports the factory requires are catalogued in [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root). For the architectural rationale behind the three-layer split — what the package owns versus what pi owns — return to [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns). To see the construction path registered into a consuming app's DI container rather than called directly, continue to [Package Module and DI Registration in the zuraffa Ecosystem](9-package-module-and-di-registration-in-the-zuraffa-ecosystem).