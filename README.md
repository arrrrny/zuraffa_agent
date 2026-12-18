<!-- ZURAFFA-LAUNCH-PROMO (valid until Dec 1, 2026) -->
## 🦒 [Zuraffa Browser](https://zuraffa.com) — now live

<div align="center">
  <a href="https://zuraffa.com"><img src="https://zuraffa.com/img/zuraffa-browser-home.jpg" alt="Zuraffa Browser — 10 Browsers. One window." width="800"></a>
</div>

**[Zuraffa Browser](https://zuraffa.com)** — the multi-tasking browser for AI agents & humans — is live on the [Mac App Store](https://apps.apple.com/app/id6811352058).

🎁 **Launch offer: 6 months free with code `ZURAFFA`** — no credit card, no subscription, no payment. Redeem in-app until **Dec 1, 2026**.

---

# zuraffa_agent

A thin, zfa-native **Zuraffa wrapper around
[pi](https://pub.dev/packages/pi)** (issue #204). The package opens a pi
runtime from injected host configuration, installs Zuraffa capability
extensions through one seam composed into pi's real `AgentOptions` hooks, and
returns pi's own conversations (and, once `pi#12` lands, submissions, watches,
tasks, and outcomes).

pi alone owns every agent loop, provider/model call, transcript/session format,
compaction, and durable scheduler — this package carries **none** of them. It
contributes only the generic Zuraffa integration: technology-agnostic
host-injection ports with pure-Dart in-memory adapters, explicit injectable DI,
and the optional `PackageModule` registration seam. Governance policy
(allowlists, risk tiers, PII scrubbing, audit) is a separate capability
(issue #205) that installs through the extension seam.

> This is a next-major clean break (v8): the previous independent agent engine
> (`LlmToolLoop`, `MissionRunner`, duplicate session/message models) was removed
> in favour of pi. Repository and history are preserved; the public API is
> intentionally not backward-compatible.

## Documentation

- [The pi wrapper architecture](docs/pi-wrapper-architecture.md) - how `pi`
  stays pure while `zuraffa_agent` provides the Zuraffa v8 integration
  (`ZfaStore`, `ZfaContext`, `ZfaSupervisor` + the WAL, `zuraffa_browser_core`
  tools and `zuraffa_ui` screens), with the capability-to-implementation map
  and the tests that pin each claim.

The dartdoc API reference for tagged releases is published at
[arrrrny.github.io/zuraffa_agent](https://arrrrny.github.io/zuraffa_agent/)
— rebuilt and redeployed automatically on every `v*` tag push by the
`docs` workflow (issue #127). ⚠️ The site goes live with the first `v*`
tag after GitHub Pages is enabled for this repository
(Settings → Pages → Build and deployment → Source: "GitHub Actions");
until both have happened the URL returns 404. Pull requests gate on
`dart doc --dry-run`, so the exported API always renders. Locally,
`dart doc` writes the same reference into `doc/api`.

## Getting started

```yaml
dependencies:
  zuraffa_agent: ^8.0.0-dev.5
```

Flutter apps also add the platform implementation for their target OS
(`zuraffa_agent_android`, `zuraffa_agent_ios`, `zuraffa_agent_macos`). The root
stays pure Dart (issue #278), so it cannot depend on them, and the Flutter tool
resolves the endorsed `default_package` wiring only for packages already in the
app's dependency graph: an app depending on `zuraffa_agent` alone gets one
`flutter pub get` warning per platform and no endorsement.

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';
```

The wrapper is organized around pi's runtime:

- **runtime** — `AgentRuntimeFactory` / `ZuraffaAgent` facade over pi's own
  `Conversation`, plus the isolate worker, supervisor runner and daemon server.
- **pi bridge** — `PiRuntimeAdapter` (the only pi construction boundary),
  `PiContextAdapter`, `PiEventPatchProjector`, `PiToolWireBridge` and
  `PiSessionSync` (pi's JSONL tree → `ZfaStore` projection).
- **ports / config** — seven technology-agnostic host-injection ports and the
  `AgentPortRegistry`.
- **extensions** — the one `ZuraffaExtension` seam and its bootstrap.
- **governance, approvals, artifacts, MCP, eval, observability** — the #205
  capability slice, installed through that seam.
- **migration** — `LegacySessionMigrator` for v7 JSONL sessions; see
  [`docs/migration-v7-to-v1.md`](docs/migration-v7-to-v1.md) for the v7 → v1
  code and data migration guide.

## Installing the `zrf` CLI

`zuraffa_agent` ships exactly one executable, `zrf`
(`bin/zfa_agent.dart` is the internal Dart entrypoint filename). It is
installed through Dart's global package activation:

```bash
# install (or upgrade to the latest published version)
dart pub global activate zuraffa_agent

# upgrade a pinned activation to the first line that ships `zrf`
dart pub global activate zuraffa_agent:^8.0.0-dev.5

# list / uninstall
dart pub global list
dart pub global deactivate zuraffa_agent
```

`zrf` ships from 8.0.0 onward (release #226): the current stable 7.6.1
exposes no `zrf`, so until 8.0.0 is published, activate from a source
checkout (below) instead.

Put the global executable directory on your `PATH` so the shell finds `zrf`:

```bash
# zsh / bash (default pub cache)
export PATH="$PATH:$HOME/.pub-cache/bin"

# if PUB_CACHE is set, use $PUB_CACHE/bin instead
# Windows: %LOCALAPPDATA%\Pub\Cache\bin
```

Then:

```bash
zrf --help
zrf --version
zrf run --prompt "summarize the repo"
zrf serve --session s1 --port 0 --token "$ZFA_AGENT_DAEMON_TOKEN"
zrf attach --port 43121 --token "$ZFA_AGENT_DAEMON_TOKEN"
```

`run` needs a model (`ZFA_AGENT_MODEL_ID`, plus the provider's API key);
`serve`/`attach` need a daemon token. Exit codes follow the Zuraffa protocol:
`0` success, `1` failure, `2` usage, `3` drift, `4` session lock.

The model descriptor `run`/`serve` build is documented in full:

| Variable | Default | Meaning |
|---|---|---|
| `ZFA_AGENT_MODEL_PROVIDER` | `openai` | provider name pi sends and resolves the API key by |
| `ZFA_AGENT_MODEL_ID` | — (required) | model identifier |
| `ZFA_AGENT_BASE_URL` | pi's OpenAI endpoint | OpenAI-compatible base URL (`…/v1`) of any provider or gateway |
| `ZFA_AGENT_CONTEXT_WINDOW` | `128000` | context window in tokens |
| `ZFA_AGENT_SUPPORTS_VISION` | `false` | the model accepts image inputs |
| `ZFA_AGENT_SUPPORTS_THINKING` | `false` | the model emits extended thinking |
| `ZFA_AGENT_SUPPORTS_TOOLS` | `true` | the model supports tool/function calling |
| `ZFA_AGENT_API_KEY` | `<PROVIDER>_API_KEY` | provider API key |

Capability variables accept `true`/`false` (or `1`/`0`); an unset or empty
value keeps the default, and anything else is a usage error.
`ZFA_AGENT_CONTEXT_WINDOW` must be a positive integer. Pointing `ZFA_AGENT_BASE_URL` at a provider is all it takes to
run against it — no host adapter:

```bash
ZFA_AGENT_MODEL_PROVIDER=subq \
ZFA_AGENT_MODEL_ID=savant-1.4 \
ZFA_AGENT_BASE_URL=https://api.subq.ai/v1 \
ZFA_AGENT_CONTEXT_WINDOW=4194304 \
ZFA_AGENT_SUPPORTS_VISION=true \
ZFA_AGENT_SUPPORTS_THINKING=true \
zrf run --prompt "summarize the repo"
```

From a source checkout, run the same entrypoint directly or activate the
checkout:

```bash
dart pub get
dart run bin/zfa_agent.dart --help
dart pub global activate --source path .
```

## Development

```bash
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart test
dart analyze
```

## Publishing

Packages ship to [pub.dev](https://pub.dev/packages/zuraffa_agent). The fleet
publishes under one version number: this root package together with the
federated platform packages (`zuraffa_agent_platform_interface`,
`zuraffa_agent_android`, `zuraffa_agent_ios`, `zuraffa_agent_macos`) — see
[PUBLISH.md](PUBLISH.md).

The `.github/workflows/publish.yml` workflow automates the flow (issue #126):

- **Every pull request** runs `pub publish --dry-run` over all five packages
  (root + the four platform packages) and fails on any packaging warning, so
  the fleet cannot drift away from publishable packaging.
- **Pushing a `v<version>` tag** validates the whole fleet first, then
  publishes the five packages in dependency order — root first, then the
  platform packages, waiting for each new version to propagate on pub.dev —
  using the `PUB_CREDENTIALS_JSON` secret. The release is gated by the
  `pub-dev` GitHub environment, so a tag push alone cannot publish.
- **A partial release** is resumed with
  `gh workflow run publish.yml -f resume_from=<package>`.

The manual flow in [PUBLISH.md](PUBLISH.md) stays as the fallback and is how
the `PUB_CREDENTIALS_JSON` credential (`~/.pub-cache/credentials.json` from one
local publish) is minted.

## Security

The engine's threat model — prompt injection via tool output, secret
exfiltration, MCP server impersonation, and model-vendor data exposure —
lives in [SECURITY.md](SECURITY.md) together with the per-threat
mitigations and the vulnerability reporting channel. High-risk tools
(`RiskTier.confirm` / `RiskTier.admin`, spec 034) are gated behind an
approval callback at dispatch. Please report vulnerabilities through
[GitHub Security Advisories](https://github.com/arrrrny/zuraffa_agent/security/advisories/new)
— not the issue tracker.

## Privacy

zuraffa_agent is an engine you embed — your application is the data
controller, and your UI is where its data flows must be disclosed.
[PRIVACY.md](PRIVACY.md) documents exactly what leaves the machine (per
LLM vendor and per MCP server), what the engine persists on local disk
(sessions, memory, artifacts, audit log) and for how long, and the
disclosure and consent duties you take on as a consumer.
[docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md) maps where each class of
data is processed and how to keep it inside your jurisdiction (vendor
regions, DPAs, self-hosted gateways). Third-party package licenses for
this repository are bundled in
[THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt) — generated from
`pubspec.lock` by `tool/generate_third_party_notices.dart`; do not edit
it by hand.

## Supported LLM providers

The `llm` slice speaks three wire protocols out of the box. Every client
takes a swappable `LlmTransport` (retry, circuit breaking, and the fallback
chain are layered on top), streams over SSE, and serializes multimodal
`ImageBlock` content in the provider's native shape.

| Provider | Client | Endpoint | Image payload |
|----------|--------|----------|---------------|
| OpenAI-compatible | `OpenAiCompatibleClient` | `POST {baseUrl}/chat/completions` | `image_url` part with a `data:` URI |
| Anthropic | `AnthropicClient` | `POST {baseUrl}/messages` | `image` block with a base64 `source` |
| Gemini | `GeminiClient` | `POST {baseUrl}/models/{model}:generateContent` | `inlineData` part (`mimeType` + base64 `data`) |

"OpenAI-compatible" covers OpenAI itself plus Kimi, Groq, vLLM, and any
gateway exposing `/chat/completions` — set `providerName` accordingly.
The three clients are contract-tested from one shared suite over recorded
wire fixtures (`test/fixtures/llm/<provider>/`), including multimodal
request construction (`generate_multimodal.json`).

### Not supported (wontfix, issue #138)

- **OpenAI Responses API** — every model the Responses API serves is
  reachable through the OpenAI-compatible Chat Completions client, and the
  Responses-only stateful features (`previous_response_id`, server-side
  conversation state) are orthogonal to zuraffa_agent's own session and
  episodic-memory model. Revisit only when a deployment requires those
  features specifically.
- **AWS Bedrock** — requires SigV4 request signing and the AWS credential
  chain: a materially different transport/auth surface with real
  maintenance cost, and no current demand. Revisit on demand.

### Token counting and pre-flight compaction

Requests are estimated client-side before each turn — context overflow is
caught before it is sent, not when the provider returns a 400. The default
`HeuristicTokenEstimator` counts ~4 characters per token; a
`TiktokenEstimator` consuming a tiktoken rank table is available when you
need higher fidelity:

```dart
final estimator = await TiktokenEstimator.load('cl100k_base.tiktoken');
final runner = MissionRunner(
  // ...executor, dispatcher, stop policy, events...
  model: Model(provider: 'openai', modelId: 'gpt-4o', contextWindow: 128000),
  tokenEstimator: estimator,
  contextCompressor: compressor,
);
```

When the pre-flight estimate reaches `model.contextWindow * 0.8`,
`MissionRunner` triggers the `ContextCompressor` proactively and replaces
the compacted head of the transcript with the snapshot it produced. Omit
`model`/`contextCompressor` to keep the pre-flight inert. The trigger
fraction is the `preflightThreshold` constructor argument (default 0.8;
must be in (0, 1], asserted).

**Pre-flight gate ↔ compressor gate interaction.** The two gates are
coordinated but independent. `compress` receives the pre-flight's estimate
(`estimatedTokens`), so the compressor's trigger counts with the same
convention as the wired estimator (a `TiktokenEstimator`'s BPE tokens, not
a chars/4 re-derivation). The compressor's own guards still apply: a
transcript of `keepRecentMessages` (10) or fewer messages — however
token-heavy — or one below its own `tokenThreshold` (default 64000
chars/4) is **declined**. A decline is logged at WARNING
(`AgentLog.compactionDeclined`) and the turn proceeds on the intact
transcript: the provider's context limit remains the backstop. For models
with a context window below ~80k tokens, lower the compressor's
`tokenThreshold` below `contextWindow * preflightThreshold` so the two
gates agree (otherwise estimates in `[0.8 × window, tokenThreshold]` fire
the pre-flight but never pass the compressor's gate).

**Orphaned tool rows.** When the transcript is rebuilt from a snapshot,
the preserved tail must not begin with orphaned tool results — tool rows
whose assistant predecessor was compacted away. Providers reject that
shape (tool results detached from the call they answer), and
`ChatMessage` carries no tool id to re-link them. The pre-flight drops
such leading tool rows when it rebuilds the transcript, and the same
invariant is part of the `ContextCompressor` contract: compressors must
not return preserved tails that begin with orphaned tool results.

## License

BSD-3-Clause. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Configuring the engine

`ZuraffaConfig` aggregates the six configuration sections the engine
consumes (provider, agent spec, engine loop, MCP transport, stop policy,
compaction strategy). Load it from a YAML document or an environment map,
validate it at startup, and hand it to `MissionRunner` — an invalid
configuration refuses to start before the first turn:

```dart
import 'package:zuraffa_agent/src/config/zuraffa_config_loader.dart';
import 'package:zuraffa_agent/src/engine/mission_runner.dart';

final config = ZuraffaConfigLoader.fromYaml(yamlDocument);
final issues = config.validate(); // List<ConfigIssue> — empty means runnable
final runner = MissionRunner(
  /* ...executor, dispatcher, stop policy, events... */
  config: config, // run() throws StateError listing every issue if invalid
);
```

Credentials never belong in the document — resolve them with a
`SecretResolver` implementation (`fromEnv` / `fromFile` / `fromVault`;
`NullSecretResolver` is the shipped stub).

Example document (each section is optional; `validate()` decides
runnability):

```yaml
provider:
  id: p1
  providerKind: openai
  baseUrl: https://llm.example.internal/api
  models: [internal/model]
  timeoutMs: 30000
agent_spec:
  id: spec-1
  name: research
  toolAllowlist: [search, read_file]
  systemPrompt: Research the topic.
engine_loop:
  id: loop-1
  sessionId: s1
  maxTurns: 8
  wallClockTimeoutMs: 60000
  repetitionThreshold: 5
mcp_transport:
  id: mcp-1
  transportType: sse
  endpoint: https://mcp.example.internal/sse
  authRequired: true
stop_policy:
  id: stop-1
  maxTurns: 16
  wallClockTimeoutMs: 0
  repetitionThreshold: 5
  enabled: true
compaction:
  id: comp-1
  sessionId: s1
  retainEntryIds: []
  summarizeEntryIds: []
  artifactRefs: []
  compactedAt: 0
```

Environment variables (all optional, prefix `ZFA_`):
`ZFA_PROVIDER_BASE_URL`, `ZFA_PROVIDER_PROVIDER_KIND`, `ZFA_PROVIDER_MODEL`,
`ZFA_PROVIDER_TIMEOUT_MS`, `ZFA_AGENT_SPEC_ID`, `ZFA_AGENT_SPEC_NAME`,
`ZFA_AGENT_SPEC_SYSTEM_PROMPT`, `ZFA_ENGINE_LOOP_MAX_TURNS`,
`ZFA_ENGINE_LOOP_SESSION_ID`, `ZFA_ENGINE_LOOP_WALL_CLOCK_TIMEOUT_MS`,
`ZFA_ENGINE_LOOP_REPETITION_THRESHOLD`, `ZFA_MCP_TRANSPORT_ENDPOINT`,
`ZFA_MCP_TRANSPORT_TYPE`, `ZFA_STOP_POLICY_MAX_TURNS`.

## Session backup, restore & retention (issue #135)

Durable stores — session trees, episodic memory, the usage ledger, the
engine event log — grow unbounded unless a policy says otherwise. Every
`SessionStorage` backend (JSONL, Hive, in-memory) ships the same three
operations, built on the versioned session-file schema (spec 110):

```dart
final store = JsonlSessionStorage('sessions/s1.jsonl');
await store.init();

await Directory('backups').create(recursive: true);
await store.backup('backups/s1.jsonl'); // atomic, versioned snapshot
await store.restore('backups/s1.jsonl'); // replaces current state, durable on return
```

A backup file IS a valid session store (schema header + `_backup`
provenance + `_meta` active leaf + entry lines), so it can be renamed and
opened directly, or restored across backends (Hive → JSONL works).
`restore` refuses snapshots newer than the supported schema version and
migrates older ones, same as `init`.

JSONL stores can also keep N generations of close-time backups (default
**0 — off**):

```dart
final store = JsonlSessionStorage(
  'sessions/s1.jsonl',
  backupGenerations: 3, // keeps s1.jsonl.backup.{1,2,3}
);
```

Each dirty `close()` rotates the just-persisted file into
`s1.jsonl.backup.1` and shifts older generations by one. The close-time
rewrite is atomic (temp + rename), so a crash mid-close can no longer
destroy the durable copy.

### Retention policies

`RetentionPolicy` states per-store limits — null axes are unlimited,
`RetentionPolicy.unlimited` (the default everywhere) never prunes:

| Axis | Meaning | Default |
| --- | --- | --- |
| `maxAge` | drop entries strictly older than `now - maxAge` | unlimited |
| `maxCount` | keep only the newest `maxCount` entries | unlimited |
| `maxBytes` | drop oldest-first while serialized size exceeds the budget — UTF-8 JSON bytes for the session stores, episodic memory and the usage ledger; rendered size (`toString().length`) for the engine event log, which has no JSON render | unlimited |

`prune()` exists on every store, with each store's own time source:
session entries use their `timestamp`, episodic memories their recording
time (persisted memories inherit the storage timestamp across engine
restarts), ledger entries their `timestamp`, and engine events their
`emittedAt`:

```dart
await storage.prune(const RetentionPolicy(maxAge: Duration(days: 30)));
await memories.prune(const RetentionPolicy(maxCount: 500));
final prunedLedger = ledger.prune(const RetentionPolicy(maxBytes: 1 << 20));
eventLog.prune(const RetentionPolicy(maxAge: Duration(days: 7)));
```

An active-leaf pointer whose entry was pruned is cleared. `UsageLedger` is
an immutable value object (spec 083), so its `prune` returns a new
projection; the mutable stores return a `PruneResult` (count + serialized
bytes removed).

### Sweeping between missions

`RetentionCoordinator` bundles the stores with their policies and is the
stock `RetentionSweep` — the hook `MissionRunner` invokes at the start of
`run()`, i.e. between missions:

```dart
final retention = RetentionCoordinator(
  sessionStorage: storage,
  sessionPolicy: const RetentionPolicy(maxAge: Duration(days: 30)),
  episodicMemoryStore: memories,
  memoryPolicy: const RetentionPolicy(maxCount: 500),
  usageLedgers: [
    UsageLedgerBinding(
      ledger: () => currentLedger,
      writeback: (pruned) => currentLedger = pruned,
      policy: const RetentionPolicy(maxBytes: 1 << 20),
    ),
  ],
  eventLog: eventLog,
  eventPolicy: const RetentionPolicy(maxAge: Duration(days: 7)),
);

final runner = MissionRunner(
  /* ...executor, dispatcher, stop policy, events... */
  retention: retention, // prune() runs before each mission's first turn
);
```

Sweep failures propagate (a sweep that cannot run is a startup failure,
consistent with config validation). No store is wired by default: without
a `retention` sweep the runner behaves exactly as before.
