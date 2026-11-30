Zuraffa's observability layer answers one question with architectural precision: *what happened, and can it be recorded without leaking a secret?* The answer is a three-layer recording model — a host-injected port, a single-purpose recorder, and a set of producers that emit typed outcomes at every governance decision point. This page documents that model end to end: the shape of an audit row, the complete outcome vocabulary, where each row is emitted, how redaction interacts with recording, and the boundaries of what the package deliberately does not implement.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L40), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L1-L8)

## The Three-Layer Recording Model

Recording is separated into three layers so that no producer ever touches a backend and no backend ever learns a payload. **Producers** (the governance extension, the MCP adapter, the eval adapter) decide *that* something happened and construct a typed value. The **recorder** (`AuditRecorder`) converts a domain entity into a telemetry event with a fixed name and a fixed attribute set. The **port** (`AgentTelemetryPort`) is the host-injection seam where the row leaves the package. The consequence is that audit recording is entirely pure Dart: there is no file handle, no socket, and no logging framework anywhere in the path, which is why the CI purity gate that confines `dart:io` to a small allowlist of adapters never has to make an exception for observability.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L11-L40), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L24-L29), [pipeline.yml](.github/workflows/pipeline.yml#L77-L148)

```mermaid
flowchart LR
    subgraph Producers["Producers (pure Dart)"]
        GE["GovernanceExtension<br/>beforeToolCall / afterToolCall / transformContext"]
        MCP["McpAdapter<br/>listTools / callTool"]
        EV["EvalAdapter<br/>run"]
    end
    subgraph Recording["Recording"]
        AR["AuditRecorder<br/>event: agent.audit"]
        SS["SecretScrubber<br/>redact before persist"]
    end
    subgraph Host["Host-owned (outside package)"]
        P["AgentTelemetryPort<br/>recordSpan / recordEvent / recordError"]
        B[("Telemetry backend<br/>OTel, Datadog, local sink")]
    end
    GE --> AR
    GE --> SS
    AR --> P
    MCP --> P
    EV --> P
    P --> B
```

The layering is not cosmetic. Because the port is an abstract class with three methods, a test can substitute `InMemoryAgentTelemetryPort` and assert on collected events with no branching between test and production adapters — the same substitution strategy the contract suite mandates for every adapter in the observability contract.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L31-L45), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L87-L92)

## The AgentTelemetryPort Seam

The port exposes exactly three verbs, and the distinction between them is meaningful. `recordEvent` carries a named, attributed occurrence — this is what all audit rows use. `recordSpan` carries a duration-bearing unit of work. `recordError` carries an exception plus stack trace. Each takes a small value object (`AgentSpan`, `AgentTelemetryEvent`) holding a `name` and a `Map<String, dynamic>` of attributes, both `const`-constructible so call sites can emit fixed events without allocation ceremony.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L8-L29)

| Method | Payload type | Used by audit recording? | Notes |
| --- | --- | --- | --- |
| `recordEvent` | `AgentTelemetryEvent` | **Yes** — every `agent.audit` row | The sole write path of `AuditRecorder` |
| `recordSpan` | `AgentSpan` | No production caller in `lib/` | Exercised only by the port contract test |
| `recordError` | `Object` + `StackTrace?` | No production caller in `lib/` | Exercised only by the port contract test |

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L25-L40), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L48-L58)

The in-memory implementation is the reference adapter: three growable lists (`spans`, `events`, `errors`) and three one-line overrides. It is pure Dart with no I/O, which makes it usable from any test surface including the `dart:io`-free engine paths.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L31-L45)

## Anatomy of an Audit Row

`AgentAuditRecord` is a zfa/Zorphy-generated entity, and its field list is the privacy contract. There is **no payload field** — not an optional one, not a nullable one. An audit row can state *that* content was scrubbed but can never carry the content itself, so a misconfigured sink cannot leak a transcript through the audit channel.

Sources: [agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L9-L24)

| Field | Type | Semantics |
| --- | --- | --- |
| `id` | `String` | Recorder-local sequential id, formatted `audit-<n>` |
| `at` | `DateTime` | UTC timestamp; defaults to `DateTime.now().toUtc()` |
| `phase` | `String` | Which seam emitted the row (`tool-call`, `approval`, `artifact-route`, `provider-request`) |
| `outcome` | `String` | Typed result of that seam (see vocabulary below) |
| `redacted` | `bool` | Whether scrubbing changed the content |
| `unredactedOptIn` | `bool` | Explicit host opt-in label; `false` by default |
| `error` | `String?` | Typed failure reason, present only on failure rows |

Sources: [agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L16-L24), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L65)

Two properties of the id scheme deserve attention. First, ids are generated from a per-recorder counter (`_seq`), so they are unique *within* one `AuditRecorder` instance rather than globally — a host that fans out across recorders must supply its own correlation key. Second, `recordOutcome` is the ergonomic path: it mints the id, stamps the time, and writes in one call, returning the record so a caller can inspect what was logged.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L65)

The wire format is a flat attribute map under the single event name `agent.audit`, with `error` omitted entirely when null rather than emitted as a null attribute. That keeps the recorded shape stable and lets a sink index on `outcome` without null-handling.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L21-L40)

## The Outcome Vocabulary

Every governance decision resolves to a typed outcome string, and the set is closed. This is what makes audit rows queryable: an operator can count `deny` rows, alert on `failClosed`, or reconcile `approvalExpired` against a stalled human, without parsing free text.

| Phase | Outcome | Emitted when | Row carries `error` |
| --- | --- | --- | --- |
| `tool-call` | `allow` | Tool passes deny-list and needs no approval; or result unchanged by scrubbing | No |
| `tool-call` | `deny` | Tool matched the policy deny-list (or default-deny) | No |
| `tool-call` | `redact` | Result content changed by scrubbing | No |
| `tool-call` | `failClosed` | Scrubber threw; result withheld and loop terminated | Yes (`redaction failed`) |
| `approval` | `approvalGranted` | Approval port granted | No |
| `approval` | `approvalDenied` | Approval port denied | No |
| `approval` | `approvalExpired` | Approval deadline (5 min) elapsed | No |
| `approval` | `missingApprovalPort` | High-tier tool but no approval port injected | Yes |
| `approval` | `durableUnavailable` | Durable approvals unavailable (pi#12) | No |
| `artifact-route` | `artifactRef` | Oversized result stored; summary + ref returned | No |
| `artifact-route` | `missingArtifactPort` | Oversized result but no artifact port | No |
| `provider-request` | `allow` / `redact` | Egress context passed through / scrubbed | No |
| `provider-request` | `failClosed` | Egress sanitization failed; exception rethrown, no request sent | Yes |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L189), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237)

Note the asymmetry between `missingApprovalPort` and `missingArtifactPort`: only the former sets `error`. Both are typed fail-closed paths, but the approval case is a configuration defect worth alerting on, while the artifact case is a routing degradation. The `durableUnavailable` outcome is the audit fingerprint of the pi#12 dependency — its presence in a log means the host is running without durable approvals.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L136-L147), [governance_extension.dart](lib/src/governance/governance_extension.dart#L220-L235)

## Emission Points Along the Hook Chain

The governance extension emits at three seams, and the placement is deliberate: the `beforeToolCall` rows are written *before* pi executes anything, which is what makes the audit trail a preventive record rather than a post-hoc description.

```mermaid
flowchart TD
    A["beforeToolCall(tool)"] --> B{"denied by policy?"}
    B -- yes --> C["audit: tool-call / deny"]
    B -- no --> D{"requires approval?"}
    D -- yes --> E["ApprovalGate.request"]
    E --> F["audit: approval / &lt;outcome&gt;"]
    D -- no --> G["audit: tool-call / allow"]
    F --> H{"granted?"}
    H -- no --> I["block tool call"]
    H -- yes --> J["pi executes tool"]
    G --> J
    J --> K["afterToolCall(result)"]
    K --> L["scrub blocks"]
    L -- throws --> M["audit: tool-call / failClosed<br/>withhold + terminate"]
    L -- ok --> N{"bytes > threshold?"}
    N -- yes --> O["audit: artifact-route / &lt;outcome&gt;"]
    N -- no --> P["audit: tool-call / redact|allow"]
    O --> Q["model sees summary + ref"]
    P --> R["model sees scrubbed content"]
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L157)

The `transformContext` seam is the provider-egress boundary and follows a different rule: on scrubber failure it writes a `failClosed` row and then **rethrows**, so no egress request is built at all. The audit row and the enforcement are the same code path, which is why the test asserts both the thrown `SecretScrubberError` and the presence of the `failClosed` event.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L220-L238)

One subtlety in the `afterToolCall` path: the `redacted` flag is computed by comparing the original and scrubbed block lists (`_sameContent`), not by trusting the scrubber. A scrubber that returns an equal-but-new string still records `allow`, and the test suite pins this behavior explicitly for both the tool-result and provider-request phases.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L116-L156), [governance_extension.dart](lib/src/governance/governance_extension.dart#L307-L319), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L240-L279)

## Redaction as a Precondition of Recording

`SecretScrubber` is what stands between a payload and a row, and it is constructed once so that a bad pattern fails at construction rather than mid-scrub. The default rule set reuses spec 109's six secret patterns (AWS access key id, GitHub PAT, JWT, private-key header, Slack token, Stripe live key) and adds email plus a deliberately broad phone pattern; the breadth is documented in-source as a conservative default that will also match benign long digit runs such as order IDs.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L30-L98)

| Rule name | Pattern intent | Replacement token |
| --- | --- | --- |
| `aws-access-key-id` | `AKIA` + 16 uppercase alphanumerics | `[REDACTED:aws-access-key-id]` |
| `github-pat` | `gh[pousr]_` + 36+ alphanumerics | `[REDACTED:github-pat]` |
| `jwt` | Three dot-separated base64url segments | `[REDACTED:jwt]` |
| `private-key-header` | PEM private-key header line | `[REDACTED:private-key-header]` |
| `slack-token` | `xox[abprs]-` + 10+ chars | `[REDACTED:slack-token]` |
| `stripe-live-key` | `[sr]k_live_` + 20+ alphanumerics | `[REDACTED:stripe-live-key]` |
| `email` | Conventional address shape | `[REDACTED:email]` |
| `phone` | `+`-optional 8+ digit run with separators | `[REDACTED:phone]` |

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L36-L83)

Failure is typed, not silent. An invalid pattern raises `SecretScrubberError` from the constructor; a throw inside `scrub` is caught and re-raised as the same type. Callers translate that into a `failClosed` audit row plus an enforcement action, which is the mechanism by which "observability never breaks the loop" and "secrets never escape" are both satisfied — the recorder itself never throws on scrub failure because scrubbing happens before recording.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L13-L23), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L85-L121)

The `unredactedOptIn` flag exists to make the exception auditable rather than invisible. It defaults to `false` everywhere, and the contract requires that an opt-in host path be *explicitly labeled* in the row — the flag is the label. A row with `unredactedOptIn: true` is therefore a deliberate, attributable decision, not a scrubber miss.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L4-L8), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L30-L36)

## Telemetry Taps Beyond Governance

Two delegated-capability adapters write to the same port with their own event names, which keeps audit and operational telemetry in one sink without conflating their schemas. `McpAdapter` emits an `mcp` event with `outcome` of `listTools`, `callTool`, or `mcpUnavailable`, and includes the tool name and `isError` on calls — but never the arguments. `EvalAdapter` emits `agent.eval` with `suite`, `case`, `outcome` (`pass`/`fail`/`cassetteError`/`evalUnavailable`) and an optional `redactedTranscript` reference, again reference-only.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L114), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L83-L140)

| Event name | Producer | Attributes | Payload content |
| --- | --- | --- | --- |
| `agent.audit` | `AuditRecorder` | `id`, `at`, `phase`, `outcome`, `redacted`, `unredactedOptIn`, `error?` | None by construction |
| `mcp` | `McpAdapter` | `outcome`, `count?`, `tool?`, `isError?` | Tool name only, never args |
| `agent.eval` | `EvalAdapter` | `suite`, `case`, `outcome`, `redactedTranscript?` | Redacted transcript reference |

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L26-L39), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L82-L112), [eval_adapter.dart](lib/src/eval/eval_adapter.dart#L128-L140)

The MCP tap also demonstrates the "unavailable is an outcome, not an exception" convention: when pi-mcp is absent, the adapter records `mcpUnavailable` and *then* throws the typed `McpUnavailableException`. The audit trail therefore explains the failure that the caller sees.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L70-L101)

## Composition and Wiring

At the composition root the telemetry port is a **required, non-nullable** member of `AgentPortRegistry`, alongside the other six ports. There is no service-locator fallback and no `missingPort` branch: the type system proves the port present, so a host cannot accidentally open a runtime with nowhere to record.

Sources: [agent_port_registry.dart](lib/src/config/agent_port_registry.dart#L1-L37)

At the extension seam the rule is different and intentionally permissive. `GovernanceExtension.create` accepts `telemetry` as optional; when omitted, `audit` is null and every emission site uses the `audit?.recordOutcome(...)` null-aware form. Governance still enforces policy — it simply keeps no trail. This is the one place where observability degrades silently, and it is worth an explicit host decision rather than a default.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67), [governance_extension.dart](lib/src/governance/governance_extension.dart#L74-L92)

Both symbols are exported from the package's public surface, so a host needs no private import to construct a recorder or supply a scrubber.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L46-L60)

## Verification

The recording path is covered at three levels: unit tests for the recorder's event shape, hook tests that assert the emitted `outcome` for each branch, and a port contract test that pins the three-verb surface. The hook tests are the substantive ones — they assert on `telemetry.events` attributes rather than on return values alone, so a regression that enforces correctly but stops recording fails the suite.

Sources: [audit_recorder_test.dart](test/observability/audit_recorder_test.dart#L9-L42), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L58-L72), [ports_contract_test.dart](test/ports/ports_contract_test.dart#L48-L58)

Because everything in the path is pure Dart, no test needs a filesystem or a fake clock beyond the injectable `at` parameter on `recordOutcome` — the recorder accepts an explicit timestamp precisely so a test can pin it.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L43-L59)

## Boundaries: What This Page Does Not Cover

The observability contract describes two further adapters — `TelemetryAdapter` (bridging pi commit/phase/submission/tool-call/provider events) and `MetricsReporter` (usage, health, crash) — plus a `telemetryError` isolation row for when the adapter itself throws. **None of the three exist in `lib/` today.** A repository-wide search finds no `TelemetryAdapter` or `MetricsReporter` declaration and no `telemetryError` producer; the only `unredactedOptIn` occurrences are the entity field and its generated plumbing. Treat the contract as the target shape and the shipped surface as `AuditRecorder` + `SecretScrubber` + the two adapter taps.

Sources: [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L10-L68), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L9)

Two smaller gaps follow from the same reading. `recordSpan` and `recordError` have no production caller, so nothing in the package currently emits duration or exception telemetry — the audit trail is event-only. And rows carry no tool name, which is a privacy property (the trail cannot leak a tool's arguments) but also a forensic limit: reconstructing *which* tool was denied requires correlating the row with the surrounding pi transcript.

Sources: [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L24-L29), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L29-L37)

## Residency of Recorded Data

Audit rows inherit the package's residency posture: they are produced on the machine running the application and leave only through the host's own telemetry backend. The residency document classifies the audit log as host-machine-only data resting on local disk, and states plainly that local stores are fully the operator's — cross-border exposure of stored data happens only if the operator copies it.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L18-L23), [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L74-L79)

## Where to Go Next

The recording layer is one of three governance outputs; the other two have their own pages. Read [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction) for the pattern set and the fail-closed contract in depth, [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate) for the `approval` phase outcomes, and [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing) for the `artifact-route` phase. For the seam that all of this plugs into, see [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions); for the port bundle as a whole, [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root). Delegated telemetry taps are covered in [MCP Tool Delegation via pi-mcp](16-mcp-tool-delegation-via-pi-mcp) and [Evaluation and Cassette Replay Delegation via pi-evals](17-evaluation-and-cassette-replay-delegation-via-pi-evals).