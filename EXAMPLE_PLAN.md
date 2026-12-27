---
schema_version: 1
repo: arrrrny/zuraffa_agent
layout: federated-plugin
primary_package: zuraffa_agent@8.0.0-dev.66
generated_from_commit: 202294c
existing_example_status: non-pubdev
packages:
  - name: zuraffa_agent
    path: .
    kind: cli
    example_dir: example
    entrypoint: example/bin/zuraffa_agent_example.dart
  - name: zuraffa_agent_platform_interface
    path: packages/zuraffa_agent_platform_interface
    kind: dart
    example_dir: packages/zuraffa_agent_platform_interface/example
    entrypoint: packages/zuraffa_agent_platform_interface/example/bin/zuraffa_agent_platform_interface_example.dart
  - name: zuraffa_agent_android
    path: packages/zuraffa_agent_android
    kind: flutter
    example_dir: packages/zuraffa_agent_android/example
    entrypoint: packages/zuraffa_agent_android/example/test/example_verification_test.dart
  - name: zuraffa_agent_ios
    path: packages/zuraffa_agent_ios
    kind: flutter
    example_dir: packages/zuraffa_agent_ios/example
    entrypoint: packages/zuraffa_agent_ios/example/test/example_verification_test.dart
  - name: zuraffa_agent_macos
    path: packages/zuraffa_agent_macos
    kind: flutter
    example_dir: packages/zuraffa_agent_macos/example
    entrypoint: packages/zuraffa_agent_macos/example/test/example_verification_test.dart
total_requirements: 22
---

# Example Plan — zuraffa_agent

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: A thin, zfa-native Zuraffa v8 wrapper around `pi` (`^0.2.0`): opens a `pi` runtime from injected host configuration, installs Zuraffa capability extensions through one seam composed into `pi`'s `AgentOptions` hooks, projects `pi`'s JSONL session tree into `ZfaStore`, ships the `zrf` CLI/daemon, and provides endorsed federated OS platform seams (Android, iOS, macOS).
- **Ecosystem role**: Core runtime & federated plugin (`8.0.0-dev.66`, Dart SDK `^3.14.0`, Flutter constraint `>=3.47.0` as pub metadata for endorsement). The root package stays **pure Dart** (`zuraffa_core: ^8.0.0-dev.58`, `zorphy_annotation: ^3.11.4`, `pi: ^0.2.0`, `crypto: ^3.0.8`; `zuraffa` is dev-only). `pi` alone owns the agent loop, provider calls, transcripts, compaction, and durable scheduler.
- **Package & barrel inventory**:
  - **5 publishable packages, 7 public barrels, 1 CLI executable (`zrf` → `bin/zfa_agent.dart`)**:
    - `zuraffa_agent` (`.`): `lib/zuraffa_agent.dart` (404 total, 239 primary, 44 companion parents / 165 companions; re-exports `package:pi/pi.dart` and `package:zorphy_annotation/zorphy_annotation.dart show(12)`), `lib/testing.dart` (36 total, 21 primary, 5 companion parents / 15 companions), CLI `zrf` (`bin/zfa_agent.dart`)
    - `zuraffa_agent_platform_interface` (`packages/zuraffa_agent_platform_interface`): `lib/zuraffa_agent_platform_interface.dart` (8 primary), `lib/testing.dart` (2 primary — `AgentPlatformFake` and `ZuraffaAgentPlatformConformanceSubject`, also exported from main barrel)
    - `zuraffa_agent_android` (`packages/zuraffa_agent_android`): `lib/zuraffa_agent_android.dart` (1 primary: `ZuraffaAgentAndroid`)
    - `zuraffa_agent_ios` (`packages/zuraffa_agent_ios`): `lib/zuraffa_agent_ios.dart` (1 primary: `ZuraffaAgentIos`)
    - `zuraffa_agent_macos` (`packages/zuraffa_agent_macos`): `lib/zuraffa_agent_macos.dart` (1 primary: `ZuraffaAgentMacos`)
  - **3 private non-publishable workspace packages** (excluded from pub.dev example target list, noted for completeness): `zuraffa_agent_federated` (`packages/`), `zuraffa_agent_verification` (`packages/zuraffa_agent_verification`), and `zuraffa_agent_workspace` (`packages/zuraffa_agent_workspace`, internal barrel `agent_workspace_test_support.dart` with 2 primary symbols).
- **Mandatory repo rules** (from `AGENTS.md` and `~/.agents/AGENTS.md`):
  - Root package stays pure Dart (no Flutter imports in `lib/`).
  - Zorphy/zfa CLI generation rule: never hand-write `$Entity` specs or hand-edit `*.zorphy.dart` files; generate via `zorphy` / `zfa` CLI + `build_runner`.
  - Test concurrency cap: always pass `dart test -j 2` / `flutter test --concurrency=2` (`arrrrny/forklift#176`).
  - Misfire rule: stop on first misfire, file issue via `/oracle-create-issue`, apply minimal documented workaround, continue.
  - CLI exit-code protocol: `0` success, `1` failure, `2` usage, `3` drift, `4` session lock, `130` cancelled.
  - Spelling rule: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

Root `example/` has 2 standalone Dart scripts (`complex_task.dart`, 310 lines; `migration_v7_to_v1.dart`, 70 lines) and a 30-line `README.md`, but **no** `example/pubspec.yaml`. Worse, `complex_task.dart` requires live `LLM_BASE_URL`, `LLM_MODEL`, and `LLM_API_KEY` env vars (exits `64` offline!), and `migration_v7_to_v1.dart` requires 2 positional file args. All 4 publishable sibling packages have only 13-line placeholder `example/README.md` files with zero Dart code and zero `example/pubspec.yaml`.

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | `example/` at root + placeholder `example/` in 4 publishable siblings | Runnable pub.dev-discoverable `example/` in ALL 5 publishable packages | Yes |
| `example/pubspec.yaml` | Missing in root AND all 4 publishable siblings | `publish_to: none` + local `path:` dependency in each package's `example/` | Yes |
| `example/README.md` | Root README documents live-LLM script; siblings have 13-line placeholders | Feature × surface × assertion table + offline run commands in all 5 | Yes |
| Entrypoint | `complex_task.dart` (live LLM) & `migration_v7_to_v1.dart` (args) | Offline self-verifying entrypoint exiting non-zero on failure in each package | Yes |
| Headless verification test (Flutter plugins) | Missing in `android`/`ios`/`macos` | `example/test/example_verification_test.dart` passing under `flutter test --concurrency=2` | Yes |
| Primary API coverage | 7 / 271 primary symbols covered (2.6%) across 7 publishable barrels | 271 / 271 unique/listed barrel slots covered offline (260 root + 11 federated) | Yes |

