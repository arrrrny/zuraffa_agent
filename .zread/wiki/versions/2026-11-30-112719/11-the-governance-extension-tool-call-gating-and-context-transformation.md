The governance extension is the single object that converts a declarative `GovernancePolicy` plus the host's telemetry, artifact, and approval ports into three live hook bodies that ride pi's own execution surfaces. It is deliberately thin: `GovernanceExtension.create` wires collaborators and returns a `ZuraffaExtension` whose `beforeToolCall`, `afterToolCall`, and `transformContext` fields are pi's function types, unmodified. The extension ships no second policy engine, no approval dispatcher, and no provider transport — pi owns execution semantics, and the wrapper only supplies the bodies (FR-001). This page documents the internal mechanics of those three hooks: the gating order, the fail-closed decision matrix, the egress scrubbing contract, and how the bodies compose with other extensions. Policy merging itself is covered in [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging); the approval and scrubbing internals live behind [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate) and [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction).
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L10)

## Construction: From Policy and Ports to Hook Bodies

`create` is a pure wiring function with one mandatory input and four optional collaborators. The policy is immediately normalized through `PolicyResolver.merge([policy])`, so every downstream decision reads one effective policy rather than a raw list. The optional ports degrade into typed fail-closed paths rather than silent passes: a missing artifact port produces a `MissingArtifactPortOutcome`, and a missing approval port produces `MissingApprovalPort` — both of which deny or withhold rather than allow. The scrubber defaults to `SecretScrubber.defaults()`, and the oversized threshold comes from the resolver (256 KiB when no policy sets one). The resulting `ZuraffaExtension` carries the identifier `zuraffa-governance` and exactly three non-null hooks; `convertToLlm` is intentionally left null because governance rides `transformContext`, not the provider-JSON seam.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L36-L67), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L20-L22)

```mermaid
flowchart LR
    P[GovernancePolicy] --> R[PolicyResolver.merge]
    T[AgentTelemetryPort] --> A[AuditRecorder]
    AR[AgentArtifactPort] --> RT[ArtifactRouter]
    AP[AgentApprovalPort] --> G[ApprovalGate]
    S[SecretScrubber] --> E
    R --> E[GovernanceExtension.create]
    A --> E
    RT --> E
    G --> E
    E --> H1[beforeToolCall]
    E --> H2[afterToolCall]
    E --> H3[transformContext]
    H1 & H2 & H3 --> B[ExtensionBootstrap.compose]
    B --> O[AgentOptions on pi runtime]
```

The three hooks are the only surface area; the composed set is handed to pi by the runtime adapter without further decision-making, which is the contract described in [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions).
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L191-L197), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L6)

## beforeToolCall: Default-Deny Gating Before Execution

The before-hook is a strict three-stage pipeline whose ordering is the security contract. First, `resolver.isDenied` implements default-deny (FR-002): a tool on the deny list is denied, and a tool on *neither* list is also denied — only an explicit allow-list entry survives. A denial returns a `BeforeToolCallResult` with a `TextBlock` block and a human-readable reason, and it happens before pi executes anything (SC-001/SC-003). Second, if the tool's effective tier (defaulting to `RiskTier.critical` for unregistered tools) appears in `requireApprovalForTiers`, the hook builds an `ApprovalRequest` with the tool name, tier, a five-minute deadline, and the raw args, then dispatches it through the `ApprovalGate`. Third, everything else returns `null` — pi's signal to continue — after recording an `allow` audit outcome.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L81)

| Stage | Condition | Hook result | Audit outcome |
|---|---|---|---|
| Deny | `isDenied` (deny list or unlisted) | typed block, `denied by governance policy` | `deny` (phase `tool-call`) |
| Approval | tier in `requireApprovalForTiers` | delegated to `_approvalResult` | `approvalGranted` / `approvalDenied` / `approvalExpired` / `missingApprovalPort` / `durableUnavailable` |
| Allow | allow-listed, no approval tier | `null` (continue) | `allow` |

The approval branch is an exhaustive switch over pi's `ApprovalOutcome` sealed type: `ApprovalGranted` returns `null`, every other case returns a typed denial block, and each case records its own audit outcome — including `durableUnavailable` for the pre-pi#12 world where durable approvals do not exist (SC-011). The gate itself and the risk-tier lattice are documented in [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate).
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

## afterToolCall: Scrub, Measure, Route

The after-hook runs a fixed sequence over `ctx.result.content`. It first scrubs every `TextBlock` through the effective scrubber while passing `ImageBlock`s through untouched; a `SecretScrubberError` short-circuits into the fail-closed result — a `TextBlock('tool result withheld: governance redaction failed')` with `isError: true` and `terminate: true` — so unredacted bytes never reach the model (SC-002). It then compares original and scrubbed content block-by-block via `_sameContent` to compute the `changed` flag that drives audit fidelity. Next it measures the scrubbed payload with `_byteSize` (UTF-8 length for text, raw base64 length for images) and, when the size exceeds the router threshold, delegates to the `ArtifactRouter`. The router's three outcomes map to three distinct hook behaviors: `InlineArtifact` re-inlines the decoded bytes as text; `ArtifactRefOutcome` replaces the content with the descriptor's summary, attaches the ref as `details`, and audits `artifactRef`; `MissingArtifactPortOutcome` withholds the result entirely with `isError` and `terminate` — the typed fail-closed path for an omitted port. Only content that is both under threshold and unchanged (or changed) reaches the model inline, with an `allow` or `redact` audit row carrying the `redacted` flag. Routing internals are detailed in [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing).
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L307-L327)

A subtle but load-bearing detail is the split between `_byteSize` and `_bytes`: the threshold check counts an image's base64 *length*, while persistence encodes text as UTF-8 and decodes an image's base64 back to raw bytes — never the `TextBlock(...)` debug representation — so a resolved artifact round-trips to the original content exactly. The test suite asserts this round-trip explicitly.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L321-L340), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L185-L199)

## transformContext: The Egress Seam

`transformContext` is the last touch before the provider call, and it is where "the model never receives unredacted content" is actually enforceable at egress. The hook iterates messages, rebuilding each through `_scrubMessage`, which covers `UserMessage`, `ToolResultMessage`, and `AssistantMessage` (scrubbing text blocks in each, preserving ids, stop reasons, and usage), and passes `CustomMessage` through verbatim. Two failure semantics distinguish it from the after-hook: a `SecretScrubberError` records a `failClosed` audit row with phase `provider-request` and then **rethrows**, so no egress request is sent at all (SC-002) — pi receives an exception rather than a redacted-but-unsanitized payload. On success it records exactly one row: `redact` with `redacted: true` if any message changed, otherwise `allow` with `redacted: false`. There is no partial-success middle ground.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189), [governance_extension.dart](lib/src/governance/governance_extension.dart#L258-L305)

| Message case | Transformation | Notes |
|---|---|---|
| `UserMessage` | text blocks scrubbed | content rebuilt |
| `ToolResultMessage` | text blocks scrubbed | `toolCallId`, `toolName`, `isError` preserved |
| `AssistantMessage` | text blocks scrubbed | `id`, `stopReason`, `usage` preserved |
| `CustomMessage` | passthrough | opaque to governance |

The audit asymmetry is intentional and tested: a clean transform records `allow`, a redacting transform records `redact` with `redacted=true`, and a throwing scrubber records `failClosed` before the exception propagates. Audit row construction is covered in [Audit Trails and Telemetry Recording](15-audit-trails-and-telemetry-recording).
Sources: [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L202-L280)

## Composition Semantics in the Bootstrap

The governance extension rarely runs alone; `ExtensionBootstrap.compose` defines how its hooks interact with any other installed extension. `beforeToolCall` and `afterToolCall` chains run in installation order and **short-circuit on the first non-null result** — pi's own contract, where a non-null `BeforeToolCallResult` replaces the tool call. `transformContext` instead **threads**: each hook receives the previous hook's output list, so a governance scrub composes with any other message-mutating extension. `convertToLlm` is first-non-null-wins because chaining provider-JSON maps is not meaningful. With zero extensions every field is null and the runtime behaves exactly as pi does; with only governance installed, exactly three fields are non-null.
Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L33), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L65-L99), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L11-L67)

## The Fail-Closed Matrix

Every degraded path in the extension resolves toward denial or withholding, never toward silent passage. This matrix is the complete set of typed failures an integrator must handle.

| Seam | Trigger | Behavior | Egress/execution |
|---|---|---|---|
| beforeToolCall | deny list or unlisted tool | typed block | blocked before execution |
| beforeToolCall | approval denied/expired | typed block | blocked |
| beforeToolCall | no approval port | `no approval port` block | blocked |
| beforeToolCall | durable approvals unavailable | typed block (pi#12) | blocked |
| afterToolCall | scrubber throws | withheld text, `isError`, `terminate` | model sees nothing |
| afterToolCall | oversized, no artifact port | withheld text, `isError`, `terminate` | model sees nothing |
| transformContext | scrubber throws | audit `failClosed`, rethrow | no provider request sent |

This posture is enforced structurally as well as behaviorally: a slice-guard test scans the governance, approvals, observability, artifacts, mcp, and eval sources and fails if a parallel runtime, a second policy engine, a browser or Flutter import, or a global service-locator read ever appears — the extension cannot quietly grow a shadow governance stack.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L40-L42), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L60)

## Where to Go Next

Having read the hook mechanics, continue with [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate) for the gate's deadline and memoization behavior, [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction) for the default rule set, and [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing) for the router's storage and reference lifecycle. For the composition contract this page builds on, return to [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions); for the merge semantics that feed every hook, see [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging).