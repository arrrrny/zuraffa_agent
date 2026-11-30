Redaction in `zuraffa_agent` is not a filter you call — it is a **pair of hook bodies** installed on two distinct pi surfaces, with two deliberately different failure semantics. `SecretScrubber` supplies the pattern engine; `GovernanceExtension` decides where it runs and what happens when it breaks. The design goal is narrow and absolute: *unredacted content never reaches the model and never leaves the process*, even when the redactor itself is broken. This page documents the rule set, the compile-at-construction guarantee, the scrub-before-size ordering invariant that keeps the artifact store clean, and the asymmetry between the two fail-closed paths.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L1-L34), [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19)

## The Two Seams and Why They Diverge

The same `RedactionRule` set is applied at two points, but the *consequence of failure* differs because the blast radius differs. In `afterToolCall` the unredacted bytes already exist inside the tool result; the only safe move is to **substitute** them with a sentinel and terminate the loop. In `transformContext` the bytes are about to be serialized into an HTTP request; the only safe move is to **abort** by rethrowing, so the hook chain never produces a payload.

```mermaid
flowchart TD
    A[Tool executes] --> B[afterToolCall]
    B --> C{_scrubBlocks}
    C -->|ok| D[byteSize check]
    C -->|SecretScrubberError| E[failClosed result<br/>isError + terminate]
    D --> F[artifact route or inline]
    G[Provider request] --> H[transformContext]
    H --> I{_scrubMessage}
    I -->|ok| J[scrubbed message list]
    I -->|SecretScrubberError| K[rethrow<br/>no egress]
    E --> L[audit: failClosed]
    K --> L
```

The `afterToolCall` branch returns `AfterToolCallResult(content: [TextBlock(_failClosedText)], isError: true, terminate: true)` — a typed, terminal outcome whose text is the constant `'tool result withheld: governance redaction failed'`. The `transformContext` branch records the audit row and then `rethrow`s, with the inline comment stating the invariant plainly: *fail closed: no egress request is sent*.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L40-L42), [governance_extension.dart](lib/src/governance/governance_extension.dart#L100-L115), [governance_extension.dart](lib/src/governance/governance_extension.dart#L166-L181)

| Dimension | `afterToolCall` (transcript seam) | `transformContext` (egress seam) |
|---|---|---|
| Failure signal | Typed `AfterToolCallResult` with `isError: true` | `SecretScrubberError` rethrown to caller |
| Loop effect | `terminate: true` — agent loop halts | Request is never constructed or sent |
| Model visibility | Sees only the withheld sentinel | Sees nothing; no request exists |
| Audit outcome | `failClosed`, error `'redaction failed'` | `failClosed`, error `'egress sanitization failed'` |
| Content traversal | `_scrubBlocks` over `ctx.result.content` | `_scrubMessage` over `List<AgentMessage>` |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L104-L114), [governance_extension.dart](lib/src/governance/governance_extension.dart#L174-L180), [governance-hooks.md](specs/205-zuraffa-governance-over-pi/contracts/governance-hooks.md#L39-L60)

## Fail at Construction, Not Mid-Scrub

`SecretScrubber` compiles every pattern in its **initializer list**, not lazily on first use. `_compile` wraps `RegExp(...)` in a `try`/`catch (FormatException)` and rethrows as `SecretScrubberError('invalid pattern for rule "<name>"')`. The consequence is that an operator who typos a regex discovers it at wiring time, in the composition root, rather than on the first tool result that happens to contain a secret. The residual mid-scrub `catch` in `scrub` exists for the honest reason that `replaceAllMapped` can still throw at runtime, and it too converts to `SecretScrubberError` so the caller's fail-closed branch is the *only* exit.

This gives three distinct failure surfaces, all funneling into one exception type: invalid pattern at construction, invalid pattern at injection, and runtime replacement failure. Because `SecretScrubberError` is a plain `implements Exception` with an optional `cause`, callers pattern-match on the type alone and never need to inspect messages.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L13-L23), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L85-L98), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L111-L121)

```dart
// Construction-time fail-closed: the broken pattern never reaches a scrubber.
SecretScrubber(rules: [RedactionRule(name: 'broken', pattern: r'(', replacement: 'x')]);
// throws SecretScrubberError: invalid pattern for rule "broken"
```

Sources: [secret_scrubber_test.dart](test/observability/secret_scrubber_test.dart#L105-L114)

## The Ordering Invariant: Scrub Before Measure

The single most consequential line ordering in the governance extension is that `_scrubBlocks` runs **before** `_byteSize` and therefore before `router.route(...)`. The artifact store receives `_bytes(scrubbed)`, not `_bytes(original)`. Without this ordering, `AgentArtifactPort` would become a durable, unredacted exfiltration channel reachable by any oversized tool result — the model would see only a reference summary while the host persisted the raw secret. The `_bytes` doc comment makes the round-trip contract explicit: text is its UTF-8 encoding and an image is its *decoded* base64, never the `TextBlock(...)` debug representation, so a resolved artifact reproduces the original (already-scrubbed) content byte-for-byte.

Note the deliberate consequence: `redacted: changed` is recorded on the `artifactRef` audit row too, so an oversized-and-scrubbed result is auditable as both.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L100-L131), [governance_extension.dart](lib/src/governance/governance_extension.dart#L329-L340), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L185-L199)

## Default Rule Set and Its Provenance

`SecretScrubber.defaults()` reuses the six-pattern regex set from spec 109's `ToolResultSanitizer` and appends two general-PII patterns. Every replacement is a **labeled** token of the form `[REDACTED:<name>]`, so a downstream reader of a transcript can identify *what class* of data was removed without the value ever having been recoverable from the log.

| Rule name | Pattern | Replacement | Provenance |
|---|---|---|---|
| `aws-access-key-id` | `AKIA[0-9A-Z]{16}` | `[REDACTED:aws-access-key-id]` | spec 109 sanitizer |
| `github-pat` | `gh[pousr]_[A-Za-z0-9]{36,}` | `[REDACTED:github-pat]` | spec 109 sanitizer |
| `jwt` | `eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+` | `[REDACTED:jwt]` | spec 109 sanitizer |
| `private-key-header` | `-----BEGIN [A-Z ]*PRIVATE KEY-----` | `[REDACTED:private-key-header]` | spec 109 sanitizer |
| `slack-token` | `xox[abprs]-[A-Za-z0-9-]{10,}` | `[REDACTED:slack-token]` | spec 109 sanitizer |
| `stripe-live-key` | `[sr]k_live_[A-Za-z0-9]{20,}` | `[REDACTED:stripe-live-key]` | spec 109 sanitizer |
| `email` | `[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}` | `[REDACTED:email]` | general PII |
| `phone` | `\+?\d[\d\s().-]{7,}\d` | `[REDACTED:phone]` | general PII, deliberately broad |

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L36-L83), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L70-L85)

The `phone` rule is the one to reason about before shipping. Its own source comment concedes it *also matches benign long digit runs* — order IDs, epoch timestamps — and directs hosts needing tighter PII matching to construct `SecretScrubber` with their own rules. This is a conscious recall-over-precision tradeoff at the default tier, not an oversight. The `matches` method exists precisely so a host can pre-flight a payload and decide whether the default set is appropriate for its domain before any scrub occurs.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L74-L81), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L100-L106), [secret_scrubber_test.dart](test/observability/secret_scrubber_test.dart#L73-L85)

## Policy Rules vs. Injected Scrubber: The Wiring Gap

There is a seam here that advanced integrators must understand, because the types suggest a connection that the code does not make. `PolicyResolver.merge` **does** deterministically union `redactionRules` across installed policies, keyed by `name` with first-wins semantics. But `GovernanceExtension.create` resolves its scrubber as `scrubber ?? SecretScrubber.defaults()` — it never reads `merged.redactionRules`. The merged policy's rules are therefore inert unless the host explicitly materializes them:

```dart
final merged = const PolicyResolver().merge([policy]);
final ext = GovernanceExtension.create(
  policy,
  scrubber: SecretScrubber(rules: merged.redactionRules), // required to honor policy rules
  telemetry: telemetry,
);
```

Omitting that injection does not fail closed — it silently falls back to the eight default patterns. That is safe (defaults are strict) but it means a policy that *narrows* the rule set will be ignored. The `RedactionRule` entity's own doc comment describes the intent ("applied by the afterTool hooks and the secret scrubber") while the resolution of *which* rule list is authoritative lives with the caller.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L43-L46), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L56-L64), [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L59), [redaction_rule.dart](lib/src/governance/entities/redaction_rule.dart#L9-L19)

## Traversal Semantics: What Gets Scrubbed and What Passes Through

Scrubbing is **content-block-type-aware**, not string-blind. `_scrubBlocks` switches on the block: a `TextBlock` is replaced by `TextBlock(scrubber.scrub(text))`; an `ImageBlock` is added unchanged. At the message level `_scrubMessage` reconstructs `UserMessage`, `ToolResultMessage`, and `AssistantMessage` with scrubbed content while preserving `toolCallId`, `toolName`, `isError`, `id`, `stopReason`, and `usage` — and passes `CustomMessage` through untouched. The practical implication is that a secret encoded inside an image (a screenshot of a credential, a base64 blob) is **not** redacted by this layer; base64 is not regex-addressable and the design declines to pretend otherwise.

Change detection is threaded through as an `onChanged` callback rather than a return value, because `_scrubBlocks` must return a new block list regardless. `_sameContent` then performs a structural diff — length, then per-index `TextBlock.text` equality, with any non-`TextBlock`/`ImageBlock` pairing treated as changed — and that single boolean drives both the audit `redacted` flag and the `redact`-vs-`allow` outcome. Audit fidelity is thus derived from *observed mutation*, never from the assumption that "the scrubber ran, therefore redact."

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L239-L256), [governance_extension.dart](lib/src/governance/governance_extension.dart#L258-L305), [governance_extension.dart](lib/src/governance/governance_extension.dart#L307-L319)

```mermaid
classDiagram
    class SecretScrubber {
        +List~RedactionRule~ rules
        +List~tuple~ _compiled
        +bool matches(String)
        +String scrub(String)
    }
    class SecretScrubberError {
        +String message
        +Object? cause
    }
    class RedactionRule {
        +String name
        +String pattern
        +String replacement
    }
    class GovernanceExtension {
        +create(policy, scrubber)$
        +_scrubBlocks(scrubber, blocks)
        +_scrubMessage(scrubber, m)
        +_sameContent(a, b)
    }
    class AuditRecorder {
        +recordOutcome(phase, outcome)
    }
    SecretScrubber "1" o-- "n" RedactionRule : compiles
    SecretScrubber ..> SecretScrubberError : throws
    GovernanceExtension ..> SecretScrubber : delegates
    GovernanceExtension ..> AuditRecorder : records
```

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L27-L34), [governance_extension.dart](lib/src/governance/governance_extension.dart#L239-L319), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L62)

## Audit Rows Are Structurally Secret-Free

The audit layer does not rely on discipline to avoid leaking secrets — the record type has **no payload field**. `AgentAuditRecord` carries `id`, `at`, `phase`, `outcome`, `redacted`, `unredactedOptIn`, and an optional `error`, and nothing else. `AuditRecorder.record` maps exactly that fixed attribute set onto an `AgentTelemetryEvent` named `agent.audit`. The `unredactedOptIn` boolean is the *only* channel by which unredacted data could ever be acknowledged, and it defaults to `false` on every `recordOutcome` call site in the governance extension. The redaction guarantee is therefore enforced by the shape of the data, not by a runtime check that could be bypassed.

Sources: [agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L9-L24), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L21-L40), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L42-L59)

| Recorded `outcome` | Emitting phase | Meaning for redaction |
|---|---|---|
| `allow` | `tool-call`, `provider-request` | Scrubber ran, content unchanged (`redacted: false`) |
| `redact` | `tool-call`, `provider-request` | Scrubber ran, content mutated (`redacted: true`) |
| `failClosed` | `tool-call`, `provider-request` | Scrubber threw; sentinel substituted or egress aborted |
| `artifactRef` | `artifact-route` | Oversized result stored post-scrub; carries `redacted` |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L105-L155), [governance_extension.dart](lib/src/governance/governance_extension.dart#L183-L187), [observability.md](specs/205-zuraffa-governance-over-pi/contracts/observability.md#L51-L54)

## Verification: How the Fail-Closed Path Is Proven

The test suite forces failure by **subclassing** the scrubber rather than by mocking an interface — `_ThrowingScrubber extends SecretScrubber` with an overridden `scrub` that unconditionally throws `SecretScrubberError('forced failure')`. This exercises the real `GovernanceExtension` catch blocks with a genuine `SecretScrubberError` type, so the test cannot pass by satisfying a mock contract that production does not honor. The two assertions that matter are that the returned text `isNot(contains(awsKey))` and that a telemetry event with `outcome == 'failClosed'` exists — proving both halves of the guarantee (no leak, and observable).

A second detail worth noting for anyone extending these tests: secret fixtures are built by **string concatenation** (`'AK' 'IA' 'ABCDEFGHIJKLMNOP'`) specifically so the literal key shape never appears in source and trips GitHub push protection. Any new redaction test should follow that convention.

Sources: [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L147-L168), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L220-L238), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L283-L293), [secret_scrubber_test.dart](test/observability/secret_scrubber_test.dart#L14-L24)

## Where to Go Next

The scrubber is one of three `afterToolCall` responsibilities; the surrounding control flow — deny-before-execute, approval gating, and the artifact handoff — is covered in [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). The rule-merging semantics that feed (but do not auto-wire) the scrubber are detailed in [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging). For the audit-row vocabulary and the telemetry port contract, continue to [Audit Trails and Telemetry Recording](15-audit-trails-and-telemetry-recording); for what happens to the bytes that survive scrubbing but exceed the threshold, see [Oversized Tool Results and Artifact Routing](14-oversized-tool-results-and-artifact-routing). To understand why `transformContext` and not `convertToLlm` carries egress sanitization, read [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions).