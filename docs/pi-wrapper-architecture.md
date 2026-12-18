# The pi wrapper architecture

`zuraffa_agent` is a thin Zuraffa v8 wrapper around the [`pi`](https://pub.dev/packages/pi)
Dart agent runtime (issue #204). This guide explains the split: how `pi`
stays pure, and where each Zuraffa v8 capability (`ZfaStore`, `ZfaContext`,
`ZfaSupervisor` + the WAL, `zuraffa_browser_core` tools, `zuraffa_ui`
screens) lives in the wrapper.

## 1. The purity invariant

- **`pi` is consumed as a hosted dependency, never vendored or patched.**
  `pubspec.yaml` declares `pi: ^0.2.0`; nothing in this repository modifies
  the resolved package. Upstream fixes arrive by upgrading the constraint.
- **`pi` owns the agent runtime**: the agent loop, provider/model calls and
  streaming, the canonical JSONL session tree, compaction, the durable
  scheduler surface (when published), and the built-in `read` / `write` /
  `edit` / `bash` tool implementations.
- **`zuraffa_agent` owns only the Zuraffa integration**: dependency-injection
  ports, lifecycle, the projection of pi's state into Zuraffa's reactive
  domain, the extension seam composed into pi's own `AgentOptions` hooks, and
  the CLI/daemon around it.
- **The proof, not the promise.** The `purity` group of
  `test/pi_bridge/pi_upstream_parity_test.dart` resolves the installed
  `package:pi`, scans its whole `lib/` and asserts it imports none of
  `package:zuraffa`, `package:zorphy` or `package:zuraffa_agent` (and that its
  `pubspec.yaml` names neither). A Zuraffa concept leaking into pi fails
  `dart test`.
- **One seam directory.** `lib/src/pi_bridge/` is where pi and Zuraffa meet.
  `PiRuntimeAdapter` is the only file that *constructs* pi's runtime
  (`Conversation`); it absorbs construction/lifecycle drift so a pi signature
  change touches one adapter, not every host. `test/pi_bridge/pi_bridge_seam_test.dart`
  pins the seam to that directory.
- **No type aliasing.** The wrapper returns and re-exports pi's own types;
  nothing aliases a pi type into a wrapper-owned twin.

## 2. Where each Zuraffa v8 capability lives

| Capability | Implementation | What it does | Pinned by |
|---|---|---|---|
| **`ZfaStore`** | `PiSessionSync`, `PiEventPatchProjector`, `AgentIsolateWorker` / `AgentIsolateHost` | pi's session tree is the source of truth; `AgentSessionDocument` and `AgentTurnRecord` are *disposable projections* rebuilt into a `ZfaStore`. A sync applies the document and every turn row as one `ZfaStore.batch`, so observers never see a half-projected commit; rows the tree no longer contains are deleted. High-frequency pi events are folded into `ZorphyPatch`es (`ZorphyPatch.compose()`) and written once per frame; the worker and host replicas converge over `IsolateZfaLink` frames. | `test/pi_bridge/*`, `packages/zuraffa_agent_verification/test/full_stack_agent_browser_ui_e2e_test.dart` |
| **`ZfaContext`** | `PiContextAdapter`, `PiToolWireBridge` | Cancellation and deadline abort pi (`Agent.abort` + pi's `isAborted` callbacks, since the Dart port has no `AbortController`); `checkpoint()` raises the typed `ZfaContextAbortedException`. pi `Usage` is charged into `ZfaContext.costLedger` exactly once per assistant message (cumulative snapshots charge only the increase), so replays and coalesced deltas never double-charge. Every tool call runs in a child context: same trace, fresh span, inherited cancellation/deadline/budget. | `test/pi_bridge/pi_context_adapter_test.dart` |
| **`ZfaSupervisor` + WAL** | `AgentSupervisorRunner` (`lib/src/runtime/agent_supervisor_runner.dart`) | Every side effect is journaled as a pending record *before* it runs (`ZfaSupervisor.dispatch` appends first, executes second); a successful effect commits its receipt, and committed receipts are never replayed. The WAL therefore gives **at-least-once** replay, so supervised effects must be idempotent (`prompt_agent` is `replaySafe: false` and is the crash fence). After a crash, `ZfaSupervisor.recover` replays safe records and surfaces `InterruptedFailure` at the first unsafe one. `supervisorCrashCount` is projected through a `ZorphyPatch` for UI telemetry and reset only after a verified committed receipt; `restartLimit` consecutive crashes without a checkpoint halt with `AppFailure.policyDenied(code: 'restartLimit')`. Journal storage is injectable; a host persists the WAL as `.zfa/runs/{runId}/wal.jsonl` through `JsonlJournalStorage`. | `packages/zuraffa_agent_verification/test/full_stack_agent_browser_ui_e2e_test.dart` group `WAL crash recovery under ZfaSupervisor`, `test/runtime/agent_supervisor_wal_test.dart` |
| **`zuraffa_browser_core` tools** | `PiWireTool.mountable`, `PiToolWireBridge` | Browser tools from the browser tool pack mount as *neutral* tools: their `name` / `description` / `inputSchema` / `intent` / `invoke` shape matches `PiWireTool`, so the wrapper wires them without importing a browser package (FR-012). The pure-Dart `MockBrowserDriver` engine (tab lifecycle, navigation, JS bridge, raw-bridge envelope validation) is the test driver. | `packages/zuraffa_agent_verification/test/full_stack_agent_browser_ui_e2e_test.dart` group `pi coding + zuraffa_browser_core workflow`, `test/pi_bridge/pi_upstream_parity_test.dart` (`workspace wiring`) |
| **`zuraffa_ui` screens** | `ApproveToolIntent` / `RejectToolIntent`, `UiScreenBoundaryParser` | Approval decisions are domain intents that a `zuraffa_ui` approval card can render. The UI render layer is Flutter-only and lives in `packages/zuraffa_agent_workspace`; the pure-Dart half is the boundary parser that validates the live-progress `UiScreenDocument` the run produces, so an untrusted document is rejected at the boundary, not trusted by the renderer. | `packages/zuraffa_agent_verification/test/full_stack_agent_browser_ui_e2e_test.dart` group `zuraffa_ui live-progress document`, `packages/zuraffa_agent_workspace` Flutter tests |
| **Governance and other capabilities** | `ZuraffaExtension`, `ExtensionBootstrap` | The one extension-installation seam: an extension carries pi's own hook function types (`beforeToolCall`, `afterToolCall`, `transformContext`, `convertToLlm`), and the bootstrap composes installed extensions in order into `AgentOptions`. Zero extensions means all-null hooks: the runtime behaves exactly as pi. | `test/extensions/*` |

## 3. The tool trust boundary

Every tool call crosses `PiToolWireBridge` through three gates before a side
effect can run:

1. **Wire validation** - the LLM's JSON arguments are decoded through the
   tool's `ZorphyIntentDescriptor` (`fromWire`), never handed to an executor
   as a raw `Map`. A rejected payload returns a structured `FieldViolation`
   error (pi `isError`), so the model can self-correct next turn.
2. **Approval policy** - `ToolApprovalPolicy` decides allow / deny / ask-user.
   Ask-user goes through the host `AgentApprovalPort` when wired, else parks in
   `pendingApprovals` until `approve()` / `reject()`; both waits are
   cancellable through the `ZfaContext`.
3. **Execution context** - the executor runs in a child `ZfaContext` and the
   outcome is recorded as a `ToolExecutionRecord`.

### Where tools come from

`pi` owns the tool loop, but it does not know this package's tools. A host
builds them (`PiWireTool.useCase` for a Zuraffa use case,
`PiWireTool.mountable` for a neutral tool pack such as `zuraffa_browser_core`,
or `BuiltinPiUseCaseTools.all` for pi's `read` / `write` / `edit` / `bash`
catalog), mounts them on a `PiToolRegistry`, and names the ones a runtime
should carry in `AgentRuntimeConfig.toolNames`:

```dart
final registry = PiToolRegistry([
  ...BuiltinPiUseCaseTools.all(execute: runBuiltin),
  browserNavigateTool,
]);
final agent = ZuraffaAgent(
  config: config.copyWith(toolNames: ['read', 'browser_navigate']),
  ports: ports,
  adapter: DefaultPiRuntimeAdapter(toolRegistry: registry),
);
```

`DefaultPiRuntimeAdapter.open` resolves those names to `PiWireTool`s, wraps
them in a `PiToolWireBridge`, and hands the bridge's `toPiTools()` output to
`Conversation.create(tools:)`. Resolution is strict: an unknown name throws
`UnknownPiToolException` naming the unknown names and the known catalog, so a
typo never produces an agent that silently lacks a tool. The registry is empty
by default, so every configured name is loud until the host mounts it. A name
listed twice installs its tool once. Installed calls run under
`ZfaContext.root()` unless the host supplies `DefaultPiRuntimeAdapter(toolContext:)`,
which is where a live run's cancellation and deadline should come from.

## 4. The isolate split

pi's loop runs in a background isolate (`AgentIsolateWorker`) while the main
isolate keeps the read/projection `ZfaStore` and the UI (`AgentIsolateHost`).
They talk over a control port pair (prompt / steer / follow-up / abort /
shutdown and lifecycle events) and two `IsolateZfaLink`s carrying
`ZorphyPatch` frames for `AgentSessionDocument` and `ToolExecutionRecord`.
The entity never crosses the isolate boundary - only patches do.

## 5. Verification map

```bash
dart analyze --fatal-infos                                  # gate the issue names
dart test -j 2                                             # unit lane (dart_test.yaml)
dart test -j 2 test/pi_bridge/pi_upstream_parity_test.dart  # pi parity + purity
dart test -j 2 test/pi_bridge/pi_bridge_seam_test.dart      # seam location
(cd packages/zuraffa_agent_verification && flutter test --concurrency=2)  # browser core + UI + WAL
```

The release line is the v8 mono-version: the package is published to pub.dev
as `8.0.0-dev.N` and tagged `v8.0.0-dev.N` (the historical `1.0.0-dev.1`
roadmap tag predates the clean-break rebuild and was superseded).
