**Template Version**: `zuraffa-1.0`

# Feature Specification: AgentRuntimeConfig.toolNames reaches pi's tool registry

**Branch**: `feat/issue-312` | **Date**: 2026-12-18

**Status**: Draft

**Input**: GitHub issue #312 — "spec(runtime): AgentRuntimeConfig.toolNames
never reaches pi's tool registry"
(https://github.com/arrrrny/zuraffa_agent/issues/312). Depends on the wrapper
runtime (spec `176-zuraffa-runtime-wrapper`) and the zero-trust tool wire
(issue #210).

## Summary

`AgentRuntimeConfig.toolNames` is declared but inert: nothing validates the
names, `DefaultPiRuntimeAdapter.open` creates pi's `Conversation` without
tools, and `ZuraffaExtension` exposes only the four hook seams. A host that
configures `toolNames: ['search']` therefore gets an agent with no tools and
no diagnostic.

This spec closes the gap with a documented tool registry. A host mounts
`PiWireTool`s on a `PiToolRegistry`, names the ones a runtime should carry in
`toolNames`, and the adapter resolves those names to pi `AgentTool`s and
installs them into `Conversation.create(tools:)`. An unknown name fails the
open loudly with `UnknownPiToolException`; the empty registry is the default,
so nothing is silently dropped.

**Out of scope**: changing `AgentRuntimeConfig`'s entity shape (the generated
Zorphy model keeps `toolNames`), adding tools to `ZuraffaExtension`, and
governance policy over the installed tools (issue #205 owns that).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Configure tools by name (Priority: P1)

A host has built its tools (Zuraffa use-case tools, neutral browser tools,
pi's built-in coding tools) and wants a runtime that carries exactly the ones
it names.

**Why this priority**: a configured tool that never reaches the model is the
whole defect.

**Independent test**: open a runtime with a registry holding `echo` and
`other`, configure `toolNames: ['echo']`, and assert pi's agent state lists
exactly `echo`.

**Acceptance Scenarios**:

1. **Given** a registry with `echo` and `other`, **When** the config names
   `['echo']`, **Then** pi receives exactly one tool named `echo`.
2. **Given** a name listed twice, **When** it resolves, **Then** its tool is
   installed once.
3. **Given** no configured names, **When** the runtime opens, **Then** pi
   receives no tools.

### User Story 2 - Fail loudly on an unknown name (Priority: P1)

A host misspells a tool name or forgets to mount it. The open must say which
names are unknown and what the catalog knows, not hand back a tool-less
agent.

**Independent Test**: open with `toolNames: ['search']` against an empty
registry; assert `UnknownPiToolException` naming `search`.

**Acceptance Scenarios**:

4. **Given** an empty registry, **When** the config names `search`, **Then**
   the open throws `UnknownPiToolException` naming `search` and an empty
   catalog, before any storage or conversation is created.
5. **Given** a registry with `echo`, **When** the config names
   `['search', 'deploy']`, **Then** the exception names both unknown names
   and lists `echo` as known.
6. **Given** two tools with one name, **When** the registry is constructed,
   **Then** it rejects the duplicate with `ArgumentError`.

### User Story 3 - The model can call an installed tool (Priority: P1)

The installed tool must be callable end to end: the model sees it in its tool
list, calls it, and reads the result on the next turn.

**Independent Test**: drive a real pi turn loop with `MockPiProvider` whose
first turn calls `echo` and whose second turn ends; assert the tool executed,
the first request advertised `echo`, and the second request carried the tool
result `echoed: hello`.

**Acceptance Scenarios**:

7. **Given** a runtime configured with `echo`, **When** the scripted model
   calls it, **Then** the tool's executor ran with the decoded intent.
8. **Given** the same run, **When** the next model turn starts, **Then** its
   messages carry a non-error `ToolResultMessage` for `echo` with the tool's
   output text.
9. **Given** a host-supplied run context, **When** the tool executes,
   **Then** it runs in a child `ZfaContext` with the same trace id and a
   fresh span id.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `PiToolRegistry` indexes `PiWireTool`s by name and exposes
  `names`, `contains` and `resolve`.
- **FR-002**: `resolve` preserves configuration order, drops duplicates, and
  throws `UnknownPiToolException` naming every unknown name and the sorted
  known catalog when any name is unknown.
- **FR-003**: `PiToolRegistry` rejects duplicate tool names at construction.
- **FR-004**: `PiToolRegistry.empty` resolves nothing.
- **FR-005**: `PiToolWireBridge.toPiTools({required ZfaContext context})`
  adapts every mounted wire tool into a pi `AgentTool`, routing each call
  through `invoke` (wire validation, approval policy, child context).
- **FR-006**: `DefaultPiRuntimeAdapter` accepts an optional `toolRegistry`
  and `toolContext`, resolves `config.toolNames` before opening storage, and
  passes the resolved pi tools to `Conversation.create(tools:)`.
- **FR-007**: With no registry the adapter behaves as the empty registry;
  with no context factory installed calls run under `ZfaContext.root()`.

### Key Entities

- `PiToolRegistry` — name → `PiWireTool` catalog.
- `UnknownPiToolException` — the loud resolution failure (`unknown`,
  `known`).
- `DefaultPiRuntimeAdapter` — the construction boundary that installs the
  resolved tools into pi.

## Files

- `lib/src/pi_bridge/pi_tool_registry.dart` — the registry + exception.
- `lib/src/pi_bridge/pi_tool_wire_bridge.dart` — `toPiTools`.
- `lib/src/pi_bridge/pi_runtime_adapter.dart` — resolve + install.
- `lib/src/runtime/agent_runtime_factory.dart` — doc contract.
- `lib/zuraffa_agent.dart` — export.
- `test/pi_bridge/pi_tool_registry_test.dart` — unit + e2e.
- `docs/pi-wrapper-architecture.md` §3 — where tools come from.
- `specs/176-zuraffa-runtime-wrapper/{data-model.md,contracts/agent-runtime-factory.md}`
  — corrected tool-name validation contract.

## Verification

- `dart analyze --fatal-infos` clean.
- `dart test -j 2 test/pi_bridge/pi_tool_registry_test.dart` green (red first:
  without the installation, the install and both e2e tests fail).
- The e2e story runs pi's real turn loop over `MockPiProvider`; no network,
  no credentials.
