The previous page opened a runtime with the package's pure-Dart reference adapters. This page covers what happens when you replace them: how a host supplies real storage, credentials, telemetry, artifacts, approvals and lifecycle implementations, which knobs composition deliberately leaves to the host, and where the two override seams (`PiRuntimeAdapter`, `ExtensionBootstrap`) sit. Everything here is verifiable in `lib/` — the wrapper owns no policy, no storage handle, and no second construction path.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L8)

## The Injection Surface in One Diagram

Host adapters are plain Dart classes that implement seven interfaces and are bundled into one `AgentPortRegistry`. The registry is the only channel through which host technology reaches the runtime — there is no service locator, no `GetIt.instance` read anywhere in `lib/`, and no per-port optional default. The diagram shows what is host-supplied, what the wrapper composes, and where pi takes over.

```mermaid
flowchart TD
    subgraph Host["Host composition root"]
        C["AgentCredentialPort impl"]
        S["AgentStoragePort impl"]
        E["AgentEgressPort impl"]
        T["AgentTelemetryPort impl"]
        A["AgentArtifactPort impl"]
        P["AgentApprovalPort impl"]
        L["AgentLifecyclePort impl"]
    end

    R["AgentPortRegistry<br/>7 required non-nullable fields"]
    CFG["AgentRuntimeConfig<br/>provider / model / prompt / tools"]
    F["AgentRuntimeFactory<br/>validates + composes"]
    B["ExtensionBootstrap<br/>(overridable)"]
    AD["PiRuntimeAdapter<br/>DefaultPiRuntimeAdapter (overridable)"]
    PI["pi Conversation"]

    C --> R
    S --> R
    E --> R
    T --> R
    A --> R
    P --> R
    L --> R
    CFG --> F
    R --> F
    F --> B
    B --> AD
    R --> AD
    CFG --> AD
    AD --> PI
```

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L33), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L58)

## What Each Port Actually Owns

Every port ships an interface plus a pure-Dart in-memory reference adapter in the same file, and the contract suite in `test/ports/` runs the same assertions against any implementation with no per-adapter branching. That is the practical contract: your production adapter must satisfy exactly what `InMemoryAgent*` satisfies (FR-008).

| Port | Method surface | Value types it owns | Read during `open()`? |
| --- | --- | --- | --- |
| `AgentCredentialPort` | `resolveApiKey`, `storeApiKey`, `clearApiKey` | none (keys are `String`) | yes — `resolveApiKey` becomes pi's `getApiKey` |
| `AgentStoragePort` | `open`, `close` | none — returns pi's `SessionStorage` | yes — `open()` feeds `Conversation.create` |
| `AgentLifecyclePort` | `onOpening`, `onOpened`, `onClosing`, `onClosed` | none | partly — `onOpening`/`onOpened`, plus `onClosed` on failure |
| `AgentEgressPort` | `send` | `AgentHttpRequest`, `AgentHttpResponse` | no |
| `AgentTelemetryPort` | `recordSpan`, `recordEvent`, `recordError` | `AgentSpan`, `AgentTelemetryEvent` | no |
| `AgentArtifactPort` | `store`, `resolve` | returns `AgentArtifactDescriptor` | no |
| `AgentApprovalPort` | `request` | `AgentApprovalRequest`, `ApprovalDecision` | no |

Sources: [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L8-L18), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L10-L17), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L9-L40), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L8-L29), [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L10-L14), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L9-L28), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L8-L14)

Two asymmetries matter when you decide where to invest effort. First, only `storage` and `credentials` are touched by the open path; the other five are consumed later by installed extensions — `GovernanceExtension.create` takes `telemetry`, `artifacts` and `approvals` directly, and a missing artifact or approval port yields the typed fail-closed path rather than a silent pass. Second, `AgentEgressPort` currently has no call site in the package: pi's provider transport is pi's own, so this port is the reserved seam for wrapper-initiated HTTP (proxy, allowlist, audit) and its `AgentHttpRequest`/`AgentHttpResponse` types exist because pi exposes no HTTP seam to borrow.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L58), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L60), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L7)

## Step 1 — Implement the Two Ports That Shape Construction

Start with storage and credentials, because they determine whether a runtime can be built at all. `AgentStoragePort.open()` must return pi's own `SessionStorage` — the wrapper defines no storage handle of its own, so a host's JSONL, Hive or remote store plugs in by returning the pi type it already implements. `AgentCredentialPort.resolveApiKey` returns `null` for "not configured", which is a value pi receives, not an error the wrapper raises.

```dart
class HostStoragePort implements AgentStoragePort {
  final SessionStorage _delegate;
  HostStoragePort(this._delegate);

  @override
  Future<SessionStorage> open() async => _delegate;   // pi's own type

  @override
  Future<void> close() async => _delegate.close();
}

class KeychainCredentialPort implements AgentCredentialPort {
  @override
  Future<String?> resolveApiKey(String provider) =>
      Keychain.read(provider);          // null when absent

  @override
  Future<void> storeApiKey(String provider, String key) =>
      Keychain.write(provider, key);

  @override
  Future<void> clearApiKey(String provider) => Keychain.delete(provider);
}
```

