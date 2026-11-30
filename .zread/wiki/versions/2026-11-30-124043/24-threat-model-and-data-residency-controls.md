This page documents the security posture of `zuraffa_agent` from first principles: what an attacker can reach through the engine, which controls stand between each threat and its asset, and how an operator keeps processed data inside a chosen jurisdiction. It is written for advanced developers who need to reason about the engine's trust boundaries before embedding it in a production application — not as a compliance checklist, but as an architectural map of where enforcement actually happens in code.

## The Trust Model: Assets, Boundaries, and the One-Line Egress Model

The engine's threat model begins with an explicit enumeration of **assets** an attacker might reach: host credentials in the process environment, host files and network reachable from tools, the mission transcript (relayed to the model vendor on every turn), and the integrity of tool execution itself. The **trust boundaries** are equally explicit: tool output is *untrusted* (it may be attacker-written content fetched from the web, a file, or an MCP server); the transcript is *semi-trusted* (it drives the next model call); MCP servers are *third parties*; and tool execution is *trusted only as far as the declaration is honest*.

Sources: [SECURITY.md](SECURITY.md#L51-L62)

The corollary is the **one-line data residency model**: the engine processes data on the machine that runs your application and sends it to exactly two kinds of destinations — the LLM endpoint(s) you configure and the MCP servers you configure. There is no first-party destination: no vendor host is hardcoded in `lib/`, and every endpoint is an operator-supplied `baseUrl`. This is not merely a policy statement; it is enforced structurally, as the fail-closed configuration section below shows.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L8-L14)

The following diagram renders the data flow with its trust boundaries made explicit — every arrow that crosses a boundary is an egress decision an operator controls:

```mermaid
flowchart LR
    U[End user] -->|prompt, files, media| A[Your application<br/>data controller]
    A --> E[zuraffa_agent engine]
    E -->|"system prompt, full history,<br/>tool schemas, sanitized tool results"| P
    subgraph P[LLM vendors — endpoints YOU configure]
        O[OpenAI-compatible]
        An[Anthropic]
        G[Gemini]
    end
    E -->|tool name + arguments| M[MCP servers — SSE or stdio]
    E --> L[(Local disk: sessions, memory,<br/>artifacts, audit log)]
    P -->|completions, tool calls, usage| E
    M -->|tool results — UNTRUSTED| E
```

Sources: [PRIVACY.md](PRIVACY.md#L32-L48)

A structural property worth internalizing: `zuraffa_agent` is a **library, not a service**. The package authors run no infrastructure and receive no data — there is no telemetry, no crash reporting, no license check, and no phone-home. The observability seams (crash reporter, tracer, metrics) ship as no-ops and only emit where the host injects an implementation. When you build on the engine, **your application is the data controller** (GDPR) / the "business" (CCPA); the LLM vendors and MCP servers you configure act as processors.

Sources: [PRIVACY.md](PRIVACY.md#L9-L30)

## The Four Standing Threats

The threat model is organized around four standing threats, each with implemented mitigations and a documented residual risk. The table is the map; the paragraphs that follow examine the enforcement mechanics that matter most for integrators.

| ID | Threat | Attack vector | Implemented mitigations | Residual risk |
|----|--------|---------------|------------------------|---------------|
| **T1** | Prompt injection via tool output | Attacker-controlled content (web fetch, file, MCP result) joins the transcript and steers the model toward dangerous tools | Risk-tier gate at dispatch; typed params validation; oversized-result policy; loop/repetition guards | No semantic "instruction-like" classification; injection targeting a *safe* tool can still run |
| **T2** | Secret exfiltration | Compromised or injected tool copies credentials into output that leaves the host | `SecretScrubber` egress sanitization before the transcript join; risk-tier gate for egress actions; typed dispatch errors | In-process tools share process secrets by design; isolation is the M-2 sandboxing workstream |
| **T3** | MCP server impersonation | Hostile server controls tool descriptions entering selection prompts and results | Operator-configured transports only; registration-time id-collision rejection; risk classification applies; per-server circuit breaking | No cryptographic identity pinning — the operator's transport config is the trust root |
| **T4** | Model vendor data exposure | Every turn relays the transcript to the configured provider | Sanitization upstream of the vendor boundary; large bodies stay in artifacts; swappable transports; compaction bounds history | Prompt content is visible to the chosen vendor by design |

Sources: [SECURITY.md](SECURITY.md#L64-L179)

**T1's enforcement is a fail-closed gate, not a filter.** Tools are declared `safe`, `confirm`, or `admin`; the approval dispatcher refuses any `confirm`/`admin` dispatch that has no wired approval callback, and an unknown tier can never silently parse to `safe` — `RiskTier.fromString` throws. Injected instructions therefore cannot reach high-risk tools without a human approval event. The typed params schema is validated *before* execution, so mismatched arguments produce typed errors and never reach the tool implementation.

Sources: [SECURITY.md](SECURITY.md#L71-L95)

**T2's enforcement is the transcript boundary itself.** The insight is architectural: the transcript is *exactly* what the next request relays to the model vendor, so sanitizing tool results before they join the transcript is sanitizing the egress. The shipped `SecretScrubber` reuses the regex set from spec 109's `ToolResultSanitizer` — AWS access key ids, GitHub tokens, JWTs, PEM private-key headers, Slack tokens, Stripe live keys — plus email and phone for general PII, and it is pure and deterministic so it is testable as a unit.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L1-L9), [spec.md](specs/109-tool-result-sanitizer/spec.md#L13-L26)

**T3's residual risk is a deployment property, not a code gap.** The registry namespaces in-process, generated, and remote-MCP tools into one namespace and rejects id collisions at registration, so a server cannot shadow an existing tool id; the tool listing cache is invalidated on reconnect so the acted-upon tool set always reflects the currently connected server. But there is no cryptographic identity pinning of an MCP server — the operator's transport configuration *is* the trust root.

Sources: [SECURITY.md](SECURITY.md#L126-L155)

**T4 is bounded, never eliminated.** Sanitization happens upstream of the vendor boundary, oversized bodies are stored as artifacts with only a bounded summary entering the prompt, and all provider clients speak over a swappable transport — pointing a deployment at a self-hosted OpenAI-compatible gateway keeps transcript data inside the operator's perimeter. The design position is explicit: *choose providers and transports according to the data sensitivity of your missions*.

Sources: [SECURITY.md](SECURITY.md#L157-L179)

## Defense-in-Depth: The Governance Extension as the Enforcement Point

All four threats converge on one architectural seam: the **governance extension** over pi. `GovernanceExtension.create` turns a `GovernancePolicy` plus the host's telemetry/artifact/approval ports into a `ZuraffaExtension` whose three hooks ride pi's real surfaces — it ships no second policy engine, approval dispatcher, or provider transport. The hook-to-threat mapping is the core of the defense:

| Hook | Enforcement | Threats addressed | Fail-closed behavior |
|------|-------------|-------------------|----------------------|
| `beforeToolCall` | Default-deny, deny-list, risk tier, approval gate — denial happens **before** execution | T1, T2 (egress actions) | Denied tool returns a block result; the tool never runs |
| `afterToolCall` | PII scrubbing, fail-closed sanitizer, oversized-result artifact routing | T1, T2, T4 | Scrubber failure substitutes a withheld-content error and terminates |
| `transformContext` | The provider-request egress seam: scrubs outgoing messages | T2, T4 | Scrubber failure **rethrows** — no egress request is sent |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19)

The **default-deny resolution** deserves precision because it is the mathematical core of the gate: a tool is denied when it is on the deny list *or* when it is on neither the allow nor the deny list. When multiple policies are installed, the merge is deterministic — deny wins over allow (the allow set has denied tools removed so the two are disjoint), the stricter `RiskTier` wins, redaction rules union by name with first-wins, and the smallest oversized-result threshold wins. An unregistered tool defaults to `RiskTier.critical`, the strictest tier.

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L1-L10), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L85)

The **fail-closed outcome matrix** is exhaustive by construction — every branch produces a typed outcome, and every "missing" condition denies rather than passes:

| Condition | Outcome | Effect |
|-----------|---------|--------|
| Tool on deny list / not on allow list | `deny` | Blocked before execution |
| Approval required, port missing | `missingApprovalPort` | Blocked — no global fallback |
| Approval deadline elapsed | `approvalExpired` | Blocked — timeout denies by default |
| Durable approval surface unavailable | `durableUnavailable` | Blocked (pi#12 not yet available) |
| Scrubber throws during `afterToolCall` | `failClosed` | Content withheld, `isError: true`, `terminate: true` |
| Scrubber throws during `transformContext` | `failClosed` + rethrow | **No egress request is sent** |
| Oversized result, artifact port missing | `missingArtifactPort` | Result withheld, not silently inlined |

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L189), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L34-L101)

Note the deliberate asymmetry in the approval gate: a missing `AgentApprovalPort` yields `MissingApprovalPort` (deny), and a timeout past the memoized deadline yields `ApprovalExpired` (deny). There is no code path in which an absent or slow approver results in a grant. The five-minute default deadline is a ceiling, not a target.

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L17-L32), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L74-L100)

## Fail-Closed Configuration: No Silent Vendor Default

The most subtle exfiltration vector is not an attacker at all — it is a *default*. Before spec 106, a consumer who constructed the provider-configuration service with no arguments silently targeted a third-party SaaS gateway (`https://api.kilo.ai/api/gateway`). The remediation is a construction-time contract: **missing configuration must fail loudly at construction, not silently at first turn**. Both the provider-configuration service and the agent-spec service now throw a typed error naming the missing configuration when constructed without an injected configuration, and every vendor reference (gateway URL, model id, provider id) was stripped from non-test code — verifiable by a case-insensitive search returning zero hits.

Sources: [spec.md](specs/106-fail-closed-config/spec.md#L13-L38), [spec.md](specs/106-fail-closed-config/spec.md#L118-L142)

This is the structural guarantee behind the one-line residency model: because no vendor host exists in `lib/`, there is no code path that can route a conversation to a vendor the consumer did not choose. The runtime config loader that produces the now-required configurations is tracked separately (issue #121).

Sources: [spec.md](specs/106-fail-closed-config/spec.md#L40-L43)

## Data Residency: Where Data Lives, Rests, and May Cross Borders

Residency controls operate on four data classes, each with a distinct control surface. The table below is the operational reference; the strongest control is always the same — point `baseUrl` at infrastructure you run.

| Data class | Processed on | Rests on | Residency control |
|------------|--------------|----------|-------------------|
| Prompts, history, tool results, media (base64), memory projections | Your host machine (transit) + configured LLM vendor | Vendor infrastructure for the abuse-monitoring window; your local stores afterward | The `baseUrl` you configure |
| MCP tool calls (name + arguments) | Your host machine + configured MCP server | The MCP server's own infrastructure | Choose MCP servers whose jurisdiction you accept |
| Session trees, memory records, turn/tool/usage records, backups, audit log | Your host machine only | Local disk under the agent home (`sessions/`, `memory/`, `artifacts/`) | Fully yours — per-platform agent home |
| API keys | Your host machine (request headers only) | Never persisted by the engine | Fully yours — host-owned secure store |

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L16-L28)

Two properties make the local-data row unusually strong. First, **all paths are caller-supplied** — the engine writes nothing outside the location you give it, and an unset agent home makes the engine *throw* rather than scatter data in the working directory. Second, **API keys are never persisted**: credentials are constructor-injected (or resolved through your `SecretResolver`), transit request headers only, and the platform secure store (`AgentPlatform.secureRead/Write/Delete`, e.g. Keychain/Keystore) is host-owned and throws until a host registers an implementation.

Sources: [PRIVACY.md](PRIVACY.md#L105-L128)

For the federated packages (`packages/zuraffa_agent_*`), the agent home resolves through `AgentPlatform.getAgentHome()` — Application Support on iOS/macOS, the app's `filesDir` on Android — so at-rest data stays in the OS-assigned app sandbox on that device. The method-channel bridge surfaces any platform error as a typed `SecureStore` failure rather than a silent fallback.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L25-L28), [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L27-L31)

**Vendor processing regions are a point-in-time review, not a guarantee.** The engine performs *no geo-routing of its own*: it speaks to whatever host the `baseUrl` names. Shipped clients and their documented postures: Anthropic routes EEA/UK/Swiss customers under Irish law with DPA transfer mechanisms; OpenAI retains inputs/outputs up to 30 days for abuse monitoring with no training by default; Google Gemini's paid tier does not train on API data but the **unpaid tier does**, and Google may cache transiently "in any country" it maintains facilities — treat Google as multi-region. If data leaving your jurisdiction is unacceptable, the unpaid Gemini tier is not an option.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L30-L55), [PRIVACY.md](PRIVACY.md#L161-L176)

The jurisdiction-control hierarchy, in descending strength: **(1)** a self-hosted / in-region OpenAI-compatible gateway (vLLM, a proxy, an in-region cloud endpoint) — the transcript never leaves your perimeter; **(2)** vendor DPAs with SCCs / UK addendum for US-processed vendors serving EU/UK users; **(3)** tier selection (Gemini paid vs. unpaid); **(4)** local-data hygiene — cross-border exposure of *stored* data only happens if you copy it, and backups to cloud storage are your decision and your documentation duty.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L57-L79)

A host that wants a hard egress chokepoint for wrapper-initiated traffic can inject an `AgentEgressPort` — pi's provider transport is pi's own, so this port exists precisely so a host can route any wrapper-initiated HTTP through its own proxy, allowlist, or audit layer.

Sources: [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L7), [agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L37-L40)

## The Purity Gate: Residency Enforcement as CI

The fastest audit path for the egress surface is mechanical, not documentary: the **runtime purity gate** in CI. `dart:io` is allowed *only* in the interface-backed I/O adapters on an explicit allowlist — any new file under `lib/src/` that imports `dart:io` fails the gate until it is consciously reviewed and added with a justification comment. The allowlist is the authoritative list of files allowed to touch the network or disk, and it is small by design: transports (`io_llm_transport.dart`, `io_sse_mcp_transport.dart`, `io_stdio_mcp_transport.dart`, `llm_http_transport.dart`), storage adapters (session stores, JSONL entity storage, persistent memory, session lock/backup), setup-time loaders (skills, prompt templates, token estimator), and the audit sink.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L77-L148), [PRIVACY.md](PRIVACY.md#L1-L7)

The gate matches `import`/`export` *directives* only — matching the bare string `dart:io` was a false-positive factory that tripped on pure-Dart files whose doc comments explain they do *not* use `dart:io`. A companion attribution gate warns when ported sources land without MIT notices. Together they make "where can data leave or land" a reviewable, version-controlled property of the build.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L84-L88), [pipeline.yml](.github/workflows/pipeline.yml#L149-L153)

## The Audit Trail Without Payload Leakage

Auditability and secrecy are usually in tension; the engine resolves it by making the audit row **structurally incapable of carrying a payload**. Every hook outcome — `allow`, `deny`, `redact`, `failClosed`, `approvalGranted`, `approvalDenied`, `approvalExpired`, `durableUnavailable`, `mcpUnavailable` — is recorded as a telemetry event named `agent.audit` through the host's `AgentTelemetryPort`. The `AgentAuditRecord` carries an id, timestamp, phase, outcome, a `redacted` flag marking scrubbing, an `unredactedOptIn` flag marking an *explicit* host opt-in, and an optional error string — and nothing else. There is no field in which a raw tool argument or result could be placed.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L40), [agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L9-L24)

The scrubber that feeds the `redacted` flag fails closed at two levels: a `RedactionRule` pattern that fails to compile throws `SecretScrubberError` *at construction* (not mid-scrub), and a scrub that throws surfaces the same typed error so the caller converts it into a fail-closed outcome. The default rule set is deliberately conservative — the phone pattern also matches benign long digit runs (order IDs, epoch timestamps) — and hosts needing tighter PII matching construct `SecretScrubber` with their own rules.

Sources: [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L36-L98), [secret_scrubber_test.dart](test/observability/secret_scrubber_test.dart#L88-L115)

One logging caveat survives the design: vendor **error bodies** can carry content into your sink, because an HTTP failure surfaces as `LlmHttpException` whose message embeds the provider's response body. API keys and request headers are never rendered, and the `FINE` level is reserved for wire bytes that no `lib/` code currently emits — but operators must keep `FINE` uninstalled in production and scrub vendor error bodies before forwarding logs to third parties.

Sources: [PRIVACY.md](PRIVACY.md#L130-L143), [PRIVACY.md](PRIVACY.md#L205-L208)

## Residual Risks and the Operator's Duty

The threat model is honest about what it does not solve, and each residual risk maps to a concrete operator action. **T1**: the engine does not semantically classify tool output as instruction-like, so a well-crafted injection targeting a *safe* tool can still run — the approval gate bounds the blast radius but does not eliminate the class. **T2**: in-process tools share the process's secrets by design; until plugin sandboxing (M-2, issue #31) lands, run agents with the minimum credentials the mission needs. **T3**: configure transports only against servers you trust. **T4**: prompt content is visible to the chosen vendor by design.

Sources: [SECURITY.md](SECURITY.md#L92-L95), [SECURITY.md](SECURITY.md#L121-L124), [SECURITY.md](SECURITY.md#L153-L155), [SECURITY.md](SECURITY.md#L177-L179)

The consumer checklist that follows from all of the above is compact: disclose egress *before the first prompt* (naming the vendors — "the AI provider" is not disclosure); obtain consent where required; surface vendor-side retention; wire the controls the engine ships (sanitizer, approval gates, retention policies, backup rotation) — **defaults are keep-everything, sanitize-nothing**; honor deletion via `prune`/delete APIs; do not log payloads; and choose the endpoint deliberately.

Sources: [PRIVACY.md](PRIVACY.md#L187-L211)

Finally, a maintenance duty: vendor terms and regions change, so the residency documents record a point-in-time review and must be updated with any PR that changes the egress surface (new vendor client, new transport), with the three vendor links re-verified at least on minor version bumps. The verification duty is the same discipline as the purity gate — treat the allowlist and the documents as one auditable surface.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L81-L89), [PRIVACY.md](PRIVACY.md#L213-L219)

## Where to Go Next

The enforcement mechanics summarized here are documented in depth elsewhere: the deterministic merge and default-deny algebra in [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification), the hook-by-hook fail-closed redaction path in [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction), the memoized-deadline approval flow in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling), and the audit/scrubber contract surface in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). For the architectural reason the engine owns only hooks and no second runtime, see [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper).