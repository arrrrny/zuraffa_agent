Governance in Zuraffa reduces to two independent questions asked about every tool call: **is this tool permitted at all**, and **how dangerous is it if it runs**. The first question is answered by a closed-world allow/deny resolution encoded in `PolicyResolver.isDenied`; the second by a four-level `RiskTier` lattice whose strictness order is derived from enum declaration order. This page documents how multiple installed `GovernancePolicy` values collapse into one effective policy, how the two axes interact inside the `beforeToolCall` hook, and where determinism is guaranteed versus where the implementation stops short of its own contract. It deliberately excludes hook chaining mechanics, redaction internals, approval deadlines, and artifact routing, which are covered on their own pages.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L1-L18), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L1-L10)

## Two Orthogonal Axes, One Effective Policy

The governance model is a **product of two lattices** rather than a single ordered scale: a permission lattice (allow / deny / unlisted) and a severity lattice (`low < medium < high < critical`). A tool's final disposition is the pair `(permission, tier)`, and the pair is computed from one merged `GovernancePolicy` value so that no hook ever observes a partially merged policy. `PolicyResolver` is a `const` value object with no injected dependencies, which makes the entire resolution surface pure and reproducible from the policy list alone — the property that lets the governance slice avoid being classified as a second policy engine.

```mermaid
graph TD
    A["Installed GovernancePolicy list"] --> B["PolicyResolver.merge"]
    B --> C["Effective GovernancePolicy (id: 'merged')"]
    C --> D["isDenied: permission axis"]
    C --> E["tierOf: severity axis"]
    D --> F["beforeToolCall: deny"]
    E --> G["requiresApproval"]
    G --> H["beforeToolCall: approval gate"]
    H --> I["allow (null)"]
    F -.-> J["pi short-circuits the tool call"]
```

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L16-L33), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L12-L31)

## Default-Deny as a Closed-World Assumption

`isDenied` is two clauses, and the second one carries the security weight: a tool on the deny list is denied, and a tool on **neither** list is also denied. This is FR-002 restated in code — permission is not inherited from the environment, from pi's registry, or from a tool's own declaration; it must be enumerated. The consequence is that an empty policy list denies everything, which is exactly the documented "no policy = default-deny" behavior: `merge(const [])` yields empty allow and deny sets, and `isDenied` then returns `true` for every possible tool name.

| Tool state | In `toolDenyList` | In `toolAllowList` | `isDenied` | Rationale |
| --- | --- | --- | --- | --- |
| Explicitly denied | yes | either | `true` | Deny is unconditional |
| Explicitly allowed | no | yes | `false` | The only permitting path |
| Unregistered | no | no | `true` | Closed world (FR-002) |

Because `merge` executes `allow.removeAll(deny)` before constructing the effective policy, the two sets are **disjoint by construction**, satisfying the `allow ∩ deny = ∅` validation stated in the data model. Notably this invariant lives in the resolver, not the entity: the Zorphy-generated `GovernancePolicy` constructor accepts any lists without cross-field validation, so a hand-built policy with a tool in both lists is only normalized when it passes through `merge`.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L52-L72), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L14-L25), [governance_policy.zorphy.dart](lib/src/governance/entities/governance_policy.zorphy.dart#L12-L21)

## Deterministic Merge: A Field-by-Field Conflict Lattice

When more than one policy is installed the wrapper must not "silently pick one"; each field therefore has an explicit, order-aware conflict rule. The rules are asymmetric on purpose — permission fields are set-unioned and then filtered, severity fields are max-combined, and the threshold is min-combined — so that every conflict resolves toward the **more restrictive** outcome.

| Field | Conflict rule | Winner | Determinism source |
| --- | --- | --- | --- |
| `toolAllowList` | Set union, then `removeAll(deny)` | Permissive union minus any deny | Sorted on output |
| `toolDenyList` | Set union | Any deny anywhere wins | Sorted on output |
| `riskTiers` | Stricter tier wins (`a.index > b.index`) | Highest enum index | First seen kept on ties |
| `redactionRules` | Union by `name` via `putIfAbsent` | First rule for a duplicated name | Policy iteration order |
| `requireApprovalForTiers` | Set union | Any tier gated by any policy | Insertion order preserved |
| `oversizedResultThreshold` | Minimum of non-null values | Smallest byte threshold | Total order on `int` |

Two subtleties deserve emphasis for advanced readers. First, strictness is **not** a hardcoded comparison table: `_stricter` compares `RiskTier.index`, so the declaration order in `risk_tier.dart` *is* the policy severity order, and reordering the enum would silently reorder governance semantics. Second, ties are resolved by first-seen retention rather than last-write-wins, which means the merged result is a function of policy list order only where the rules explicitly say so — tier ties and duplicate redaction names — and order-independent everywhere else.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L10-L22), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L44-L100)

## Risk Tier Classification and the Critical Default

