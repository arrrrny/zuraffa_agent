The approval gate is the **only** mechanism by which a tool invocation may be paused for a human decision, and it is deliberately the smallest possible surface: one request value object, one sealed outcome hierarchy, one host port, and one hook call site. Everything about escalation safety — who presents the prompt, what happens when nobody answers, and what happens when the host wired nothing at all — is resolved into a **typed outcome** rather than an exception or a silent pass. This page documents that resolution path end to end, including the pi#12-gated durable surface that is declared but not yet claimed.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L1-L16), [approval-gate.md](specs/205-zuraffa-governance-over-pi/contracts/approval-gate.md#L1-L9)

## Position in the beforeToolCall Decision Chain

Approval is **step four** of a five-step ordered pipeline, not a standalone check. The governance extension first merges all installed policies deterministically, then applies default-deny, and only then consults the gate — meaning a denied tool never reaches an approval prompt, and an allow-listed tool at a non-gated tier never blocks on a human. Because the hook returns a `BeforeToolCallResult` rather than throwing, denial is enforced by pi before the tool body executes; no model egress or tool side effect occurs while the gate is open.

```mermaid
flowchart TD
    A[beforeToolCall ctx] --> B[merge policies]
    B --> C{resolver.isDenied?}
    C -- yes --> D[block: denied by policy<br/>audit outcome=deny]
    C -- no --> E{requiresApproval?}
    E -- no --> F[return null - allow<br/>audit outcome=allow]
    E -- yes --> G[ApprovalGate.request]
    G --> H{outcome}
    H -- Granted --> F
    H -- Denied --> I[block: approval denied]
    H -- Expired --> J[block: approval expired]
    H -- MissingPort --> K[block: no approval port]
    H -- DurableUnavailable --> L[block: durable unavailable]
```

The tier that drives step four is resolved with a **critical default**: an unregistered tool is `RiskTier.critical`, and `requiresApproval` is a simple membership test of that tier against `GovernancePolicy.requireApprovalForTiers`. Consequently a policy that lists `critical` in its approval tiers gates every tool it has not explicitly classified — the safe direction of failure for an unannotated tool registry.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L87), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L18-L31)

## The Request and Outcome Value Model

`ApprovalRequest` is a plain immutable value: tool name, tier, deadline, and arguments. The arguments map is copied into the port-facing request's `details` field, and the prompt string is composed by the wrapper from the tier name and tool name — the host receives a presentation-ready request and never a governance object. `ApprovalOutcome` is a sealed Dart class hierarchy with exactly five cases, which makes the call site's `switch` exhaustive at compile time; adding a sixth outcome becomes a build error rather than a silently unhandled path.

| Outcome | Trigger | Tool executes? | Audit `outcome` |
| --- | --- | --- | --- |
| `ApprovalGranted` | port returns `ApprovalDecision.approved` | yes | `approvalGranted` |
| `ApprovalDenied` | port returns `ApprovalDecision.denied` | no | `approvalDenied` |
| `ApprovalExpired` | `TimeoutException` past the memoized deadline | no | `approvalExpired` |
| `MissingApprovalPort` | `ApprovalGate` constructed with `port: null` | no | `missingApprovalPort` |
| `DurableUnavailable` | gate constructed with `durable: true` | no | `durableUnavailable` |

Every non-grant outcome is translated by `_approvalResult` into a `BeforeToolCallResult` carrying both a model-visible `TextBlock` and a diagnostic `reason`, so the block is legible in the transcript and in logs without exposing the argument payload. The two "configuration" outcomes additionally record an `error` attribute, distinguishing an operator wiring mistake from a genuine human refusal.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L17-L62), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L9-L28), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L62)

## Deadline Semantics: Deny by Default

The deadline is **memoized by construction** — a `final Duration` on an immutable request, never recomputed or extended mid-flight — and is applied as a single `.timeout(request.deadline)` around the port call. A `TimeoutException` is caught locally and converted to `ApprovalExpired`; it is never rethrown, and there is no retry, no second prompt, and no grace period. The governance extension supplies a fixed **five-minute** deadline for every gated call, so the escalation window is a property of the installed extension rather than of the individual tool.

