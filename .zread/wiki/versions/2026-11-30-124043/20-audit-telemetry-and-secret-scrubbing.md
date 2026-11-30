Zuraffa's observability layer answers a single question with two mechanisms: *what happened* is written down as a typed audit row, and *what must never be written down* is removed before anything is written. The first is `AuditRecorder`, a thin writer that converts governance outcomes into `agent.audit` telemetry events; the second is `SecretScrubber`, a pure-Dart regex engine that redacts secret-like substrings from any payload bound for a model, a provider, or a host telemetry backend. Neither depends on pi, and neither stores a raw payload by default — that combination is what the spec calls "secret-safe observability" (FR-005, SC-006). This page covers the two classes, the value objects they exchange with the governance slice, and the exact points in the hook pipeline where they fire. Policy resolution, approval gating, and artifact routing are covered separately in [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification), [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling), and [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references).

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L22), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L1-L9), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L1-L8)

## Two Seams, One Guarantee

The architecture is deliberately asymmetric. Scrubbing is a **synchronous, pure function** over a string — no ports, no I/O, no async — so it can be applied at every egress boundary without introducing a failure mode of its own beyond a thrown error. Auditing is the opposite: a **write-through adapter** that owns no storage and forwards to whatever `AgentTelemetryPort` the host injected. The scrubber protects content; the recorder describes the decision. They meet only in the governance extension, which calls the scrubber first and then records the *fact* that scrubbing occurred — never the content itself.

```mermaid
graph LR
    subgraph Hook["GovernanceExtension hooks"]
        B["beforeToolCall"]
        A["afterToolCall"]
        T["transformContext"]
    end
    S["SecretScrubber<br/>pure regex, compile-once"]
    R["AuditRecorder"]
    P["AgentTelemetryPort<br/>(host-injected)"]
    H["Host telemetry backend"]
    M["Model / provider egress"]

    A -->|"scrub text blocks"| S
    T -->|"scrub messages"| S
    S -.->|"throws SecretScrubberError"| A
    S -.->|"throws SecretScrubberError"| T
    B -->|"recordOutcome"| R
    A -->|"recordOutcome"| R
    T -->|"recordOutcome"| R
    R -->|"recordEvent('agent.audit')"| P
    P --> H
    T -->|"scrubbed messages only"| M
```

Read the dashed edges as the fail-closed path: a scrubber failure does not degrade to "pass through unchanged", it aborts the hook and produces a typed failure record instead. The dependency direction matters for the slice guard — `lib/src/observability` is scanned alongside the rest of the governance slice to prove it imports neither Flutter nor a browser package and reads no global service locator.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19), [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L115), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L35)

## The Audit Row and Its Wire Format

`AgentAuditRecord` is a Zorphy-generated entity with six fields, and its shape *is* the security contract: there is no payload field to leak. `id` identifies the row, `at` is a UTC timestamp, `phase` names the pipeline stage, `outcome` names the typed decision, `redacted` records whether content was scrubbed before the row was written, `unredactedOptIn` records an explicit host opt-in, and `error` carries a typed failure name when the outcome is a failure. Because the record carries only these scalars, "no secrets by default" is enforced structurally rather than by discipline at the call site.

| Field | Type | Role in the audit contract |
|---|---|---|
| `id` | `String` | Row identity; generated as `audit-<seq>` by the recorder |
| `at` | `DateTime` | UTC timestamp of the decision |
| `phase` | `String` | Pipeline stage: `tool-call`, `provider-request`, `approval`, `artifact-route` |
| `outcome` | `String` | Typed decision name (`allow`, `deny`, `redact`, `failClosed`, …) |
| `redacted` | `bool` | Whether content was scrubbed before recording |
| `unredactedOptIn` | `bool` | Host explicitly opted into raw payloads |
| `error` | `String?` | Typed failure name; omitted from the event when null |

Sources: [agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L9-L24), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L38-L47)

## AuditRecorder Mechanics

`AuditRecorder` holds one dependency — the host's `AgentTelemetryPort` — and exposes two entry points. `record` takes a fully-formed `AgentAuditRecord` and flattens it into an `AgentTelemetryEvent` named by the constant `AuditRecorder.eventName` (`agent.audit`). `recordOutcome` is the ergonomic path used throughout the governance extension: it mints a fresh id from a private monotonic counter, defaults the timestamp to `DateTime.now().toUtc()`, constructs the record, writes it, and returns it so a caller can assert on the row it just produced. The attribute map is built with a conditional spread on `error`, so a successful row has no `error` key at all rather than a null one — a small detail that keeps downstream telemetry queries from having to special-case nulls.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L14-L40), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L66)

The port itself is the widest part of the surface: `recordSpan`, `recordEvent`, and `recordError`, with `AgentSpan` and `AgentTelemetryEvent` as plain `(name, attributes)` value carriers. `InMemoryAgentTelemetryPort` ships in the same file as a pure-Dart collector with three public lists, which is why the observability tests can assert on recorded outcomes without a test double framework. Note the division of labour: `AuditRecorder` uses only `recordEvent`; the MCP and eval adapters also write events under their own names (`mcp`, `agent.eval`), and nothing in the package calls `recordSpan` or `recordError` yet.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L8-L45), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L25-L39), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L70-L88), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L83-L96)

## SecretScrubber: Compile Once, Match or Replace

The scrubber's design rests on one decision: **all patterns compile in the constructor**. `SecretScrubber` stores `List<(RedactionRule, RegExp)>` built by a static `_compile` helper, so a malformed pattern raises `SecretScrubberError` at construction time rather than halfway through a tool result. That converts a class of latent runtime failures into an immediate, attributable configuration error — the same fail-closed philosophy the spec applies to sanitizer failures generally (FR-003).

Two read methods sit on top of the compiled set. `matches` short-circuits on the first pattern that hits and is intended for "does this need scrubbing?" checks. `scrub` folds `replaceAllMapped` over every rule in order, substituting each rule's `replacement` token, and wraps the whole fold in a try/catch that rethrows as `SecretScrubberError`. Sequential application means overlapping patterns are resolved by rule order, not by specificity.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L27-L34), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L85-L121)

### The Default Rule Set

`SecretScrubber.defaults()` reuses the six secret patterns from spec 109's `ToolResultSanitizer` and adds two general-PII patterns. Each replacement is a tagged token, so a redacted payload remains self-describing in a transcript.

| Rule name | Pattern (source) | Replacement token |
|---|---|---|
| `aws-access-key-id` | `AKIA[0-9A-Z]{16}` | `[REDACTED:aws-access-key-id]` |
| `github-pat` | `gh[pousr]_[A-Za-z0-9]{36,}` | `[REDACTED:github-pat]` |
| `jwt` | `eyJ…\.…\.…` three base64url segments | `[REDACTED:jwt]` |
| `private-key-header` | `-----BEGIN … PRIVATE KEY-----` | `[REDACTED:private-key-header]` |
| `slack-token` | `xox[abprs]-[A-Za-z0-9-]{10,}` | `[REDACTED:slack-token]` |
| `stripe-live-key` | `[sr]k_live_[A-Za-z0-9]{20,}` | `[REDACTED:stripe-live-key]` |
| `email` | standard local@domain.tld shape | `[REDACTED:email]` |
| `phone` | `\+?\d[\d\s().-]{7,}\d` | `[REDACTED:phone]` |