Already covered by existing `example/*.dart` (7 symbols in `zuraffa_agent.dart`): `AgentSessionDocument`, `AgentTurnRecord`, `LegacySessionMigrator`, `projectMigratedSession`, `BuiltinPiUseCaseTools`, `PiToolWireBridge`, `InMemoryAgentApprovalPort`.

### Per-Package Sibling Table

| Package | Path | `example_dir` | Barrels | Primary Symbols | Current Dart Files |
| ------- | ---- | ------------- | ------- | --------------- | ------------------ |
| `zuraffa_agent` | `.` | `example` | `zuraffa_agent.dart`, `testing.dart` (+ CLI `zrf`) | 239 + 21 = 260 | 2 (380 lines, non-pubdev) |
| `zuraffa_agent_platform_interface` | `packages/zuraffa_agent_platform_interface` | `packages/zuraffa_agent_platform_interface/example` | `zuraffa_agent_platform_interface.dart`, `testing.dart` | 8 + 2 = 10 (8 unique) | 0 |
| `zuraffa_agent_android` | `packages/zuraffa_agent_android` | `packages/zuraffa_agent_android/example` | `zuraffa_agent_android.dart` | 1 | 0 |
| `zuraffa_agent_ios` | `packages/zuraffa_agent_ios` | `packages/zuraffa_agent_ios/example` | `zuraffa_agent_ios.dart` | 1 | 0 |
| `zuraffa_agent_macos` | `packages/zuraffa_agent_macos` | `packages/zuraffa_agent_macos/example` | `zuraffa_agent_macos.dart` | 1 | 0 |

## 3. Execution & Verification Harness

All 22 requirements run completely offline and deterministically using `MockPiProvider`, `XrayTestClient`, `InMemoryAgent*` ports, `InMemoryMcpDelegate`, `InMemoryEvalDelegate`, loopback `AgentDaemonServer`/`AgentDaemonClient` (`127.0.0.1:0`), temp directories, `zrf` subprocesses (`dart run ../bin/zfa_agent.dart`), `AgentPlatformFake`, and fake `ZfaAgentChannelInvoke` handlers.

```bash
# Root pure-Dart package + CLI
cd example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_agent_example.dart

# Platform interface (pure Dart)
cd ../packages/zuraffa_agent_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_agent_platform_interface_example.dart

# Federated Flutter plugins (android, ios, macos)
for pkg in zuraffa_agent_android zuraffa_agent_ios zuraffa_agent_macos; do
  (
    cd "../packages/$pkg/example"
    flutter pub get
    dart format --output=none --set-exit-if-changed .
    flutter analyze --fatal-infos
    flutter test --concurrency=2 test/example_verification_test.dart
  )
done
```

- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/<repo>#N]` or `[BLOCKED arrrrny/<repo>#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**: Preserve existing `complex_task.dart` and `migration_v7_to_v1.dart` as optional/documented scripts, while `example/bin/zuraffa_agent_example.dart` runs all offline requirements using `MockPiProvider`, temp directories, loopback TCP `127.0.0.1:0`, and `Process.run('dart', ['run', '../bin/zfa_agent.dart', ...])` — zero live LLM API keys or external internet.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_agent` / `zuraffa_agent.dart` | DI, Module & Port Registry | `registerZuraffaAgentPackage`, `ZuraffaAgentPackageModule`, `AgentPortRegistry` | Registers cleanly into DI & bundles all 7 host ports | PASS |
| REQ-02 | `zuraffa_agent` / `zuraffa_agent.dart` | All 7 Host Ports & In-Memory Adapters | All 20 `ports` symbols (`Agent*Port`, `InMemoryAgent*Port`, request/decision/http/span/event types) | Every port stores, retrieves, records, approves, and tears down offline | PASS |
| REQ-03 | `zuraffa_agent` / `zuraffa_agent.dart` | Domain Config, Phase, Failure & Records | `AgentArtifactDescriptor`, `AgentRuntimeConfig`, `AgentRunPhase` (+7 leaves + companions), `AgentRunFailure`, `AgentSessionDocument`, `AgentTurnRecord` (+Key/KeyField), `ToolExecutionRecord` (+Key/KeyField) | Wire round-trip, union `when`/`*Morphing`, `copyWith` null-clearing, `ZfaStore` persistence | WORKAROUND(arrrrny/zorphy#1392) |
| REQ-04 | `zuraffa_agent` / `zuraffa_agent.dart` | Domain Policies, Instructions & Skills | `ToolApprovalPolicy` (+3 leaves + companions), `CompactionPolicy` (+3 leaves + companions), `AgentInstructionsFile`, `AgentSkillsCatalog`, `CompactSessionUseCase`, `BranchSessionUseCase`, `LoadAgentSkillsUseCase` | Union codecs, `AGENTS.md`/`SKILL.md` discovery in temp dir, branch/compact use cases | PASS |
| REQ-05 | `zuraffa_agent` / `zuraffa_agent.dart` | Domain Intents & Wire Codecs | `AgentContextThreshold`, `AgentUiPatch`, `CaptureDomSnapshotIntent`, `AgentSessionIntent` (+3), `AgentTurnIntent` (+4), `ContextMaintenanceIntent` (+2), `ToolApprovalIntent` (+2) + `*WireCodecs` | Every intent leaf survives wire round-trip cleanly | PASS |
| REQ-06 | `zuraffa_agent` / `zuraffa_agent.dart` | Turn, Approval & Durable Session Use Cases | `TurnUseCase`, `PromptAgentUseCase`, `SteerAgentUseCase`, `FollowUpAgentUseCase`, `AbortTurnUseCase`, `ApproveToolUseCase`, `RejectToolUseCase`, `ResumeSessionUseCase`, `ResumeSessionDurableUseCase`, `registerResumeSessionDurableDurableTask`, `StreamAgentEventsUseCase` | Execute all turn/approval/resume/stream use cases over `MockPiProvider` | PASS |
| REQ-07 | `zuraffa_agent` / `zuraffa_agent.dart` | Approval Gate & Outcome Union | `ApprovalRequest`, `ApprovalOutcome` (+6 leaves), `ApprovalGate` | Granted, denied, expired, aborted, missing port, and durable-unavailable outcomes | PASS |
| REQ-08 | `zuraffa_agent` / `zuraffa_agent.dart` | Artifact Routing | `AgentArtifactRef`, `ArtifactRoutingOutcome` (+3 leaves), `ArtifactRouter` | Inline vs ref routing threshold + missing artifact port fallback | PASS |
| REQ-09 | `zuraffa_agent` / `zuraffa_agent.dart` | Extension Seam | `AgentExtensionHooks`, `ExtensionBootstrap`, `ZuraffaExtension` | Compose hooks deterministically without mutating `pi` internals | PASS |
| REQ-10 | `zuraffa_agent` / `zuraffa_agent.dart` | Governance, Redaction & Policy | `AgentAuditRecord`, `AgentEvaluationReport`, `GovernancePolicy`, `RedactionRule`, `RiskTier`, `PolicyResolver`, `GovernanceExtension` | Allow/confirm/admin/deny decisions, redaction rules, audit record emission | PASS |
| REQ-11 | `zuraffa_agent` / `zuraffa_agent.dart` | MCP Adapter Seam | `McpTool`, `McpCallResult`, `McpDelegate`, `McpUnavailableException`, `InMemoryMcpDelegate`, `McpAdapter` | Register/call MCP tools offline + typed `McpUnavailableException` | PASS |
| REQ-12 | `zuraffa_agent` / `zuraffa_agent.dart` | Eval Adapter Seam | `EvalSuite`, `EvalCaseResult`, `EvalRunResult`, `EvalDelegate`, `EvalUnavailableException`, `CassetteException`, `InMemoryEvalDelegate`, `EvalAdapter` | Run eval suite offline + typed unavailable/cassette exceptions | PASS |
| REQ-13 | `zuraffa_agent` / `zuraffa_agent.dart` | Observability, X-Ray & Secret Scrubber | `AuditRecorder`, `AgentXray`, `agentXrayRetention`, `agentXrayEventRetention`, `agentXrayMarker`, `agentXrayExtensionNamespace`, `agentXrayRequestParam`, `registerAgentXrayExtensions`, `handleAgentXrayExtension`, `SecretScrubberError`, `SecretScrubber` | Event/audit capture, X-Ray request handling, secret scrubbing & error handling | PASS |
| REQ-14 | `zuraffa_agent` / `zuraffa_agent.dart` | `pi` Bridge, Wire Tools & Projector | All 22 `pi_bridge` symbols | Session sync, builtin tool wire bridge, cost estimation, projector, deadline scheduler | PASS |
| REQ-15 | `zuraffa_agent` / `zuraffa_agent.dart` | Provider Resilience & Retry | `LlmHttpStatusError`, `LlmProviderError`, `ResilientProviderDispatcher`, `llmFailureChain`, `classifyLlmFailure`, `ProviderBackoffPolicy`, `isTransientProviderFailure`, `retryingLoopStreamFn` | Classify 429/5xx/4xx errors, retry transient failures with backoff, stop on fatal | PASS |
| REQ-16 | `zuraffa_agent` / `zuraffa_agent.dart` | Core Runtime, `ZuraffaAgent` & Isolate Protocol | 29 `runtime` symbols (factory, market, agent, isolate host/worker/commands/events, supervisor, patch decoders) | Open `ZuraffaAgent` offline, command/event round-trip, patch decoders, lifecycle states | PASS |
| REQ-17 | `zuraffa_agent` / `zuraffa_agent.dart` | Daemon Server/Client & Session Lock | `AgentDaemonServer`, `AgentDaemonClient`, `ZfaAgentExitCodes`, `AgentDaemonException`, `AgentDaemonEntity`, `AgentDaemonFrameException`, `AgentDaemonLineSplitter`, `agentDaemonProtocolVersion`, `AgentSessionLockException`, `AgentSessionLock` | Loopback serve/attach (`127.0.0.1:0`), protocol drift check, line splitter, lock conflict | PASS |
| REQ-18 | `zuraffa_agent` / `zuraffa_agent.dart` | Legacy Session Migration (v7 → pi tree) | All 11 `migration` symbols | Idempotent migration in temp dir, torn tail report, `ZfaStore` projection | PASS |
| REQ-19 | `zuraffa_agent` / `testing.dart` | Testing Barrel (`MockPiProvider`, Scenarios & X-Ray Client) | All 21 `testing.dart` primary symbols (5 companion parents / 15 companions) | Scripted thinking/text/toolCall/corruptToolCall/crash turns, scenario codecs, `XrayTestClient` | PASS |
| REQ-20 | `zuraffa_agent` / CLI `zrf` (`bin/zfa_agent.dart`) | CLI Subprocess Verification | `zrf` (`run`, `serve`, `attach`, `version`, `--version`, `help`, `--help`) | Exit codes `0`, `1`, `2`, flags/env validation, non-loopback rejection | PASS |
| REQ-21 | `zuraffa_agent_platform_interface` / both barrels | Platform Interface & Conformance Testing | `ZfaAgentChannelInvoke`, `ZuraffaAgentMethodChannelPlatform`, `ZuraffaAgentPlatformPort`, `UnimplementedZuraffaAgentPlatform`, `zuraffaAgentPlatformRegistry`, `validateSecureStoreKey`, `AgentPlatformFake`, `ZuraffaAgentPlatformConformanceSubject` | Fake channel invoke, key validation, registry, conformance suite green | PASS |
| REQ-22 | `zuraffa_agent_{android,ios,macos}` / all 3 barrels | Federated OS Implementations (Offline) | `ZuraffaAgentAndroid`, `ZuraffaAgentIos`, `ZuraffaAgentMacos` | Register + pass conformance suite via fake method channel in each Flutter plugin | PASS |

### REQ-01: DI Registration, Package Module & `AgentPortRegistry`

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `registerZuraffaAgentPackage`, `ZuraffaAgentPackageModule`, `AgentPortRegistry`
- **Scenario to Implement**: Bundle all 7 `InMemoryAgent*Port` adapters in `AgentPortRegistry`, register the runtime via both `registerZuraffaAgentPackage` and `ZuraffaAgentPackageModule`, and resolve registered services offline.
- **Assertions Required**:
  - `AgentPortRegistry` exposes all 7 non-null host ports.
  - `registerZuraffaAgentPackage` and `ZuraffaAgentPackageModule` complete cleanly without touching Flutter or network.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe double-registration behavior and ensure pure-Dart resolution requires no `zuraffa` Layer-3 runtime dependency.

### REQ-02: Host Injection Ports & In-Memory Adapters (`ports`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentApprovalRequest`, `ApprovalDecision`, `AgentApprovalPort`, `InMemoryAgentApprovalPort`, `AgentArtifactPort`, `InMemoryAgentArtifactPort`, `AgentCredentialPort`, `InMemoryAgentCredentialPort`, `AgentHttpRequest`, `AgentHttpResponse`, `AgentEgressPort`, `InMemoryAgentEgressPort`, `AgentLifecyclePort`, `InMemoryAgentLifecyclePort`, `AgentStoragePort`, `InMemoryAgentStoragePort`, `AgentSpan`, `AgentTelemetryEvent`, `AgentTelemetryPort`, `InMemoryAgentTelemetryPort`
- **Scenario to Implement**: Exercise every single one of the 7 `InMemory*` adapters (approval request/decision, artifact write/read, credential store/lookup/delete, egress HTTP mock request/response, lifecycle hooks, storage get/put/delete, telemetry span/event emission).
- **Assertions Required**:
  - Each adapter satisfies its port contract deterministically in memory.
  - Credential lookup never leaks secrets in `toString()` / telemetry events.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify missing key/artifact lookups return null or typed failure rather than throwing raw `StateError`.

### REQ-03: Domain Config, `AgentRunPhase`, Failure & Durable Records

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentArtifactDescriptor`, `AgentRuntimeConfig`, `AgentRunPhase`, `AgentRunPhaseIdle`, `AgentRunPhaseThinking`, `AgentRunPhaseStreaming`, `AgentRunPhaseExecutingTool`, `AgentRunPhaseAwaitingApproval`, `AgentRunPhaseCompacting`, `AgentRunPhaseFailed`, `AgentRunFailure`, `AgentSessionDocument`, `AgentRunPhaseWireCodecs`, `AgentRunPhaseWhenE`, `AgentRunPhaseIdleMorphing`, `AgentRunPhaseThinkingMorphing`, `AgentRunPhaseStreamingMorphing`, `AgentRunPhaseExecutingToolMorphing`, `AgentRunPhaseAwaitingApprovalMorphing`, `AgentRunPhaseCompactingMorphing`, `AgentRunPhaseFailedMorphing`, `AgentTurnRecordKey`, `AgentTurnRecord`, `AgentTurnRecordKeyField`, `ToolExecutionRecordKey`, `ToolExecutionRecord`, `ToolExecutionRecordKeyField`
- **Scenario to Implement**: Build `AgentRuntimeConfig.fromTrusted(...)`, `AgentArtifactDescriptor`, `AgentRunFailure`, `AgentSessionDocument`, `AgentTurnRecord`, and `ToolExecutionRecord`; round-trip every `AgentRunPhase` leaf through `AgentRunPhaseWireCodecs`, `AgentRunPhaseWhenE`, and all 7 `*Morphing` companions; store/read all 3 durable entities in a `ZfaStore`.
- **Assertions Required**:
  - All 7 `AgentRunPhase` leaves round-trip cleanly through wire codecs and exhaustive `when`.
  - `AgentSessionDocument`, `AgentTurnRecord`, and `ToolExecutionRecord` round-trip via `toWire()`/`fromWire()` and persist with typed `Key`/`KeyField`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe nullable `copyWith` clearing on `AgentRuntimeConfig.systemPrompt` and `AgentSessionDocument` optional metadata.

### REQ-04: Policies, Instructions, Skills & Maintenance Use Cases

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `ToolApprovalPolicy`, `ToolApprovalAuto`, `ToolApprovalAsk`, `ToolApprovalDeny`, `ToolApprovalPolicyWireCodecs`, `ToolApprovalPolicyWhenE`, `ToolApprovalAutoMorphing`, `ToolApprovalAskMorphing`, `ToolApprovalDenyMorphing`, `CompactionPolicy`, `CompactionDisabled`, `CompactionThreshold`, `CompactionSummarize`, `CompactionPolicyWireCodecs`, `CompactionPolicyWhenE`, `CompactionDisabledMorphing`, `CompactionThresholdMorphing`, `CompactionSummarizeMorphing`, `AgentInstructionsFile`, `AgentSkillsCatalog`, `CompactSessionUseCase`, `BranchSessionUseCase`, `LoadAgentSkillsUseCase`
- **Scenario to Implement**: Round-trip every `ToolApprovalPolicy` and `CompactionPolicy` leaf via `*WireCodecs`, `*WhenE`, and `*Morphing`. Create temp `AGENTS.md` and `SKILL.md` files, discover them with `LoadAgentSkillsUseCase` producing `AgentInstructionsFile` and `AgentSkillsCatalog`, and execute `CompactSessionUseCase` and `BranchSessionUseCase` offline over a synthetic pi session tree.
- **Assertions Required**:
  - All 3 `ToolApprovalPolicy` and 3 `CompactionPolicy` leaves survive wire round-trip.
  - `LoadAgentSkillsUseCase` discovers temp instruction/skill files cleanly; compact/branch use cases update session state deterministically.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `LoadAgentSkillsUseCase` skips malformed frontmatter cleanly without crashing.

### REQ-05: Domain Intents & Wire Codecs

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentContextThreshold`, `AgentUiPatch`, `CaptureDomSnapshotIntent`, `AgentContextThresholdWireCodecs`, `AgentUiPatchWireCodecs`, `CaptureDomSnapshotIntentWireCodecs`, `AgentSessionIntent`, `StartSessionIntent`, `ResumeSessionIntent`, `BranchSessionIntent`, `AgentSessionIntentWireCodecs`, `AgentTurnIntent`, `PromptAgentIntent`, `SteerAgentIntent`, `FollowUpAgentIntent`, `AbortTurnIntent`, `AgentTurnIntentWireCodecs`, `ContextMaintenanceIntent`, `CompactSessionIntent`, `LoadAgentSkillsIntent`, `ContextMaintenanceIntentWireCodecs`, `ToolApprovalIntent`, `ApproveToolIntent`, `RejectToolIntent`, `ToolApprovalIntentWireCodecs`
- **Scenario to Implement**: Construct every single intent and value type above and round-trip each through its `*WireCodecs` companion, verifying discriminator preservation and rejection of unknown discriminators.
- **Assertions Required**:
  - All 15 intent/value types round-trip with value equality.
  - Unknown wire discriminator throws/returns a typed boundary error rather than a null/silent fallback.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Check whether `AgentUiPatch` clears optional fields accurately across wire round-trip.

### REQ-06: Turn, Approval, Resume & Stream Use Cases

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `TurnUseCase`, `PromptAgentUseCase`, `SteerAgentUseCase`, `FollowUpAgentUseCase`, `AbortTurnUseCase`, `ApproveToolUseCase`, `RejectToolUseCase`, `ResumeSessionUseCase`, `ResumeSessionDurableUseCase`, `registerResumeSessionDurableDurableTask`, `StreamAgentEventsUseCase`
- **Scenario to Implement**: Wire all use cases against an offline `MockPiProvider` session and execute prompt → steer → follow-up → approve/reject tool → abort → stream events → resume session → register & run `ResumeSessionDurableUseCase` via `registerResumeSessionDurableDurableTask`.
- **Assertions Required**:
  - All 10 use cases + durable task registration succeed offline under `ZfaContext`.
  - `StreamAgentEventsUseCase` emits ordered events and closes cleanly on cancel.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `registerResumeSessionDurableDurableTask` is safe to invoke once and does not silently overwrite existing tasks.

### REQ-07: Approval Gate & Outcome Union (`approvals`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `ApprovalRequest`, `ApprovalOutcome`, `ApprovalGranted`, `ApprovalDenied`, `ApprovalExpired`, `ApprovalAborted`, `MissingApprovalPort`, `DurableUnavailable`, `ApprovalGate`
- **Scenario to Implement**: Drive `ApprovalGate` across all 6 `ApprovalOutcome` branches (`ApprovalGranted`, `ApprovalDenied`, `ApprovalExpired`, `ApprovalAborted`, `MissingApprovalPort`, `DurableUnavailable`) using `ApprovalRequest` and scripted/missing approval ports.
- **Assertions Required**:
  - Exhaustive switch handles all 6 sealed `ApprovalOutcome` subtypes with distinct semantics.
  - Missing approval port yields `MissingApprovalPort` rather than silently granting permission.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Confirm `ApprovalGate` fails closed (never auto-grants) when durable storage is unavailable or signal aborts.

### REQ-08: Artifact Router (`artifacts`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentArtifactRef`, `ArtifactRoutingOutcome`, `InlineArtifact`, `ArtifactRefOutcome`, `MissingArtifactPortOutcome`, `ArtifactRouter`
- **Scenario to Implement**: Route a small payload (`InlineArtifact`), a large payload exceeding the inline threshold with a configured `InMemoryAgentArtifactPort` (`ArtifactRefOutcome` carrying `AgentArtifactRef`), and a large payload with no artifact port (`MissingArtifactPortOutcome`) through `ArtifactRouter`.
- **Assertions Required**:
  - All 3 `ArtifactRoutingOutcome` variants are reached and assert payload integrity.
  - Large payloads are never silently truncated when the artifact port is absent.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe exact inline byte-threshold boundary (limit vs limit + 1 byte).

### REQ-09: Single Extension Seam (`extensions`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentExtensionHooks`, `ExtensionBootstrap`, `ZuraffaExtension`
- **Scenario to Implement**: Define two `ZuraffaExtension` instances, compose them via `ExtensionBootstrap` into `AgentExtensionHooks`, and invoke the composed hooks offline verifying execution order and short-circuit/block behavior.
- **Assertions Required**:
  - Extensions compose deterministically in registration order.
  - Duplicate extension IDs are handled explicitly without silent clobbering.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify a blocking hook prevents downstream hooks/tools from executing.

### REQ-10: Governance Policy, Redaction & Audit (`governance`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentAuditRecord`, `AgentEvaluationReport`, `GovernancePolicy`, `RedactionRule`, `RiskTier`, `PolicyResolver`, `GovernanceExtension`
- **Scenario to Implement**: Configure a `GovernancePolicy` with `RedactionRule` entries and tool tiers across every `RiskTier`, evaluate decisions through `PolicyResolver`, install `GovernanceExtension` into the extension seam, and inspect emitted `AgentAuditRecord` and `AgentEvaluationReport` (plus Zorphy companions).
- **Assertions Required**:
  - Low-risk allowed, confirm/admin tiers gated behind approval, denied tools blocked.
  - `RedactionRule` scrubs secrets from audit records; wire codecs round-trip `AgentAuditRecord`, `AgentEvaluationReport`, `GovernancePolicy`, and `RedactionRule`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Confirm unknown tool names fail closed under `PolicyResolver` rather than defaulting to auto-allow.

### REQ-11: MCP Adapter Seam (`mcp`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `McpTool`, `McpCallResult`, `McpDelegate`, `McpUnavailableException`, `InMemoryMcpDelegate`, `McpAdapter`
- **Scenario to Implement**: Mount `McpAdapter` over `InMemoryMcpDelegate` registered with a synthetic `McpTool`, invoke the tool asserting `McpCallResult`, then call without a delegate/tool verifying `McpUnavailableException`.
- **Assertions Required**:
  - `McpAdapter` discovers and executes `McpTool` offline.
  - Missing delegate or unknown tool raises typed `McpUnavailableException`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Ensure `McpDelegate` custom errors do not bypass error taxonomy silently.

### REQ-12: Eval Adapter Seam (`eval`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `EvalSuite`, `EvalCaseResult`, `EvalRunResult`, `EvalDelegate`, `EvalUnavailableException`, `CassetteException`, `InMemoryEvalDelegate`, `EvalAdapter`
- **Scenario to Implement**: Run an `EvalSuite` via `EvalAdapter` over `InMemoryEvalDelegate`, inspect `EvalRunResult` and `EvalCaseResult`, and trigger both `EvalUnavailableException` and `CassetteException` paths deterministically.
- **Assertions Required**:
  - `EvalRunResult` aggregates passing/failing `EvalCaseResult` counts accurately.
  - Missing delegate and corrupt cassette produce typed `EvalUnavailableException` / `CassetteException`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe empty `EvalSuite` execution behavior.

### REQ-13: Observability, Agent X-Ray & Secret Scrubber (`observability`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AuditRecorder`, `AgentXray`, `agentXrayRetention`, `agentXrayEventRetention`, `agentXrayMarker`, `agentXrayExtensionNamespace`, `agentXrayRequestParam`, `registerAgentXrayExtensions`, `handleAgentXrayExtension`, `SecretScrubberError`, `SecretScrubber`
- **Scenario to Implement**: Record audit entries with `AuditRecorder`, capture events in `AgentXray` exercising `agentXrayRetention` and `agentXrayEventRetention` caps, register/handle extension requests via `registerAgentXrayExtensions` and `handleAgentXrayExtension` using `agentXrayMarker`, `agentXrayExtensionNamespace`, and `agentXrayRequestParam`, and scrub secret patterns via `SecretScrubber` (also triggering `SecretScrubberError`).
- **Assertions Required**:
  - Retention limits bound stored records/events deterministically.
  - `SecretScrubber` redacts secrets and surfaces `SecretScrubberError` on invalid/unscrubbable rule configurations.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe nested maps/lists and regex ReDoS-safe patterns in `SecretScrubber`.

### REQ-14: `pi` Bridge, Wire Tools, Projector & Deadline Scheduler (`pi_bridge`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `PiRuntimeAdapter`, `DefaultPiRuntimeAdapter`, `PiSessionSync`, `PiBuiltinIntent`, `PiBuiltinExecutor`, `BuiltinPiUseCaseTools`, `PiToolWireBridge`, `PiToolWireDetails`, `ToolCallArguments`, `PiWireTool`, `UnknownPiToolException`, `PiToolRegistry`, `PiProjectorCancel`, `PiProjectorScheduler`, `PiCostEstimator`, `PiEventPatchProjector`, `PiUsageCost`, `PiDeadlineHandle`, `PiDeadlineScheduler`, `TimerPiDeadlineScheduler`, `PiContextAdapter`, `piContextMessageRetention`
- **Scenario to Implement**: Construct `DefaultPiRuntimeAdapter` (as `PiRuntimeAdapter`), project a temp JSONL tree with `PiSessionSync`, build `BuiltinPiUseCaseTools` (`PiBuiltinIntent`, `PiBuiltinExecutor`) wired through `PiToolWireBridge` (`PiToolWireDetails`, `ToolCallArguments`, `PiWireTool`) and `PiToolRegistry` (triggering `UnknownPiToolException`), run `PiEventPatchProjector` with a custom `PiProjectorScheduler`/`PiProjectorCancel`, compute `PiUsageCost` with `PiCostEstimator`, exercise `TimerPiDeadlineScheduler` (`PiDeadlineScheduler`, `PiDeadlineHandle`), and adapt messages via `PiContextAdapter` respecting `piContextMessageRetention`.
- **Assertions Required**:
  - Builtin tool bridge validates arguments, invokes handler, and returns typed wire details.
  - Unknown tool throws `UnknownPiToolException`.
  - Cost estimator, patch projector, context retention, and deadline cancel all behave deterministically.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `PiContextAdapter` keeps tool-call/tool-result pairs balanced when trimming to `piContextMessageRetention`.

### REQ-15: Provider Resilience & Progressive Backoff (`resilience`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `LlmHttpStatusError`, `LlmProviderError`, `ResilientProviderDispatcher`, `llmFailureChain`, `classifyLlmFailure`, `ProviderBackoffPolicy`, `isTransientProviderFailure`, `retryingLoopStreamFn`
- **Scenario to Implement**: Feed synthetic 429, 503, timeout, and 401/400 `LlmHttpStatusError` / `LlmProviderError` values through `classifyLlmFailure`, `llmFailureChain`, and `isTransientProviderFailure`. Wrap a scripted failing-then-succeeding stream in `retryingLoopStreamFn` and `ResilientProviderDispatcher` using a fast zero-jitter `ProviderBackoffPolicy`.
- **Assertions Required**:
  - 429/503 are classified transient and retried until success or cap; 401/400 fail immediately.
  - `llmFailureChain` converts errors into typed `AppFailure` values without raw exception leakage.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify max-retry exhaustion preserves the original HTTP status code and failure classification.

### REQ-16: Core Runtime, `ZuraffaAgent` & Isolate Protocol (`runtime` part 1)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentRuntimeFactory`, `ZfaContextMarket`, `effectiveTurnContext`, `kAgentCompactionThresholdRatio`, `registerDefaultAgentReactions`, `ZuraffaAgent`, `AgentIsolateSpawner`, `AgentIsolateHost`, `AgentIsolateWorker`, `AgentIsolateCommand`, `AgentPromptCommand`, `AgentSteerCommand`, `AgentFollowUpCommand`, `AgentAbortCommand`, `AgentShutdownCommand`, `AgentPatchAck`, `AgentIsolateEvent`, `AgentIsolateReady`, `AgentRunStarted`, `AgentRunCompleted`, `AgentRunFailed`, `AgentRunAborted`, `AgentCommandFailed`, `AgentWorkerStopped`, `AgentIsolateBootstrap`, `decodeAgentSessionPatch`, `decodeToolExecutionPatch`, `AgentSupervisorRunner`, `ZfaAppLifecycleState`
- **Scenario to Implement**: Open `ZuraffaAgent` via `AgentRuntimeFactory` with `ZfaContextMarket`, `effectiveTurnContext`, `kAgentCompactionThresholdRatio`, and `registerDefaultAgentReactions`. Round-trip every `AgentIsolateCommand` (5 subtypes), `AgentPatchAck`, and `AgentIsolateEvent` (7 subtypes), exercise `AgentIsolateBootstrap` / `AgentIsolateHost` / `AgentIsolateWorker` / `AgentIsolateSpawner` offline (in-process or spawned fake worker), run `decodeAgentSessionPatch` / `decodeToolExecutionPatch`, and notify `AgentSupervisorRunner` of `ZfaAppLifecycleState` transitions.
- **Assertions Required**:
  - `ZuraffaAgent.open()` returns a `pi` `Conversation` offline.
  - Every command/event subtype round-trips cleanly and patch decoders reject malformed patches with typed failures.
  - `AgentSupervisorRunner` handles all `ZfaAppLifecycleState` values gracefully.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `AgentIsolateHost` cleans up spawned worker cleanly on shutdown without hanging the Dart VM.

### REQ-17: Daemon Server/Client & Session Lock (`runtime` part 2)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `AgentDaemonServer`, `AgentDaemonClient`, `ZfaAgentExitCodes`, `AgentDaemonException`, `AgentDaemonEntity`, `AgentDaemonFrameException`, `AgentDaemonLineSplitter`, `agentDaemonProtocolVersion`, `AgentSessionLockException`, `AgentSessionLock`
- **Scenario to Implement**: Acquire `AgentSessionLock` in a temp directory, trigger `AgentSessionLockException` from a competing acquire, start `AgentDaemonServer` bound to `127.0.0.1:0` with a synthetic token over a `MockPiProvider`-backed `Agent`, attach `AgentDaemonClient` for both `AgentDaemonEntity` values (`session`/`tool`), test protocol-mismatch `AgentDaemonException` (`agentDaemonProtocolVersion + 1`), feed fragmented/malformed chunks to `AgentDaemonLineSplitter` (`AgentDaemonFrameException`), verify `ZfaAgentExitCodes` constants, and shut down cleanly.
- **Assertions Required**:
  - Server binds ephemeral loopback port, accepts matching token/protocol, rejects bad token or mismatched protocol with typed `AgentDaemonException`.
  - `AgentSessionLock` prevents concurrent owners and releases cleanly on exit.
  - `AgentDaemonLineSplitter` handles split UTF-8/JSONL frames and rejects oversized/corrupt frames with `AgentDaemonFrameException`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Ensure server shuts down immediately with zero dangling sockets on `stop()`.

### REQ-18: Legacy v7 → `pi` Tree Migration (`migration`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/zuraffa_agent.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`, `example/migration_v7_to_v1.dart`
- **Public Surface Covered**: `LegacySessionSchemaException`, `LegacySessionFile`, `LegacySessionMapping`, `LegacySessionCodec`, `legacySessionSchemaVersion`, `piSessionProjectionVersion`, `migrationMarkerType`, `LegacySessionMigrationReport`, `SessionFileRename`, `LegacySessionMigrator`, `projectMigratedSession`
- **Scenario to Implement**: Write a synthetic v7 JSONL fixture (and a torn-tail fixture + invalid-schema fixture) to a temp dir. Run `LegacySessionMigrator` twice (proving idempotency), inspect `LegacySessionMigrationReport`, `SessionFileRename`, `legacySessionSchemaVersion`, `piSessionProjectionVersion`, and `migrationMarkerType`, decode via `LegacySessionCodec` (`LegacySessionFile`, `LegacySessionMapping`), assert `LegacySessionSchemaException` on bad input, and project into `ZfaStore` via `projectMigratedSession`.
- **Assertions Required**:
  - First run migrates entries; second run sets `alreadyMigrated == true` (no-op).
  - Torn tail reports `tearLineNumber`/`tearReason`; bad schema throws `LegacySessionSchemaException`.
  - `projectMigratedSession` converges identically across repeated projections.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify existing `example/migration_v7_to_v1.dart` continues to compile and pass against a temp fixture.

### REQ-19: Testing Barrel (`MockPiProvider`, Scenarios & `XrayTestClient`)

- **Package & Barrel(s)**: `zuraffa_agent` — `package:zuraffa_agent/testing.dart`
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: `MockChunk`, `MockThinking`, `MockText`, `MockToolCall`, `MockCorruptToolCall`, `MockTurn`, `MockRequest`, `MockPiCrash`, `MockPiProvider`, `MockScenarioPolicy`, `NominalScenario`, `FailingScenario`, `CorruptBoundaryScenario`, `CrashAfterScenario`, `MockScenarioPolicyWireCodecs`, `MockScenarioPolicyWhenE`, `NominalScenarioMorphing`, `FailingScenarioMorphing`, `CorruptBoundaryScenarioMorphing`, `CrashAfterScenarioMorphing`, `XrayTestClient`
- **Scenario to Implement**: Configure `MockPiProvider` with `MockTurn` entries covering `MockThinking`, `MockText`, `MockToolCall`, `MockCorruptToolCall` (`MockChunk`), inspect captured `MockRequest`s, trigger `MockPiCrash` under `CrashAfterScenario`, round-trip all 4 `MockScenarioPolicy` leaves (`NominalScenario`, `FailingScenario`, `CorruptBoundaryScenario`, `CrashAfterScenario`) via `*WireCodecs`, `*WhenE`, and `*Morphing`, and query an `AgentXray` instance through `XrayTestClient`.
- **Assertions Required**:
  - `MockPiProvider` replays scripted chunks deterministically and records every `MockRequest`.
  - All 4 `MockScenarioPolicy` variants round-trip through wire codecs and behave distinctly.
  - `XrayTestClient` reads recorded events cleanly offline.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `testing.dart` imports cleanly alongside `zuraffa_agent.dart` with zero symbol collisions.

### REQ-20: `zrf` CLI Subprocess Verification (`bin/zfa_agent.dart`)

- **Package & Barrel(s)**: `zuraffa_agent` — executable `zrf` (`bin/zfa_agent.dart`)
- **Target Example File(s)**: `example/bin/zuraffa_agent_example.dart`
- **Public Surface Covered**: CLI executable `zrf` (`bin/zfa_agent.dart`), subcommands `run`, `serve`, `attach`, `version`, `--version`, `help`, `--help`
- **Scenario to Implement**: Spawn `dart run ../bin/zfa_agent.dart` (from `example/`) as a real subprocess in a temp working directory for: `--help` (exit 0), `help` (exit 0), `--version` (exit 0, reports `zrf 8.0.0-dev.66`), `version` (exit 0), unknown command (exit 2), `run` missing `--prompt` (exit 2), `run --prompt "hi"` missing `ZFA_AGENT_MODEL_ID` (exit 2), invalid `ZFA_AGENT_CONTEXT_WINDOW=abc` (exit 2), invalid `ZFA_AGENT_SUPPORTS_VISION=maybe` (exit 2), `serve` missing token (exit 2), `serve --host 0.0.0.0 --token x` without `--allow-remote` (exit 2), `attach --port 1 --token x` unreachable (exit 1).
- **Assertions Required**:
  - Every subprocess exits with the exact protocol code from `ZfaAgentExitCodes` (`0`, `1`, `2`).
  - `--version` matches `pubspec.yaml` version (`8.0.0-dev.66`) — zero stale hardcoded constant.
  - No command hangs waiting on stdin or network.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe whether `resolveZfaAgentVersion()` returns `'unknown'` when invoked from `example/` instead of repo root.

### REQ-21: `zuraffa_agent_platform_interface` & Conformance Suite

- **Package & Barrel(s)**: `zuraffa_agent_platform_interface` — `package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart` and `package:zuraffa_agent_platform_interface/testing.dart`
- **Target Example File(s)**: `packages/zuraffa_agent_platform_interface/example/bin/zuraffa_agent_platform_interface_example.dart`
- **Public Surface Covered**: `ZfaAgentChannelInvoke`, `ZuraffaAgentMethodChannelPlatform`, `ZuraffaAgentPlatformPort`, `UnimplementedZuraffaAgentPlatform`, `zuraffaAgentPlatformRegistry`, `validateSecureStoreKey`, `AgentPlatformFake`, `ZuraffaAgentPlatformConformanceSubject`
- **Scenario to Implement**: Test `UnimplementedZuraffaAgentPlatform` raises `UnimplementedError`/typed failure, validate legal/illegal keys with `validateSecureStoreKey`, exercise `ZuraffaAgentMethodChannelPlatform` over a fake `ZfaAgentChannelInvoke`, register/restore via `zuraffaAgentPlatformRegistry`, and run `AgentPlatformFake` through `ZuraffaAgentPlatformConformanceSubject` (imported from `testing.dart`).
- **Assertions Required**:
  - `validateSecureStoreKey` accepts valid keys and rejects empty/traversal/illegal-char keys.
  - `AgentPlatformFake` satisfies all conformance checks in `ZuraffaAgentPlatformConformanceSubject`.
  - Both barrels import cleanly without conflicts.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `zuraffaAgentPlatformRegistry` resets cleanly after each check so sibling tests cannot leak state.

### REQ-22: Federated Platform Packages (Android, iOS, macOS)

- **Package & Barrel(s)**:
  - `zuraffa_agent_android` — `package:zuraffa_agent_android/zuraffa_agent_android.dart`
  - `zuraffa_agent_ios` — `package:zuraffa_agent_ios/zuraffa_agent_ios.dart`
  - `zuraffa_agent_macos` — `package:zuraffa_agent_macos/zuraffa_agent_macos.dart`
- **Target Example File(s)**:
  - `packages/zuraffa_agent_android/example/test/example_verification_test.dart`
  - `packages/zuraffa_agent_ios/example/test/example_verification_test.dart`
  - `packages/zuraffa_agent_macos/example/test/example_verification_test.dart`
- **Public Surface Covered**: `ZuraffaAgentAndroid`, `ZuraffaAgentIos`, `ZuraffaAgentMacos`
- **Scenario to Implement**: In each platform plugin's `example/test/example_verification_test.dart`, bind a fake `TestDefaultBinaryMessengerBinding` MethodChannel handler simulating native filesDir/Keystore/Keychain responses, call `registerWith()` (and direct construction), and verify each implementation satisfies `ZuraffaAgentPlatformConformanceSubject` offline.
- **Assertions Required**:
  - Each plugin registers itself into `zuraffaAgentPlatformRegistry` cleanly.
  - All platform operations dispatch expected channel methods and pass conformance assertions offline.
  - Simulated `PlatformException` errors map cleanly to typed failures.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify Flutter endorsement warning documented in root `README.md` (pure-Dart root cannot depend on Flutter OS packages) does not break `flutter pub get` inside each plugin's `example/`.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_agent` | `zuraffa_agent.dart` | 404 | 239 | 165 (44) | `REQ-01..REQ-18`, `REQ-20` | `0` |
| `zuraffa_agent` | `testing.dart` | 36 | 21 | 15 (5) | `REQ-19` | `0` |
| `zuraffa_agent_platform_interface` | `zuraffa_agent_platform_interface.dart` | 8 | 8 | 0 (0) | `REQ-21` | `0` |
| `zuraffa_agent_platform_interface` | `testing.dart` | 2 | 2 | 0 (0) | `REQ-21` | `0` |
| `zuraffa_agent_android` | `zuraffa_agent_android.dart` | 1 | 1 | 0 (0) | `REQ-22` | `0` |
| `zuraffa_agent_ios` | `zuraffa_agent_ios.dart` | 1 | 1 | 0 (0) | `REQ-22` | `0` |
| `zuraffa_agent_macos` | `zuraffa_agent_macos.dart` | 1 | 1 | 0 (0) | `REQ-22` | `0` |

Group-level accounting for `zuraffa_agent.dart` (239 primary symbols):
- `approvals` (9): `REQ-07`
- `artifacts` (6): `REQ-08`
- `config` (1): `REQ-01`
- `di` (1): `REQ-01`
- `domain` (86): `REQ-03` (27), `REQ-04` (23), `REQ-05` (25), `REQ-06` (11)
- `eval` (8): `REQ-12`
- `extensions` (3): `REQ-09`
- `governance` (7): `REQ-10`
- `mcp` (6): `REQ-11`
- `migration` (11): `REQ-18`
- `module` (1): `REQ-01`
- `observability` (11): `REQ-13`
- `pi_bridge` (22): `REQ-14`
- `ports` (20): `REQ-02`
- `resilience` (8): `REQ-15`
- `runtime` (39): `REQ-16` (29), `REQ-17` (10)

*(Private non-publishable packages `zuraffa_agent_federated`, `zuraffa_agent_verification`, and `zuraffa_agent_workspace` are excluded from the publishable pub.dev table above. `AgentPlatformFake` and `ZuraffaAgentPlatformConformanceSubject` appear in both `zuraffa_agent_platform_interface` barrels, giving 8 unique primary symbols across 10 barrel entries. CLI executable `zrf` (`bin/zfa_agent.dart`) is covered by `REQ-20`.)*

## 6. Gap & Workaround Log

Appended in real time by `package-example-build` whenever a real package or ecosystem misfire is discovered and filed via `/oracle-create-issue`.

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
| REQ-20 | dart-lang/sdk (dartdev) | `dart run zrf` (repo root) and `dart run zuraffa_agent:zrf` (from `example/`) do not resolve the pubspec `executables: {zrf: zfa_agent}` mapping on Dart 3.14 — dartdev looks for `bin/<name>.dart` (`Could not find bin/zrf.dart in package zuraffa_agent`) | not filed (upstream Dart tooling; flagged in the PR for a maintainer decision) | REQ-20 spawns `dart run ../bin/zfa_agent.dart` by path (the documented harness command) and asserts the mapping plus the `--version` banner; documented in `example/README.md` |
| REQ-03 | arrrrny/zorphy | Composite `<Entity>Key` is a record (`({String sessionId, int turnIndex})`) and `entity.principalKey` returns it, but `zuraffa_core`'s `ZfaStore.read` keys composites by the components `Map` (`encodeKey`), so `store.read(desc, entity.principalKey)` throws `BoundaryViolationFailure(code: key.unsupported)` | [#1392](https://github.com/arrrrny/zorphy/issues/1392) | Example addresses the store by the components map and `descriptor.zfaPrincipalKeyOf(entity)`; the typed key is exercised through `XFields.key.equals(...)`. Record: `.workarounds/composite-principal-key-record/workaround.md` |