```mermaid
sequenceDiagram
    participant Hook as beforeToolCall
    participant Gate as ApprovalGate
    participant Host as AgentApprovalPort
    participant Audit as AuditRecorder
    Hook->>Gate: request(tool, tier, deadline=5m, args)
    Gate->>Host: AgentApprovalRequest(id, prompt, details)
    alt host answers in time
        Host-->>Gate: approved / denied
    else deadline elapses
        Host--xGate: TimeoutException
    end
    Gate-->>Hook: ApprovalOutcome
    Hook->>Audit: recordOutcome(phase: approval, outcome: ...)
    Note over Hook: non-grant blocks before execution
```

The critical property is that the timeout is **fail-closed**: an unanswered prompt is indistinguishable, at the hook, from an explicit refusal in terms of authorization — both block — and only the audit `outcome` distinguishes them. Note also that `durable: true` short-circuits *before* the port is consulted, so the durable path can never accidentally present a prompt through the non-durable port.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L22-L24), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L74-L100), [governance_extension.dart](lib/src/governance/governance_extension.dart#L81-L91), [approval-gate.md](specs/205-zuraffa-governance-over-pi/contracts/approval-gate.md#L37-L52)

## Two-Layer Port Injection and the Missing-Port Guarantee

There are two distinct nullability regimes, and the difference is intentional. At the composition root, `AgentPortRegistry` declares all seven ports as **required, non-nullable** constructor arguments, so an omitted approval port is a compile error at wiring time. At the extension seam, `GovernanceExtension.create` accepts `AgentApprovalPort? approvals` because an extension may legitimately be installed for redaction-only duties; that optional-ness is what makes `MissingApprovalPort` reachable, and the gate resolves it to a typed fail-closed block rather than a global service-locator lookup. The absence of any `GetIt.instance` read is not a convention here — it is asserted by a guard test that scans `lib/src/approvals` and the sibling governance directories for the forbidden token.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [governance_extension.dart](lib/src/governance/governance_extension.dart#L44-L67), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L54-L57), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L54-L69)

## The pi#12 Durable Surface

Durable approvals are specified as pi signals plus memoized deadlines plus host presentation, but pi#12 has not landed; the wrapper therefore ships the **interface and the typed unavailability**, and claims nothing more. `ApprovalGate.durable` defaults to `false`, and `GovernanceExtension.create` constructs the gate without overriding it — so the durable branch is currently reachable only by direct construction, which is precisely what the contract's independent test does. This is the FR-011 pattern applied to approvals: unstable upstream capability stays behind a declared wrapper interface that compiles today and returns `durableUnavailable` until the primitive exists.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L59-L78), [governance_extension.dart](lib/src/governance/governance_extension.dart#L67), [approval-gate.md](specs/205-zuraffa-governance-over-pi/contracts/approval-gate.md#L11-L34), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L353-L356)

## Verification Surface

Three test groups pin the behavior. The gate's own suite drives all five outcomes with an in-memory port, a scripted 30-second slow port against a 10-millisecond deadline, and a `durable: true` gate whose port must record **zero** requests. The governance hook suite proves the integration: a `high`-tier allow-listed tool produces exactly one recorded approval request and a `null` hook result on grant, and a non-null `reason` containing `approval` on denial. The guard suite supplies the negative-space guarantee that no second approval dispatcher exists in the slice.

| Test file | Property under test |
| --- | --- |
| `test/approvals/approval_gate_test.dart` | all five outcomes; durable path never touches the port |
| `test/governance/governance_hooks_test.dart` | tier-driven gating, single prompt per call, deny blocks |
| `test/governance/governance_slice_guard_test.dart` | no `GetIt.instance`, no parallel dispatcher in `lib/src/approvals` |

Sources: [approval_gate_test.dart](test/approvals/approval_gate_test.dart#L20-L75), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L87-L116), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L36)

## Where to Go Next

The gate is one branch of a larger governance pipeline; the surrounding stages are documented separately. Read [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification) for the merge and tier-resolution rules that decide whether the gate is consulted at all, then [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) for the post-execution stages. For the telemetry contract that records every approval outcome, continue to [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing); for how the seven ports — including `AgentApprovalPort` — reach the composition root, see [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model).