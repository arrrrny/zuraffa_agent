When a tool returns more data than a model can usefully consume — a multi-megabyte file dump, a decoded image, a verbose API response — the runtime faces a decision: truncate (and lose information silently), or persist the bytes somewhere the model can reference later. zuraffa_agent resolves this with a dedicated **ArtifactRouter** that intercepts oversized results in pi's `afterToolCall` hook, stores the raw bytes through a host-injected **AgentArtifactPort**, and replaces the inline content with a compact **AgentArtifactRef** summary. The governing invariant is absolute: **the router never truncates into the model**. Either the model sees the full inline content, or it sees a reference — never a silently shortened version of the truth.

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L1-L8), [artifact-router.md](specs/205-zuraffa-governance-over-pi/contracts/artifact-router.md#L5-L8)

## The Routing Decision Model

The router is a small, pure state machine over three outcomes, modeled as a Dart `sealed class` so that any consumer switching on the result is forced by the compiler to handle every case. This is the mechanism that makes "never silently truncate" a **type-level guarantee** rather than a runtime convention.

```mermaid
flowchart TD
    A["route(toolName, bytes)"] --> B{"bytes.length <= threshold?"}
    B -- Yes --> C["InlineArtifact(bytes)<br/>content stays inline"]
    B -- No --> D{"AgentArtifactPort present?"}
    D -- No --> E["MissingArtifactPortOutcome<br/>withheld, NOT truncated"]
    D -- Yes --> F["port.store('oversized-result', bytes)"]
    F --> G["ArtifactRefOutcome(ref)<br/>model sees summary + ref"]
```

The three outcomes form an exhaustive, self-documenting contract. `InlineArtifact` carries the untouched bytes; `ArtifactRefOutcome` carries an `AgentArtifactRef` (id, kind, byteSize, summary); and `MissingArtifactPortOutcome` carries only the byte size, signaling that the result was withheld rather than truncated. Because `ArtifactRoutingOutcome` is `sealed`, the governance extension's `switch` over these cases is compile-time exhaustive — adding a fourth outcome would break the build until every call site handles it.

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L27-L73)

## The AgentArtifactPort: Host-Owned Persistence

The router itself stores nothing. Persistence is delegated to the **AgentArtifactPort**, one of the seven required host-injection ports, whose contract is deliberately minimal: `store(kind, bytes)` returns a generated `AgentArtifactDescriptor`, and `resolve(id)` returns the bytes or `null`. The wrapper ships only a pure-Dart `InMemoryAgentArtifactPort` for tests; a production host supplies its own adapter (filesystem, object store, database) with no branching in the router.

| Member | Signature | Responsibility |
|--------|-----------|----------------|
| `store` | `Future<AgentArtifactDescriptor> store(String kind, List<int> bytes)` | Persist bytes, return an id/kind/byteCount descriptor |
| `resolve` | `Future<List<int>?> resolve(String id)` | Round-trip: return stored bytes or `null` for unknown id |
| `InMemoryAgentArtifactPort` | `implements AgentArtifactPort` | Test adapter; assigns sequential `artifact-N` ids |

The `AgentArtifactDescriptor` is a Zorphy-generated entity carrying exactly three fields — `id`, `kind`, and `byteCount` — which is why a resolved artifact can be verified against its descriptor's declared size. The port abstraction is what lets the identical contract suite run against both the in-memory adapter and a host's production adapter without any per-adapter conditional logic (FR-009).

Sources: [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L10-L30), [agent_artifact_descriptor.dart](lib/src/domain/entities/agent_artifact_descriptor/agent_artifact_descriptor.dart#L9-L15), [artifact_router_contract_test.dart](test/artifacts/artifact_router_contract_test.dart#L10-L32)

## Integration: The afterToolCall Seam

The router does not run in isolation; it is wired into pi's `afterToolCall` hook by the `GovernanceExtension`. The extension constructs a single `ArtifactRouter` at creation time, deriving its threshold from the merged governance policy. When a tool result returns, the hook first scrubs secrets, then measures the **byte size** of the scrubbed content — and only if that size exceeds the router's threshold does it invoke `route`.

```mermaid
flowchart LR
    R["afterToolCall(ctx)"] --> S["_scrubBlocks (secrets)"]
    S --> M{"byteSize > threshold?"}
    M -- No --> N["return scrubbed content"]
    M -- Yes --> RT["router.route(toolName, bytes)"]
    RT --> O1["InlineArtifact → decode text"]
    RT --> O2["ArtifactRefOutcome → summary + ref, audit artifactRef"]
    RT --> O3["MissingArtifactPort → withheld, isError, terminate"]
```

Two details make this integration robust. First, byte measurement and byte extraction are **symmetric**: `_byteSize` counts a `TextBlock` as its UTF-8 length and an `ImageBlock` as its base64 length, while `_bytes` emits the UTF-8 encoding of text and the *decoded* base64 of an image — so a resolved artifact round-trips to the original content rather than a debug representation. Second, the `ArtifactRefOutcome` path attaches the ref as `details` and records an audit row with phase `artifact-route`, while the `MissingArtifactPortOutcome` path fails closed with `isError: true` and `terminate: true` — the oversized result is explicitly withheld, never partially delivered.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L321-L341)

## Threshold Resolution and Deterministic Merging

The threshold is not a fixed constant; it is resolved from the **merged governance policy**. Each `GovernancePolicy` may set an `oversizedResultThreshold`, and when multiple policies are installed the `PolicyResolver` merges them deterministically — the **smallest** threshold wins, so the most conservative (eagerest-to-route) policy dominates. When no policy sets one, the resolver falls back to `defaultOversizedThreshold` of 256 KiB.

| Concern | Rule | Source |
|---------|------|--------|
| Default threshold | `256 * 1024` bytes (256 KiB) | `defaultOversizedThreshold` |
| Multi-policy merge | smallest non-null threshold wins | `merge` loop |
| Effective value | `policy.oversizedResultThreshold ?? default` | `oversizedThreshold` |
| Comparison | route when `bytes.length > threshold` (strict) | `route` guard |

This mirrors the resolver's broader "stricter wins" philosophy — deny beats allow, the stricter risk tier wins — applied to result sizing. A host that wants aggressive offloading installs a low threshold; one that tolerates large inline results installs a high one; and the merge guarantees the tightest constraint is honored regardless of policy ordering.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L20-L65), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L83-L85), [governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L18-L27)

## The Fail-Closed Posture

The design's most consequential decision is what happens when no artifact port is available. A naive implementation would truncate the oversized bytes to fit the model's context — but that silently corrupts the model's view of reality. zuraffa_agent instead returns `MissingArtifactPortOutcome`, which the governance hook translates into an explicit error result (`oversized result withheld: no artifact port`) with `terminate: true`. The model is told the result was withheld, not shown a lie.

This is consistent with the package's broader fail-closed stance around scrubbing and egress: when the runtime cannot guarantee fidelity, it refuses rather than degrades. Note the layered defense at the composition root — `AgentPortRegistry` declares all seven ports as **required, non-nullable** constructor arguments, so in a fully-wired runtime a missing artifact port is a compile error, not a runtime path. The `MissingArtifactPortOutcome` branch is the defense-in-depth that keeps the router correct even when used standalone (as in tests) with a `null` port.

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L44-L62), [governance_extension.dart](lib/src/governance/governance_extension.dart#L136-L148), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37)

## Verifying the Contract

Correctness is pinned by two complementary test suites. The **behavioral suite** exercises the three outcomes directly — under-threshold stays inline, over-threshold is stored and referenced with the correct `kind` and `byteSize`, and a null port yields the typed missing-port outcome. The **contract suite** is parameterized purely by the port under test, so a host proves its production adapter satisfies the identical contract by calling `runArtifactRouterContract` with its own port — no per-adapter branching, no duplicated assertions.

Sources: [artifact_router_test.dart](test/artifacts/artifact_router_test.dart#L10-L37), [artifact_router_contract_test.dart](test/artifacts/artifact_router_contract_test.dart#L10-L32)

## Where to Go Next

The artifact router is one of three post-execution governance concerns that ride pi's `afterToolCall` and `transformContext` hooks. To see how secret bytes are removed *before* sizing and routing, read [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction). To understand the audit rows emitted on every `artifact-route` outcome, continue to [Audit Trails and Telemetry Recording](15-audit-trails-and-telemetry-recording). For the full picture of how these hooks are composed into pi's `AgentOptions`, return to [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions).