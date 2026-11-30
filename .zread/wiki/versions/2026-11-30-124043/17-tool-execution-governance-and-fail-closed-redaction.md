This page dissects the two hook bodies that make the Zuraffa wrapper *safe by construction* rather than safe by convention: the `beforeToolCall` gate that decides whether a tool runs at all, and the `afterToolCall` / `transformContext` redaction path that guarantees the model never observes unredacted or oversized bytes. The unifying principle is **fail-closed**: whenever a governance component cannot do its job — a scrubber throws, an artifact port is missing, an approval port is absent — the system withholds content and terminates rather than passing it through. This is the enforcement layer that rides pi's real hook surfaces without shipping a second policy engine.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L10)

## The Three Governance Seams

Governance is not a monolith; it is three distinct hook bodies attached to three distinct pi surfaces, each enforcing a different invariant. The `beforeToolCall` hook denies **before execution**, the `afterToolCall` hook redacts **tool results before the model sees them**, and `transformContext` scrubs the **outgoing provider request** as the last egress checkpoint. The extension carries only these hook bodies — pi owns execution, the wrapper supplies policy-free functions.

```mermaid
flowchart LR
    A[Tool Call] --> B[beforeToolCall]
    B -->|non-null result| X[Blocked before execution]
    B -->|null| C[pi executes tool]
    C --> D[afterToolCall]
    D -->|scrub / route / fail-closed| E[Tool result to model]
    E --> F[transformContext]
    F -->|scrub egress or throw| G[Provider request]
```

The table below maps each seam to its enforcement point, the failure mode it prevents, and the audit phase it records.

| Seam | pi Surface | Enforcement Point | Prevents | Audit Phase |
|------|-----------|-------------------|----------|-------------|
| `beforeToolCall` | `AgentOptions.beforeToolCall` | Pre-execution | Unapproved / unlisted tool runs | `tool-call`, `approval` |
| `afterToolCall` | `AgentOptions.afterToolCall` | Post-execution, pre-model | Unredacted / oversized bytes reach model | `tool-call`, `artifact-route` |
| `transformContext` | `AgentOptions.transformContext` | Pre-provider egress | Unredacted content leaves the process | `provider-request` |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L44-L67), [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L17-L47)

## Before Execution: Default-Deny and the Approval Gate

The `beforeToolCall` body encodes **default-deny** as its first principle. A tool is denied if it appears on the deny list *or* if it appears on neither the allow nor the deny list — the resolver returns `true` for any unregistered tool. When denied, the hook returns a non-null `BeforeToolCallResult` carrying a `TextBlock` block, which pi interprets as "replace this tool call," so the tool never executes. Only after surviving the deny check does the hook consult the approval gate for high-tier tools.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L72), [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94)

The approval branch is itself fail-closed across five outcomes. A missing approval port, a durable-approval backend that is unavailable, a denial, or an expiry all resolve to a blocking `BeforeToolCallResult` — none of them fall through to "allow." The `tierOf` resolver defaults an unregistered tool to `RiskTier.critical`, the strictest tier, so an unknown tool can never be silently downgraded.

```mermaid
flowchart TD
    S[beforeToolCall] --> D{isDenied?}
    D -->|yes| B1[block: denied by policy]
    D -->|no| R{requiresApproval?}
    R -->|no| A0[return null - allow]
    R -->|yes| G[ApprovalGate.request]
    G --> GR[Granted -> null]
    G --> DE[Denied -> block]
    G --> EX[Expired -> block]
    G --> MP[MissingPort -> block]
    G --> DU[DurableUnavailable -> block]
```

| Approval Outcome | Result | Audit Outcome |
|------------------|--------|---------------|
| `ApprovalGranted` | `null` (allow) | `approvalGranted` |
| `ApprovalDenied` | block | `approvalDenied` |
| `ApprovalExpired` | block | `approvalExpired` |
| `MissingApprovalPort` | block | `missingApprovalPort` |
| `DurableUnavailable` | block | `durableUnavailable` |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

## After Execution: Fail-Closed Redaction

The `afterToolCall` body is where the fail-closed doctrine is most visible. It scrubs every `TextBlock` in the tool result through the `SecretScrubber`; if the scrubber throws a `SecretScrubberError`, the hook does **not** pass the original content through. Instead it returns a terminal `AfterToolCallResult` whose text is the constant `_failClosedText` (`"tool result withheld: governance redaction failed"`), with `isError: true` and `terminate: true`. The unredacted bytes are never placed in the result the model will read.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L115), [governance_extension.dart](lib/src/governance/governance_extension.dart#L40-L42)

The scrubber itself is engineered to fail loudly rather than silently. Patterns are compiled once at construction, so an invalid regex throws a `SecretScrubberError` at build time rather than mid-scrub. The `scrub` method wraps any runtime failure in the same typed error. This means the only two ways redaction can go wrong — a bad rule or a runtime fault — both surface as the typed exception the hook converts into a fail-closed outcome.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L85-L98), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L108-L121)

When scrubbing succeeds, the hook compares the scrubbed blocks against the original with `_sameContent` to compute a `changed` flag, then records either `redact` (with `redacted: true`) or `allow`. Only after this accounting does it hand the scrubbed content onward — and if the result exceeds the oversized threshold, it routes to the artifact path rather than returning inline bytes.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L116-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L307-L319)

## The Oversized Fail-Closed Branch

Oversized handling is a second fail-closed path layered onto redaction. Once content is scrubbed and measured, an over-threshold result is routed through the `ArtifactRouter`. If an artifact port was injected, the bytes are persisted and the model sees only an `AgentArtifactRef` summary. If **no** artifact port was injected, the router returns `MissingArtifactPortOutcome`, and the hook converts that into a terminal `"oversized result withheld: no artifact port"` result — it never truncates the bytes into the model's context.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L118-L149), [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L44-L72)

| Routing Outcome | Model Sees | Terminates? |
|-----------------|-----------|-------------|
| `InlineArtifact` | decoded inline bytes | no |
| `ArtifactRefOutcome` | `AgentArtifactRef.summary` | no |
| `MissingArtifactPortOutcome` | "oversized result withheld" | yes (`isError`) |

The stored bytes are the raw content — a text block's UTF-8 encoding or an image's decoded base64 — never the `TextBlock(...)` debug representation, so a resolved artifact round-trips to the original tool output.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L329-L340), [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L58-L72)

## Egress: The Provider-Request Checkpoint

Redacting tool results is insufficient if the same secrets can leave through the provider request. The `transformContext` hook scrubs the full message list — user, tool-result, and assistant messages — as the last touch before the provider call. Its fail-closed behavior is the sharpest of the three: on a `SecretScrubberError` it records a `failClosed` outcome and **rethrows**, so no egress request is ever assembled. Where `afterToolCall` substitutes a withheld message, `transformContext` aborts the request entirely.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189), [governance_extension.dart](lib/src/governance/governance_extension.dart#L258-L305)

```mermaid
flowchart TD
    T[transformContext] --> L{loop messages}
    L --> S{scrub ok?}
    S -->|yes| C[append scrubbed msg]
    S -->|no| F[record failClosed + rethrow]
    F --> N[No egress request sent]
    C --> L
    L -->|done| R[record allow/redact]
```

The scrubber walks each message variant structurally: `UserMessage` and `ToolResultMessage` scrub their content blocks, `AssistantMessage` scrubs only its text blocks while preserving ids and usage, and `CustomMessage` passes through untouched. A `changed` flag drives the final `allow`-vs-`redact` audit decision, so an ordinary request records `allow` with `redacted: false` rather than a spurious redaction.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L183-L189), [governance_extension.dart](lib/src/governance/governance_extension.dart#L263-L305)

## Composition and Short-Circuit Semantics

These hook bodies do not run in isolation; the `ExtensionBootstrap` composes every installed extension's hooks in installation order. For `beforeToolCall` and `afterToolCall`, a non-null result short-circuits the chain — the first hook to return a value wins, which is precisely why a governance block or fail-closed substitution halts downstream hooks. `transformContext` instead threads the message list through each hook in sequence, so a rethrow propagates and aborts the whole egress.

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L63), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L65-L87)

## Audit Accounting for Every Outcome

Every branch — allow, deny, redact, failClosed, the five approval outcomes, and the artifact-route outcomes — is recorded through the `AuditRecorder`, which emits a typed `agent.audit` telemetry event carrying `phase`, `outcome`, `redacted`, and an optional `error`. The record deliberately carries **no raw payload**: the `redacted` flag marks scrubbing and `unredactedOptIn` marks an explicit host opt-in, so the audit trail itself never becomes a leak vector.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L40), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L62)

| Fail-Closed Trigger | Seam | Model/Network Effect | Audit Outcome |
|---------------------|------|----------------------|---------------|
| Scrubber throws | `afterToolCall` | withheld message, terminate | `failClosed` |
| Scrubber throws | `transformContext` | rethrow, no egress | `failClosed` |
| No artifact port | `afterToolCall` | withheld message, terminate | `missingArtifactPort` |
| No approval port | `beforeToolCall` | block before execution | `missingApprovalPort` |
| Durable approvals down | `beforeToolCall` | block before execution | `durableUnavailable` |

## Where to Go Next

The default-deny and risk-tier classification that feed the `beforeToolCall` gate are detailed in [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification). The approval outcomes and deadline handling behind the gate are expanded in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling). The oversized routing branch is covered fully in [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references), and the audit/telemetry plumbing in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). For the composition mechanics that short-circuit these hooks, see [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics).