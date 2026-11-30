This page explains how `zuraffa_agent` keeps your data safe, private, and inside the jurisdiction you choose. It is written for developers who are new to the package. The story has two halves that always work together: a **policy layer** (the human-readable promises in `SECURITY.md`, `PRIVACY.md`, and `docs/DATA_RESIDENCY.md`) and an **enforcement layer** (the actual Dart code in `lib/src/governance`, `lib/src/observability`, `lib/src/approvals`, and the host-injection ports). By the end you will understand what data flows where, which threats the engine defends against, and which controls you must wire up yourself.

Sources: [SECURITY.md](SECURITY.md#L1-L5), [PRIVACY.md](PRIVACY.md#L9-L30), [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L8-L14)

## The One-Line Mental Model
Before any detail, hold this single idea: **zuraffa_agent is a library, not a service.** The package authors run no servers and receive no data — there is no telemetry, no crash reporting, no license check, and no phone-home. The only network traffic the engine can produce is (1) LLM calls to the endpoint *you* configure and (2) MCP traffic to the servers *you* configure. Everything else stays on the machine that runs your application. This is why data residency is largely *your* decision expressed through configuration, not something the vendor decides for you.

Sources: [PRIVACY.md](PRIVACY.md#L11-L23), [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L10-L14)

## Where Data Lives and Where It Flows
The diagram below is the whole privacy surface in one picture. Read it left to right: an end user's prompt enters your application, the engine relays the **full transcript** to the LLM vendor you configured, sends **tool names and arguments** to the MCP servers you configured, and writes everything else to **local disk** that you own.

```mermaid
flowchart LR
    U[End user] -->|prompt, files, media| A[Your application]
    A --> E[zuraffa_agent engine]
    E -->|"system prompt, full history,<br/>tool schemas, tool results"| P
    subgraph P[LLM vendors — endpoints YOU configure]
        O[OpenAI-compatible]
        An[Anthropic]
        G[Gemini]
    end
    E -->|tool name + arguments| M[MCP servers — SSE or stdio]
    E --> L[(Local disk: sessions,<br/>memory, artifacts, audit)]
    P -->|completions, tool calls, usage| E
    M -->|tool results| E
```

The key insight for a beginner is that **the transcript is the data**. Every mission turn relays the system prompt, the entire message history, tool definitions, and tool results verbatim to the model vendor. That makes tool output the main PII channel — the engine does not redact names, emails, or file paths on its own. The shipped `RegexToolResultSanitizer` scrubs *credentials* (AWS keys, GitHub tokens, JWTs, PEM blocks, Slack/Stripe keys) but it is **opt-in**, so raw tool output goes to the vendor unless you wire the sanitizer.

Sources: [PRIVACY.md](PRIVACY.md#L32-L91), [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L16-L28)

### Data Residency at a Glance
The table below is the residency contract. Notice that the only column you truly control is the last one — the `baseUrl` you configure and the MCP servers you choose. There is **no first-party destination**: no vendor host is hardcoded anywhere in `lib/`.

| Data class | Processed on | Rests on | Residency control |
| --- | --- | --- | --- |
| Prompts, history, tool results, media, memory | Your host + configured LLM vendor | Vendor for abuse-monitoring window; local stores after | The `baseUrl` you configure |
| MCP tool calls (name + args) | Your host + configured MCP server | The MCP server's infrastructure | Choose MCP servers whose jurisdiction you accept |
| Session trees, memory, audit log | Your host machine only | Local disk under the agent home | Fully yours |
| API keys | Your host (request headers only) | Never persisted by the engine | Fully yours |

Sources: [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L18-L28)

## The Threat Model: Four Standing Threats
Security here is organized around four threats an attacker might reach through the engine. Understanding them tells you *why* each control exists. The assets at risk are host credentials in the process environment, host files and network reachable from tools, the mission transcript, and the integrity of tool execution itself. The trust boundaries are blunt: tool output is **untrusted**, the transcript is **semi-trusted**, MCP servers are **third parties**, and tool execution is trusted only as far as the declaration is honest.

Sources: [SECURITY.md](SECURITY.md#L51-L62)

| Threat | What goes wrong | Primary mitigation |
| --- | --- | --- |
| **T1** Prompt injection via tool output | Attacker content in a tool result steers the model into dangerous tools | Risk-tier gate at dispatch; typed params validation; oversized-result policy; loop guards |
| **T2** Secret exfiltration | A tool reads secrets and copies them into output that leaves the host | Egress sanitization at the transcript boundary; risk-tier gate for egress tools |
| **T3** MCP server impersonation | A hostile MCP server controls tool descriptions and results | Explicit operator-configured transports; registration-time collision rejection; per-server circuit breaking |
| **T4** Model vendor data exposure | Whatever enters the transcript is processed by the vendor | Sanitization upstream of the vendor; large bodies stay in artifacts; swappable self-hosted transports |

Sources: [SECURITY.md](SECURITY.md#L64-L179)

The honest part matters for beginners: each threat lists a **residual risk**. The engine does not semantically classify tool output as "instruction-like," there is no cryptographic identity pinning of MCP servers, and in-process tools share the process's secrets by design. The approval gate exists precisely to **bound the blast radius** of these residual risks rather than pretend they are solved.

Sources: [SECURITY.md](SECURITY.md#L92-L95), [SECURITY.md](SECURITY.md#L121-L124), [SECURITY.md](SECURITY.md#L153-L155)

## How the Engine Enforces Policy in Code
The policy documents above are backed by real code. The central class is `GovernanceExtension`, which hooks into pi's lifecycle at three seams. This is the enforcement engine — it ships no second policy engine or provider transport; pi owns execution and this only supplies hook bodies.

```mermaid
flowchart TD
    A[beforeToolCall] -->|default-deny, deny-list,<br/>risk tier, approval gate| B{Allowed?}
    B -->|no| X[Block tool BEFORE execution]
    B -->|yes| C[Tool runs]
    C --> D[afterToolCall]
    D -->|PII scrub + fail-closed sanitizer| E{Too large?}
    E -->|yes| F[Route to artifact store,<br/>model sees summary only]
    E -->|no| G[Return scrubbed content]
    H[transformContext] -->|scrub outgoing messages,<br/>throw on failure = no egress| I[Provider request]
```

The three hooks map directly to the threats. `beforeToolCall` denies by default and consults the approval gate before a high-tier tool runs — this is the T1 defense. `afterToolCall` scrubs credentials and routes oversized results to an artifact reference so the model never sees unredacted or oversized bytes — the T2/T4 defense. `transformContext` scrubs the outgoing messages and, critically, **rethrows on scrubber failure so no egress request is sent** — a fail-closed guarantee.

Sources: [lib/src/governance/governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L67), [lib/src/governance/governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189)

### Default-Deny and Deterministic Merging
Two design choices make the governance predictable. First, **default-deny**: a tool in neither the allow list nor the deny list is denied, and an unregistered tool defaults to the strictest tier, `RiskTier.critical`. Second, when multiple policies are installed the `PolicyResolver` merges them deterministically — deny wins over allow, the stricter risk tier wins, redaction rules union by name (first wins), and the smallest oversized-result threshold wins. Determinism means the same inputs always produce the same effective policy, which is what makes the system auditable.

Sources: [lib/src/governance/policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L87), [lib/src/governance/entities/risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

### The Secret Scrubber and Fail-Closed Redaction
The `SecretScrubber` is the T2 workhorse. It compiles a default rule set once at construction — so a bad regex fails at construction, not mid-scrub — and any failure surfaces as a `SecretScrubberError` that the caller turns into a fail-closed outcome. The default patterns cover AWS access key ids, GitHub tokens, JWTs, PEM private-key headers, Slack tokens, and Stripe live keys, plus deliberately broad email and phone matchers. Sanitization is pure and deterministic (same input → same output), which makes it trivially testable as a unit.

Sources: [lib/src/observability/secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L1-L98), [lib/src/observability/secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L100-L122)

### Risk Tiers and the Approval Gate
Tools are classified into four tiers, and the approval gate refuses any high-tier dispatch that lacks a wired host port. The gate is **fail-closed by design**: a timeout past the memoized deadline denies, a missing approval port denies, and the library's default callback always denies. A beginner should internalize that "no configuration" means "deny," never "allow."

| Tier | Meaning | Dispatch behavior |
| --- | --- | --- |
| `low` | read-only / idempotent | dispatches without confirmation |
| `medium` | permitted; a host may gate it | host's choice |
| `high` | destructive or egress-capable | gated through the approval port when configured |
| `critical` | operator-only, strictest | always gated |

Sources: [lib/src/governance/entities/risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22), [lib/src/approvals/approval_gate.dart](lib/src/approvals/approval_gate.dart#L54-L100)

### Oversized Results Never Reach the Model Whole
The `ArtifactRouter` enforces a simple rule: an over-threshold tool result is persisted to the host's artifact store and the model sees only a short reference summary. It **never truncates into the model**, and a missing artifact port yields a typed `MissingArtifactPortOutcome` rather than a silent truncation. This bounds how much attacker-controlled text can enter a single turn (the T1/T4 containment).

Sources: [lib/src/artifacts/artifact_router.dart](lib/src/artifacts/artifact_router.dart#L1-L72), [lib/src/governance/governance_extension.dart](lib/src/governance/governance_extension.dart#L118-L149)

### Secret-Safe Audit Trails
Every governance outcome — allow, deny, redact, failClosed, approvalGranted/Denied/Expired, missingArtifactPort — is recorded as an `agent.audit` telemetry event. The `AgentAuditRecord` carries **no raw payload by default**: a `redacted` flag marks whether content was scrubbed and an `unredactedOptIn` flag marks an explicit host opt-in. This gives you a complete, privacy-preserving trail of every security decision without leaking the secrets the trail is meant to protect.

Sources: [lib/src/observability/audit_recorder.dart](lib/src/observability/audit_recorder.dart#L1-L40), [lib/src/governance/entities/agent_audit_record.dart](lib/src/governance/entities/agent_audit_record.dart#L9-L24)

## Host-Injection Ports: Where You Own the Trust Root
The wrapper defines no infrastructure of its own — it depends on abstract ports that your application implements. This is the mechanism that makes residency and secret handling *your* responsibility and *your* control. The credential port is host-owned (Keychain/Keystore/secret manager); the egress port lets you route any wrapper-initiated HTTP through your own proxy, allowlist, and audit; the storage port returns pi's own session storage that you back with JSONL, Hive, or remote.

| Port | What it controls | Why it matters for security |
| --- | --- | --- |
| `AgentCredentialPort` | Resolve/store/clear provider API keys | Keys live in your secure store, never in the engine |
| `AgentEgressPort` | Route wrapper HTTP through host egress | You can enforce proxy/allowlist/audit on all traffic |
| `AgentStoragePort` | Open the session/transcript store | You decide where at-rest data physically lives |

Sources: [lib/src/ports/agent_credential_port.dart](lib/src/ports/agent_credential_port.dart#L1-L33), [lib/src/ports/agent_egress_port.dart](lib/src/ports/agent_egress_port.dart#L1-L40), [lib/src/ports/agent_storage_port.dart](lib/src/ports/agent_storage_port.dart#L1-L17)

## Keeping Data in a Chosen Jurisdiction
Residency is a configuration decision, and the strongest control is a self-hosted or in-region gateway. Point `baseUrl` at an OpenAI-compatible gateway you run (vLLM, a proxy, an in-region cloud endpoint) and the transcript never leaves your perimeter. Where you must use a US-processed vendor for EU/UK users, the lawful path is the vendor's Data Processing Addendum with its SCCs. Tier selection matters too: the unpaid Gemini tier grants Google the right to use submitted content, so if data leaving your jurisdiction is unacceptable, that tier is not an option.

Sources: [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L57-L79)

The engine performs **no geo-routing of its own** — it speaks to whatever host the `baseUrl` names, and multi-region vendors may process anywhere their current terms allow. Local data (sessions, memory, artifacts, audit) is fully yours and stays in the OS-assigned app sandbox on the federated platform packages; cross-border exposure of stored data only happens if *you* copy it (for example, backups to cloud storage).

Sources: [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L30-L55), [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L74-L79)

## Retention and Your Responsibilities as a Consumer
By default the engine keeps everything indefinitely — every store defaults to unlimited retention, backup rotation is off, and the audit log never expires. Retention only happens if you wire it via `RetentionPolicy` (max age/count/bytes) and `backupGenerations > 0`. When you ship an application that embeds zuraffa_agent, **your application is the data controller** (GDPR) or the "business" (CCPA); the vendors are processors. That means you must disclose before the first prompt, obtain consent where required, surface vendor-side retention, wire the shipped controls (sanitizer, approval gates, retention), honor deletion, avoid logging payloads, and choose the endpoint deliberately.

Sources: [PRIVACY.md](PRIVACY.md#L145-L159), [PRIVACY.md](PRIVACY.md#L187-L211)

## How Compliance Is Enforced Continuously
The privacy promises are not just prose — CI keeps them honest. The **runtime purity gate** in the pipeline fails any pull request that adds a `dart:io` import to a file outside a small, justified allowlist of I/O adapters. This is the fastest audit path for the egress surface: the only files allowed to open sockets or files are enumerated and reviewed. There is also a third-party-notices gate that regenerates `THIRD_PARTY_NOTICES.txt` from the locked dependency graph and fails when it drifts, plus an attribution gate for ported sources.

Sources: [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L77-L148), [PRIVACY.md](PRIVACY.md#L213-L219), [docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L81-L88)

## Reporting a Vulnerability
Security issues are reported privately through GitHub Security Advisories — the only monitored channel. Include the affected version, a minimal reproduction, the threat-model category, and your impact assessment. The team practices coordinated disclosure with a default 90-day window and credits reporters. Supported versions are **7.3.x**; older lines are not supported.

Sources: [SECURITY.md](SECURITY.md#L7-L35), [.github/SECURITY.md](.github/SECURITY.md#L1-L18)

## Where to Go Next
To understand how the governance extension plugs into pi's `AgentOptions`, read [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions). For the full policy-merge and hook-gating mechanics, see [Governance Policy Model and Deterministic Policy Merging](10-governance-policy-model-and-deterministic-policy-merging) and [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation). To see the approval gate and risk tiers in depth, continue to [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate) and [Secret Scrubbing and Fail-Closed Redaction](13-secret-scrubbing-and-fail-closed-redaction). For how credentials and egress ports are injected, read [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root). Finally, for the supply-chain side of integrity, proceed to [Dependency and Supply-Chain Integrity](24-dependency-and-supply-chain-integrity).