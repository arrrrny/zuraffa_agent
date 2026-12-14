# Migrating from zuraffa_agent v7 to the pi-backed line (v1)

The v7 runtime is retired. `zuraffa_agent` no longer ships its own agent loop,
provider clients, session/message models, compaction or scheduler: **pi owns
the runtime**, and this package is the thin Zuraffa wrapper around it (specs
[176](../specs/176-zuraffa-runtime-wrapper/spec.md) and
[205](../specs/205-zuraffa-governance-over-pi/spec.md)).

This is a **breaking change by design** (the epic's v8-redesign ruling): there
is no code-level v7 compatibility shim, and no v7 type is re-declared here. The
migration has two halves:

1. **Code** — move to the wrapper's ports, extension seam and pi types.
2. **Data** — convert old JSONL sessions into pi trees, then project them into
   a `ZfaStore` (`LegacySessionMigrator`).

## Code migration map

| Area | v7 | v1 (this package) |
| --- | --- | --- |
| Runtime | `MissionRunner`, `LlmToolLoop`, engine events | `AgentRuntimeFactory.open()` → pi's own `Conversation` |
| Imports | `package:zuraffa_agent/src/engine/...`, `src/llm/...` internals | `package:zuraffa_agent/zuraffa_agent.dart` only (it re-exports `package:pi`) |
| Provider config | `ZuraffaConfig` / loader, provider + fallback chain | `AgentRuntimeConfig(modelProvider, modelId, …)` + host ports |
| Host injection | service-locator reads (`GetIt.instance`) | `AgentPortRegistry` — seven required ports, no global lookup |
| Sessions | v7 `Session`, `SessionTreeEntry`, `JsonlSessionStorage` | pi `Session` / `SessionStorage`; `PiSessionSync` projects into `AgentSessionDocument` + `AgentTurnRecord` |
| Governance | v7 hook pipeline, policy engine, approval dispatcher | `ZuraffaExtension` seam + `GovernanceExtension.create(policy)` over pi hooks |
| Registration | v7 module wiring | `ZuraffaAgentPackageModule` / `registerZuraffaAgentPackage(registry)` |
| CLI | v7 entrypoints | `zrf` (installed from `bin/zfa_agent.dart`) |

### Imports

```dart
// v7: internals were reachable and commonly imported
import 'package:zuraffa_agent/src/engine/mission_runner.dart';
import 'package:zuraffa_agent/src/llm/llm_transport.dart';

// v1: one public surface; pi's types come through the barrel
import 'package:zuraffa_agent/zuraffa_agent.dart';
```

If you need a pi type, it is already exported by the barrel (FR-005): do not
add a direct `pi` dependency just to name `Session` or `AgentMessage`.

### Ports and provider configuration

```dart
// v7: configuration carried provider/fallback details and adapters were
// looked up globally.
final runner = MissionRunner(config: ZuraffaConfig.fromEnvironment());

// v1: compose the ports explicitly (all seven are required and non-nullable)
final factory = AgentRuntimeFactory(
  config: AgentRuntimeConfig.fromTrusted(
    modelProvider: 'openai',
    modelId: 'gpt-4o',
    toolNames: ['search'],
  ),
  ports: AgentPortRegistry(
    credentials: myCredentialAdapter,
    storage: myStorageAdapter,
    egress: myEgressAdapter,
    telemetry: myTelemetryAdapter,
    artifacts: myArtifactAdapter,
    approvals: myApprovalAdapter,
    lifecycle: myLifecycleAdapter,
  ),
);
final conversation = await factory.open();
```

A missing port is a compile error at the composition root, not a runtime
`missingPort` outcome. Pure-Dart in-memory adapters live beside each port for
tests.

### Sessions

pi's JSONL tree is canonical; `AgentSessionDocument` is a **projection**, never
a second transcript. Do not write the store directly:

```dart
final storage = JsonlSessionStorage('/path/session.jsonl');
await storage.init();
final session = Session(storage);
final sync = PiSessionSync(
  session: session,
  store: store,
  sessionId: 'my-session',
  workingDirectory: '/work',
);
await sync.resume();          // hydrate the projection
await sync.switchBranch(id);  // follow another branch
```

### Governance hooks

```dart
// v7: register middleware in the hook pipeline.
// v1: build one extension and install it through the single seam.
final governance = GovernanceExtension.create(
  policy,
  telemetry: myTelemetryPort,
  artifacts: myArtifactPort,
  approvals: myApprovalPort,
);
final conversation = await factory.open(extensions: [governance]);
```

Governance contributes hook bodies (`beforeToolCall`, `afterToolCall`,
`transformContext`, `convertToLlm`); pi executes them. There is no second
policy engine or approval dispatcher.

### PackageModule registration

```dart
final bootstrap = await ZuraffaBootstrap.run(
  descriptors: descriptors,
  modules: const [ZuraffaAgentPackageModule()],
  persistence: persistence,
);
```

The module registers the package's descriptors and reaction rules; a host that
only needs the registry can call `registerZuraffaAgentPackage(registry)`
directly.

## Data migration: v7 JSONL → pi tree → ZfaStore

Legacy session files are migrated as data. The migrator reads the file
read-only, maps every entry onto pi's tree, and writes an atomically renamed
target. It never imports the v7 package.

```dart
final report = await LegacySessionMigrator(
  sourcePath: '/backup/legacy-session.jsonl',
  targetPath: '/sessions/session.jsonl',
).run();

final store = ZfaStore(registry: ZfaTypeRegistry([
  AgentSessionDocument.descriptor,
  AgentTurnRecord.descriptor,
]));
final document = await projectMigratedSession(
  piSessionPath: '/sessions/session.jsonl',
  store: store,
  sessionId: 'legacy-session',
  workingDirectory: '/work',
);
```

Or from the CLI:

```sh
dart run tool/migrate_v7_session.dart legacy.jsonl pi-tree.jsonl
dart run example/migration_v7_to_v1.dart legacy.jsonl pi-tree.jsonl
```

### Guarantees

- **Branch preservation** — entry ids and `parentId` links are kept, every
  sibling branch survives, and the active leaf from the legacy `_meta` line is
  preserved. The active branch is written last because pi's JSONL has no
  durable leaf id: a reopened file defaults its leaf to the last entry.
- **Schema versions** — a legacy `_schema` header is honored (absent header =
  v1; current legacy version = 3). Newer files are refused, never downgraded.
  The pi tree carries a `zuraffa.migration` provenance entry recording the
  source version, the projection version and the source fingerprint.
- **Crash recovery** — the target is staged in `<target>.migrating` and renamed
  into place; a stale temp file is discarded and a truncated target is detected
  and rewritten by the next run.
- **Idempotent** — a second run over a complete target is a no-op.
- **No dual-writer divergence** — the legacy file is never modified, the pi
  tree is the only writer of the transcript, and the store is rebuilt from it,
  so re-projecting converges on the same rows.
- **Torn legacy tails** are salvaged exactly as the v7 store salvaged them (up
  to the first corrupt line) and reported.

### What is carried where

| v7 entry | pi entry |
| --- | --- |
| `message` (user / assistant / toolResult / custom) | `MessageEntry` (content blocks, stop reason and usage folded in from the turn/usage records) |
| `turn` / `turnRecord` | `CustomEntry('legacy.turnRecord')` |
| `toolInvocation` | `CustomEntry('legacy.toolInvocation')` |
| `usage` | `CustomEntry('legacy.usage')` (also folded into the assistant message) |
| `compaction` | `CompactionEntry` |
| `thinkingLevel` | `ThinkingLevelChangeEntry` |
| `modelChange` | `ModelChangeEntry` |
| `branchSummary` | `BranchSummaryEntry` |
| `label` | `LabelEntry` (target = the label entry's parent) |
| `custom` | `CustomEntry` |
| unknown | `CustomEntry('legacy.unknown')` — never dropped |

## Verification

```sh
dart analyze --fatal-infos
dart test -j 2 test/migration
```
