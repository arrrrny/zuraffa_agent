A tool that returns two megabytes of file content, a base64 screenshot, or a database dump can consume an entire model context window in a single turn. Zuraffa's answer is not truncation — truncation silently destroys information the model may still need, and it is indistinguishable from a bug when it happens. Instead, the governance extension measures every tool result after redaction, and when the payload crosses a policy-defined byte threshold it **persists the bytes through a host-injected port and hands the model an opaque reference plus a one-line summary**. This page documents that path end to end: the router value objects, the threshold's provenance in merged policy, the exact hook wiring inside `afterToolCall`, the byte-encoding rules that make a stored artifact round-trip, and the typed failure that occurs when no artifact port was injected.

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L1-L8), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L147-L172)

## The Routing Contract in Three Outcomes

The router is deliberately small — one class, one method, three possible outcomes — because its correctness property is a *closed set of behaviors* rather than a spectrum. `ArtifactRouter.route` compares `bytes.length` against an injected `threshold` and returns one of three sealed subtypes of `ArtifactRoutingOutcome`. Under the threshold, `InlineArtifact` carries the bytes through untouched. Over the threshold with a port present, `ArtifactRefOutcome` carries an `AgentArtifactRef`. Over the threshold with no port, `MissingArtifactPortOutcome` carries only the byte count — notably *not* the bytes, which is the type-level expression of "the result is withheld."

The reference itself is a plain four-field value object: `id`, `kind`, ` byteSize`, and `summary`. The `kind` recorded for oversized results is the fixed string `oversized-result`, and the summary is composed as `oversized <toolName> result (<n> bytes)`. That summary is the *only* text the model receives, which is why a tool named `returning_2mb` cannot leak its payload into context.

