This page documents the **data model** at the heart of Zuraffa's governance slice — the `GovernancePolicy` entity, its `RiskTier` and `RedactionRule` companions — and the **`PolicyResolver`** that merges one or more policies into a single effective policy through fixed, reproducible rules. It is the foundation on which tool-call gating, redaction, and artifact routing are built; those runtime behaviors are covered separately in [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). The guiding principle throughout is that governance is **product-neutral data plus a pure merge function**: no policy is ever silently chosen, and every resolution rule is deterministic and auditable.

## The GovernancePolicy Entity

`GovernancePolicy` is a Zorphy-generated entity whose logical shape is defined once and emitted into immutable Dart. It carries six fields that together describe the complete governance posture for a runtime: a `String id`, a `List<String> toolAllowList`, a `List<String> toolDenyList`, a `Map<String, RiskTier> riskTiers`, a `List<RedactionRule> redactionRules`, a `List<RiskTier> requireApprovalForTiers`, and a nullable `int? oversizedResultThreshold`. The entity is annotated `@Zorphy(generateJson: true, generateCompareTo: true)`, so it round-trips through JSON and supports structural comparison without any hand-written boilerplate. The generated companion supplies `copyWith`, `copyWithField`, `patchWithGovernancePolicy`, and JSON serialization, all of which treat the receiver as immutable and never mutate it in place.
Sources: [governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L12-L27), [governance_policy.zorphy.dart](lib/src/governance/entities/governance_policy.zorphy.dart#L11-L60)

The model encodes two invariants that the rest of the system relies on. First, **allow ∩ deny = ∅**: the allow and deny sets must be disjoint, a constraint the resolver actively enforces after merging. Second, **default-deny**: a tool that appears in neither the allow list nor the deny list is treated as denied. This second rule is not stored as a field — it is a property of the *query* semantics, expressed by `PolicyResolver.isDenied`, which means an empty policy denies every tool rather than permitting everything. The `oversizedResultThreshold` is intentionally nullable so that "unset" is a distinct state that the resolver can resolve to a default.
Sources: [governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L12-L27), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L14-L25)

## RiskTier: The Ordered Gate Key

`RiskTier` is a plain Dart enum — deliberately *not* Zorphy-generated — because it carries no model boilerplate and is consumed directly as a field type by `GovernancePolicy`. Its four members are declared in ascending order of strictness: `low`, `medium`, `high`, `critical`. This declaration order is load-bearing: the resolver compares tiers by their `index`, so a higher index means a stricter tier. `low` is permitted without a gate, `medium` may be gated by a host, `high` is routed through the approval port when configured, and `critical` is always gated and is the strictest possible classification.
Sources: [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

The ordering matters because two policies may classify the same tool differently, and the merge must pick the *stricter* classification deterministically. By encoding strictness as enum index, the resolver reduces "which tier wins" to a simple integer comparison (`a.index > b.index`), eliminating any ambiguity about relative severity.
Sources: [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L36-L42)

## RedactionRule: Named PII Patterns

`RedactionRule` is a Zorphy-generated value object with three fields: `name` (for example `email`, `phone`, `awsKey`, `bearerToken`), `pattern` (a regex source string), and `replacement` (the redaction token). It is the unit of PII scrubbing applied by the `afterTool` hooks and the secret scrubber. The contract requires that a pattern which fails to compile causes the sanitizer to **fail closed** rather than leak — a property enforced at scrub time, not at merge time. Because rules are identified by `name`, the name is the natural key for unioning rule sets during a merge.
Sources: [redaction_rule.dart](lib/src/governance/entities/redaction_rule.dart#L9-L19), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L31-L36)

## Deterministic Policy Merging

The `PolicyResolver` is a `const`, stateless class whose `merge` method folds an ordered `List<GovernancePolicy>` into a single effective `GovernancePolicy` with the `id` `'merged'`. The merge exists because more than one policy may be installed, and the wrapper's contract forbids silently picking one — instead it combines them by fixed rules and records the outcome. Each field follows its own resolution strategy, chosen so that the combined policy is always at least as strict as any single input.

The diagram below shows the per-field resolution pipeline; each policy in the input list contributes to every branch, and the branches converge into the single `merged` result.

```mermaid
flowchart TD
    A[Input: List of GovernancePolicy] --> B{For each policy}
    B --> C[allow: set union]
    B --> D[deny: set union]
    B --> E[riskTiers: stricter index wins]
    B --> F[redactionRules: first name wins]
    B --> G[approval tiers: set union]
    B --> H[threshold: minimum wins]
    C --> I[allow.removeAll deny]
    D --> I
    I --> Z[merged GovernancePolicy]
    E --> Z
    F --> Z
    G --> Z
    H --> Z
```

The table below enumerates each field's merge rule, the tie-breaking behavior, and the resulting orientation (whether the merged value trends stricter or more permissive).

| Field | Merge rule | Tie-break / edge | Orientation |
|-------|-----------|------------------|-------------|
| `toolAllowList` | Set union across policies | Sorted on output; then `removeAll(deny)` | Permissive, then clipped |
| `toolDenyList` | Set union across policies | Sorted on output; wins over allow | Strict |
| `riskTiers` | Stricter `RiskTier` (higher index) | First seen kept on equal tier | Strict |
| `redactionRules` | Union keyed by `name` | First rule wins for a duplicate name | Order-dependent |
| `requireApprovalForTiers` | Set union | Insertion order preserved | Strict |
| `oversizedResultThreshold` | Minimum of non-null values | Smallest wins; `null` if all null | Strict (smaller = route sooner) |

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65)

### Deny Wins Over Allow

After unioning both sets, the resolver executes `allow.removeAll(deny)`, guaranteeing the disjointness invariant (`allow ∩ deny = ∅`) that the data model mandates. A tool that any policy denies is therefore removed from the combined allow set, so a denial in one policy can never be overridden by an allowance in another. This is the single most important safety property of the merge: **deny is subtractive and irreversible** across the policy set.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L52-L54), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L44-L53)

### Stricter Risk Tier Wins

For each tool present in any policy's `riskTiers` map, the resolver keeps the tier with the higher enum index. When two policies assign the *same* tier, the first one seen is retained, which makes the outcome reproducible for a fixed input order. The comparison is delegated to a private helper `_stricter(a, b) => a.index > b.index`, keeping the strictness definition in one place.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L36-L42), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L87-L87)

### Redaction Rules Union by Name

Redaction rules are accumulated into a map keyed by `name` via `putIfAbsent`, so the union contains every distinct rule name and, for a duplicated name, the **first** rule encountered wins. This is the one merge branch whose result depends on input ordering: two policies that both define an `email` rule will resolve to whichever appears first in the list. The behavior is still deterministic — it is a pure function of the ordered input — but it is order-sensitive by design, and the tests assert exactly this first-wins semantics.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L43-L46), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L63-L88)

### Approval Tiers and Oversized Threshold

Approval-required tiers are unioned into a set, so requiring approval for `high` in one policy and `critical` in another yields a merged policy requiring approval for both. The oversized-result threshold resolves to the **smallest** non-null value across policies, meaning the most aggressive (earliest) artifact-routing threshold dominates; if no policy sets one, the merged field stays `null` and the query layer later substitutes the default.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L47-L49), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L90-L100)

## Determinism Guarantees

"Deterministic" here has a precise meaning grounded in the implementation: `merge` is a pure function of an **ordered** input list, producing byte-identical output for the same input order every time. Two properties reinforce this. First, the `toolAllowList` and `toolDenyList` are emitted as sorted lists (`toList()..sort()`), so set iteration order never leaks into the result. Second, all tie-breaks are explicitly defined — first-seen for equal tiers and duplicate rule names — so there is no reliance on hash ordering or ambient state. The one order-sensitive branch (duplicate redaction-rule names) is documented and tested rather than left implicit. An empty input list yields an empty merged policy, which under default-deny denies all tools.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L56-L64), [policy_resolver_test.dart](test/governance/policy_resolver_test.dart#L30-L34)

## Querying the Effective Policy

Beyond `merge`, the resolver exposes four pure query methods that the governance extension calls at hook time. `isDenied` implements default-deny: a tool is denied if it is on the deny list *or* absent from the allow list. `tierOf` returns a tool's effective tier, defaulting to `RiskTier.critical` for any unregistered tool — the safest possible default. `requiresApproval` checks whether that effective tier is in the approval set. `oversizedThreshold` returns the effective byte threshold, falling back to `defaultOversizedThreshold` (256 KiB) when no policy set one.
Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L20-L22), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L85)

| Query | Signature | Default behavior |
|-------|-----------|------------------|
| `isDenied` | `(policy, toolName) → bool` | Unregistered tool → denied |
| `tierOf` | `(policy, toolName) → RiskTier` | Unregistered tool → `critical` |
| `requiresApproval` | `(policy, toolName) → bool` | Based on effective tier membership |
| `oversizedThreshold` | `(policy) → int` | No policy value → 256 KiB |

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L85)

## How the Model Meets the Runtime

The resolver is the seam between static policy data and live enforcement. `GovernanceExtension.create` accepts a single `GovernancePolicy` plus host ports, then calls `resolver.merge([policy])` to normalize it through the exact same code path used for multi-policy merges — even a lone policy is passed through the resolver so that deny/allow disjointness and default thresholds are applied uniformly. The resulting `merged` policy is what the `beforeToolCall`, `afterToolCall`, and `transformContext` hooks consult via `isDenied`, `requiresApproval`, `tierOf`, and `oversizedThreshold`. This keeps the policy model and merge logic entirely separate from execution, which pi owns.
Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L14-L39)

The architecture guardrails reinforce this separation: the governance slice is forbidden from introducing a second policy engine, a parallel runtime, or generated pi duplicates, and a dedicated guard test scans the slice sources to assert their absence. The policy model is therefore pure data plus one pure resolver — it computes *what* is allowed, never *how* tools execute.
Sources: [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L54-L90), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L308-L318)

## Where to Go Next

Having established the policy model and merge semantics, continue with the runtime that consumes them in [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). For how `RiskTier` drives the approval decision specifically, see [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate). To understand how `RedactionRule` is applied and how fail-closed scrubbing works, read [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction), and for the threshold's downstream effect see [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing).