This page is the practical guide to the composition layer of `zuraffa_agent`: how a host turns plain Dart objects into live pi behavior. Two mechanisms carry all of it — the **extension seam** (`ZuraffaExtension` values composed by `ExtensionBootstrap` into pi's four real hook surfaces) and the **governance subsystem** (one `ZuraffaExtension` built from a `GovernancePolicy` plus the host's telemetry, artifact, and approval ports). By the end you will know how to install a governance policy, add your own capability extension alongside it, predict exactly which hook runs when, and read the audit trail every decision leaves behind.

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L1-L10), [governance_extension.dart](lib/src/governance/governance_extension.dart#L1-L19)

## The Composition Model at a Glance

Composition flows in one direction: your host code builds a list of `ZuraffaExtension` values, the `AgentRuntimeFactory` hands that list to `ExtensionBootstrap.compose`, and the resulting `AgentExtensionHooks` value is installed verbatim onto pi's `Conversation` by the `PiRuntimeAdapter`. The factory composes; the adapter does not decide — a division the source states explicitly. With zero extensions every hook is `null` and the runtime behaves exactly as pi does, which makes governance strictly additive rather than a replacement runtime.

```mermaid
flowchart LR
    subgraph Host["Host composition root"]
        P["GovernancePolicy"]
        Ports["AgentPortRegistry\n(telemetry, artifacts, approvals, ...)"]
        Custom["Custom ZuraffaExtension(s)"]
    end
    P --> GE["GovernanceExtension.create"]
    Ports --> GE
    GE --> Ext["List&lt;ZuraffaExtension&gt;"]
    Custom --> Ext
    Ext --> F["AgentRuntimeFactory.open"]
    F --> B["ExtensionBootstrap.compose"]
    B --> H["AgentExtensionHooks\n(4 composed hooks)"]
    H --> A["DefaultPiRuntimeAdapter"]
    A --> Pi["pi Conversation\n(agent.beforeToolCall / afterToolCall /\ntransformContext / convertToLlm)"]
    Pi --> Model["LLM provider + tools"]
```

Sources: [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L52-L72), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L41-L70)

## The Extension Seam: One Class, Four Nullable Hooks

A `ZuraffaExtension` is a carrier of **hook bodies, never policy** — the class doc is explicit that allowlists, argument guards, risk tiers, minimization, PII scrubbing, and audit all arrive as *one such extension* (the governance extension), and the package defines none of that machinery itself. Every field is nullable, so an extension contributes only the hooks it needs; the `id` exists purely for diagnostics. The function types are pi's own (`package:pi`), re-exported by this package so hosts never import pi directly.

| Field | pi surface | Purpose |
|---|---|---|
| `beforeToolCall` | `AgentOptions.beforeToolCall` | Denial **before** execution |
| `afterToolCall` | `AgentOptions.afterToolCall` | Sees and can replace tool results |
| `transformContext` | `AgentOptions.transformContext` | Last touch before the provider call — where "the model never receives unredacted content" is enforceable |
| `convertToLlm` | `AgentOptions.convertToLlm` | Message-to-provider-JSON conversion |

Sources: [zuraffa_extension.dart](lib/src/extensions/zuraffa_extension.dart#L14-L47), [agent_extension_hooks.dart](lib/src/extensions/agent_extension_hooks.dart#L1-L6)

## Composing Extensions into pi Hooks

Call `factory.open(extensions: [...])` (or the `ZuraffaAgent.open` facade, which forwards the same list). The bootstrap walks your list **in installation order** and folds the non-null hooks of each extension into one composed hook per surface. The composition semantics differ per surface, and the difference is the single most important thing to internalize:

| Surface | Composition rule | Consequence for your design |
|---|---|---|
| `beforeToolCall` | Chain in order; a **non-null result short-circuits** the rest | An early extension can deny a call before a later one ever sees it |
| `afterToolCall` | Chain in order; non-null result short-circuits | Same first-writer-wins behavior on results |
| `transformContext` | **Threads**: each hook receives the previous hook's output | Order determines the scrubbing pipeline; all hooks always run |
| `convertToLlm` | **First non-null hook wins** | Chaining converters is not meaningful; only one converter ever applies |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L17-L33), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L35-L99)

A minimal custom extension contributes a single hook; everything else stays `null` and the bootstrap emits `null` for that surface:

```dart
final auditTrail = ZuraffaExtension(
  id: 'my-audit',
  afterToolCall: (ctx, {isAborted}) async {
    // observe ctx.result; return null to let the chain continue
    return null;
  },
);

final conversation = await agent.open(extensions: [auditTrail]);
```

Sources: [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L20-L31), [zuraffa_agent.dart](lib/src/runtime/zuraffa_agent.dart#L33-L35)

## Installing the Governance Extension

`GovernanceExtension.create` turns one `GovernancePolicy` plus the host's ports into a `ZuraffaExtension` with id `zuraffa-governance`. The policy is merged through a `PolicyResolver` (so the extension always sees one effective policy), the scrubber defaults to `SecretScrubber.defaults()`, and each port is optional — but a **missing artifact or approval port yields a typed fail-closed path, never a silent pass**. The audit recorder is built only when a telemetry port is supplied.

```dart
final governance = GovernanceExtension.create(
  GovernancePolicy(
    id: 'baseline',
    toolAllowList: ['read_file', 'deploy'],
    toolDenyList: ['rm'],
    riskTiers: {'deploy': RiskTier.high},
    requireApprovalForTiers: [RiskTier.high],
    redactionRules: [
      RedactionRule(
        name: 'email',
        pattern: r'\S+@\S+\.\S+',
        replacement: '[REDACTED:email]',
      ),
    ],
    oversizedResultThreshold: 256 * 1024,
  ),
  telemetry: myTelemetryPort,   // receives agent.audit rows
  artifacts: myArtifactPort,    // stores oversized results
  approvals: myApprovalPort,    // presents high-tier approvals
);

final conversation = await agent.open(extensions: [governance]);
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L50-L67), [governance_hooks_test.dart](test/governance/governance_hooks_test.dart#L19-L34)

## Policy Resolution and Default-Deny

A `GovernancePolicy` is a Zorphy-generated value entity with six governance fields plus an id. Two rules dominate everything else: **default-deny** — a tool in neither the allow nor the deny list is denied — and **deterministic merge** when more than one policy is installed. The resolver never silently picks a winner: deny wins over allow (the allow set is made disjoint from deny), the **stricter** `RiskTier` wins by enum index, redaction rules union by name with first-seen winning, approval tiers union, and the **smallest** oversized-result threshold wins.

| Field | Type | Effect |
|---|---|---|
| `toolAllowList` / `toolDenyList` | `List<String>` | Deny beats allow; unlisted = denied |
| `riskTiers` | `Map<String, RiskTier>` | Unregistered tools default to `RiskTier.critical` |
| `requireApprovalForTiers` | `List<RiskTier>` | Tiers that must pass the approval gate |
| `redactionRules` | `List<RedactionRule>` | Named pattern + replacement token pairs |
| `oversizedResultThreshold` | `int?` | Defaults to 256 KiB when unset |

Sources: [governance_policy.dart](lib/src/governance/entities/governance_policy.dart#L12-L27), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L85), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L9-L22)

## The Governance Hook Pipeline

The three governance hooks form a gauntlet around every tool call and every provider request. Denial happens **before** execution; redaction and size control happen **after**; egress scrubbing happens at the provider boundary, where a scrubber failure rethrows so no request is sent at all.

```mermaid
flowchart TD
    subgraph Before["beforeToolCall"]
        B1{"isDenied?\n(deny list OR not in allow list)"} -->|"yes"| BD["block: denied by policy\n+ audit 'deny'"]
        B1 -->|"no"| B2{"tier in\nrequireApprovalForTiers?"}
        B2 -->|"yes"| BG["ApprovalGate.request\n(5-minute memoized deadline)"]
        BG -->|"granted"| BA["null → tool runs\n+ audit 'allow'"]
        BG -->|"denied / expired / no port"| BX["block: approval outcome\n+ audit row"]
        B2 -->|"no"| BA
    end
    subgraph After["afterToolCall"]
        A1["scrub content blocks"] -->|"scrubber throws"| AF["fail closed: error result\n'tool result withheld'\n+ audit 'failClosed'"]
        A1 -->|"ok"| A2{"bytes > threshold?"}
        A2 -->|"yes"| AR["ArtifactRouter.route"]
        AR -->|"port present"| ARef["model sees AgentArtifactRef summary"]
        AR -->|"no port"| AM["fail closed: 'no artifact port'"]
        A2 -->|"no"| AOK["scrubbed content + audit allow/redact"]
    end
    subgraph Egress["transformContext"]
        E1["scrub every message"] -->|"scrubber throws"| EF["rethrow → NO egress\n+ audit 'failClosed'"]
        E1 -->|"ok"| EOK["scrubbed messages + audit allow/redact"]
    end
```

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94), [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [governance_extension.dart](lib/src/governance/governance_extension.dart#L159-L189)

The fail-closed philosophy is consistent across all three surfaces: the after-tool path substitutes the literal text `tool result withheld: governance redaction failed` with `isError: true, terminate: true`, and the egress path rethrows the `SecretScrubberError` after recording a `failClosed` audit row — unredacted content reaches neither the model nor any egress port.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L40-L42), [governance_extension.dart](lib/src/governance/governance_extension.dart#L102-L115), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L108-L121)

## Approvals, Artifacts, and Audit Outcomes

Every branch of the pipeline collapses into a small, typed outcome vocabulary — sealed classes, not booleans — which is what makes the behavior testable and the audit rows predictable.

**Approval outcomes** (`ApprovalGate.request` wraps the host port call in `.timeout(request.deadline)`, so a timeout denies by default; the durable pi#12 surface returns `DurableUnavailable` until it lands):

| Outcome | Meaning |
|---|---|
| `ApprovalGranted` | Host approved; the tool proceeds (audit `approvalGranted`) |
| `ApprovalDenied` | Host denied; typed block before execution |
| `ApprovalExpired` | Memoized deadline elapsed; denies by default |
| `MissingApprovalPort` | No port injected — no global fallback (audit `missingApprovalPort`) |
| `DurableUnavailable` | pi#12 durable surface not yet available |

Sources: [approval_gate.dart](lib/src/approvals/approval_gate.dart#L34-L101), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L237)

**Artifact routing outcomes** (`ArtifactRouter.route` returns `InlineArtifact` at or below the threshold; above it, a present port stores the raw bytes — text as UTF-8, images as decoded base64 — and the model sees only a summary reference):

| Outcome | Model sees |
|---|---|
| `InlineArtifact` | Original bytes, unchanged |
| `ArtifactRefOutcome` | `AgentArtifactRef` summary; bytes persisted via `AgentArtifactPort` |
| `MissingArtifactPortOutcome` | Typed error result — never silent truncation |

Sources: [artifact_router.dart](lib/src/artifacts/artifact_router.dart#L27-L73), [governance_extension.dart](lib/src/governance/governance_extension.dart#L329-L340)

**Audit rows**: when a telemetry port is present, every outcome is written as an `AgentTelemetryEvent` named `agent.audit` with attributes `id`, `at`, `phase` (`tool-call`, `artifact-route`, `approval`, `provider-request`), `outcome` (`allow`, `deny`, `redact`, `failClosed`, `approvalGranted`, `approvalDenied`, `approvalExpired`, `missingApprovalPort`, `durableUnavailable`, `artifactRef`, `missingArtifactPort`), a `redacted` flag, and an optional `error` — **never a raw payload**. The default scrubber ships eight rules (AWS key, GitHub PAT, JWT, private-key header, Slack token, Stripe live key, email, and a deliberately broad phone pattern) and compiles every pattern at construction so a bad regex fails fast.

Sources: [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L14-L66), [secret_scrubber.dart](lib/src/observability/secret_scrubber.dart#L36-L98)

## Ordering and Composition Guidance

Because `beforeToolCall`/`afterToolCall` short-circuit on a non-null result while `transformContext` always threads, **list order is a security-relevant decision**, not a cosmetic one. A custom extension that returns a non-null `BeforeToolCallResult` placed *before* the governance extension will mask governance denial for that call; placed *after*, governance runs first and can deny before your hook is consulted. The same logic applies to `convertToLlm`, where only the first non-null converter is ever used — the source notes governance PII scrubbing deliberately rides `transformContext` instead, precisely so it composes with other transformers rather than competing for the single converter slot.

| Goal | Recommended composition |
|---|---|
| Governance must always decide first | Install `GovernanceExtension.create(...)` **before** custom extensions in the list |
| Custom pre-tool veto that should override governance | Install it **before** governance (it short-circuits; use deliberately) |
| Multiple context transforms (e.g., trimming + scrubbing) | Any order works — they thread; put the scrubber last for a final guarantee |
| Custom provider-JSON conversion | Only one `convertToLlm` extension can win; do not install two |

Sources: [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L1-L9), [extension_bootstrap.dart](lib/src/extensions/extension_bootstrap.dart#L89-L99), [extension_seam_test.dart](test/extensions/extension_seam_test.dart#L33-L66)

## Troubleshooting

| Symptom | Likely cause | Resolution |
|---|---|---|
| A tool you expected to run is blocked with "denied by governance policy" | Default-deny: the tool is in neither list | Add it to `toolAllowList` (or remove it from `toolDenyList`, which wins) |
| High-tier tool blocked with "no approval port" | `requireApprovalForTiers` matched but no `AgentApprovalPort` injected | Inject the port via `AgentPortRegistry`; the gate fails closed by design |
| Model receives "tool result withheld: governance redaction failed" | Scrubber threw on tool output (or a custom rule has a bad pattern) | Check the `failClosed` audit row's `error`; fix the `RedactionRule` pattern |
| Provider call never fires; `SecretScrubberError` propagates | Egress scrubbing failed in `transformContext` | Intended fail-closed behavior; fix the scrubber/rules |
| Large results replaced by a summary | Result exceeded `oversizedResultThreshold` | Expected; resolve the `AgentArtifactRef` through your artifact port |
| "oversized result withheld: no artifact port" | Over threshold with no `AgentArtifactPort` | Inject the port; the router refuses silent truncation |
| Your extension's hook never runs | An earlier extension short-circuited with a non-null result | Reorder the extension list |

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L72), [governance_extension.dart](lib/src/governance/governance_extension.dart#L136-L147), [approval_gate.dart](lib/src/approvals/approval_gate.dart#L75-L92)

## Where to Go Next

To understand *why* the composition rules are shaped this way — pi's non-null short-circuit contract, the all-null baseline, and the threading model — continue to [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics). For the resolver's merge algebra and the `RiskTier` default of `critical` in depth, see [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification); for the three hook bodies end-to-end, [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction). The approval deadline mechanics are detailed in [High-Risk Tool Approvals and Deadline Handling](18-high-risk-tool-approvals-and-deadline-handling), artifact persistence in [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references), and the audit/scrubber design in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). If you have not yet injected the seven host ports these hooks depend on, start with [Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options) and [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model).