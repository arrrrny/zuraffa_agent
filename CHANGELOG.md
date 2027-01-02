## 8.0.0-dev.82 - 2027-01-02

- Lockstep 8.0.0-dev.82 release: `zorphy`/`zorphy_annotation ^5.0.1`, `zuraffa_core ^8.0.0-dev.82`, `zuraffa_ci ^1.5.16`, `zuraffa_mutation_gate ^0.20.7`, `zuraffa_mutation_test ^2.0.13`, Dart `^3.14.0`.

## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.59 - 2026-12-22

dev.59 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

### Changed
- Mono-version alignment to 8.0.0-dev.58: fleet deps and mutation toolchain floors move together.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.51 - 2026-12-20

8.0.0-dev.51: tool-name registry wiring, CLI version read from pubspec, and the pi-wrapper architecture guide

- **`AgentRuntimeConfig.toolNames` now reaches pi's tool registry** (issue
  #312): `PiToolRegistry` is the host-contributed catalog those names resolve
  against, `PiToolWireBridge.toPiTools()` adapts the mounted wire tools into
  pi `AgentTool`s, and `DefaultPiRuntimeAdapter` installs exactly the resolved
  set into `Conversation.create(tools:)`. An unknown name fails the open with
  `UnknownPiToolException` naming the unknown names and the known catalog
  instead of yielding a tool-less agent; the empty registry is the default.
  `docs/pi-wrapper-architecture.md` §3 documents where tools come from.

- **CLI version from pubspec** (issue #310): `zrf version`, `--version` and
  `--help` report the version read from the package's own `pubspec.yaml`
  instead of the hand-copied `zfaAgentVersion` constant, which had drifted to
  `8.0.0-dev.5` while the package was `8.0.0-dev.49`; the CLI test now asserts
  the output equals the pubspec version instead of pinning the constant.
- **Pi-wrapper architecture guide** (issue #226, ZAG-018): new
  `docs/pi-wrapper-architecture.md` documents how `pi` stays pure (hosted
  dependency, never patched; one `lib/src/pi_bridge/` seam with
  `PiRuntimeAdapter` as the only construction boundary) and maps each Zuraffa
  v8 capability to its implementation and pinning test - `ZfaStore`
  projections, `ZfaContext` cancellation/deadline/cost, `ZfaSupervisor` + the
  WAL, `zuraffa_browser_core` tools, `zuraffa_ui` screens and the extension
  seam. README links it from Documentation. Also corrected the stale
  pre-#236 `lib/src/pi/` paths in `docs/agent-domain-projections.md`.

## 8.0.0-dev.5 - 2026-12-14

8.0.0-dev.5: republish of the v8 pre-release carrying the agent-workspace visual verification work (issue #224, merged via #263) so downstream consumers locked on `arrrrny/zuraffa_agent#224` can resolve a fresh pre-release. No source change beyond the version bump — the #224 code already landed on master; this is the outstanding publish the locked consumers were waiting on.

## 8.0.0-dev.4

8.0.0-dev.4: base-repair pre-release. Restores the master gate to green (stale formatted zorphy part regenerated, 7 analyzer infos cleared, THIRD_PARTY_NOTICES.txt regenerated) and continues the v8 pre-release line so the root package's dependency on pre-release zuraffa is publishable. No behavioral change.

## 8.0.0 - 2026-11-25

8.0.0: clean-break rebuild of zuraffa_agent as a thin Zuraffa wrapper around pi (issue #204, spec `specs/176-zuraffa-runtime-wrapper/`). The package no longer ships its own agent runtime — pi alone owns every agent loop, provider/model call, transcript/session format, compaction and durable scheduler, and zuraffa_agent contributes only the generic Zuraffa integration: 7 host-injection ports with pure-Dart in-memory adapters, the `AgentPortRegistry` (all ports required/non-nullable), one `ZuraffaExtension` seam composed into pi's `AgentOptions` hooks, the `AgentRuntimeFactory` / `ZuraffaAgent` facade returning pi's own `Conversation`, and the `PiRuntimeAdapter` as the only file that constructs pi. The old engine (`lib/src/engine`, `llm`, `mcp`, `eval`, `benchmark`, `example`, and the one-off `tool/` scripts) and its tests are removed.

## 7.6.1 - 2026-11-20

7.6.1: pub.dev score improvements across the fleet — added a pana-recognized example/README.md to 12 packages (zuraffa_observability, session, storage, graphql, minio, tui, ffi, vendure, flutter, inappwebview, ocr, purchase); cleared all analyzer infos in zuraffa and zuraffa_flutter (deprecated flutter/material.dart -> material_ui, withOpacity -> withValues) for 50/50 static analysis.

## 7.6.0 - 2026-11-19

Fleet release 7.6.0: zuraffa_observability moves its OTel base to dartastic_opentelemetry with a sealed test-capture seam + facade re-exports (issue #4); zuraffa_vendure + zuraffa_graphql adopt graphql_plus ^5.3.0; fleet-wide zorphy/zorphy_annotation raised to ^2.5.1 with all entities regenerated from scratch.

## 7.5.0 - 2026-11-15

Release 7.5.0: Signal-backed view-state migration template with SignalScope ownership (#2076); signal listener/subscription cleanup on eager-delivery throw (#2081, #2083); UseCase/StreamUseCase catch-all SEVERE logs now carry the cause (#2077, #2079); dependencies upgraded and pinned to latest resolvable.

## 7.4.2 - 2026-11-13

- Mono-version fleet alignment to 7.4.2; internal dependencies refreshed; xml override 7.1.0.

## 7.4.1 - 2026-11-11

Fleet release 7.4.1: core adds zfa tunnel (Cloudflare-hosted MCP servers), MCP streamable-HTTP transport with usecase tools, blocking lifecycle hooks (#2032), typed tool param coercion (#2061); whole fleet mono-aligned to 7.4.1.

## 7.3.6 - 2026-11-02

- Mono-version fleet alignment to 7.3.6; internal dependencies refreshed; xml override 7.1.0.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## Unreleased

- **Swarm cooperative cancellation** (issue #140): `AgentSwarm` firstCompleted/quorum
  runs signal every non-finished member's `CancellationToken` once the winner/quorum
  lands; the token threads through `SubAgentDispatchService.dispatch` into
  `MissionRunner.run`/`runStream`, which stop at the next turn boundary with the new
  `MissionStatus.cancelled` / `SubAgentDispatchStatus.cancelled` outcomes (a member
  that never observes the token still runs to completion detached).
- **Two-lane `dart_test.yaml`** (issue #140): `dart test` is the unit lane —
  integration-tagged tests are skipped with a stated reason, concurrency 4 — and
  `dart test -P integration` is the serial integration lane (concurrency 1, the
  nightly live-LLM tier).
- **No default proxy** (issue #140): the hardcoded `LLM_PROXY_URL` →
  `https://localhost:8890` default in the live integration test is stripped — proxy
  URLs are operator-supplied (explicit or env-loaded); unset means direct egress.
- **Housekeeping** (issue #140): `.github/CODEOWNERS` added, the required
  status-check list documented in `CONTRIBUTING.md`, and the stale STUB header
  replaced with a one-line summary in `fallback_chain_client.dart`.
- **Publish automation** (issue #126): `.github/workflows/publish.yml` — every
  PR runs a `pub publish --dry-run` matrix over all five packages and fails on
  any packaging warning; pushing a `v<version>` tag validates the whole fleet
  first, then publishes it to pub.dev in the PUBLISH.md dependency order
  (root → platform interface → android/ios/macOS) with a pub.dev propagation
  wait after each package the next one depends on. The release is gated by the
  `pub-dev` environment (required reviewers) and
  uses the `PUB_CREDENTIALS_JSON` secret; a partially published fleet is
  resumed with `gh workflow run publish.yml -f resume_from=<package>`. README
  install snippet refreshed to `^7.3.2` (mono-version policy) and a
  Publishing section added.
- **Breaking**: `SessionStorage` implementations must now also implement
  `backup(dest)`, `restore(src)` and `prune(policy)` (issue #135).
- **Session backup/restore + retention/TTL policy** (issue #135): `SessionStorage.backup(dest)` /
  `restore(src)` on every backend (JSONL, Hive, in-memory) over a versioned envelope that is itself a
  valid session file (PS-1: the `_schema` header carries the schema version; newer snapshots are
  refused, older ones migrate). `RetentionPolicy` (max age / max count / max bytes) + `prune()` on
  `SessionStorage`, `EpisodicMemoryStore` (+ persistent), `UsageLedger` (new projection — spec 083
  immutability), and `EngineEventLog`. `RetentionCoordinator` is the stock `RetentionSweep` the
  `MissionRunner` calls between missions. JSONL close-time N-generation backups (`backupGenerations`,
  default off) and an atomic close-time rewrite — the pre-135 in-place flush was the exact crash
  window the issue cites. Retention defaults are "unlimited"; configuration is documented in the
  README (Session backup, restore & retention).
- **Analyzer hardening** (issue #116): the 4 pre-existing analyzer warnings are fixed and
  `analysis_options.yaml` gains a stricter lint set — `avoid_dynamic_calls`,
  `require_trailing_commas`, `prefer_const_constructors`, `prefer_const_declarations`,
  `directives_ordering`, `sort_pub_dependencies`, `public_member_api_docs`,
  `lines_longer_than_80_chars` — with `unused_import` re-enabled as `warning` (was `ignore`).
  zfa/Zorphy-generated subtrees descope the style/doc lints via nested `analysis_options.yaml`
  files (generated output is never hand-edited); ~1,400 doc comments added across hand-written
  `lib/` code.

## 7.3.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family ships at 7.3.0 together with the core.
- `zuraffa` dependency constraints unified to ^7.3.0; cross-family constraints move with the release.
- Fleet-wide `dependency_overrides: xml: 7.1.0`; README install guides refreshed to 7.3.0.

## 7.2.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family now ships at the same version as the core.
- `zuraffa` dependency constraint unified to ^7.2.0 across the fleet.
- zuraffa_storage now wraps the maintained `zuraffa_minio` fork instead of the abandoned `minio` package (xml 7 compatible).
- Fleet-wide `dependency_overrides: xml: 7.1.0` policy; README install guides refreshed to the release version.

## 0.6.0

- Consolidates the 0.5.1 and 0.5.2 releases onto `master` — both were cut from
  release branches and are recorded in full below. No further API changes.
- `LlmRequest.responseFormat` passthrough for OpenAI-compatible JSON mode
  (0.5.2) and the `zuraffa` `^7.0.0` widening (0.5.1).

## 0.5.2

- `LlmRequest.responseFormat`: OpenAI-compatible `response_format` passthrough
  (e.g. `{'type': 'json_object'}` for JSON mode), emitted verbatim into the
  request body by `OpenAiCompatibleClient` when set. Consumers migrating from
  the 0.1.x map-based `generate(messages:, tools:, config:)` API need this to
  keep JSON-mode calls (invoice extraction, structured output) working.

## 0.5.1

- Widen `zuraffa` to `^7.0.0` — zuraffa 7 kept the APIs the engine uses
  (`UseCase`, `Result`, `NoParams`, `GetIt`); constraint-only change, no code
  changes. The 0.1.x → 0.5.x engine API rename is unchanged and tracked
  separately by consumers.

## 0.5.0

- **Structured logging** (issue #119): `package:logging` facade with named
  subsystem loggers, level policy, and consumer-injected sinks (spec 112).
- **EngineEventBus error observability** (issue #134): default SEVERE route
  plus `EngineEventSubscriberError` so subscriber failures are observable
  instead of swallowed (spec 113).
- **JsonlSessionStorage** (issue #136): single-writer lock + streaming
  `entries()` for session persistence (spec 114).
- **Federated platform packages** (spec 115): `zuraffa_agent_android`,
  `zuraffa_agent_ios`, `zuraffa_agent_macos` over
  `zuraffa_agent_platform_interface` — the method-channel `AgentPlatform`
  seam.
- **Runnable example** (issue #111): minimal agent host app.
- All specs refined to the latest zfa template conformance (zuraffa-1.0).

## 0.4.0

- **Tool-result sanitization** (issue #118): `ToolResultSanitizer` with six
  built-in regex rules (AWS key, GitHub PAT, JWT, private-key headers,
  Slack tokens, Stripe live keys), configurable per rule, wired into
  `MissionRunner` so secret-bearing tool output is redacted before it
  reaches the model vendor.
- **Session storage schema versioning** (issue #122): `SessionSchema`
  (current version 3), JSONL header line + legacy detection + atomic
  rewrite at open, `SessionMigrator` ordered registry (1→2, 2→3),
  Hive meta-box stamp, `StoreOpenResult.schemaVersion` /
  `migratedFromVersion`. Migration policy documented in `ARCHITECTURE.md`.
- **Grader diversity** (issue #125): common `Grader` interface with
  `ExactMatchGrader`, `RegexGrader`, `JsonPathGrader` (documented subset),
  `LlmJudgeGrader` (injected completion seam), and a bind-by-id
  `GraderRegistry`.
- Built under the zfa TDD discipline: 3 specs, 34 behaviors, mutant-audited
  (bypass / migration-disabled / unknown-id mutants all killed).

## 0.3.1

- **Built on the published `zuraffa` framework (^6.2.2)** — fleet-wide
  constraint sync. No API changes.

## 0.3.0

- **Fail-closed configuration** (issue #117): `ProviderConfigProvider` and
  `YamlAgentSpecProvider` no longer invent defaults — constructing without an
  injected configuration throws immediately. All vendor references stripped
  from non-test code. **Breaking**: no-arg construction of these two
  providers was previously possible and is now an error.
- **`ZuraffaConfig`** (issue #121): one aggregate over the six engine
  configuration sections with typed startup validation (`missing` /
  `outOfRange` / `incompatible` issues), YAML + environment loaders
  (`ZFA_*` variables), a `SecretResolver` interface, and a fail-fast gate in
  `MissionRunner.run` — an invalid configuration refuses to start before the
  first turn. README documents the contract with a working example.
- **MCP resilience** (issue #120): per-server circuit breaker (fail-fast
  `circuit-open` after N consecutive failures, cooldown probe recovery),
  per-call timeout (default 30s, typed `timeout` error, never auto-retried),
  and opt-in transient retry for read-only tools. `McpToolDescriptor` gains
  an additive `readOnly` flag.
- Built under the zfa TDD discipline: 3 specs, 40 behaviors, mutant-audited.

## 0.2.0

- Production MCP transports: `IoStdioMcpTransport` (subprocess JSON-RPC over
  stdin/stdout) and `IoSseMcpTransport` (bearer-authenticated SSE stream +
  JSON-RPC POST) replace the last `UnimplementedError` stubs — the engine can
  now talk to real MCP servers (issue #107).
- Lifecycle safety: idempotent open/close, typed `McpWireClosedException` /
  `McpWireOpenException` failures compatible with the client reconnect
  policy, pending sends drained typed on close/exit.
- Server-pushed tools-changed notifications surface on both transports;
  log noise and unknown ids are tolerated silently.
- Hygiene: zero TODO/FIXME/HACK in `lib/`; purity allowlist completed with
  the spec-076 memory adapter; built under the zfa TDD discipline (24
  behaviors, mutant-audited).

## 0.1.1

- Packaging release on the standard zuraffa package template: README,
  CHANGELOG, BSD-3 LICENSE/NOTICE, homepage/repository/issue_tracker/topics,
  and a hosted `zuraffa: ^6.1.0` dependency (was a git dependency on a
  development ref).
- Migrated all 85 specs to the current zfa spec format and ran the zfa TDD
  plan gates across the corpus (85/85 test-lists); suite 1202 passing,
  analyzer clean. Misfire on the zuraffa 6.2.1 barrel collision resolved —
  arrrrny/zuraffa#1344.

## 0.1.0

- Initial release: the agent engine of the Zuraffa ecosystem.
- Mission and session engines: typed mission runners, session storage
  (in-memory, JSONL, and Hive-backed stores), compaction, and event-driven
  engine loop with a typed `EngineEventBus`.
- LLM seam: provider configuration, HTTP transport, and a swappable
  `LlmTransport` port.
- MCP integration: client plumbing for Model Context Protocol servers with
  tool bridging into the engine.
- Eval harness: scenario-driven evaluation of missions with graders and
  reports.
- DI via the Zuraffa composition-root conventions; entities generated with
  Zorphy (`zorphy_annotation` + `json_serializable`).
- Built under the zfa TDD discipline (spec-driven red→green cycles,
  mutation-audited suites).
