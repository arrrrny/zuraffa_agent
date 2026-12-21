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
and the optional `ZuraffaAgentPackageModule` registration seam. Governance
policy (allowlists, risk tiers, PII scrubbing, audit) is a separate capability
(issue #205) that installs through the extension seam.

> This is a next-major clean break (v8): the previous independent agent engine
> (its own loop, missions and duplicate session/message models) was removed in
> favour of pi. Repository and history are preserved; the public API is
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
  zuraffa_agent: ^8.0.0-dev.52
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

The architecture — the pi / Zuraffa split, where each v8 capability lives, the
tool trust boundary and the isolate split — is documented in
[`docs/pi-wrapper-architecture.md`](docs/pi-wrapper-architecture.md).

## Installing the `zrf` CLI

`zuraffa_agent` ships exactly one executable, `zrf`
(`bin/zfa_agent.dart` is the internal Dart entrypoint filename). It is
installed through Dart's global package activation:

```bash
# install (or upgrade to the latest published version)
dart pub global activate zuraffa_agent

# upgrade a pinned activation to the first line that ships `zrf`
dart pub global activate zuraffa_agent:^8.0.0-dev.52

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

The threat model — prompt injection via tool output, secret
exfiltration, MCP server impersonation, and model-vendor data exposure —
lives in [SECURITY.md](SECURITY.md) together with the per-threat
mitigations and the vulnerability reporting channel. High-risk tools
(`RiskTier.confirm` / `RiskTier.admin`, spec 034) are gated behind an
approval callback at dispatch. Please report vulnerabilities through
[GitHub Security Advisories](https://github.com/arrrrny/zuraffa_agent/security/advisories/new)
— not the issue tracker.

## Privacy

zuraffa_agent is a runtime you embed — your application is the data
controller, and your UI is where its data flows must be disclosed.
[PRIVACY.md](PRIVACY.md) documents exactly what leaves the machine (per
LLM vendor and per MCP server), what the runtime persists on local disk
and for how long, and the disclosure and consent duties you take on as a
consumer.
[docs/DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md) maps where each class of
data is processed and how to keep it inside your jurisdiction (vendor
regions, DPAs, self-hosted gateways). Third-party package licenses for
this repository are bundled in
[THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt) — generated from
`pubspec.lock` by `tool/generate_third_party_notices.dart`; do not edit
it by hand.

## Models and providers

pi owns provider and model calls, streaming and the wire protocols; the
wrapper carries none of them. A host picks a model with
`AgentRuntimeConfig.modelProvider` / `modelId`. The `zrf` CLI reads them from
the environment: `ZFA_AGENT_MODEL_PROVIDER` (default `openai`),
`ZFA_AGENT_MODEL_ID`, the key from `ZFA_AGENT_API_KEY` or pi's
`<PROVIDER>_API_KEY`, `ZFA_AGENT_CONTEXT_WINDOW` (default 128000) and
`ZFA_AGENT_SYSTEM_PROMPT`. The [pi package](https://pub.dev/packages/pi)
documents the providers and models it supports.

## License

BSD-3-Clause. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Configuring the runtime

`AgentRuntimeConfig` carries what the host decides: the model
(`modelProvider`, `modelId`), an optional `systemPrompt`, `thinkingLevel`,
the `toolNames` pi should expose, and the optional `market`
(`ZfaMarketContext`). `AgentPortRegistry` bundles the seven host-injected
ports (credentials, storage, egress, telemetry, artifacts, approvals,
lifecycle). Pass both to `ZuraffaAgent` and call `open()` to get pi's own
`Conversation`:

```dart
import 'package:zuraffa_agent/zuraffa_agent.dart';

Future<void> main() async {
  final agent = ZuraffaAgent(
    config: AgentRuntimeConfig.fromTrusted(
      modelProvider: 'openai',
      modelId: 'gpt-4o',
      systemPrompt: 'Research the topic.',
      toolNames: const ['read', 'bash'],
    ),
    ports: AgentPortRegistry(
      credentials: InMemoryAgentCredentialPort(),
      storage: InMemoryAgentStoragePort(),
      egress: InMemoryAgentEgressPort(),
      telemetry: InMemoryAgentTelemetryPort(),
      artifacts: InMemoryAgentArtifactPort(),
      approvals: InMemoryAgentApprovalPort(),
      lifecycle: InMemoryAgentLifecyclePort(),
    ),
  );

  final conversation = await agent.open();
  print(conversation);
}
```

The `InMemory*` adapters are the shipped pure-Dart implementations; a real
host implements the same port interfaces over its own credential store,
storage, HTTP client and telemetry. Capabilities (governance, approvals,
artifacts, MCP, eval, observability) install through the single extension
seam: `open(extensions: [ZuraffaExtension(id: …, beforeToolCall: …)])`,
where each hook is pi's own function type.

## Sessions and migration

pi owns the canonical session tree, transcripts and compaction. The wrapper
projects pi's JSONL tree into Zuraffa's reactive `ZfaStore` through
`PiSessionSync`; `AgentSessionDocument` and `AgentTurnRecord` are disposable
projections that can be rebuilt from the tree at any time.

Session-maintenance use cases over pi's tree are exported from
`session_maintenance_usecases.dart`:

- `CompactSessionUseCase` drives pi's context-window summarization under the
  `CompactionPolicy` union (`CompactionDisabled`, `CompactionThreshold`,
  `CompactionSummarize`).
- `BranchSessionUseCase` moves pi's leaf to another tree node.
- `LoadAgentSkillsUseCase` discovers `AGENTS.md` instruction files and
  `SKILL.md` skills.

For v7 sessions, `LegacySessionMigrator` converts a legacy JSONL session into
a pi tree (idempotently) and projects it into the store; see
[`docs/migration-v7-to-v1.md`](docs/migration-v7-to-v1.md) and
[`example/migration_v7_to_v1.dart`](example/migration_v7_to_v1.dart). The v7
session backup, restore and retention API is no longer part of the public
surface: the session tree and its lifecycle belong to pi.