`tierOf` performs a single map lookup with a `critical` fallback, and that fallback is the classification backbone of the whole system: an **allow-listed but unclassified** tool is treated as the strictest tier rather than the loosest. The four tiers form a monotone severity chain in which only the top two are governance-relevant by default, since `requiresApproval` is a membership test of the resolved tier against `requireApprovalForTiers`.

| Tier | Index | Documented meaning | Approval behavior |
| --- | --- | --- | --- |
| `low` | 0 | Permitted without an approval gate | Never gated unless a policy adds it |
| `medium` | 1 | Permitted; a host may gate it | Gated only if listed |
| `high` | 2 | Gated through `AgentApprovalPort` when configured (FR-004) | Gated when listed |
| `critical` | 3 | Always gated; strictest tier | Gated when listed, and the default for unknown tools |

The interaction between the two axes produces a non-obvious but deliberate outcome: because `isDenied` is evaluated **before** `requiresApproval` in the hook body, the `critical` default is unreachable for an unregistered tool — default-deny already rejected it. The `critical` fallback therefore governs exactly one population, tools explicitly present on the allow list with no `riskTiers` entry, and for that population it means "treat as most dangerous" rather than "reject". Any host that allow-lists a tool without classifying it is opting into critical-tier scrutiny, not into silent permission.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L81), [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L93), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L27-L29)

## Resolution Order Inside the Hook

The `beforeToolCall` body is a strict three-stage cascade in which each stage can terminate the call, and the ordering is load-bearing: denial precedes classification, classification precedes approval, and approval precedes the permissive `null` return that lets pi execute. A denied tool is never classified and never presented to the approval port, so no approval prompt can leak the existence of a denied tool, and no audit row for `approval` is written for it — only `outcome: 'deny'` under phase `tool-call`.

```mermaid
sequenceDiagram
    participant Pi
    participant Gov as GovernanceExtension
    participant R as PolicyResolver
    participant Gate as ApprovalGate
    Pi->>Gov: beforeToolCall(ctx)
    Gov->>R: isDenied(merged, tool)
    alt denied
        Gov-->>Pi: BeforeToolCallResult(block, reason)
    else permitted
        Gov->>R: tierOf + requiresApproval
        alt tier requires approval
            Gov->>Gate: request(toolName, tier, deadline, args)
            Gate-->>Gov: ApprovalOutcome
            Gov-->>Pi: null or typed denial
        else no approval needed
            Gov-->>Pi: null (allow)
        end
    end
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L18-L31), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L58-L116)

## Determinism Guarantees and the Audit Boundary

Three guarantees are enforced by tests and one contract clause is only partially realized, which matters when reasoning about forensic reconstruction of a governance decision. The guarantees: deny-beats-allow across policies, stricter-tier-wins, and default-deny for unregistered tools are each pinned by `policy_resolver_test.dart`, while `governance_hooks_test.dart` pins the same behavior at the hook surface. The gap: `contracts/governance-hooks.md` step 2 requires the merge to be *recorded in the audit row*, but `GovernanceExtension.create` merges once at construction time and `AuditRecorder.recordOutcome` emits only `phase`, `outcome`, `redacted`, `unredactedOptIn`, and an optional `error` — there is no merge or shadowing field, so a merged decision is auditable only through its per-call allow/deny outcome. Note also that `create` currently normalizes a **single** policy through `merge([policy])`, meaning the multi-policy lattice is fully implemented and tested at the resolver level while the extension entry point exercises it with a one-element list; the returned `ZuraffaExtension` is handed to the runtime factory's `extensions` parameter, where installation-order composition takes over.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L25), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L43-L62), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L21-L23), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L60)

## Architectural Boundary: No Second Policy Engine

Resolution is deliberately confined to pure functions over value objects. `PolicyResolver` holds no state, reads no global service locator, and the governance slice is guarded by a source-scanning test that fails if any file under `lib/src/governance` (and the sibling governance slices) mentions a parallel runtime, a browser or Flutter import, or a duplicated pi message/session type. This is the structural expression of FR-001: the wrapper contributes the *decision*, pi contributes the *execution*, and the allow/deny outcome is delivered as pi's own typed `BeforeToolCallResult` so that short-circuiting is pi's semantics rather than a wrapper invention.

Sources: [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L69), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L1-L18), [governance_extension.dart](lib/src/governance/governance_extension.dart#L16-L19)

## Where to Go Next

Hook installation order and the non-null short-circuit rule that turns a governance denial into an executed decision are documented in [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics). The post-execution half of the same policy — PII scrubbing, fail-closed sanitizer behavior, and oversized-result handling — is in [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) and [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references). The approval branch reached from `critical` and `high` tiers, including memoized deadlines and the `durableUnavailable` outcome, is covered in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling); the audit vocabulary that records every branch is in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). For the injection surface that supplies telemetry, artifact, and approval ports into `GovernanceExtension.create`, see [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model).