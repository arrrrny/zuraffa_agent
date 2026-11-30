This page documents the **verification spine** of `zuraffa_agent`: the exact commands a developer runs locally, the mechanism that reproduces the GitHub Actions gate on a developer machine without duplicating it, and the job topology that branch protection enforces on every pull request. The governing design principle is **single-source verification** — the local gate and the remote gate execute the *same* workflow definition, so "is CI green?" has a real, reproducible answer before code ever leaves the machine. Everything here is verified against the repository's scripts, workflows, and configuration; agent-driven spec delivery is covered separately in [Spec-Driven Delivery and Agent Workflow](8-spec-driven-delivery-and-agent-workflow), and release/dependency integrity in [Publishing and Dependency Integrity](9-publishing-and-dependency-integrity).

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L1-L28), [scripts/local_ci.sh](scripts/local_ci.sh#L1-L12)

## Prerequisites and Initial Setup

The package is **pure Dart** with no Flutter dependency, constrained to SDK `^3.11.0`. A fresh clone needs only the Dart SDK and a `pub get`; the one trap to know about is that a maintainer's `pubspec.yaml` may carry `dependency_overrides:` with `path:` entries pointing at local copies that do not exist on your machine — remove them before resolving on a fresh clone.

| Tool | Requirement | Verified by |
|---|---|---|
| Dart SDK | `^3.11.0` (per `pubspec.yaml`) | `dart pub get` |
| Git | clone + branch workflow | — |
| `kimi` CLI, `gh` | only for the agent pipeline (`scripts/pipeline.sh`) | pipeline preflight |
| `python3` | only for `local_ci.sh` (it embeds a Python runner) | script header |

Sources: [pubspec.yaml](pubspec.yaml#L27-L43), [CONTRIBUTING.md](CONTRIBUTING.md#L7-L20), [scripts/pipeline.sh](scripts/pipeline.sh#L44-L66)

## The Local Verification Loop

Three commands constitute the local gate, and they mirror the CI `verify` job exactly: **`dart format .` must produce no diffs**, **`dart analyze` must be clean under `--fatal-infos`**, and the suite must run with a **concurrency cap** (`dart test -j 2`) because an uncapped suite can saturate the host. The static-analysis strictness is defined in `analysis_options.yaml`: the package keeps strict type-checking (`strict-casts`, `strict-inference`, `strict-raw-types`) while excluding `packages/**`, since each federated subpackage analyzes in its own context.

Test execution is tiered through `dart_test.yaml`. The **default run is the unit lane** — fast, concurrency 4, `slow`-tagged tests excluded, and `integration`-tagged tests *skipped with a stated reason* rather than silently running. The integration tier is a first-class preset that runs serially (concurrency 1) and un-skips the tag:

| Command | Lane | Concurrency | Behavior |
|---|---|---|---|
| `dart test` | unit (default) | 4 | excludes `slow`, skips `integration` with reason |
| `dart test -P integration` | integration | 1 (serial) | runs live-LLM tests for real |
| `dart test -j 2` | unit, capped | 2 | the form CI and CONTRIBUTING mandate |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L22-L28), [analysis_options.yaml](analysis_options.yaml#L1-L33), [dart_test.yaml](dart_test.yaml#L10-L37)

## Reproducing CI Locally with `local_ci.sh`

The central insight of the local gate is that it **does not duplicate the workflow**. `scripts/local_ci.sh` parses `.github/workflows/*` at run time, selects the workflow whose triggers match the event being simulated (default: `pull_request`), and executes its jobs and steps in order — edit the workflow and the local run changes with it, with no second copy to drift. The script is a thin Bash entry point that resolves the repo root and then `exec`s an embedded Python 3 program implementing the runner.

```mermaid
flowchart TD
    A[./scripts/local_ci.sh] --> B[Parse .github/workflows/*]
    B --> C{Select workflow for event}
    C -->|default: pull_request| D[Expand strategy.matrix cross product]
    D --> E[Execute jobs and steps in order]
    E --> F{Step outcome}
    F -->|pass| G[✓ ran]
    F -->|continue-on-error| H[⚠ advisory, as in CI]
    F -->|fail on gitignored path| I[⚠ local-only, not a CI failure]
    F -->|hard fail| J[✗ failed — stop unless --keep-going]
    G & H & I & J --> K[Summary: ran / checked / skipped / advisory / local-only / failed]
```

The runner is deliberately honest about **what it cannot reproduce**, printing each limitation instead of guessing: the platform (CI is `ubuntu-latest`; `sudo apt-get install` becomes a local presence probe), GitHub contexts (`${{ secrets.* }}`, `${{ inputs.* }}`, `${{ vars.* }}`, and friends cause a step to be SKIPPED with the reason printed), and `uses:` actions (toolchain setups become version *assertions* against the local tool; checkout/cache/artifact actions are noted as no-ops). Secrets are the one context an operator can supply for real — `LOCAL_CI_SECRET_<NAME>=…` or `LOCAL_CI_SECRETS="<NAME>,…"` — and the report prints secret *names* only, masking any value a step echoes to `***` exactly as GitHub masks log output.

| Flag | Effect |
|---|---|
| `--plan` | print every step that would run, execute nothing |
| `--list` | list workflows, triggers, and jobs |
| `--job <id>` | run a single job by id |
| `--event <name>` | simulate a different trigger (e.g. `push`) |
| `--keep-going` | do not stop at the first failure |
| `-v` | echo each command before running it |
| `--strict` | count failures on gitignored/untracked paths as real |

Two failure-classification behaviors deserve emphasis. First, a failure whose every mentioned path lives in a gitignored or untracked location is reported as **local-only** — CI's clean checkout cannot have that file, so it is not a CI failure (pass `--strict` to count it anyway). Second, `continue-on-error: true` failures are **advisory** locally, exactly as in CI. The exit status is 0 only when every executed step passed.

Sources: [scripts/local_ci.sh](scripts/local_ci.sh#L14-L70), [scripts/local_ci.sh](scripts/local_ci.sh#L1360-L1450), [scripts/local_ci.sh](scripts/local_ci.sh#L1664-L1740)

## What CI Enforces: The `spec-pipeline` Workflow

Every pull request targeting `main`/`master` triggers the `spec-pipeline` workflow, with one run per PR ref (superseded runs are cancelled). The gate is a set of named jobs, each visible as a distinct check in the PR list:

| Job | SDK | Gates | Advisory? |
|---|---|---|---|
| `format` | pinned 3.13.7 | `dart format --set-exit-if-changed` over `lib test tool example` | no |
| `verify` | matrix: stable + beta | `dart analyze --fatal-infos`, `dart test -j 2`, runtime-purity gate, attribution gate | no |
| `third-party-notices` | pinned 3.13.7 | `THIRD_PARTY_NOTICES.txt` must match `pubspec.lock` | no |
| `coverage` | pinned 3.13.7 | ≥ 80% line coverage over hand-written `lib/` | no |
| `pana` | stable | pub.dev scoring parity (pana 0.23.19) | yes |
| `osv-scanner` | — | vulnerability scan of committed `pubspec.lock` (pinned v2.7.0) | yes |
| `eval` | stable | golden suites vs. real models; skips cleanly without `LLM_API_KEY` | no |
| `pipeline` | stable | full spec chain, **manual dispatch only** | no |

The `verify` job's **runtime-purity gate** (constitution VII) is worth internalizing: `dart:io` may be imported *only* by an explicit allowlist of interface-backed I/O adapters (session stores, transports, the usage ledger, the audit sink, and similar). Any new file importing `dart:io` fails the gate until it is consciously reviewed and added to the allowlist with a justification comment. A companion guard test, `test/no_forbidden_imports_test.dart`, scans `lib/` sources to assert the absence of browser packages, parallel runtimes (`LlmToolLoop`, `MissionRunner`), and global service-locator reads (`GetIt.instance`).

The SDK-pinning rationale is consistent across jobs: `format`, `third-party-notices`, and `coverage` pin **3.13.7** so their output cannot drift with the moving stable channel, while `verify` deliberately rides stable *and* beta — testing both channels is that matrix's entire point.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L1-L43), [pipeline.yml](.github/workflows/pipeline.yml#L45-L153), [pipeline.yml](.github/workflows/pipeline.yml#L155-L183), [test/no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L60)

## The Coverage Gate

Coverage runs as its own job so the expensive tracing executes once on the pinned SDK rather than once per matrix leg. The procedure is exact and order-sensitive: `rm -rf coverage` first (because `dart test --coverage=DIR` **appends** to an existing directory), then `dart test -j 2 --exclude-tags=integration --coverage=coverage`, then `format_coverage` to lcov, then `tool/check_coverage.dart coverage/lcov.info 80`. The gate tool exits 0 at/above threshold, 1 below it, and 2 on usage errors, and it partitions results into two buckets:

| Bucket | Measured at landing (pinned 3.13.7) | Policy |
|---|---|---|
| hand-written `lib/` | 86.32% (7400/8573) | **gated, floor 80** |
| generated (`*.g.dart`, `*.zorphy.dart`) | 18.55% (598/3224) | reported, not gated |
| total `lib/` | 67.80% (7998/11797) | reported |

The policy is one-directional: **raise the threshold deliberately; never lower it to make a red run green.** The baseline lives in exactly one place — the header of `tool/check_coverage.dart` — and the workflow comments point there rather than restating numbers that would go stale. The lcov artifact is uploaded on every run (even failures), and the Codecov upload is explicitly optional/advisory with `fail_ci_if_error: false`.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L185-L253), [tool/check_coverage.dart](tool/check_coverage.dart#L1-L47)

## Nightly Verification (Advisory)

Beyond the PR gate, the `nightly-verification` workflow runs on a 02:30 UTC schedule (plus manual dispatch) and is **non-blocking by design** — every gate step carries `continue-on-error: true`, so a red nightly never blocks a PR; each job still publishes its numbers as artifacts for cross-run diffing. Its five jobs are mutation testing (dmuti over the wire/state zone with a ≥ 80% mutant-kill-rate gate, plus the formalized manual rubric), load benchmarks (JSONL session append at 1k/10k/100k, MissionRunner wall-clock, failover latency), fixture-drift detection against provider API references, the **live-LLM integration lane** (`dart test -P integration` — the only lane that exercises the integration tier, self-skipping safely when secrets are unset), and the nightly eval suite. Branch protection on `master` mirrors the `spec-pipeline` checks; the nightly stays advisory for PRs.

Sources: [nightly.yml](.github/workflows/nightly.yml#L1-L30), [nightly.yml](.github/workflows/nightly.yml#L121-L172), [CONTRIBUTING.md](CONTRIBUTING.md#L30-L48)

## Troubleshooting Guide

| Symptom | Diagnosis | Resolution |
|---|---|---|
| `local_ci.sh` SKIPs a step with a context reason | the step needs `${{ secrets.* }}` / `${{ github.* }}` with no local value | supply `LOCAL_CI_SECRET_<NAME>=…`; otherwise the skip is expected fidelity behavior |
| Step fails locally but only names gitignored paths | local-only failure, impossible in CI's clean checkout | clean the artifact or pass `--strict` to count it |
| `dart pub get` fails on a fresh clone | maintainer `dependency_overrides:` with `path:` entries | remove the overrides section, re-run |
| `format` check fails with zero code changes | local SDK formatter differs from pinned 3.13.7 | format with 3.13.7, or accept the CI-pinned result |
| Coverage job fails despite green tests | stale `coverage/` directory merged into the measurement | `rm -rf coverage` before measuring (the gate does this; replicate it) |
| Purity gate fails on a new `dart:io` import | constitution VII allowlist is explicit | justify and add the adapter to the allowlist in `pipeline.yml` |
| Integration tests "pass" trivially | default lane skips `integration`-tagged tests by design | run `dart test -P integration` (serial) |

Sources: [scripts/local_ci.sh](scripts/local_ci.sh#L26-L57), [CONTRIBUTING.md](CONTRIBUTING.md#L18-L28), [pipeline.yml](.github/workflows/pipeline.yml#L77-L148)

## Where to Go Next

Having internalized the verification spine, the natural progression is: **[Spec-Driven Delivery and Agent Workflow](8-spec-driven-delivery-and-agent-workflow)** for the `scripts/pipeline.sh` / `scripts/bootstrap.sh` agent chain that consumes this gate (its `test` stage literally runs `dart analyze --fatal-infos` and `dart test`), then **[Publishing and Dependency Integrity](9-publishing-and-dependency-integrity)** for how the same lockfile discipline extends to release. For the architectural "why" behind the purity and governance gates, continue to **[Architecture & Runtime Design](10-architecture-and-runtime-design)** and **[Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls)**.