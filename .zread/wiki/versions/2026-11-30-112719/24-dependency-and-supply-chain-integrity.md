`zuraffa_agent` is a thin wrapper over `pi`, which means its own code surface is small but its **dependency surface is the product**: everything the runtime actually does is reached through packages resolved from pub.dev. This page documents the four mechanisms that keep that surface auditable — a committed lockfile with content hashes, CI gates that fail on drift, deterministic third-party license notices, and a publish path that cannot upload unreviewed code — and it records where the declared gates and the actual tree currently disagree.

## The Integrity Model: Four Layers, One Artifact

Supply-chain integrity here is not a single scanner; it is a chain in which each layer consumes the output of the previous one. The **committed `pubspec.lock`** is the root artifact: Dependabot diffs it, the freshness gate resolves against it, the notices generator parses it, osv-scanner scans it, and every `pub get` in CI is forced to agree with it. Remove the lockfile and every downstream control loses its meaning, which is why the repository consciously overrides the "libraries don't commit lockfiles" convention.

```mermaid
flowchart TD
    A["pubspec.yaml<br/>caret constraints"] -->|dart pub get| B["pubspec.lock<br/>85 pinned entries + sha256"]
    B --> C["--enforce-lockfile<br/>every CI pub get"]
    B --> D["Dependabot<br/>weekly update PRs"]
    B --> E["dependency-freshness<br/>majors-behind gate"]
    B --> F["THIRD_PARTY_NOTICES.txt<br/>generated, drift-gated"]
    B --> G["osv-scanner<br/>advisory vuln scan"]
    C --> H["PR merge gate<br/>spec-pipeline"]
    F --> H
    H --> I["v* tag → publish.yml<br/>dry-run + approval + ordered upload"]
```

Sources: [ARCHITECTURE.md](ARCHITECTURE.md#L154-L177), [pubspec.lock](pubspec.lock#L1-L14), [pipeline.yml](.github/workflows/pipeline.yml#L66-L70)

## Layer 1 — The Declared Surface

The root package declares five runtime dependencies and five dev dependencies, all as caret ranges over published packages. The only non-obvious entry is `pi: ^0.2.0`, the wrapped runtime itself; the rest are the Zuraffa ecosystem packages plus code generation and serialization tooling. The SDK floor is `^3.11.0`, while CI pins the toolchain to `3.13.7` for gates whose output must not drift with the moving `stable` channel.

| Dependency | Range | Role |
|---|---|---|
| `pi` | `^0.2.0` | The wrapped agent runtime (loop, providers, transcripts) |
| `zuraffa` | `^7.6.1` | Host composition root / DI |
| `zorphy`, `zorphy_annotation` | `^2.5.1` | Declarative spec entities |
| `json_annotation` | `^4.12.0` | Serialization annotations |
| dev: `build_runner`, `json_serializable`, `lints`, `mocktail`, `test` | — | Codegen, lint, and test tooling |

Every direct dependency resolves from **pub.dev over HTTPS** — the lockfile contains 85 entries, all `source: hosted`, with no `git` or `path` entries in the resolved graph. That matters because a git dependency can only be pinned to a commit SHA or release tag, never a moving branch tip; the resolution policy states this explicitly and treats a hosted release as the preferred end state.

Sources: [pubspec.yaml](pubspec.yaml#L27-L43), [ARCHITECTURE.md](ARCHITECTURE.md#L154-L162)

## Layer 2 — The Lockfile as the Reviewed Artifact

Each of the 85 lockfile entries carries the fields that make a resolution reproducible and tamper-evident: the host URL, the package name, a `sha256` content hash, and the dependency classification (`direct main`, `direct dev`, or `transitive` — currently 5 / 5 / 75). The content hash is described in the architecture as **the pin that survives a registry compromise of version metadata**: even if pub.dev served different bytes under the same version string, the hash in the committed lockfile would not match.

```mermaid
flowchart LR
    subgraph LockEntry["one pubspec.lock entry"]
      N["name: analyzer"] --- V["version: 14.7.0"]
      V --- S["sha256: 6c39bd54…"]
      S --- U["url: https://pub.dev"]
      U --- D["dependency: transitive"]
    end
    U -.->|archive fetched| T["api/archives/analyzer-14.7.0.tar.gz"]
    S -.->|verified by pub| T
```

The enforcement mechanism is uniform: **every `pub get` in every workflow runs with `--enforce-lockfile`** (pipeline format, verify matrix, notices, coverage, pana, eval, dispatch, publish pre-flight). A constraint edited without re-resolving, or a floor with no published version, fails fast instead of silently re-resolving to whatever the registry serves that minute. The upgrade procedure is correspondingly narrow: edit the constraint, run `dart pub get`, review the lockfile diff — new transitive packages are the review surface — and commit both files together; never hand-edit the lock.

Sources: [pubspec.lock](pubspec.lock#L1-L14), [ARCHITECTURE.md](ARCHITECTURE.md#L163-L185), [pipeline.yml](.github/workflows/pipeline.yml#L66-L70)

## Layer 3 — Blocking Gates vs. Advisory Signals

The pipeline deliberately splits dependency controls into two tiers. **Blocking** gates protect the integrity of the artifact and its legal notices; **advisory** jobs surface information that is not yet trustworthy enough to hold a merge hostage — the workflow comments state the reasoning plainly: a weekly alarm that is permanently red gets ignored.

| Job | Workflow | Trigger | Blocking? | What it asserts |
|---|---|---|---|---|
| `third-party-notices` | pipeline | PR | **Yes** | Regenerated notices match the committed file byte-for-byte |
| `verify` (attribution step) | pipeline | PR | Warning only | Ported sources still carry MIT attribution markers |
| `dry-run` | publish | PR | **Yes** | All five packages publish with `0 warnings` |
| `osv-scanner` | pipeline | PR | No (`continue-on-error`) | Known advisories against `pubspec.lock` |
| `pana` | pipeline | PR | No | pub.dev score parity, pinned pana `0.23.19` |
| `pub-outdated` | dependency-freshness | Mon 03:00 UTC | Yes (in its own workflow) | No direct dependency behind its latest major |
| Dependabot | — | Weekly | PR-based | Update PRs for the pub ecosystem |

The osv-scanner job also demonstrates the same "pin what you execute" discipline applied to tooling rather than libraries: it downloads a **pinned v2.7.0 binary and verifies it against the published `SHA256SUMS`** before running it.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L149-L183), [pipeline.yml](.github/workflows/pipeline.yml#L255-L299), [publish.yml](.github/workflows/publish.yml#L55-L111), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L1-L43), [dependabot.yml](.github/dependabot.yml#L1-L17)

### Freshness policy and Dependabot scope

The freshness gate fails only when a **direct** dependency is behind its latest major; transitive majors and advisory-affected current versions degrade to `::warning` annotations. Dependabot is scoped to the root package alone, and the configuration explains why: the federated subpackages resolve through `path` overrides to sibling checkouts, which Dependabot's update environment cannot resolve, and their external dependency surface is essentially the Flutter SDK. Practical hygiene guidance for contributors appears in the contributing guide, including the warning that any `path:` entries in `dependency_overrides` exist only on the maintainer's machine and must be removed on a fresh clone.

Sources: [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L3-L11), [dependabot.yml](.github/dependabot.yml#L11-L17), [CONTRIBUTING.md](CONTRIBUTING.md#L18-L21)

## Third-Party Notices: Deterministic Generation, Not Hand Maintenance

`THIRD_PARTY_NOTICES.txt` (3,597 lines covering all 85 locked packages) is a **generated artifact**, and the generator is engineered so that regeneration is a reliable CI operation rather than a best-effort script. It parses the committed lockfile, fetches each hosted package's archive from `api/archives/<name>-<version>.tar.gz`, extracts license files from the gzip-compressed tar — handling ustar prefix fields, GNU longname (`typeflag L`) and pax extended headers so deep paths survive — and renders a byte-identical document across runs on the same lockfile.

```mermaid
flowchart TD
    L["pubspec.lock"] --> P["parseLock → 85 LockedPackage"]
    P --> W["6 concurrent workers<br/>3 attempts, exp. backoff, 90s timeouts"]
    W --> X["extractLicenseFiles<br/>tar.gz → license candidates"]
    X --> Y["pickLicenseText<br/>exact name → prefix → shallowest path"]
    Y --> R["renderDocument<br/>sorted, no timestamps"]
    R --> O["THIRD_PARTY_NOTICES.txt"]
    W -->|any fetch fails| F["exit 2 — nothing written"]
```

Three design decisions carry the integrity weight. **Determinism**: no timestamps, stable sort, stable wording, and the CI job pins the SDK to `3.13.7` so output cannot drift with a toolchain bump. **Fail-closed on fetch errors**: six workers with exponential backoff; if any license fetch still fails, the tool exits `2` and writes nothing, so a partial notices file can never be committed. **No silent omission**: packages whose archive ships no license file, and all non-hosted dependencies, render an explicit `UNKNOWN` marker with a resolution URL instead of being dropped — over-inclusion is treated as the legally safe direction, since the lockfile alone cannot separate dev-only from runtime transitive closures.

| Exit code | Meaning | Operator action |
|---|---|---|
| `0` | Notices written | Commit the regenerated file |
| `1` | `pubspec.lock` missing or parsed to zero packages | Run from the package root |
| `2` | ≥1 license fetch failed after retries | Rerun (transient pub.dev errors) |

Sources: [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L1-L31), [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L130-L243), [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L358-L430), [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt#L1-L22), [pipeline.yml](.github/workflows/pipeline.yml#L155-L183)

## Attribution for Ported Code

Dependencies are not the only third-party content in the tree: the package carries **ported and adapted software** from `pi_agent` and `dart_agent_core`, both MIT-licensed. `NOTICE` records the upstream branches, copyright holders, and the specific ported components (tool schema validation, SKILL.md loader, prompt templates, local execution environment, SSE parser). The pipeline's attribution gate checks for those markers (`dart_agent_core`, `pi_agent`, `Zechner`, `Memex`) and emits a `::warning::` when a change lands without them — a heuristic reminder rather than a hard block, and it is the only automated coverage for this obligation.

Sources: [NOTICE](NOTICE#L1-L14), [pipeline.yml](.github/workflows/pipeline.yml#L149-L153)

## Federated Subpackages: Overrides as the Weak Point

The four member packages under `packages/` are version-locked to the root (`zuraffa_agent: ^7.6.1`) and each declares a single `dependency_overrides` entry pinning `xml: 7.1.0` — a fleet-wide policy that keeps graphs still pulling the abandoned `minio` (xml 6.x) resolvable. Overrides are the one place where the resolved graph can diverge from the declared constraints, which is exactly why the publish gate treats a stray `path:` dependency as a pre-flight validation failure and why Dependabot excludes these packages.

| Package | Version | Publisher | External surface |
|---|---|---|---|
| `zuraffa_agent` (root) | 8.0.0 | `dart pub publish` | 5 hosted deps |
| `zuraffa_agent_platform_interface` | 7.6.1 | `flutter pub publish` | Flutter SDK + root |
| `zuraffa_agent_android` / `_ios` / `_macos` | 7.6.1 | `flutter pub publish` | Flutter SDK + root + interface |

Note the **mono-version mismatch**: the root is at `8.0.0` while all four members remain at `7.6.1`, and the publish workflow's mono-version check requires all five pubspecs to agree before a tag release can proceed.

Sources: [packages/zuraffa_agent_android/pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L20-L30), [pubspec.yaml](pubspec.yaml#L15-L15), [publish.yml](.github/workflows/publish.yml#L164-L190)

## Publish-Time Integrity

Publication is where supply-chain controls become irreversible, and `publish.yml` is built around that fact. On every PR a matrix runs `pub publish --dry-run` across all five packages and asserts the literal sentence `Package has 0 warnings` — not merely a zero exit code, because `--dry-run` exits 0 while reporting warnings. On a `v*` tag, the job runs in the `pub-dev` GitHub environment with required reviewers, so a tag push alone cannot publish; it validates **every** package still to be published before the first upload, because published versions are immutable and unretractable. Credentials are the pub.dev OAuth `credentials.json` (written `chmod 600` at runtime, never a PAT in the workflow body), and each dependent package is preceded by a poll of `pub.dev/api/packages/<name>/versions/<v>` so a constraint is never validated against an index that does not yet serve it. Tag runs are excluded from `cancel-in-progress` to avoid a half-released fleet.

Sources: [publish.yml](.github/workflows/publish.yml#L1-L53), [publish.yml](.github/workflows/publish.yml#L93-L111), [publish.yml](.github/workflows/publish.yml#L119-L210), [publish.yml](.github/workflows/publish.yml#L211-L266), [PUBLISH.md](PUBLISH.md#L26-L32)

## Verified Drift: Declared Controls Without Implementations

Three references in documentation and workflow configuration point at files that are **not present in the tree** as of this writing. They are recorded here rather than omitted, because a gate that cannot execute is worse than no gate — it produces a false sense of coverage.

| Reference | Declared in | State in tree |
|---|---|---|
| `tool/check_dependency_freshness.dart` (run by the freshness workflow) | dependency-freshness.yml | Absent — `tool/` contains only `check_coverage.dart` and `generate_third_party_notices.dart` |
| `test/dependency_hygiene_test.dart` (unit test for the majors-behind policy) | dependency-freshness.yml comment | Absent |
| `test/supply_chain_integrity_test.dart` (enforces the resolution policy) | ARCHITECTURE.md | Absent |

The practical consequence: the weekly `dependency-freshness` run would fail at its final step, and the resolution-strategy policy in the architecture document is currently enforced by review and by `--enforce-lockfile` alone rather than by a test.

Sources: [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L5-L11), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L40-L43), [ARCHITECTURE.md](ARCHITECTURE.md#L150-L152)

## Operator Playbooks

**Upgrade a dependency.** Edit the constraint in `pubspec.yaml` → `dart pub get` → review the `pubspec.lock` diff (version bumps and new transitive packages) → `dart run tool/generate_third_party_notices.dart` → commit `pubspec.yaml`, `pubspec.lock`, and `THIRD_PARTY_NOTICES.txt` together. The PR fails on any of the three being out of sync.

**Reproduce the gates locally before pushing.**

```bash
dart pub get --enforce-lockfile
dart analyze --fatal-infos
dart test -j 2
dart run tool/generate_third_party_notices.dart   # must produce no git diff
```

**Respond to an advisory.** An osv-scanner finding is advisory by design; triage it against the locked version, upgrade through the procedure above, and flip `continue-on-error` to `false` on the osv-scanner job only once published advisories are worth gating on — the same promotion path the workflow comments describe for `pana`.

Sources: [ARCHITECTURE.md](ARCHITECTURE.md#L178-L185), [CONTRIBUTING.md](L23-L31), [pipeline.yml](.github/workflows/pipeline.yml#L278-L299)

## Where to Go Next

The lockfile and notices are the *what*; the surrounding controls explain the *why*. Read [Security, Privacy, and Data Residency](23-security-privacy-and-data-residency) for the threat model and vulnerability-reporting channel that these gates support, [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing) for how the blocking and advisory tiers fit the whole pipeline, and [Federated Platform Packages (Android, iOS, macOS)](18-federated-platform-packages-android-ios-macos) for why the member packages sit outside Dependabot's reach. For the codegen and receipt machinery that also produces committed artifacts, see [zfa Code Generation, Entities, and Run Receipts](20-zfa-code-generation-entities-and-run-receipts).