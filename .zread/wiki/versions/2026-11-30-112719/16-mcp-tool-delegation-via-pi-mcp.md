This page explains how `zuraffa_agent` exposes MCP (Model Context Protocol) tools **without owning an MCP client**. The wrapper contributes only three things — governance metadata (tool-name prefixing and risk-tier wiring), telemetry taps, and a typed failure when pi-mcp is absent — while pi-mcp owns transport, listing, and call execution. The design is normative in spec 205 (FR-006, SC-008) and implemented in a single 116-line adapter.
Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L1-L8), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L253-L259)

## The Delegation Boundary: What the Wrapper Owns vs. What pi-mcp Owns
The governing principle is **thin delegation**: duplicating an MCP client would recreate the drift the wrapper architecture exists to remove. The contract file draws the line explicitly — transport (SSE / stdio / in-proc), listing, call execution, reconnect, auth, and transport resilience all belong to pi-mcp; tool-name prefixing, risk-tier lookup, the telemetry tap, and the default-deny governance decision for unregistered MCP tools stay in `zuraffa_agent`.
Sources: [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L1-L45)

```mermaid
flowchart LR
    subgraph Host["Host application"]
        H["registers MCP server"]
    end
    subgraph Wrapper["zuraffa_agent (this package)"]
        A["McpAdapter<br/>prefix + risk-tier + telemetry tap"]
        T["AgentTelemetryPort"]
    end
    subgraph Pi["pi-mcp (when present)"]
        D["McpDelegate<br/>transport · listing · calls<br/>reconnect · auth"]
    end
    H --> A
    A -->|"listTools / callTool"| D
    A -->|"mcp events"| T
    A -.->|"delegate == null"| X["McpUnavailableException<br/>(typed, fail-closed)"]
```

| Concern | Owner | Evidence |
|---|---|---|
| Transport (SSE / stdio / in-proc), reconnect, auth | pi-mcp | Contract "What delegates to pi-mcp" |
| Tool listing and call execution | pi-mcp | `McpDelegate.listTools` / `callTool` |
| Governance lookup name `mcp__<server>__<tool>` | wrapper | `McpAdapter.prefix` |
| Risk-tier wiring via `GovernancePolicy` | wrapper | `PolicyResolver.tierOf` |
| Telemetry taps (audit + metrics) | wrapper | `AgentTelemetryPort.recordEvent` |
| Behavior when pi-mcp absent | wrapper | typed `mcpUnavailable`, no second client |

Sources: [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L31-L45), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L56-L68)

## Anatomy of the Adapter
`McpAdapter` is deliberately minimal: a nullable `McpDelegate` (the pi-mcp surface) plus a required `AgentTelemetryPort`. The delegate is an abstract seam with just two methods, so a production adapter wrapping pi-mcp and the pure-Dart `InMemoryMcpDelegate` (scripted pi-mcp for tests) are interchangeable. `McpTool` and `McpCallResult` are minimal mirrors of pi-mcp's shapes — value objects only, no transport logic.
Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L12-L31), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L41-L54)

| Member | Role |
|---|---|
| `McpAdapter({delegate, telemetry})` | Constructor; `delegate` is nullable to model "pi-mcp absent" |
| `McpAdapter.prefix(server, tool)` | Static; returns `mcp__<server>__<tool>` for governance lookup |
| `listTools()` | Delegates, then emits a `mcp` telemetry event with tool count |
| `callTool(name, args)` | Delegates, then emits a `mcp` event with tool name and `isError` |
| `McpUnavailableException` | Typed exception thrown when no delegate is wired |

Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L33-L39), [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L70-L114)

## Governance Metadata: Prefixing and Risk Tiers
The prefix function is the entire namespace-collision strategy at this layer: a server tool `search` on server `github` becomes `mcp__github__search`, which is the key governance policies are written against. This matters because the governance extension resolves every tool call through `PolicyResolver`: `isDenied` implements **default-deny** (a tool in neither the allow nor deny list is denied), and `tierOf` returns `RiskTier.critical` for any unregistered tool. An MCP tool the host never registered therefore lands in the strictest tier automatically, and `requiresApproval` can route it through the approval gate before pi ever executes it.
Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L67-L68), [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L67-L81), [governance_extension.dart](lib/src/governance/governance_extension.dart#L69-L94)

| Governance question | Resolver method | Default for unregistered MCP tool |
|---|---|---|
| Is the call allowed? | `isDenied` | Denied (default-deny) |
| What risk tier applies? | `tierOf` | `RiskTier.critical` |
| Is approval required? | `requiresApproval` | Yes, if `critical` is in `requireApprovalForTiers` |

Sources: [policy_resolver.dart](lib/src/governance/policy_resolver.dart#L24-L65), [risk_tier.dart](lib/src/governance/entities/risk_tier.dart#L10-L22)

## Fail-Closed When pi-mcp Is Absent
The null-delegate path is a first-class behavior, not an afterthought. Both `listTools` and `callTool` check the delegate first; when it is missing they record an `mcp` telemetry event with `outcome: 'mcpUnavailable'` and throw `McpUnavailableException`. The spec is emphatic that the wrapper **never ships a second MCP client** — the typed failure is the whole fallback story (SC-008), and a grep guard (SC-010) enforces that no parallel MCP model exists in the slice.
Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L70-L101), [spec.md](specs/205-zuraffa-governance-over-pi/spec.md#L336-L343)

```mermaid
sequenceDiagram
    participant Host
    participant Adapter as McpAdapter
    participant Tel as AgentTelemetryPort
    participant Pi as McpDelegate (pi-mcp)
    Host->>Adapter: callTool("mcp__github__search", args)
    alt delegate present
        Adapter->>Pi: callTool(name, args)
        Pi-->>Adapter: McpCallResult(output, isError)
        Adapter->>Tel: event mcp{outcome: callTool, tool, isError}
        Adapter-->>Host: McpCallResult
    else delegate null
        Adapter->>Tel: event mcp{outcome: mcpUnavailable}
        Adapter-->>Host: throw McpUnavailableException
    end
```

## Telemetry Taps
Every adapter operation is observable through the host-injected `AgentTelemetryPort` — the same port used by the governance audit trail. Successful listings emit `{outcome: 'listTools', count: N}`; calls emit `{outcome: 'callTool', tool: <name>, isError: <bool>}`; the absent-delegate path emits `{outcome: 'mcpUnavailable'}`. Because the port is host-injected, tests substitute `InMemoryAgentTelemetryPort`, which simply collects events for assertion.
Sources: [mcp_adapter.dart](lib/src/mcp/mcp_adapter.dart#L81-L113), [agent_telemetry_port.dart](lib/src/ports/agent_telemetry_port.dart#L16-L45)

## Contract Parity and Testing
The contract suite in `test/mcp/` runs the same four scenarios against the adapter with no per-adapter branching (SC-009): delegation plus telemetry on `listTools`, result pass-through on `callTool`, the typed `mcpUnavailable` outcome with a recorded event, and the `mcp__server__tool` prefix format. Swapping `InMemoryMcpDelegate` for a production pi-mcp-backed delegate requires no test changes — that is the payoff of the abstract seam.
Sources: [mcp_adapter_test.dart](test/mcp/mcp_adapter_test.dart#L9-L50), [mcp-adapter.md](specs/205-zuraffa-governance-over-pi/contracts/mcp-adapter.md#L41-L45)

## Historical Context: The Superseded Native-Client Track
Earlier specs (003, 015, 049, 105, 108) describe a native MCP client with in-proc/SSE/stdio transports, per-server circuit breakers, and retry policies. Under the wrapper architecture these transports and resilience behaviors are **owned by pi-mcp**, not reimplemented here; spec 205's delegation model is the current normative surface. Treat the older specs as design history, and the `McpAdapter` + `McpDelegate` pair as the live contract.
Sources: [spec.md](specs/003-tools-and-mcp/spec.md#L47-L62), [spec.md](specs/105-production-mcp-transports/spec.md#L1-L12), [spec.md](specs/108-mcp-resilience/spec.md#L1-L20)

## Where to Go Next
- To see how MCP tool calls are gated and scrubbed at runtime, read [The Governance Extension: Tool-Call Gating and Context Transformation](11-the-governance-extension-tool-call-gating-and-context-transformation) and [Risk Tiers and the Approval Gate](12-risk-tiers-and-the-approval-gate).
- For the sibling delegation pattern (eval/cassettes to pi-evals), continue to [Evaluation and Cassette Replay Delegation via pi-evals](17-evaluation-and-cassette-replay-delegation-via-pi-evals).
- For the overall ownership split that makes this delegation possible, revisit [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns).