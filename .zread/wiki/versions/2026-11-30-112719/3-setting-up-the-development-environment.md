This page takes a new contributor from a clean checkout to a verified local development environment. It focuses on the commands and guardrails needed to work on `zuraffa_agent` safely; runtime construction and contribution review are covered separately in [Quick Start: Opening Your First pi Runtime](2-quick-start-opening-your-first-pi-runtime) and [Contributing and the Pull-Request Lifecycle](4-contributing-and-the-pull-request-lifecycle).

## What You Need Before Cloning

`zuraffa_agent` is a **pure Dart package** at the repository root, but the repository also contains four federated Flutter packages. The root package declares Dart `^3.11.0`, while CI pins the formatting, coverage, and reproducibility jobs to Dart `3.13.7`; using that pinned SDK locally gives the closest match to the required checks. Flutter is needed only when working in `packages/`, whose manifests require Flutter `>=3.44.0` and Dart `^3.8.0`. The root analysis configuration deliberately excludes `packages/**`, so the root and federated packages are separate analysis contexts.

| Area | Toolchain | Why it matters |
|---|---|---|
| Root package | Dart `^3.11.0`; CI-pinned `3.13.7` | Dependency resolution, generation, tests, formatting, and coverage |
| Federated packages | Flutter `>=3.44.0` | Android, iOS, macOS, and platform-interface development |
| Local CI simulation | Bash and Python 3 | `scripts/local_ci.sh` parses and executes workflow steps locally |
| Spec pipeline | `kimi`, Dart, and GitHub CLI (`gh`) | Required by the optional spec-driven automation preflight |

Sources: [pubspec.yaml](pubspec.yaml#L27-L43), [pipeline.yml](.github/workflows/pipeline.yml#L19-L43), [analysis_options.yaml](analysis_options.yaml#L9-L18), [zuraffa_agent_android/pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L9-L24), [local_ci.sh](scripts/local_ci.sh#L1-L12), [pipeline.sh](scripts/pipeline.sh#L44-L65)

## Clone and Create a Working Branch

Start with a normal clone and create a focused branch before changing code. The repository’s fleet guidance additionally requires PR/issue work to happen in a task-specific clone under `/tmp`, rather than in `~/Developer`; that rule matters when you are working through the automated review pool.

```bash
git clone https://github.com/arrrrny/zuraffa_agent.git
cd zuraffa_agent
git checkout -b fix/<issue>-<short-slug>
```

A fresh clone should not need local-only `dependency_overrides`. If you encounter `path:` overrides in a checkout, treat them as maintainer-local metadata and remove them before dependency resolution. Do not commit such overrides: the publishing guide explicitly says they remain in package metadata and must stay out of the tree.

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L7-L20), [AGENTS.md](AGENTS.md#L135-L150), [PUBLISH.md](PUBLISH.md#L37-L52)

## Install Dependencies and Generate Code

Run dependency resolution from the repository root. The committed `pubspec.lock` is part of the reproducible setup, and CI uses `--enforce-lockfile` to detect drift between the manifest and lockfile. For a local check that mirrors CI, use:

```bash
dart pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
```

Generation is not optional for a complete development setup. `build.yaml` enables Zorphy and `json_serializable` generation over `lib/src/**` and `test/**`; the package’s domain entities are Zorphy-generated. The build configuration also excludes `lib/src/engine/events/engine_event.dart` from JSON generation to preserve a tracked placeholder. Generated files such as `*.g.dart` and `*.zorphy.dart` should not be hand-edited.

```mermaid
flowchart LR
    A[Clone repository] --> B[Install Dart/Flutter]
    B --> C[dart pub get --enforce-lockfile]
    C --> D[build_runner generation]
    D --> E[Format and analyze]
    E --> F[Run capped tests]
    F --> G[Run local CI gate]
```

Sources: [pubspec.yaml](pubspec.yaml#L27-L43), [build.yaml](build.yaml#L1-L33), [README.md](README.md#L73-L80), [pipeline.yml](.github/workflows/pipeline.yml#L35-L43), [check_coverage.dart](tool/check_coverage.dart#L29-L42)

## Understand the Workspace Layout

The root is the app-facing package; the `packages/` directory contains the platform implementation and shared interface. Root commands should be run at the root unless you are deliberately developing a federated package.

```text
.
├── lib/                         # Root package source and public exports
├── test/                        # Root unit and architecture-guard tests
├── tool/                        # Coverage and notices utilities
├── packages/                    # Flutter federated packages
│   ├── zuraffa_agent_platform_interface/
│   ├── zuraffa_agent_android/
│   ├── zuraffa_agent_ios/
│   └── zuraffa_agent_macos/
├── scripts/                     # Local CI and spec pipeline drivers
├── .github/workflows/           # CI and release definitions
├── build.yaml                   # Root code generation configuration
├── dart_test.yaml               # Test tiers and concurrency defaults
└── pubspec.lock                 # Committed dependency resolution
```

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L77), [packages/zuraffa_agent_platform_interface/README.md](packages/zuraffa_agent_platform_interface/README.md#L1-L11), [CONTRIBUTING.md](CONTRIBUTING.md#L50-L72)

## Run the Local Verification Loop

The repository requires capped test concurrency. Use `dart test -j 2`, keep formatting clean, and make analysis fatal on informational findings, matching the CI gate. The default test configuration is the unit lane; integration-tagged tests are skipped unless explicitly selected with `-P integration`.

```bash
dart format .
dart analyze --fatal-infos
dart test -j 2
```

For an integration run, use `dart test -j 2 -P integration`. The integration lane can require live credentials in CI, but tests are designed to self-skip when the required secrets are absent. Do not raise test concurrency on a shared development host.

| Command | Purpose | Local expectation |
|---|---|---|
| `dart format .` | Formatting | No diff |
| `dart analyze --fatal-infos` | Static analysis | Clean |
| `dart test -j 2` | Unit lane | Pass |
| `dart test -j 2 -P integration` | Integration tier | Pass or explicitly skip without credentials |
| `./scripts/local_ci.sh --plan` | Show local CI steps | No commands executed |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L22-L46), [dart_test.yaml](dart_test.yaml#L10-L37), [AGENTS.md](AGENTS.md#L261-L280), [nightly.yml](.github/workflows/nightly.yml#L121-L172)

## Reproduce the CI Gate Locally

`scripts/local_ci.sh` is the preferred way to answer “would CI pass?” because it reads `.github/workflows/*` at runtime instead of maintaining a second copy of the gate. It defaults to the `pull_request` event, runs jobs in order, and reports unsupported GitHub contexts rather than guessing. Secrets can be supplied explicitly with `LOCAL_CI_SECRET_<NAME>` or through `LOCAL_CI_SECRETS`; values are masked in output.

```bash
./scripts/local_ci.sh --list
./scripts/local_ci.sh --plan
./scripts/local_ci.sh
./scripts/local_ci.sh --job verify
```

The local runner cannot reproduce Linux, GitHub-hosted actions, or repository secrets exactly. It prints those limitations and skips affected steps with a reason. Treat a local-only failure caused by untracked or ignored files as distinct from a CI failure unless you intentionally pass `--strict`.

Sources: [local_ci.sh](scripts/local_ci.sh#L14-L57), [local_ci.sh](scripts/local_ci.sh#L60-L75), [AGENTS.md](AGENTS.md#L197-L259)

## Coverage and Generated Notices

Coverage is a separate CI job with an **80% minimum over hand-written `lib/` lines**. Generated `.g.dart` and `.zorphy.dart` files are reported but not gated. The coverage directory must be removed before each run because the coverage test command appends data; stale data can only inflate the measured result.

```bash
rm -rf coverage
dart test -j 2 --exclude-tags=integration --coverage=coverage
dart run coverage:format_coverage --lcov --in=coverage --out=coverage/lcov.info --report-on=lib
dart run tool/check_coverage.dart coverage/lcov.info 80
```

If you change dependencies, regenerate the third-party notices from the committed lockfile and commit the result:

```bash
dart run tool/generate_third_party_notices.dart
```

The notices file is generated content; never edit it manually. CI regenerates it and fails on drift.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L185-L235), [check_coverage.dart](tool/check_coverage.dart#L1-L42), [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L1-L31), [pipeline.yml](.github/workflows/pipeline.yml#L155-L183)

## Optional: Spec Pipeline and `zfa` Workflow

The root package carries a `package_mode: true` marker in `zfa.yaml`, and `.zfa/context.json` defines the generated and manual zones. The bootstrap script runs six specs in dependency order through `scripts/pipeline.sh`; the pipeline’s preflight requires `kimi`, `dart`, and `gh`, plus a successful headless `kimi` round trip. Use `--dry-run` to inspect the order without executing it.

```bash
./scripts/bootstrap.sh --dry-run
./scripts/pipeline.sh <spec-slug> --dry-run
```

Generated pipeline state belongs under `.workflow/state/` and must not be committed. The committed `.zfa/context.json`, corpus, manifests, receipts, and plan snapshots are source or retained records; run output and `last_run_*` files are generated.

Sources: [zfa.yaml](zfa.yaml#L1-L13), [context.json](.zfa/context.json#L1-L35), [bootstrap.sh](scripts/bootstrap.sh#L1-L13), [pipeline.sh](scripts/pipeline.sh#L1-L25), [CONTRIBUTING.md](CONTRIBUTING.md#L50-L72)

## Troubleshooting

| Symptom | Check | Action |
|---|---|---|
| `pub get` resolves differently | `pubspec.yaml` versus `pubspec.lock` | Use `dart pub get --enforce-lockfile`; do not commit a re-resolved lock unless intended |
| Analyze fails only on generated code | `build_runner` output is stale | Re-run generation with `--delete-conflicting-outputs` |
| Tests overwhelm the host | Test concurrency | Use `dart test -j 2`; never use an uncapped run |
| Local CI skips a step | GitHub context or platform limitation | Read the printed reason; supply an approved local secret only when appropriate |
| Coverage seems too high | Existing `coverage/` data | Delete `coverage/` before rerunning the coverage sequence |
| Flutter package does not resolve at root | Wrong working directory | Run Flutter commands inside the relevant `packages/` member |
| Spec pipeline cannot start | Preflight tools | Install/verify `kimi`, `dart`, and `gh`; use `--dry-run` to inspect first |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L18-L28), [local_ci.sh](scripts/local_ci.sh#L26-L57), [pipeline.sh](scripts/pipeline.sh#L44-L65), [check_coverage.dart](tool/check_coverage.dart#L14-L24)

## Next Step

Once the environment is verified, continue with [Quick Start: Opening Your First pi Runtime](2-quick-start-opening-your-first-pi-runtime), then read [Contributing and the Pull-Request Lifecycle](4-contributing-and-the-pull-request-lifecycle) before opening a pull request.