Sources: [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L17), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L8-L18), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L47-L57)

The remaining five adapters follow the same shape, and their null/empty semantics are part of the contract rather than incidental: `AgentArtifactPort.resolve` returns `null` for an unknown id (there is no `AgentArtifactRef` type), `store` returns the `AgentArtifactDescriptor` so the *host* persists it, and `AgentApprovalPort.request` returns one of exactly two `ApprovalDecision` values.

Sources: [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L16-L30), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L22-L43), [agent_artifact_descriptor.dart](lib/src/domain/entities/agent_artifact_descriptor/agent_artifact_descriptor.dart#L9-L14)

## Step 2 — Prove Your Adapter Against the Shared Contract Suite

Because the suite runs unbranched, verifying a production adapter is a matter of pointing the same assertions at your class. The pattern below mirrors how the package tests its own reference adapters; a host adapter that passes it satisfies the same contract the in-memory one does.

```dart
group('HostStoragePort contract', () {
  test('open yields a usable pi SessionStorage and close releases it', () async {
    final port = HostStoragePort(FileSessionStorage('session.jsonl'));
    expect(await port.open(), isA<SessionStorage>());
    await port.close();
  });
});
```

Sources: [ports_contract_test.dart](test/ports/ports_contract_test.dart#L1-L4), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L20-L30), [host-ports.md](specs/176-zuraffa-runtime-wrapper/contracts/host-ports.md#L95-L100)

The guard that keeps this honest is static: `test/no_forbidden_imports_test.dart` scans every file under `lib/` and fails on a browser-package import, a parallel runtime type, or a `GetIt.instance` read. Your adapters live in the host application, not in `lib/`, which is exactly why the dependency direction stays one-way.

Sources: [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L7), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L36-L56)

## Step 3 — Register the Registry at the Composition Root

With adapters written, the composition root is a single literal. All seven fields are `required` and non-nullable, so an omission is a compile error at this line rather than a runtime outcome; the factory performs no port validation at all, because the type system already proves the check unreachable.

```dart
final ports = AgentPortRegistry(
  credentials: KeychainCredentialPort(),
  storage: HostStoragePort(FileSessionStorage('session.jsonl')),
  egress: ProxyEgressPort(),
  telemetry: OtlpTelemetryPort(),
  artifacts: BlobStoreArtifactPort(),
  approvals: PushNotificationApprovalPort(),
  lifecycle: MetricsLifecyclePort(),
);

final agent = ZuraffaAgent(config: config, ports: ports);
```

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L30-L33), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L23-L31)

If the host runs inside a zuraffa application, the additive alternative is to let `ZuraffaAgentPackageModule.registerDependencies` merge the package into the app's DI container. That seam is registration-only — the registrar is currently empty because no entities have been generated, and the module creates no second agent loop, message format or session store.

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L22-L28), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L9-L17), [package-module.md](specs/176-zuraffa-runtime-wrapper/contracts/package-module.md#L40-L49)

## Configuring Runtime Options

Runtime behaviour is split across three layers, and knowing which layer owns a knob prevents most surprises. `AgentRuntimeConfig` carries five fields; the adapter owns the pi construction details the config does not model; the `extensions:` argument on `open()` carries capability hooks.

| Option | Owner | Effect | Failure mode |
| --- | --- | --- | --- |
| `modelProvider` | config | pi `Model.provider` | `ArgumentError` from the factory constructor when empty |
| `modelId` | config | pi `Model.modelId` | `ArgumentError` from the factory constructor when empty |
| `systemPrompt` | config | pi `Conversation.create(systemPrompt:)` | none — `null` means pi's default |
| `thinkingLevel` | config (String) | parsed by name into pi `ThinkingLevel` | `ArgumentError` naming the unknown value, thrown inside `open()` |
| `toolNames` | config | carried only; pi resolves tools | none — no catalog exists to validate against |
| context window | adapter | `defaultContextWindow = 128000` stamped onto `Model` | fixed unless you override the adapter |
| hooks | `open(extensions:)` | composed into pi's four hook surfaces | none — empty list means all-null hooks |

Sources: [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L9-L17), [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L12-L19), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L33-L58), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82)

Two of these deserve emphasis. `toolNames` is **required** in the generated constructor yet never read by the open path — pi owns the tool registry, so a name that resolves to nothing is pi's diagnostic to raise, and the wrapper has no catalog to check it against. And the context window is the one option the config cannot express: the adapter picks pi's own default because the wrapper's config carries no such field, which makes a custom `PiRuntimeAdapter` the only way to change it.

Sources: [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L13-L19), [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L26-L29), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L34-L37), [data-model.md](specs/176-zuraffa-runtime-wrapper/data-model.md#L14-L24)

## Overriding the Construction Boundary

`PiRuntimeAdapter` is the only file that constructs pi's runtime, and it is injectable precisely so a host can change construction details — context window, resume-instead-of-create, an alternate pi build — without forking the package. Both entry points accept an override; the factory additionally accepts an `ExtensionBootstrap` override, which the `ZuraffaAgent` facade does not expose.

```dart
final agent = ZuraffaAgent(
  config: config,
  ports: ports,
  adapter: MyResumingAdapter(),          // replaces DefaultPiRuntimeAdapter
);

final factory = AgentRuntimeFactory(
  config: config,
  ports: ports,
  adapter: MyResumingAdapter(),
  bootstrap: MyOrderedBootstrap(),       // factory only
);
```

Sources: [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L21-L31), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L25-L33), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L44-L62)

An override receives the composed hooks and must not re-decide them: the bootstrap composes, the adapter installs. The default implementation wires all four onto `conversation.agent` because `Conversation.create` exposes only three of them, and that asymmetry is a construction detail the boundary absorbs — a pi signature change touches this one file rather than every host.

Sources: [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L60-L70), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L7), [pi-runtime-adapter.md](specs/176-zuraffa-runtime-wrapper/contracts/pi-runtime-adapter.md#L5-L8)

The same seam is what makes the wrapper testable without a provider: the package's own tests inject a capturing adapter that records the hooks it was handed and returns a real in-memory `Conversation`, so wiring is asserted without a network call.

Sources: [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L150-L166), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L77-L86)

## Lifecycle and Teardown Are Split

The lifecycle port is driven by the factory, not by pi, and the split is asymmetric: `onOpening` then `onOpened` on success, `onOpening` then `onClosed` on failure with pi's error rethrown untouched. The wrapper never calls `onClosing`, never calls `onClosed` after a successful open, and never calls `AgentStoragePort.close()` — teardown is the host's, through `conversation.close()` plus your own `storage.close()` and `onClosing`/`onClosed` pair.

| Callback | Called by the wrapper | When |
| --- | --- | --- |
| `onOpening` | yes | before the adapter runs |
| `onOpened` | yes | after the adapter returns a `Conversation` |
| `onClosed` | yes, failure only | the adapter threw; error is rethrown as-is |
| `onClosing` | no | host-driven teardown |
| `storage.close()` | no | host-driven teardown |

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L57-L72), [agent_lifecycle_port.dart](lib/src/ports/agent_lifecycle_port.dart#L1-L14), [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L10-L17), [zuraffa_agent_test.dart](test/zuraffa_agent_test.dart#L46-L55)

## Before / After: Reference Adapters to Production Adapters

| Concern | With in-memory reference adapters | With host adapters |
| --- | --- | --- |
| Transcript | `InMemorySessionStorage`, lost on exit | pi `SessionStorage` the host persists and can resume |
| API keys | `Map<String, String>` in-process | keychain / secret manager; `null` still means "not configured" |
| Oversized results | byte map with generated ids | host blob store; descriptor persisted by the host |
| Approvals | scripted `ApprovalDecision` | human notify path; two-value decision only |
| Telemetry | lists you can assert on | spans, events and errors forwarded to the host backend |
| Egress | records requests, returns `200` | proxy/allowlist; no package call site today |
| Teardown | nothing to release | host calls `conversation.close()`, `storage.close()`, `onClosing`/`onClosed` |

Sources: [agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L19-L37), [agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L20-L33), [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L16-L30), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L30-L43), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L31-L45), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L42-L57)

## Troubleshooting Adapter Wiring

| Symptom | Cause | Resolution |
| --- | --- | --- |
| `The named parameter 'x' is required` at the registry literal | a port omitted | supply all seven; there is no fallback and no runtime check |
| Provider rejects the call with a missing key | `resolveApiKey` returned `null` | store the key via `storeApiKey` or your secret manager |
| `ArgumentError` on `thinkingLevel` inside `open()` | name is not a pi `ThinkingLevel` | use `off`, `minimal`, `low`, `medium`, `high`, or omit |
| Context window is always 128000 | config has no such field | inject a custom `PiRuntimeAdapter` |
| Lifecycle records `opening, closed` | the adapter threw | read the rethrown pi error; no wrapper cause is added |
| Session not resumable after exit | `storage.close()` / `conversation.close()` never called | the host owns teardown |
| `toolNames` entry has no effect | pi resolves tools, not the wrapper | register the tool with pi; names are unvalidated here |

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L28-L36), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L34-L37), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L72-L82), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L35-L50), [agent-runtime-factory.md](specs/176-zuraffa-runtime-wrapper/contracts/agent-runtime-factory.md#L26-L33)

## Where to Go Next

With adapters injected and options set, the next step is capability composition: [Composing Extensions and Governance Policies](5-composing-extensions-and-governance-policies) covers what the `extensions:` argument does and how the governance extension consumes the telemetry, artifact and approval ports you just wired. For the internals behind this page, continue with [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model), [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration), and [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports). If you registered through the module instead of direct construction, [Zuraffa PackageModule and DI Registrar Seam](14-zuraffa-packagemodule-and-di-registrar-seam) details that path, and [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations) returns to the open-and-prompt flow.