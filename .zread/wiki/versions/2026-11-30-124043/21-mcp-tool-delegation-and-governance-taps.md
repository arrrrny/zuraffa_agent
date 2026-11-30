This page explains the narrow seam through which the Zuraffa wrapper participates in Model Context Protocol tool execution. The wrapper deliberately owns almost nothing here: **pi-mcp owns transport, listing, and call execution**, and `zuraffa_agent` contributes exactly two things — a deterministic governance lookup name and a telemetry tap — plus a typed failure when pi-mcp is absent. Understanding this boundary is what makes the rest of the governance story coherent, because every MCP tool call ultimately flows through the same `beforeToolCall` / `afterToolCall` / `transformContext` hooks described in [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics).

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L1-L8), [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L5-L8)

## The Delegation Boundary

The architectural rule is stated as a non-negotiable constraint: MCP adaptation *must* delegate to pi-mcp when available, and the package *must not* ship a second MCP client. Everything the wrapper keeps is generic DI and governance metadata; everything protocol-shaped is delegated. This is not an optimization — it is the mechanism that prevents the drift the migration was designed to remove.

| Concern | Owner | Where it lives |
| --- | --- | --- |
| Transport (SSE / stdio / in-proc) | pi-mcp | delegated behind `McpDelegate` |
| Tool listing and call execution | pi-mcp | delegated behind `McpDelegate` |
| Reconnect, auth, transport resilience | pi-mcp | delegated; not reimplemented |
| Governance lookup name (`mcp__<server>__<tool>`) | `zuraffa_agent` | `McpAdapter.prefix` |
| Risk-tier wiring | `zuraffa_agent` | `GovernancePolicy.riskTiers` + `PolicyResolver` |
| Telemetry tap for list/call | `zuraffa_agent` | `AgentTelemetryPort` |
| Default-deny for unregistered MCP tools | `zuraffa_agent` | `PolicyResolver.isDenied` |

The contract is explicit that `McpAdapter` is **not a port**: it does not appear in the host-injection port set, because pi-mcp already owns the transport surface and adding a wrapper port would create a competing abstraction.

Sources: [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L26-L50), [host-ports.md](specs/205-zuraffa-governance-over-pi/contracts/host-ports.md#L68-L71), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L256-L258)

## Anatomy of the Adapter

The entire delegation surface is four small types plus one adapter class. `McpTool` and `McpCallResult` are minimal mirrors of pi-mcp's shapes — name/description and output/isError — not a re-modelling of the protocol. `McpDelegate` is the two-method seam (`listTools`, `callTool`) that a production adapter satisfies by wrapping pi-mcp, and that tests satisfy with the pure-Dart `InMemoryMcpDelegate`.

```mermaid
classDiagram
    class McpAdapter {
        -McpDelegate? _delegate
        -AgentTelemetryPort _telemetry
        +prefix(server, tool)$ String
        +listTools() Future~List~McpTool~
        +callTool(name, args) Future~McpCallResult~
    }
    class McpDelegate {
        <<abstract>>
        +listTools() Future~List~McpTool~
        +callTool(name, args) Future~McpCallResult~
    }
    class InMemoryMcpDelegate {
        +tools List~McpTool~
    }
    class McpTool {
        +name String
        +description String
    }
    class McpCallResult {
        +output String
        +isError bool
    }
    class McpUnavailableException {
        +message String
    }
    class AgentTelemetryPort {
        <<abstract>>
        +recordEvent(event)
    }
    McpAdapter o-- McpDelegate
    McpAdapter o-- AgentTelemetryPort
    McpDelegate <|.. InMemoryMcpDelegate
    McpDelegate ..> McpTool
    McpDelegate ..> McpCallResult
    McpAdapter ..> McpUnavailableException
```

Note the nullability of `_delegate`: it is `McpDelegate?`, and that single nullable field is what encodes the "pi-mcp absent" case. There is no fallback branch, no alternate client, and no capability negotiation — absence is a typed exception plus an audit tap.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L13-L54), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L68)

## The Two Governance Taps

**Tap one is the name.** `McpAdapter.prefix(server, tool)` is a pure static function producing `mcp__<server>__<tool>`. Its purpose is not cosmetic: pi presents that exact string to `beforeToolCall`, so a host's allow list, deny list, and `riskTiers` map must be keyed by the prefixed form. A host that writes `toolAllowList: ['read_file']` will find the tool denied, because the lookup key is `mcp__filesystem__read_file`.

**Tap two is telemetry.** Both `listTools` and `callTool` emit one `AgentTelemetryEvent` named `mcp` on the injected `AgentTelemetryPort`, and both emit the same event name on the unavailable path. The attribute sets differ by operation, which makes the tap cheap to filter downstream.

| Operation | `outcome` | Additional attributes |
| --- | --- | --- |
| `listTools` (delegate present) | `listTools` | `count` |
| `callTool` (delegate present) | `callTool` | `tool`, `isError` |
| either (delegate null) | `mcpUnavailable` | none |

This tap writes directly to the telemetry port rather than through `AuditRecorder`, so MCP events land under the event name `mcp` while governance hook outcomes land under `agent.audit`. The `mcpUnavailable` string is nonetheless part of the shared audit outcome vocabulary, which keeps the two streams joinable by `outcome`.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L67-L114), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L16-L33), [audit_recorder.dart](lib/src/observability/audit_recorder.dart#L21-L22), [data-model.md](specs/205-zuraffa-governance-over-pi/data-model.md#L39-L47)

## How an MCP Call Meets Governance

The adapter never makes a policy decision. Governance happens one layer up, in the composed pi hooks, and it happens **before execution** — which is the property that makes default-deny meaningful for MCP tools whose arguments the wrapper never inspects.

```mermaid
flowchart TD
    A[pi tool call: mcp__server__tool] --> B{ExtensionBootstrap composed hooks}
    B --> C[beforeToolCall]
    C --> D{isDenied? deny list or unlisted}
    D -- yes --> E[block: denied by governance policy + audit deny]
    D -- no --> F{requiresApproval? tier in requireApprovalForTiers}
    F -- yes --> G[ApprovalGate.request with 5m deadline]
    G --> H{outcome}
    H -- granted --> I[delegate.callTool via McpAdapter]
    H -- denied/expired/missingPort/durableUnavailable --> J[typed block + audit]
    F -- no --> I
    I --> K[afterToolCall: scrub blocks]
    K --> L{scrubber threw?}
    L -- yes --> M[fail closed: withheld + terminate]
    L -- no --> N{bytes > threshold?}
    N -- yes --> O[ArtifactRouter: ref or missing-port block]
    N -- no --> P[return scrubbed content + audit allow/redact]
```

Three details deserve emphasis. First, an MCP tool that appears in neither list is denied by construction, so registering an MCP server does not widen the default-deny surface — and an MCP server whose tool name overlaps a pi built-in is resolved by the same policy rather than by silently dropping either tool. Second, an unregistered tool that somehow reaches `tierOf` resolves to `RiskTier.critical`, the strictest tier, so tier lookup fails safe. Third, the result path is where MCP output is actually contained: scrubbing runs first, then the byte threshold routes oversized payloads to an `AgentArtifactRef` instead of into the model.

Sources: [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94), [governance_extension.dart](lib/src/governance/governance_extension.dart#L96-L157), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L85), [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L36-L38)

## Failure Semantics

Every failure in this slice is typed and observable; none degrades into a silent pass. That discipline is what lets a host distinguish "pi-mcp is not installed" from "the tool was denied" from "the artifact port is missing".

| Condition | Type / signal | Model-visible effect |
| --- | --- | --- |
| pi-mcp absent | `McpUnavailableException` + `mcp` event with `outcome: mcpUnavailable` | none; no second client is attempted |
| Tool denied by policy | `BeforeToolCallResult(block: …)` | "tool denied by governance policy" |
| Approval denied / expired | typed block | "tool denied: approval denied / expired" |
| No approval port | `MissingApprovalPort` block | "tool denied: no approval port" |
| Durable approvals unavailable | `DurableUnavailable` block | "tool denied: durable approvals unavailable" |
| Scrubber failure | `AfterToolCallResult(isError: true, terminate: true)` | "tool result withheld: governance redaction failed" |
| Oversized, no artifact port | `MissingArtifactPortOutcome` block | "oversized result withheld: no artifact port" |

The unavailable path is verified by contract test: constructing `McpAdapter(delegate: null, …)` and calling `listTools` must throw `McpUnavailableException` *and* leave an event whose `outcome` attribute is `mcpUnavailable` — the failure is never silent.

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L33-L39), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L70-L101), [governance_extension.dart](lib/src/governance/governance_extension.dart#L199-L234), [mcp_adapter_test.dart](test/mcp/mcp_adapter_test.dart#L31-L44)

## Contract Parity and Guard Rails

The adapter is exercised through a single suite with no per-adapter branching: the pure-Dart `InMemoryMcpDelegate` stands in for scripted pi-mcp, and a production delegate satisfies the identical `McpDelegate` interface. Parity is a structural consequence of the seam having exactly two methods, not a testing convention layered on top.

Two guard rails keep the boundary honest. The slice guard test scans `lib/src/mcp` alongside the other governance directories and asserts the absence of a parallel runtime, a second policy engine, a browser or Flutter import, generated pi message/session duplicates, and `GetIt.instance` reads. Separately, the specification isolates the not-yet-landed pi-mcp surface behind the wrapper-owned `McpDelegate` interface and forbids representing it as already implemented — which is precisely why `_delegate` is nullable and why the in-memory implementation exists in the same file.

One structural fact worth internalizing: `McpAdapter` is exported from the package root but is **not** wired into `AgentRuntimeFactory`, the DI registrar, or the module seam. It is a host-composed capability, not a runtime default — the factory's only composition point is `List<ZuraffaExtension>`, and MCP governance arrives there as hook bodies rather than as an adapter registration.

Sources: [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L52-L56), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L1-L20), [governance_slice_guard_test.dart](test/governance/governance_slice_guard_test.dart#L52-L70), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L283-L288), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L68-L69), [agent_runtime_factory.dart](lib/src/runtime/agent_runtime_factory.dart#L55-L72)

## Where to Go Next

MCP delegation is best understood as one input to the governance pipeline rather than a subsystem of its own. The hook composition and short-circuit rules that decide whether an MCP call is blocked, approved, or allowed to execute are covered in [Extension Hook Composition and Short-Circuit Semantics](15-extension-hook-composition-and-short-circuit-semantics); the default-deny and tier-classification mechanics that key off `mcp__<server>__<tool>` in [Default-Deny Policy Resolution and Risk Tier Classification](16-default-deny-policy-resolution-and-risk-tier-classification); the result-side scrubbing and fail-closed redaction in [Tool Execution Governance and Fail-Closed Redaction](17-tool-execution-governance-and-fail-closed-redaction); oversized MCP payloads in [Oversized Result Routing and Artifact References](19-oversized-result-routing-and-artifact-references); and the audit stream these taps feed in [Audit Telemetry and Secret Scrubbing](20-audit-telemetry-and-secret-scrubbing). For the parallel delegation story on the evaluation side, continue to [Evaluation and Cassette Replay Delegation](22-evaluation-and-cassette-replay-delegation).