The phone rule is documented in-source as **deliberately broad**: it also matches benign long digit runs such as order IDs and epoch timestamps. That is an explicit trade of precision for recall on the default path, and the documented remedy is to construct `SecretScrubber` with a tighter custom rule set rather than to loosen the default. The test suite reflects the same care in reverse — secret-shaped fixtures are assembled by string concatenation so no literal key shape ever sits in the repository to trip push protection.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L36-L83), [secret_scrubber_test.dart](lib/src/observability/secret_scrubber_test.dart#L14-L34)

## Where Scrubbing and Recording Actually Fire

`GovernanceExtension.create` is the composition point: it resolves the policy, defaults the scrubber to `SecretScrubber.defaults()`, and constructs an `AuditRecorder` **only if** a telemetry port was supplied. That last conditional is why every audit call in the extension is written `audit?.recordOutcome(...)` — omitting the telemetry port disables auditing without disabling governance. The resulting phase/outcome matrix is the observable behaviour of the whole slice.

| Hook | Condition | Phase | Outcome | `redacted` |
|---|---|---|---|---|
| `beforeToolCall` | deny-list or unlisted tool | `tool-call` | `deny` | false |
| `beforeToolCall` | approval required, gate result | `approval` | `approvalGranted` / `approvalDenied` / `approvalExpired` / `missingApprovalPort` / `durableUnavailable` | false |
| `beforeToolCall` | permitted | `tool-call` | `allow` | false |
| `afterToolCall` | scrubber threw | `tool-call` | `failClosed` (+ `error: redaction failed`) | false |
| `afterToolCall` | content changed by scrub | `tool-call` | `redact` | true |
| `afterToolCall` | content unchanged | `tool-call` | `allow` | false |
| `afterToolCall` | oversized, artifact stored | `artifact-route` | `artifactRef` | mirrors `changed` |
| `afterToolCall` | oversized, no artifact port | `artifact-route` | `missingArtifactPort` | false |
| `transformContext` | scrubber threw | `provider-request` | `failClosed` (+ `error: egress sanitization failed`), then rethrow | false |
| `transformContext` | any message changed | `provider-request` | `redact` | true |
| `transformContext` | nothing changed | `provider-request` | `allow` | false |

Two behaviours deserve emphasis. In `afterToolCall`, the change detection is a structural comparison (`_sameContent`) of the original and scrubbed block lists, not a string compare of a serialized payload — so an `ImageBlock` is passed through untouched and never fed to the regex engine. In `transformContext`, the fail-closed branch records the row and then **rethrows**, which is the mechanism that guarantees no egress request leaves the process with unscrubbed content (SC-002).

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L94), [governance_extension.dart](lib/src/governance/governance_extension.dart#L116-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237), [governance_extension.dart](lib/src/governance/governance_extension.dart#L307-L319)

## Wiring It Into a Host

Configuration is pure injection. `AgentPortRegistry` declares all seven host ports as required non-nullable constructor arguments, so a host that forgets `telemetry` fails to compile at the composition root rather than silently losing its audit trail at runtime — the concrete meaning of "no global service-locator fallback" (FR-006). The governance extension then receives that port, plus an optional `scrubber` override, and everything else follows.

```dart
// Host side: telemetry is mandatory at the composition root.
final registry = AgentPortRegistry(
  credentials: ..., storage: ..., egress: ...,
  telemetry: myTelemetryBackend,   // receives `agent.audit` events
  artifacts: ..., approvals: ..., lifecycle: ...,
);

// Governance side: scrubber is overridable, audit is optional.
final ext = GovernanceExtension.create(
  policy,
  telemetry: registry.telemetry,
  scrubber: SecretScrubber(rules: myRules), // defaults() if omitted
);
```

Omitting `telemetry` from `GovernanceExtension.create` yields a fully functional governance extension with no audit trail; omitting `artifacts` or `approvals` yields typed fail-closed outcomes rather than a silent pass. The asymmetry is intentional: audit is observability, while artifacts and approvals are safety.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37), [governance_extension.dart](lib/src/governance/governance_extension.dart#L44-L67), [audit_recorder_test.dart](test/observability/audit_recorder_test.dart#L9-L41)

## Verification and Known Boundaries

The observability tests are small and behavioural. `secret_scrubber_test.dart` exercises each default pattern, a benign-payload no-op, a custom rule set, and an invalid pattern (`r'('`) that must throw `SecretScrubberError` at construction. `audit_recorder_test.dart` asserts the event name, the attribute flattening, and the `recordOutcome` helper. The fail-closed paths are proven one level up in `governance_hooks_test.dart`, which injects a `_ThrowingScrubber` and asserts both that no unredacted content survives and that a `failClosed` event was recorded.

| Area | Implemented | Boundary |
|---|---|---|
| Audit rows | `agent.audit` events for every hook outcome | `TelemetryAdapter` and `MetricsReporter` from the contract are not present; pi commit/phase/submission spans are not yet tapped |
| Unredacted opt-in | `unredactedOptIn` field and `recordOutcome` parameter exist | No in-tree caller sets it `true`; the contract's `includeUnredactedPayloads` flag has no implementation |
| Policy-driven rules | `PolicyResolver` merges `redactionRules` deterministically (first rule wins per name) | The merged rules are not fed into `SecretScrubber`; the extension uses the constructor-supplied or default rule set |
| Port usage | `recordEvent` only | `recordSpan` and `recordError` are declared but unused by the package |

Sources: [secret_scrubber_test.dart](lib/src/observability/secret_scrubber_test.dart#L88-L115), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L147-L168), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L10-L39), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L43-L61), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L24-L29)

## Where to Go Next

The audit and scrubbing seams are the *reporting* half of governance; the *deciding* half lives one layer over. Read [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction) for the full `afterToolCall` pipeline that consumes the scrubber, then [MCP Tool Delegation and Governance Taps](21-mcp-tool-delegation-and-governance-taps) and [Evaluation and Cassette Replay Delegation](22-evaluation-and-cassette-replay-delegation) for the other two adapters that write telemetry events. For why raw payloads must never reach a host backend by default, continue to [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls); for the ports themselves, see [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model).