```mermaid
flowchart TD
    A["route(toolName, bytes)"] --> B{"bytes.length <= threshold?"}
    B -- yes --> C["InlineArtifact(bytes)"]
    B -- no --> D{"_port == null?"}
    D -- yes --> E["MissingArtifactPortOutcome(byteSize)"]
    D -- no --> F["port.store('oversized-result', bytes)"]
    F --> G["AgentArtifactDescriptor(id, kind, byteCount)"]
    G --> H["ArtifactRefOutcome(AgentArtifactRef)"]
```

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L12-L73), [artifact_router.md](specs/205-zuraffa-governance-over-pi/contracts/artifact-router.md#L33-L47)

## Where the Threshold Comes From

The threshold is never hardcoded at the routing site. `PolicyResolver.merge` folds every installed `GovernancePolicy` into one effective policy, and for the oversized threshold it applies a **smallest-wins** rule: each policy's non-null `oversizedResultThreshold` replaces the running value only when strictly smaller. The rationale is fail-safe composition — adding a stricter policy can only make routing more aggressive, never less. When no policy sets a value, `oversizedThreshold` falls back to `defaultOversizedThreshold`, which is 256 KiB. `GovernanceExtension.create` reads that resolved value once, at construction time, and passes it into the router, so threshold changes require rebuilding the extension rather than mutating shared state.

| Policy configuration | Effective threshold | Rationale |
| --- | --- | --- |
| No policy sets a value | 256 KiB (`defaultOversizedThreshold`) | Conservative default that fits typical context budgets |
| One policy sets 1000 | 1000 bytes | Single source, used verbatim |
| Policies set 1000 and 256 | 256 bytes | Smallest wins; stricter policy tightens routing |
| Policy sets a value above 256 KiB | That value | Explicit host override is honored, not clamped |

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L20-L65), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L83-L85), [governance_extension.dart](lib/src/governance/governance_extension.dart#L63-L66), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L90-L100)

## Hook Integration: Routing as the Last Stage of `afterToolCall`

Routing is not a standalone step a host must remember to call. It is the terminal stage of the governance extension's `afterToolCall` hook, which means it inherits an ordered pipeline: **scrub first, then measure, then route**. The hook scrubs every `TextBlock` through the `SecretScrubber`; a `SecretScrubberError` short-circuits into a fail-closed `AfterToolCallResult` with `isError` and `terminate` both set, so an unscubrable payload never reaches the router. Only after scrubbing does the hook compute `_byteSize` over the scrubbed blocks and compare against `router.threshold`.

This ordering matters for a security reason worth stating explicitly: because measurement happens *after* redaction, the byte count and the persisted artifact both reflect redacted content. A secret that was replaced by a shorter placeholder reduces the measured size, and the stored artifact can never contain the original secret. The hook also computes `changed` by comparing original and scrubbed block lists, and threads it into the audit record as `redacted`, so an artifact routed from redacted content is auditable as such.

```mermaid
flowchart LR
    A["ctx.result.content"] --> B["_scrubBlocks"]
    B -- SecretScrubberError --> C["fail-closed: isError + terminate"]
    B --> D["_byteSize(scrubbed)"]
    D --> E{"byteSize > threshold?"}
    E -- no --> F["AfterToolCallResult(scrubbed)"]
    E -- yes --> G["router.route(toolName, _bytes(scrubbed))"]
    G --> H["summary text + details: ref"]
    G --> I["withheld text: isError + terminate"]
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L239-L256)

## The Three Hook Branches and Their Audit Signatures

Each routing outcome maps to a distinct model-visible result and a distinct audit row written under phase `artifact-route`. The mapping is exhaustive over the sealed hierarchy — the Dart `switch` has no default arm, so adding a fourth outcome becomes a compile error rather than a silent fallthrough.

| Outcome | Model sees | `isError` / `terminate` | Audit `outcome` | `redacted` flag |
| --- | --- | --- | --- | --- |
| `InlineArtifact` | Decoded inline text | not set | none (falls through to tool-call row) | n/a |
| `ArtifactRefOutcome` | `ref.summary` only; `ref` in `details` | not set | `artifactRef` | reflects scrubbing |
| `MissingArtifactPortOutcome` | `oversized result withheld: no artifact port` | `true` / `true` | `missingArtifactPort` | n/a |

The `ArtifactRefOutcome` branch is the only one that populates `AfterToolCallResult.details` with the `AgentArtifactRef`, giving the host UI and logs a structured handle without putting bytes in the model stream. The missing-port branch is intentionally terminal: `terminate: true` prevents the loop from continuing with a degraded result, which satisfies the requirement that an oversized result is never silently truncated into the model.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L118-L149), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L21-L40), [artifact-router.md](specs/205-zuraffa-governance-over-pi/contracts/artifact-router.md#L39-L42)

## Byte Encoding and Round-Trip Fidelity

The router's public signature takes `List<int>`, so the hook must convert `List<ContentBlock>` to bytes. Two private helpers do this, and their symmetry is a correctness requirement rather than a convenience. `_byteSize` sums `utf8.encode(text).length` for text blocks and `base64Data.length` for image blocks. `_bytes` mirrors that exactly: `utf8.encode(text)` for text, `base64.decode(base64Data)` for images, concatenated via `expand`. The decoded image bytes are what a host persists — never the `TextBlock(...)` debug representation.

The regression suite pins this property directly. It routes a 24-byte text result through the hook with a threshold of 4, casts `out.details` to `AgentArtifactRef`, resolves the id through the in-memory port, and asserts both that `utf8.decode(stored)` equals the original string and that the stored bytes do **not** contain the substring `TextBlock`. A naive `toString()`-based implementation passes the first assertion's spirit but fails the second, which is precisely the bug the test exists to catch.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L321-L340), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L185-L199)

## The Port Seam and Contract Parity

`AgentArtifactPort` is one of the seven host-injection ports and has exactly two methods: `store(kind, bytes)` returning a Zorphy-generated `AgentArtifactDescriptor`, and `resolve(id)` returning bytes or `null` for an unknown id. The wrapper persists nothing itself — `store` returns the descriptor and the host owns the storage. `InMemoryAgentArtifactPort` is the pure-Dart reference adapter: it assigns sequential ids (`artifact-0`, `artifact-1`, …), stores an unmodifiable copy of the bytes, and resolves by map lookup. Because it touches no `dart:io`, it satisfies the package's io-free constraint.

Parity is proven structurally rather than by assertion. `runArtifactRouterContract(port, threshold)` is a single contract function parameterized only by the port under test; it exercises the inline path and the over-threshold path with no per-adapter branching. A host validating a production adapter calls the same function against its own port. In `AgentPortRegistry` the `artifacts` field is a required, non-nullable constructor argument, so at the composition root a missing port is a compile error — while `GovernanceExtension.create` accepts a nullable `artifacts` specifically so the *hook-level* missing-port path remains reachable and testable.

| Adapter | Location | `dart:io` free | Used by |
| --- | --- | --- | --- |
| `InMemoryAgentArtifactPort` | `lib/src/ports/agent_artifact_port.dart` | yes | tests, local runs, contract suite |
| Host production adapter | host package | host's choice | `runArtifactRouterContract` parity proof |

Sources: [agent_artifact_port.dart](lib/src/ports/agent_artifact_port.dart#L1-L30), [artifact_router_contract_test.dart](test/artifacts/artifact_router_contract_test.dart#L10-L32), [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L18-L37), [artifact_router.md](specs/205-zuraffa-governance-over-pi/contracts/artifact-router.md#L49-L53)

## Behavioral Summary and Verification Surface

Three test files cover this subsystem, each answering a different question. `test/artifacts/artifact_router_test.dart` verifies the router in isolation: under-threshold stays inline and stores nothing (asserting `resolve('artifact-0')` is null), over-threshold stores and references with `kind == 'oversized-result'`, and a null port yields the typed outcome. `test/artifacts/artifact_router_contract_test.dart` verifies adapter parity. `test/governance/governance_hooks_test.dart` verifies the wired hook: that the model-visible text contains `oversized` and not the raw payload, and that the stored artifact round-trips.

| Guarantee | Verification |
| --- | --- |
| Under-threshold results are never stored | `artifact_router_test.dart` asserts `resolve` returns null |
| Over-threshold results are stored with correct kind and size | `artifact_router_test.dart` asserts `kind` and `byteSize` |
| Missing port is typed, not silent truncation | `artifact_router_test.dart` and hook test assert typed/terminal outcome |
| Model never sees oversized bytes | hook test asserts text excludes the raw payload |
| Stored bytes round-trip to original content | hook test asserts `utf8.decode(stored) == raw` |
| Any port satisfies the same contract | `runArtifactRouterContract` with no adapter branching |

Sources: [artifact_router_test.dart](test/artifacts/artifact_router_test.dart#L10-L36), [artifact_router_contract_test.dart](test/artifacts/artifact_router_contract_test.dart#L28-L32), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L170-L199)

## Where to Go Next

The routing path sits downstream of two governance stages documented separately: the pre-execution gate in [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) and the approval flow in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling). The audit rows emitted under phase `artifact-route` are explained in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). For how the seven ports — including `AgentArtifactPort` — reach the composition root, see [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model), and for the policy merge rules that determine the threshold, see [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification).