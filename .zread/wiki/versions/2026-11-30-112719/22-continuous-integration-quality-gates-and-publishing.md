This page documents the automation that stands between a pull request and a published package: five GitHub Actions workflows, the local runner that reproduces them, the stage-gated spec pipeline that produces the changes in the first place, and the pub.dev release sequence for the five-package fleet. The organizing principle across all of it is **a gate is either blocking or advisory, and the workflow file says which** — `continue-on-error: true` is the marker that separates a merge blocker from a signal. Everything here is verified against the workflow files at HEAD; the closing section records where the automation and the tree have drifted apart, because that drift is operationally relevant.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L1-L16), [publish.yml](.github/workflows/publish.yml#L1-L28), [CONTRIBUTING.md](CONTRIBUTING.md#L30-L48)

## The Gate Topology

Five workflows share the same repository but fire on disjoint events, and only one of them can block a merge. `spec-pipeline` and the `docs` dry-run and `publish` dry-run jobs run on `pull_request`; `nightly-verification` and `dependency-freshness` run on cron; `publish` and the docs deploy run on `v*` tags. Concurrency is scoped per ref everywhere, with one deliberate asymmetry: PR runs cancel superseded work, while tag runs never cancel, because a cancelled publish leaves immutable, unretractable versions behind.

```mermaid
flowchart TD
    PR[pull_request opened / updated] --> SP[spec-pipeline]
    PR --> PD[publish: dry-run matrix]
    PR --> DD[docs: docs-dry-run]
    TAG[push tag v*] --> PB[publish: publish fleet]
    TAG --> DP[docs: publish-docs to Pages]
    CRON[cron 02:30 UTC daily] --> NV[nightly-verification]
    MON[cron 03:00 UTC Mondays] --> DF[dependency-freshness]
    MANUAL[workflow_dispatch] --> SP
    MANUAL --> PB
    MANUAL --> DF

    SP --> BLOCK{BLOCKING}
    PD --> BLOCK
    DD --> BLOCK
    DF --> BLOCK
    NV --> ADV[advisory: continue-on-error]
    PB --> RELEASE[pub.dev release]
```

| Workflow | Trigger | Blocking? | What it proves |
|---|---|---|---|
| `spec-pipeline` | `pull_request` on main/master, manual dispatch | Yes (except `pana`, `osv-scanner`) | Format, analyze, unit tests, runtime purity, notices sync, ≥80% coverage |
| `publish` (dry-run job) | `pull_request` | Yes | All five packages still pass `pub publish --dry-run` with zero warnings |
| `docs` (`docs-dry-run`) | `pull_request` | Yes | `dart doc` renders the public API with zero warnings |
| `publish` (publish job) | `v*` tag, manual `resume_from` | Release path | Fleet mono-version, pre-flight validation, ordered upload |
| `docs` (`publish-docs`) | `v*` tag, manual | Release path | dartdoc build → GitHub Pages deploy |
| `nightly-verification` | Cron 02:30 UTC, manual | No — every gate step is advisory | Mutation kill-rate, load benchmarks, fixture drift, live-LLM integration lane, evals |
| `dependency-freshness` | Cron Mondays 03:00 UTC, manual | Yes within its own run | No direct dependency is behind its latest major |

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L3-L16), [publish.yml](.github/workflows/publish.yml#L30-L52), [docs.yml](.github/workflows/docs.yml#L22-L31), [nightly.yml](.github/workflows/nightly.yml#L1-L29), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L1-L29)

## The Pull-Request Gate, Job by Job

`spec-pipeline` is the merge gate, and its jobs are deliberately narrow so a red check names its own cause. The **format** job is separate from `analyze` for exactly that reason, and it pins the SDK to `3.13.7` rather than riding `stable`: a moving formatter would fail the gate with zero code changes. It runs `dart pub get --enforce-lockfile` first because `dart format` reads the package language version to select tall style, and without a resolved config it falls back to a lower default and disagrees with the committed formatting. The **verify** job is the only matrixed job (`stable` and `beta`, `fail-fast: false`), and it carries three gates beyond analyze and test: a runtime-purity gate that greps `lib/src/` for `import`/`export` of `dart:io` and fails on any file not in a hand-maintained allowlist of I/O adapters, and an attribution gate that warns when ported sources carry no MIT markers.

Every job resolves dependencies with `--enforce-lockfile`, so `pubspec.yaml` and the committed `pubspec.lock` cannot drift apart silently — the resolved graph stays auditable and scannable, which is also what makes the notices, OSV, and freshness gates meaningful.

| Job | SDK | Gate | Advisory |
|---|---|---|---|
| `format` | 3.13.7 (pinned) | `dart format --set-exit-if-changed` | No |
| `verify` | stable, beta | `dart analyze --fatal-infos`, `dart test -j 2`, dart:io purity, attribution | No (attribution warns) |
| `third-party-notices` | 3.13.7 | Regenerates `THIRD_PARTY_NOTICES.txt`, fails on any diff | No |
| `coverage` | 3.13.7 | ≥80% line coverage over hand-written `lib/` | No |
| `pana` | stable | pub.dev score parity | Yes |
| `osv-scanner` | n/a (pinned v2.7.0) | Vulnerability scan of `pubspec.lock` | Yes |
| `eval` | stable | pass@k over golden suites, needs `LLM_API_KEY` | Skips cleanly without the secret |
| `pipeline` | stable | Full spec chain, manual dispatch only | n/a |

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L19-L43), [pipeline.yml](.github/workflows/pipeline.yml#L45-L153), [pipeline.yml](.github/workflows/pipeline.yml#L155-L183), [pipeline.yml](.github/workflows/pipeline.yml#L255-L299)

Two of these gates deserve their own explanation. The **third-party notices** job does not compare text — it re-runs `tool/generate_third_party_notices.dart`, which parses the committed lockfile, downloads each locked package's archive from pub.dev, extracts the license verbatim, and renders a deterministic, alphabetically sorted file. The job then fails if `git status --porcelain` shows any change, so a dependency bump that forgets the notices cannot merge. Exit code 2 from the generator means at least one license fetch failed and nothing was written, which is what prevents a partial notices file from ever being committed. The **purity gate** matches import and export *directives* only, not the raw string `dart:io` — matching bare text was a false-positive factory that tripped on doc comments explaining that a file does *not* use `dart:io`. New I/O adapters must be added to the allowlist with a justification comment, which turns each `dart:io` in the engine into a reviewed decision.

Sources: [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L1-L30), [pipeline.yml](.github/workflows/pipeline.yml#L77-L148), [pipeline.yml](.github/workflows/pipeline.yml#L172-L183)

## The Coverage Gate

Coverage runs as its own job rather than a matrix leg because VM coverage tracing is expensive and SDK-sensitive; it runs once on the pinned SDK. The measurement excludes the `integration` tag, since a skipped test still emits an empty `.vm.json` that `format_coverage` cannot parse, and the raw directory is wiped first because `dart test --coverage=DIR` *appends* — stale isolate data from a previous run can only ever raise the number the gate checks.

The threshold policy lives in exactly one place, the header of `tool/check_coverage.dart`, and the workflow deliberately does not restate the baseline: a stale copy is worse than none, because it is what the next reviewer quotes. The gate splits `lib/` into two buckets and gates only the hand-written one.

| Bucket | Measured at landing | Role |
|---|---|---|
| Hand-written `lib/` | 86.32% (7400/8573) | Gated, floor 80 |
| Generated (`*.g.dart`, `*.zorphy.dart`) | 18.55% (598/3224) | Reported, not gated |
| Total `lib/` | 67.80% (7998/11797) | Reported |

Exit codes are part of the contract: `0` at or above threshold, `1` below it (the CI failure), `2` for a usage error — an unreadable report, an unparsable threshold, or a report that measured no gated lines. The last case matters because `NaN < threshold` is false, so without the guard an empty measurement would pass silently. The lcov file is uploaded as the `coverage-lcov` artifact on every run, and the Codecov upload is explicitly non-blocking with `fail_ci_if_error: false` since no token is configured.

Sources: [check_coverage.dart](tool/check_coverage.dart#L1-L39), [check_coverage.dart](tool/check_coverage.dart#L169-L259), [pipeline.yml](.github/workflows/pipeline.yml#L185-L253), [.gitignore](.gitignore#L30-L33)

## Test Tiers and Which Lane Runs Them

`dart_test.yaml` defines two lanes, and CI runs each in exactly one place. The default lane is the **unit** lane: `slow` is excluded and `integration` is *skipped with a stated reason* rather than silently run. The `integration` preset un-skips that tag and forces `concurrency: 1`, because live-provider tests must not race each other. Pull requests run only the unit lane — secrets are not available to `pull_request` workflows — so the live-LLM path is exercised exclusively by the nightly integration job, which is safe to schedule unconditionally: with the operator's secrets unset the tests self-skip with a reason.

That nightly job also demonstrates a subtle correctness requirement: it sets `shell: bash` so the runner uses `-eo pipefail`, without which `| tee` would mask a real test failure and leave the log as the only trace. Its output is uploaded under `if: always()` so "skipped for lack of secrets", "ran and passed", and "ran and failed" are distinguishable from the artifact list rather than from a red step buried in a log.

Sources: [dart_test.yaml](dart_test.yaml#L1-L36), [nightly.yml](.github/workflows/nightly.yml#L121-L172), [pipeline.yml](.github/workflows/pipeline.yml#L73-L75)

## Scheduled and Advisory Verification

The nightly runs four advisory jobs — mutation testing with an ≥80% kill-rate threshold plus a formalized manual mutant rubric, load benchmarks for JSONL append and failover latency, LLM fixture drift against provider documentation, the integration lane, and eval suites. None of them can block a merge, both because they carry `continue-on-error: true` and because a scheduled run has no PR to block; their value is the artifact each publishes, which makes a regression diffable rather than silent.

`dependency-freshness` is the one scheduled workflow that is genuinely blocking within its own run: `dart run tool/check_dependency_freshness.dart` fails when a *direct* dependency is behind its latest major, while transitive majors and advisory-affected current versions surface as `::warning` annotations. The reasoning is stated in the file and is worth internalizing: a weekly alarm that is permanently red gets ignored. The policy is unit-testable and locally runnable for the same reason. Dependabot covers the same ecosystem weekly over the committed lockfile, root package only, because the federated members resolve through `path:` overrides that Dependabot's update environment cannot resolve.

Sources: [nightly.yml](.github/workflows/nightly.yml#L31-L119), [nightly.yml](.github/workflows/nightly.yml#L174-L212), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L1-L43), [dependabot.yml](.github/dependabot.yml#L1-L22)

## Reproducing the Gate Locally

`scripts/local_ci.sh` exists because a red check with no steps executed is noise, not signal. Its design decision is the important part: **it does not duplicate the workflow**. It parses `.github/workflows/*` at run time, selects the workflow whose triggers match the simulated event (default `pull_request`), expands the matrix as a cross product with `include`/`exclude` merged the way GitHub does, and executes the jobs and steps in dependency order. Edit the workflow and the local run changes with it, so there is no second copy to drift.

The runner is equally explicit about what it cannot reproduce, and skips loudly instead of guessing: Linux (the step *set* is identical, the platform is not, and `sudo apt-get install` becomes a local presence probe), `${{ secrets.* }}` / `inputs.*` / `steps.*` / `github.event.*` (a step needing one is skipped with the reason printed), `uses:` actions (toolchain setups become a version assertion against the local tool; checkout, cache, and artifact actions are noted as no-ops), `container:` jobs, and Windows runners. `continue-on-error` is honoured as advisory, and a failure whose every mentioned path lives in a gitignored or untracked directory is reported as **local-only** rather than as a red gate, since CI's clean checkout does not have those paths. Operators can supply real secret values via `LOCAL_CI_SECRET_<NAME>=…` or `LOCAL_CI_SECRETS="<NAME>,…"`; the report names which secrets were real and which were blanked, and masks supplied values to `***` in both echoed and captured output.

| Invocation | Effect |
|---|---|
| `./scripts/local_ci.sh` | Run every job of the auto-selected gate, in order |
| `./scripts/local_ci.sh --plan` | Print every step that would run, execute nothing |
| `./scripts/local_ci.sh --job coverage` | Run one job by id |
| `./scripts/local_ci.sh --event push` | Simulate the push-triggered workflow selection |
| `./scripts/local_ci.sh --keep-going` | Do not stop at the first failure |
| `./scripts/local_ci.sh --strict` | Count local-only failures as real |

Sources: [local_ci.sh](scripts/local_ci.sh#L1-L40), [local_ci.sh](scripts/local_ci.sh#L371-L380), [local_ci.sh](scripts/local_ci.sh#L1973-L2030), [local_ci.sh](scripts/local_ci.sh#L2032-L2060)

## The Spec Pipeline That Produces the Change

Upstream of CI sits `scripts/pipeline.sh`, the stage driver that chains `spec → plan → tasks → implement → test → review → patch → test → merge`, invoking a headless coding agent per stage. Its architecture is a **gate per stage**: a stage only advances when its exit condition passes, and completed stages are recorded in `.workflow/state/<spec>/stages.done` so a resumed run skips them. `gate_test` is the same predicate CI applies — `dart analyze --fatal-infos` plus a green `dart test` — and `gate_impl` additionally refuses to pass while any task checkbox is unchecked or any analyzer error or warning remains. A preflight validates the executor contract with a headless round-trip and three retries, keeping each attempt's stdout and stderr as evidence, because a transient quota or network error must not kill the run. The halt condition is absolute: the first generator misfire writes `misfire.md` and stops the pipeline, and no stage may proceed past it. `scripts/bootstrap.sh` simply runs the six spec pipelines in dependency order.

Sources: [pipeline.sh](scripts/pipeline.sh#L1-L20), [pipeline.sh](scripts/pipeline.sh#L46-L96), [pipeline.sh](scripts/pipeline.sh#L98-L140), [bootstrap.sh](scripts/bootstrap.sh#L1-L12)

## Publishing the Fleet

Publishing is where the workflow's caution is highest, because pub.dev versions are immutable and unretractable. The PR gate is a matrix `pub publish --dry-run` over all five packages with `fail-fast: false`, so one broken member cannot hide the state of the other four, and it asserts the sentence `Package has 0 warnings` rather than merely a zero exit code — `--dry-run` exits 0 while reporting warnings. The root keeps the literal `dart pub publish`; the four federated members publish through `flutter pub publish` because they declare `flutter: {sdk: flutter}` and `dart pub publish` refuses Flutter-SDK dependencies. Both jobs pin Flutter 3.47.9, chosen not from the members' `>=3.44.0` floor but from what the tree actually resolves with: the `xml: 7.1.0` override requires Dart ^3.13.0, and 3.47.9 bundles Dart 3.13.7.

```mermaid
sequenceDiagram
    participant Dev
    participant CI as publish.yml
    participant Env as GitHub env pub-dev
    participant Pub as pub.dev
    Dev->>CI: bump version + CHANGELOG, tag v<version>, push
    CI->>CI: verify fleet mono-version (5 pubspecs + tag)
    CI->>CI: restore OAuth credentials.json (mode 600)
    CI->>CI: pre-flight validate every remaining package
    Note over CI,Env: human approval gate blocks all uploads
    Env-->>CI: approved
    CI->>Pub: 1/5 zuraffa_agent (dart pub publish --force)
    CI->>Pub: poll /versions/<v> until 2xx (up to 10 min)
    CI->>Pub: 2/5 platform_interface
    CI->>Pub: poll until resolvable
    CI->>Pub: 3/5 android, 4/5 ios, 5/5 macos
```

Four mechanisms make a partial release recoverable rather than fatal. The **mono-version check** compares all five pubspecs and, on a tag push, the tag itself, failing before any upload if a member disagrees — a member left behind either publishes a stale version or fails its own `zuraffa_agent: ^<version>` constraint *after* the root is already immutable. The **pre-flight** step validates every package still to be published before the first upload, for the same reason. The **propagation wait** polls `https://pub.dev/api/packages/<name>/versions/<v>` and requires a 2xx, not a substring match against the package document, which can silently stop matching. And **`resume_from`** ranks the publish order so a re-run starts at the next unpublished package instead of re-attempting 1/5, which pub.dev would reject. The credential is pub.dev's OAuth `credentials.json` stored in `PUB_CREDENTIALS_JSON` (legacy name `PUB_DEV_PAT` still read as fallback), and the job runs in the `pub-dev` environment so a required human reviewer stands between a tag push and an upload.

Sources: [publish.yml](.github/workflows/publish.yml#L55-L111), [publish.yml](.github/workflows/publish.yml#L113-L163), [publish.yml](.github/workflows/publish.yml#L164-L240), [publish.yml](.github/workflows/publish.yml#L241-L311), [PUBLISH.md](PUBLISH.md#L1-L45)

Packaging hygiene is enforced from two other directions. `.pubignore` keeps `/specs/`, `/scripts/`, `/tool/`, `/docs/`, `/build/`, `/.zfa/`, `/.workflow/`, and the PR working documents out of the archive — note that `docs/` is excluded because the pub layout convention requires `doc/`, so the directory stays in-repo only. `PUBLISH.md` records the two failure modes that motivated the gate: a 47 MB test dill was once committed under `build/`, and `dependency_overrides` must never be committed because pub does not strip them from the archive, it only ignores them in hosted packages.

Sources: [.pubignore](.pubignore#L1-L22), [PUBLISH.md](PUBLISH.md#L46-L66), [publish.yml](.github/workflows/publish.yml#L93-L111)

## Documentation as a Gate

`docs.yml` applies the same predicate twice. On pull requests, `dart doc --output=/tmp/doc --dry-run` renders the whole public API in memory and fails on **any** warning, not just errors, because `dart doc` only exits non-zero on errors while unresolved `[symbol]` references are warnings — and a broken public-API doc link is breakage. The check anchors on both the per-line diagnostics and the stable summary line (`Found N warnings`), so a reworded prefix cannot turn the gate silently green. On `v*` tags the same predicate guards the real build before `configure-pages`, `upload-pages-artifact`, and `deploy-pages` run; a tag pushed straight at master never passed the PR gate, so refusing to publish a warning-bearing reference is what keeps a broken API off the hosted site. The workflow declares `contents: read` at the top level and re-grants `pages: write` / `id-token: write` only inside the publish job, so the job that checks out PR content can never inherit a repo-level write default.

Sources: [docs.yml](.github/workflows/docs.yml#L1-L31), [docs.yml](.github/workflows/docs.yml#L33-L68), [docs.yml](.github/workflows/docs.yml#L70-L120)

## Drift Register: Where Automation and Tree Disagree

The following are verifiable at HEAD and matter when you next touch this automation. They are recorded here rather than silently fixed because each is a decision about intent, not a typo.

| Observation | Evidence | Consequence |
|---|---|---|
| Root is `8.0.0`, all four members are `7.6.1` | `pubspec.yaml` line 15 vs each member's line 5 | The tag job's mono-version step fails before any upload until the fleet is aligned |
| `format` job formats `example`, but no `example/` directory exists | `pipeline.yml` L37-L43; 8.0.0 removed `example/` per `CHANGELOG.md` L3 | The blocking format gate is exposed to a missing-path error |
| `verify` comment says it matches `dart_test.yaml`'s `concurrency: 2`; the file declares `4` | `pipeline.yml` L73-L75 vs `dart_test.yaml` L4 | Comment is stale; the `-j 2` flag is the effective cap |
| `CONTRIBUTING.md` lists `pana`, `osv-scanner`, and `pipeline` as required checks | `CONTRIBUTING.md` L35-L42 | `pana`/`osv-scanner` are `continue-on-error`; `pipeline` only runs on manual dispatch — branch protection cannot require what never reports |
| Nightly and eval jobs invoke tools absent from `tool/` | `nightly.yml` L47-L53, L85, L109; `pipeline.yml` L329 reference `mutation_rubric.dart`, `benchmark/`, `check_llm_fixture_drift.dart`, `run_eval_suites.dart`; `tool/` holds only `check_coverage.dart` and `generate_third_party_notices.dart` | Those steps fail (advisory) or skip; the 8.0.0 clean break removed the engine-era scripts |
| `dependency-freshness` cites a unit test that does not exist | `dependency-freshness.yml` L4-L6 references `test/dependency_hygiene_test.dart` | The policy is currently ungated by tests |

Sources: [pubspec.yaml](pubspec.yaml#L15-L15), [zuraffa_agent_android/pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L5-L5), [CHANGELOG.md](CHANGELOG.md#L1-L3), [pipeline.yml](.github/workflows/pipeline.yml#L37-L43), [nightly.yml](.github/workflows/nightly.yml#L47-L53), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L1-L6)

## Where to Go Next

The gates above verify properties of code whose architecture is documented elsewhere: [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails) explains what the unit lane actually asserts and how the `no_forbidden_imports` guard relates to the purity gate; [The Spec-Driven Delivery Pipeline](19-the-spec-driven-delivery-pipeline) covers the stage contract that `scripts/pipeline.sh` enforces; [Dependency and Supply-Chain Integrity](24-dependency-and-supply-chain-integrity) expands on the lockfile, notices, OSV, and freshness gates; and [Security, Privacy, and Data Residency](23-security-privacy-and-data-residency) covers the secret-handling and data-egress posture that the `pub-dev` environment and credential restore steps depend on. For the release mechanics themselves, `PUBLISH.md` remains the canonical operator checklist that `publish.yml` was written to make executable.