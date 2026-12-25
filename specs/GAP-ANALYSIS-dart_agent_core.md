> **SUPERSEDED (2026-12-25)** — This gap analysis predates the pi-wrapper rewrite
> (issue [#204](https://github.com/arrrrny/zuraffa_agent/issues/204), closed) and
> describes the pre-v8 independent agent engine that no longer exists. Per
> [`pubspec.yaml`](../pubspec.yaml) — v8.0.0-dev.N, "a thin, zfa-native Zuraffa
> wrapper around pi" — and [`README.md`](../README.md), `pi` owns every agent loop,
> provider/model call, transcript/session, compaction and durable scheduler; this
> package contributes only the Zuraffa integration: DI ports, lifecycle, the
> extension seam, and the CLI/daemon. The authoritative current map is
> [`docs/pi-wrapper-architecture.md`](../docs/pi-wrapper-architecture.md). Kept only
> as a historical record; do not use it to judge current coverage.

# Gap Analysis: zuraffa_agent vs dart_agent_core

**Original date**: 2026-08-27
**Superseded**: 2026-12-25 (pi-wrapper rewrite, issue #204)

## Why this file is superseded

The original matrix compared `zuraffa_agent` (pre-v8: its own engine, its own LLM
clients, tool registry, planner, episodic memory, hooks, event bus) against
`dart_agent_core`. That engine was removed in the clean-break v8 rewrite (issue
#204): `pubspec.yaml` now depends on `pi: ^0.2.0`, and the package is a thin
Zuraffa wrapper around it. Every "missing" row in the original matrix was either
implemented by `pi` itself (loop, providers, sessions, compaction, scheduler,
built-in tools) or replaced by the Zuraffa integration seam (registry, tools,
hooks, supervisor, projections). Re-auditing `zuraffa_agent` against
`dart_agent_core` is therefore not meaningful; the capability map lives in
[`docs/pi-wrapper-architecture.md`](../docs/pi-wrapper-architecture.md).

## Remaining wrapper gaps

Only genuine remaining gaps in the wrapper, by area. Where an area has no genuine
gap, that is stated rather than inventing one.

### DI (dependency injection)
- Genuine remaining: the package contributes seven entity descriptors and the
  default agent reactions, registered once via `ZuraffaAgentPackageModule` /
  `registerZuraffaAgentPackage` (import-scoped, last-write-wins per type name).
  There is no in-package provider graph and no per-call provider override — the
  host composes its own providers and activates the module. By design, not a defect.
  Evidence: `lib/src/module/zuraffa_agent_package_module.dart`,
  `lib/src/di/zuraffa_agent_package_registrar.dart`.

### Lifecycle
- Genuine remaining: the module lifecycle is descriptor/reaction registration plus
  disposal of an optional platform port; agent runtime construction is the host's
  via `DefaultPiRuntimeAdapter.open`, and crash/restart policy (WAL at-least-once
  replay, `restartLimit` halt) lives in `ZfaSupervisor` when the host opts in.
  There is no package-level "start the runtime" default. By design, not a defect.
  Evidence: `lib/src/module/zuraffa_agent_package_module.dart`,
  `lib/src/runtime/agent_supervisor_runner.dart`, `docs/pi-wrapper-architecture.md` §2.

### Extensions
- No genuine gap. The single seam — `ZuraffaExtension` + `ExtensionBootstrap`
  composed into pi's `AgentOptions` hook types — is complete; zero extensions
  means all-null hooks and the runtime behaves exactly as `pi`.
  Evidence: `docs/pi-wrapper-architecture.md` §2, `lib/src/extensions/extension_bootstrap.dart`.

### Daemon
- Genuine remaining: one `AgentDaemonServer` owns one session. There is no
  multi-session registry or daemon-wide discovery; clients attach to a single
  session's authenticated, versioned socket.
  Evidence: `lib/src/runtime/agent_daemon_server.dart` (header).

### Isolation
- Genuine remaining: the isolate split is one worker/host pair per runtime — pi's
  loop in `AgentIsolateWorker`, the read/projection `ZfaStore` and UI in
  `AgentIsolateHost`, talking over control frames and `IsolateZfaLink` patch
  frames. There is no multi-isolate fan-out or pooled isolates. By design, not a defect.
  Evidence: `docs/pi-wrapper-architecture.md` §4,
  `lib/src/runtime/agent_isolate_worker.dart`, `lib/src/runtime/agent_isolate_host.dart`.

### Federated packages
- Genuine remaining: the federated platform surface is minimal — agent home plus
  a secure store (`getAgentHome`, `secureRead`/`secureWrite`/`secureDelete`) on
  the `dev.zuraffa/agent_platform` channel under `ZfaPlatformCallGuard`. The OS
  plugin packages are thin single-file forwards of `ZuraffaAgentMethodChannelPlatform`
  that add only registration and the channel transport. Anything beyond this
  surface needs a new port and channel method.
  Evidence: `packages/zuraffa_agent_platform_interface/lib/src/zuraffa_agent_platform.dart`,
  `packages/zuraffa_agent_android/lib/src/zuraffa_agent_android_platform.dart`
  (and the `zuraffa_agent_ios` / `zuraffa_agent_macos` counterparts).

Tooling note (not a wrapper gap): the `zfa make` `kind: watch` archetype emits a
stub body, so `StreamAgentEventsUseCase` hand-subclasses the kernel archetype
(`lib/src/domain/usecases/stream_agent_events_usecase.dart`); generated output is
never hand-edited, so this is a generator limitation, not wrapper debt.
