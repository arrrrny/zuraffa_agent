# zuraffa_agent examples

- **`bin/zuraffa_agent_example.dart`** — the pub.dev example: a self-verifying,
  offline tour of the package that runs every requirement of
  [`EXAMPLE_PLAN.md`](../EXAMPLE_PLAN.md) (REQ-01..REQ-20) and exits non-zero
  on the first failure.
- `complex_task.dart` (live LLM) and `migration_v7_to_v1.dart` (file
  migration) — the two standalone scripts documented at the end.

## Self-verifying example

`example/` is its own pub package (`publish_to: none`) that depends on the
working copy through `zuraffa_agent: path: ../`, so it exercises exactly the
sources in this checkout. A full run takes a few minutes because the CLI
checks spawn real `dart run ../bin/zfa_agent.dart` subprocesses.

```sh
cd example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_agent_example.dart
```

Output contract: one `[PASS] REQ-NN: <title>` line per requirement, then
`ALL CHECKS PASSED` (exit 0). A failed check prints `[FAIL] REQ-NN: <title>`
with its message and the run exits 1; a failure outside the per-check loop
(an `EXAMPLE_ONLY` filter that matches nothing) or an unhandled asynchronous
error is reported as `[FAIL] …` and also exits 1. `[NOTE]` lines carry
non-failing findings, and `[WORKAROUND <owner>/<repo>#<n>]` lines report
every tracked workaround a requirement leans on (REQ-03 and REQ-14 →
`arrrrny/zorphy#1392`).

Offline by construction: providers are scripted (`MockPiProvider`), host
ports are the in-memory adapters, the daemon binds `127.0.0.1:0`, every file
lives in a temp directory, and no API key is read.

```sh
# Narrow a run to the listed requirements.
EXAMPLE_ONLY=REQ-17,REQ-20 dart run bin/zuraffa_agent_example.dart

# Exercise the REQ-15 invalid-policy probe: ProviderBackoffPolicy validates
# through assert, which plain `dart run` keeps off (the run prints a [NOTE]).
dart run --enable-asserts bin/zuraffa_agent_example.dart
```

`dart test -j 2` (also run by the workspace gate, which tests every package
below `example/`) covers the parts that do not need the whole tour: the
requirement registry (`lib/src/requirements.dart`), the `EXAMPLE_ONLY`
selection, REQ-01 under `package:test`, and the CLI's exit-code contract for
a narrowed run and for a filter that matches nothing.

### Feature × surface × assertion

Every symbol below comes from `package:zuraffa_agent/zuraffa_agent.dart`
unless noted.

| Req | Public surface | Asserted |
| --- | --- | --- |
| REQ-01 | `registerZuraffaAgentPackage`, `ZuraffaAgentPackageModule`, `AgentPortRegistry` | Registration completes in pure Dart with no Flutter or network; the registry exposes all 7 non-null host ports |
| REQ-02 | The 7 `Agent*Port`s and their `InMemoryAgent*Port`s, request/decision/http/span/event types | Every adapter stores, retrieves, records, approves and tears down deterministically; missing lookups answer null or a typed failure; credential `toString()`/telemetry never leak a secret |
| REQ-03 | `AgentArtifactDescriptor`, `AgentRuntimeConfig`, `AgentRunPhase` (+7 leaves), `AgentRunFailure`, `AgentSessionDocument`, `AgentTurnRecord`, `ToolExecutionRecord` (+Keys/KeyFields) | Wire round-trip, exhaustive `when`/`*Morphing`, `copyWith` null-clearing, `ZfaStore` persistence (composite keys: see findings) |
| REQ-04 | `ToolApprovalPolicy`, `CompactionPolicy` (+ leaves, codecs), `AgentInstructionsFile`, `AgentSkillsCatalog`, `CompactSessionUseCase`, `BranchSessionUseCase`, `LoadAgentSkillsUseCase` | Union codecs round-trip; `AGENTS.md`/`SKILL.md` discovery in a temp dir skips malformed frontmatter; compact/branch update session state |
| REQ-05 | `AgentContextThreshold`, `AgentUiPatch`, `CaptureDomSnapshotIntent`, `AgentSessionIntent`, `AgentTurnIntent`, `ContextMaintenanceIntent`, `ToolApprovalIntent` + `*WireCodecs` | Every leaf round-trips with value equality; unknown discriminators are typed boundary errors |
| REQ-06 | `TurnUseCase`, `PromptAgentUseCase`, `SteerAgentUseCase`, `FollowUpAgentUseCase`, `AbortTurnUseCase`, `ApproveToolUseCase`, `RejectToolUseCase`, `ResumeSessionUseCase`, `ResumeSessionDurableUseCase`, `registerResumeSessionDurableDurableTask`, `StreamAgentEventsUseCase` | prompt → steer → follow-up → approve/reject → abort → stream → resume over `MockPiProvider`; the event stream is ordered and closes on cancel |
| REQ-07 | `ApprovalRequest`, `ApprovalOutcome` (+6 leaves), `ApprovalGate` | Granted, denied, expired, aborted, missing-port and durable-unavailable outcomes; the gate fails closed |
| REQ-08 | `AgentArtifactRef`, `ArtifactRoutingOutcome` (+3 leaves), `ArtifactRouter` | Inline vs ref routing at the exact byte threshold; large payloads are never truncated when the artifact port is missing |
| REQ-09 | `AgentExtensionHooks`, `ExtensionBootstrap`, `ZuraffaExtension` | Deterministic composition order, duplicate extension ids handled explicitly, a blocking hook stops downstream hooks |
| REQ-10 | `AgentAuditRecord`, `AgentEvaluationReport`, `GovernancePolicy`, `RedactionRule`, `RiskTier`, `PolicyResolver`, `GovernanceExtension` | Allow/confirm/admin/deny per `RiskTier`, unknown tools fail closed, redaction in audit records, wire codecs |
| REQ-11 | `McpTool`, `McpCallResult`, `McpDelegate`, `McpUnavailableException`, `InMemoryMcpDelegate`, `McpAdapter` | Register/call offline; a missing delegate or unknown tool raises typed `McpUnavailableException` |
| REQ-12 | `EvalSuite`, `EvalCaseResult`, `EvalRunResult`, `EvalDelegate`, `EvalUnavailableException`, `CassetteException`, `InMemoryEvalDelegate`, `EvalAdapter` | Accurate pass/fail aggregation (empty suite included); typed unavailable/cassette exceptions |
| REQ-13 | `AuditRecorder`, `AgentXray`, `agentXrayRetention`, `agentXrayEventRetention`, `agentXrayMarker`, `agentXrayExtensionNamespace`, `agentXrayRequestParam`, `registerAgentXrayExtensions`, `handleAgentXrayExtension`, `SecretScrubber`, `SecretScrubberError` | Retention caps bound records/events; X-Ray request handling; nested maps/lists scrubbed; typed `SecretScrubberError` |
| REQ-14 | The 22 `pi_bridge` symbols (`DefaultPiRuntimeAdapter`, `PiSessionSync`, `BuiltinPiUseCaseTools`, `PiToolWireBridge`, `PiToolRegistry`, `UnknownPiToolException`, `PiEventPatchProjector`, `PiCostEstimator`, `TimerPiDeadlineScheduler`, `PiContextAdapter`, …) | Session sync and branching, tool bridge validation + `UnknownPiToolException`, cost estimation, patch projection under a manual scheduler, deadline cancel, context retention keeps tool pairs balanced |
| REQ-15 | `LlmHttpStatusError`, `LlmProviderError`, `ResilientProviderDispatcher`, `llmFailureChain`, `classifyLlmFailure`, `ProviderBackoffPolicy`, `isTransientProviderFailure`, `retryingLoopStreamFn` | 429/503/timeouts are transient and retried with backoff; 401/400 fail at once; exhaustion keeps the original status; errors map to typed `AppFailure`s |
| REQ-16 | `AgentRuntimeFactory`, `ZfaContextMarket`, `effectiveTurnContext`, `kAgentCompactionThresholdRatio`, `registerDefaultAgentReactions`, `ZuraffaAgent`, `AgentIsolateHost`/`Worker`/`Spawner`/commands/events, patch decoders, `AgentSupervisorRunner`, `ZfaAppLifecycleState` | `ZuraffaAgent.open()` offline with lifecycle states; all 5 command and 7 event subtypes round-trip; malformed patches rejected; in-process isolate host shuts down cleanly |
| REQ-17 | `AgentDaemonServer`, `AgentDaemonClient`, `ZfaAgentExitCodes`, `AgentDaemonException`, `AgentDaemonEntity`, `AgentDaemonFrameException`, `AgentDaemonLineSplitter`, `agentDaemonProtocolVersion`, `AgentSessionLock(Exception)` | Loopback serve/attach on `127.0.0.1:0` for both entities; bad token / protocol mismatch rejected with typed codes; fragmented and corrupt frames; exit-code constants; lock conflict and clean release |
| REQ-18 | The 11 `migration` symbols (`LegacySessionMigrator`, `LegacySessionCodec`, `LegacySessionSchemaException`, `projectMigratedSession`, …) | First run migrates, second is `alreadyMigrated`; torn tail reports line and reason; bad schema throws; `ZfaStore` projection is idempotent |
| REQ-19 | `package:zuraffa_agent/testing.dart` — `MockPiProvider`, `MockTurn`/`MockChunk`s, `MockScenarioPolicy` (+4 leaves, codecs), `XrayTestClient` | Scripted thinking/text/toolCall/corruptToolCall/crash turns replay deterministically with every request recorded; `testing.dart` and `zuraffa_agent.dart` import side by side |
| REQ-20 | CLI `zrf` (`bin/zfa_agent.dart`): `run`, `serve`, `attach`, `version`, `--version`, `help`, `--help` | Real subprocesses exit with the protocol codes (`0`/`1`/`2`) for every flag/env case; `--version` matches `pubspec.yaml`; the `executables: {zrf: zfa_agent}` mapping is declared |

### Findings recorded while building the example

- **Composite store keys (`arrrrny/zorphy#1392`).** `ZfaStore.read/upsert`
  reject the record form of a composite `principalKey` for `AgentTurnRecord`
  and `ToolExecutionRecord`. REQ-03 and REQ-14 address the store by the key's
  components map and mark every site with
  `WORKAROUND(composite-principal-key-record)`; details in
  [`.workarounds/composite-principal-key-record/workaround.md`](../.workarounds/composite-principal-key-record/workaround.md).
- **Asserts are off under `dart run`.** `ProviderBackoffPolicy` validates its
  arguments with `assert`; run with `--enable-asserts` (above) to exercise
  the invalid-policy probe.
- **`executables:` alias and `dart run`.** On Dart 3.14 neither
  `dart run zrf` (from the repo root) nor `dart run zuraffa_agent:zrf`
  (from here) resolves the pubspec `executables:` mapping — dartdev looks for
  `bin/<name>.dart`. REQ-20 spawns `dart run ../bin/zfa_agent.dart` by path
  and asserts the mapping plus the `--version` banner; for a `zrf` binary on
  `PATH` use `dart pub global activate zuraffa_agent` (see the root README).

## Federated examples

The root package stays pure Dart and cannot depend on the Flutter OS
packages, so their examples live next to them:
[`packages/zuraffa_agent_platform_interface/example`](../packages/zuraffa_agent_platform_interface/example/README.md)
(REQ-21) and the plugin examples
[`android`](../packages/zuraffa_agent_android/example/README.md),
[`ios`](../packages/zuraffa_agent_ios/example/README.md),
[`macos`](../packages/zuraffa_agent_macos/example/README.md) (REQ-22). Each
runs offline; `flutter pub get` inside every plugin example succeeds with
the endorsement setup the root README documents.

## `complex_task.dart` — a full agent run

Gives the model four real tools (`bash`, `read`, `write`, `edit`) over a scratch
workspace and asks it to build, run, debug and document a small Dart program.
The example verifies the result itself (`dart run fizz.dart`) after the agent
finishes and exits non-zero if the agent left a failing program.

Any OpenAI-compatible endpoint works; the key is read from the environment and
never appears in the code:

```sh
LLM_BASE_URL=https://api.subq.ai/v1 \
LLM_MODEL=subq-savant-1.4 \
LLM_API_KEY=... \
dart run example/complex_task.dart
```

Set `KEEP_WORKSPACE=1` to keep the scratch directory after the run.

Note: the `bash` tool executes real shell commands in the scratch workspace.

## `migration_v7_to_v1.dart` — legacy data migration

Migrates a v7 JSONL session into a pi tree and projects it into a `ZfaStore`:

```sh
dart run example/migration_v7_to_v1.dart <legacy.jsonl> <pi-tree.jsonl>
```
