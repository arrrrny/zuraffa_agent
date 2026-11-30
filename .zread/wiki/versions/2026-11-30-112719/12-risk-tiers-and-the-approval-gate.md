Risk tiers are the classification vocabulary that governance uses to decide whether a tool call proceeds silently, proceeds at the host's discretion, or must pass through a human-mediated approval gate before pi is allowed to execute it. The approval gate is the wrapper-owned mechanism that presents such a request to the host, waits within a memoized deadline, and returns a typed outcome that the `beforeToolCall` hook converts into either a pass-through or a pre-execution denial. This page documents the four-tier enum, the deterministic resolution of tier and approval configuration across merged policies, the gate's request/outcome protocol, and how the governance extension wires the two together so that a denied or expired approval blocks the tool **before** any execution or model egress occurs. Durable approvals are explicitly out of scope until pi#12 lands; the gate states this honestly rather than claiming a capability it does not have.

Sources: [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L1-L23), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L1-L10)

## The Four Risk Tiers

`RiskTier` is a plain Dart enum deliberately declared by hand rather than emitted by Zorphy, because it carries no generated model boilerplate (`copyWith`/`==`/`toJson`) and is consumed by Zorphy only as a field type. Its four members are ordered from least to most restrictive, and that declaration order is load-bearing: the enum's `index` is the strictness ordering used during policy merging. `low` is permitted with no gate; `medium` is permitted but a host may choose to gate it; `high` is gated through `AgentApprovalPort` when the policy so configures; and `critical` is the strictest tier. Critically, an **unregistered** tool does not default to `low` — `PolicyResolver.tierOf` returns `RiskTier.critical` for any tool absent from the `riskTiers` map, so an unknown tool inherits the strictest classification rather than silently slipping through.

Sources: [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L74-L77)

| Tier | `index` | Default gate behavior | Escalation path |
|------|---------|-----------------------|-----------------|
| `low` | 0 | Permitted, no approval | None |
| `medium` | 1 | Permitted; host may gate | Host discretion |
| `high` | 2 | Gated via `AgentApprovalPort` when configured (FR-004) | Approval gate |
| `critical` | 3 | Strictest; also the fallback for unregistered tools | Approval gate |

## Configuration Surface: Tiers and Approval Requirements

Two fields on `GovernancePolicy` drive tier behavior. `riskTiers` is a `Map<String, RiskTier>` mapping tool name to tier, and `requireApprovalForTiers` is a `List<RiskTier>` enumerating which tiers must pass the gate. The decision that a given tool needs approval is a pure set-membership test: `requiresApproval` returns true when the tool's effective tier is contained in `requireApprovalForTiers`. This separation means the policy author declares tiers once and then opts whole tiers into gating, rather than annotating each tool individually. The policy also carries `toolAllowList` and `toolDenyList`, which are resolved before tier consideration under a default-deny rule.

Sources: [governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L12-L27), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L79-L81)

## Deterministic Merge: Stricter Tier Wins

When more than one `GovernancePolicy` is installed, the wrapper merges them deterministically rather than picking one arbitrarily. For risk tiers specifically, the merge keeps the **stricter** tier for each tool: `_stricter(a, b)` is defined as `a.index > b.index`, so a `critical` classification always overrides a `low` one for the same tool, and on a tie the first-seen value is retained. Approval tiers are unioned across policies, so a tool gated by any installed policy remains gated. This is a fail-safe merge direction — combining a permissive policy with a restrictive one yields the restrictive classification, never the permissive one. The resolver's own tests assert both behaviors: `low` merged with `critical` yields `critical`, and approval tiers from separate policies appear together in the merged set.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L87-L87), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L55-L98)

```mermaid
flowchart TD
    A["Policy A: t1 = low"] --> M["PolicyResolver.merge"]
    B["Policy B: t1 = critical"] --> M
    M --> S{"_stricter(critical, low)\ncritical.index > low.index"}
    S -->|"true"| R["merged riskTiers: t1 = critical"]
    C["Policy A: requireApproval = [high]"] --> U["approval union"]
    D["Policy B: requireApproval = [critical]"] --> U
    U --> R2["merged requireApprovalForTiers = [high, critical]"]
```

## The Approval Gate Protocol

`ApprovalGate` is the wrapper-owned gate. It is constructed with a nullable `AgentApprovalPort` and a `durable` flag (default false). A request is an `ApprovalRequest` carrying the tool name, its `RiskTier`, a **memoized** `Duration deadline`, and the tool arguments. The gate's `request` method short-circuits in two fail-closed ways before touching the host: if `durable` is true it immediately returns `DurableUnavailable` (the pi#12 surface is not yet available), and if no port was injected it returns `MissingApprovalPort` — there is no global service-locator fallback. Otherwise it builds an `AgentApprovalRequest` whose prompt names both the tier and the tool, forwards it to the host port wrapped in `.timeout(request.deadline)`, and maps the host's `ApprovalDecision` to a typed outcome. A `TimeoutException` past the memoized deadline denies by default, returning `ApprovalExpired`.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L17-L101), [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L9-L28)

The outcome type is a sealed class with five variants, each of which the governance extension treats as a distinct fail-closed branch. This table is the complete decision surface a caller must handle.

| Outcome | Trigger | Tool executes? |
|---------|---------|----------------|
| `ApprovalGranted` | Host returned `ApprovalDecision.approved` | Yes |
| `ApprovalDenied` | Host returned `ApprovalDecision.denied` | No |
| `ApprovalExpired` | Memoized deadline elapsed | No |
| `MissingApprovalPort` | No `AgentApprovalPort` injected | No |
| `DurableUnavailable` | Constructed with `durable: true` (pre-pi#12) | No |

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L34-L62), [approval_gate_test.dart](test/approvals/approval_gate_test.dart#L20-L63)

```mermaid
sequenceDiagram
    participant Hook as beforeToolCall
    participant Gate as ApprovalGate
    participant Port as AgentApprovalPort (host)
    Hook->>Gate: request(ApprovalRequest{tier, deadline, args})
    alt durable == true
        Gate-->>Hook: DurableUnavailable
    else port == null
        Gate-->>Hook: MissingApprovalPort
    else
        Gate->>Port: request(AgentApprovalRequest) with .timeout(deadline)
        alt host approves
            Port-->>Gate: approved
            Gate-->>Hook: ApprovalGranted
        else host denies
            Port-->>Gate: denied
            Gate-->>Hook: ApprovalDenied
        else deadline elapses
            Port--xGate: TimeoutException
            Gate-->>Hook: ApprovalExpired
        end
    end
```

## Wiring into the Governance Extension

`GovernanceExtension.create` constructs a single `ApprovalGate` from the host's optional `approvals` port and embeds the tier decision in the `beforeToolCall` hook, which runs on pi's real surface. The hook's ordering is the safety-critical part: it first checks `isDenied` (default-deny) and blocks immediately if the tool is denied; only then does it check `requiresApproval`. When approval is required it calls the gate with a five-minute deadline and the tool's arguments, then routes the outcome through `_approvalResult`. That mapping is exhaustive over the sealed outcome type — `ApprovalGranted` returns `null` (allow pi to proceed), while every other outcome returns a `BeforeToolCallResult` whose `block` is a `TextBlock` denial and whose `reason` names the cause. Because this all happens inside `beforeToolCall`, a denied, expired, or port-less approval prevents the tool from ever executing, and no model egress occurs while the gate is open.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L94), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237)

| Outcome | Audit `phase`/`outcome` | Hook return |
|---------|-------------------------|-------------|
| `ApprovalGranted` | `approval` / `approvalGranted` | `null` (proceed) |
| `ApprovalDenied` | `approval` / `approvalDenied` | block "tool denied: approval denied" |
| `ApprovalExpired` | `approval` / `approvalExpired` | block "tool denied: approval expired" |
| `MissingApprovalPort` | `approval` / `missingApprovalPort` (+error) | block "tool denied: no approval port" |
| `DurableUnavailable` | `approval` / `durableUnavailable` | block "tool denied: durable approvals unavailable" |

Every branch records an audit outcome, so the approval decision trail is observable through the telemetry port. The extension's own tests confirm the two principal paths: a `high`-tier tool configured in `requireApprovalForTiers` produces exactly one request to the in-memory approval port and passes when granted, and produces a non-null denial whose reason contains "approval" when the host denies.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L87-L116)

## Architectural Boundary: No Second Approval Dispatcher

The design deliberately avoids re-implementing an approval subsystem. The `AgentApprovalRequest` and `ApprovalDecision` shapes are the port's own minimal contract until pi#12's durable signals land, at which point issue #205 bridges the two; the wrapper does not claim a durable gate (FR-010, SC-011). A slice-guard test enforces this boundary by scanning the governance, approvals, observability, artifacts, MCP, and eval sources and asserting the absence of a second policy engine, a second approval dispatcher, a Flutter/browser dependency, or a global `GetIt.instance` read. The gate presents through the host port and never renders UI itself. This keeps the wrapper a thin governance layer over pi rather than a parallel runtime.

Sources: [agent_approval_port.dart](lib/src/ports/agent_approval_port.dart#L1-L7), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L40)

## Where to Go Next

The approval gate is one branch of the `beforeToolCall` decision; the deny/allow branch and the deterministic merge that feeds it are covered in [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging) and [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). For what happens to a tool result after execution, continue to [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction) and [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing). To see how every approval branch is recorded, read [Audit Trails and Telemetry Recording](15-audit-trails-and-telemetry-recording). The host-injection contract that supplies the `AgentApprovalPort` is detailed in [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root).