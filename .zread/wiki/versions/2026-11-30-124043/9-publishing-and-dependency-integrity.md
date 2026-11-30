This page documents the release machinery of the `zuraffa_agent` fleet: how five federated packages reach pub.dev without ever leaving a half-released graph behind, and how the repository keeps its dependency surface auditable — lockfile pinning, weekly freshness alarms, Dependabot coverage, and a *generated* third-party notices file that fails the build when it drifts. It is written for maintainers who need to cut a release, debug a red packaging gate, or reason about what the archive actually contains.

## The Fleet Topology and Publish Order

The unit of release is not a package but a **fleet of five**: the pure-Dart root plus four federated members. Ordering is forced by declared constraints — every member depends on `zuraffa_agent`, and the three platform members additionally depend on `zuraffa_agent_platform_interface` — so the publish sequence is a topological sort of the internal graph, not a preference. Because pub.dev versions are immutable and unretractable, the order is also the *risk* order: the root goes first and cannot be pulled back if a member later fails validation.

```mermaid
graph LR
  A["1. zuraffa_agent<br/>(root, pure Dart)"] --> B["2. zuraffa_agent_platform_interface"]
  B --> C["3. zuraffa_agent_android"]
  B --> D["4. zuraffa_agent_ios"]
  B --> E["5. zuraffa_agent_macos"]
  A -.->|"members also declare<br/>zuraffa_agent: ^version"| C
  A -.-> D
  A -.-> E
```

The toolchain split follows from the dependency declarations rather than taste: the members declare `flutter: {sdk: flutter}`, which `dart pub publish` refuses, so they publish via `flutter pub publish`, while the root keeps the literal `dart pub publish`. One Flutter action provisions both, pinned to `3.47.9` — deliberately *not* the members' `flutter: ">=3.44.0"` floor, because the committed resolution (`dependency_overrides: xml: 7.1.0`, analyzer `14.7.0`) requires Dart `^3.13.0` and the 3.44.0 SDK ships Dart 3.12.0, which fails `pub get`.
Sources: [publish.yml](.github/workflows/publish.yml#L1-L28), [publish.yml](.github/workflows/publish.yml#L60-L92), [pubspec.lock](pubspec.lock#L14-L24), [zuraffa_agent_platform_interface/pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L1-L27)

## Two Gates: Packaging Drift on PRs, Release on Tags

Publishing is split across two triggers so that packaging breakage is discovered by the cheapest possible event. Every pull request runs a five-leg matrix `pub publish --dry-run`, one leg per package, with `fail-fast: false` so a broken member cannot mask the state of the other four. The assertion is on the sentence `Package has 0 warnings`, not on the exit code, because `--dry-run` exits 0 while reporting warnings; hints are tolerated since every member prints the `Non-dev dependencies are overridden in pubspec.yaml` notice produced by its committed `xml` override.

```mermaid
flowchart TD
  PR["pull_request"] --> M["matrix: 5 packages<br/>pub get --enforce-lockfile<br/>publish --dry-run"]
  M --> G{"'Package has 0 warnings'?"}
  G -- no --> RF["fail PR check"]
  TAG["push tag v*"] --> V["mono-version check<br/>all 5 pubspecs"]
  V -->|mismatch| RF
  V -->|agree| P["pre-flight validate<br/>every remaining package"]
  P -->|warnings| RF
  P -->|clean| U["1/5 root: dart pub publish --force"]
  U --> W1["poll pub.dev /versions/&lt;v&gt;"]
  W1 --> U2["2/5 platform_interface"]
  U2 --> W2["poll pub.dev"]
  W2 --> U3["3/5 android → 4/5 ios → 5/5 macos"]
```

Concurrency policy encodes the same asymmetry: pull-request runs cancel superseded runs, tag runs never do, because the only run that could cancel a release is another run of the same ref and stopping between two uploads strands an immutable partial fleet.
Sources: [publish.yml](.github/workflows/publish.yml#L30-L53), [publish.yml](.github/workflows/publish.yml#L55-L111), [PUBLISH.md](PUBLISH.md#L15-L33)

## The Mono-Version Invariant (and Its Current Drift)

Fleet policy is one version number across all five packages, enforced mechanically before anything uploads: the tag job strips the `v` from the pushed tag, then `awk`-extracts the `version:` field from the root and every `packages/*/pubspec.yaml`, failing on the first disagreement. On a `workflow_dispatch` resume there is no tag to compare against, so the root pubspec becomes the reference release version. The rationale is asymmetric failure: a member left behind either publishes a stale version under the new tag or fails its own `zuraffa_agent: ^<version>` constraint *after* the root is already uploaded and unretractable.

| Manifest | Declared version | Constrains root as |
|---|---|---|
| `pubspec.yaml` (root) | `8.0.0` | — |
| `packages/zuraffa_agent_platform_interface/pubspec.yaml` | `7.6.1` | `^7.6.1` |
| `packages/zuraffa_agent_android/pubspec.yaml` | `7.6.1` | `^7.6.1` |
| `packages/zuraffa_agent_ios/pubspec.yaml` | `7.6.1` | `^7.6.1` |
| `packages/zuraffa_agent_macos/pubspec.yaml` | `7.6.1` | `^7.6.1` |

The tree as committed violates the invariant: the root is at `8.0.0` while all four members remain at `7.6.1`, and a caret constraint of `^7.6.1` does not admit `8.0.0`. A `v8.0.0` tag pushed against this tree therefore fails at the mono-version step, before any credential is restored — which is the gate working as designed. The install snippet in the README is a third place the version is duplicated (`zuraffa_agent: ^7.3.8`), and the fleet policy requires it to move in the same change as the bump.
Sources: [pubspec.yaml](pubspec.yaml#L8-L19), [zuraffa_agent_android/pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L1-L30), [zuraffa_agent_ios/pubspec.yaml](packages/zuraffa_agent_ios/pubspec.yaml#L1-L23), [zuraffa_agent_macos/pubspec.yaml](packages/zuraffa_agent_macos/pubspec.yaml#L1-L23), [publish.yml](.github/workflows/publish.yml#L164-L190), [README.md](README.md#L49-L53), [PUBLISH.md](PUBLISH.md#L64-L66)

## Lockfile Enforcement as the Integrity Baseline

Every workflow that resolves the graph does so with `dart pub get --enforce-lockfile`, which fails the build when `pubspec.yaml` and the committed `pubspec.lock` drift apart instead of silently re-resolving. This is the load-bearing control for everything else on this page: the notices generator reads the *committed* lock, Dependabot diffs against it, the freshness gate resolves it, and the publish job resolves exactly the graph that was reviewed. The root lock currently pins 85 hosted entries (86 package keys including the root) with `sdks: dart: ">=3.13.0 <4.0.0"`, and the member locks add two SDK-sourced entries for `flutter`.
Sources: [pipeline.yml](.github/workflows/pipeline.yml#L57-L70), [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L25-L43), [nightly.yml](.github/workflows/nightly.yml#L26-L46), [docs.yml](.github/workflows/docs.yml#L44-L52), [pubspec.lock](pubspec.lock#L1-L10)

## Freshness Alarms and Dependabot Coverage

Two independent mechanisms watch for staleness, and they are tuned to different failure economics. The scheduled `dependency-freshness` workflow runs weekly (Mondays 03:00 UTC, off-peak alongside the 02:30 nightly) and is intended to fail only when a **direct** dependency is a major version behind; transitive majors and advisory-affected current versions are demoted to `::warning` annotations, on the stated principle that a permanently red weekly alarm gets ignored. Dependabot is configured for the pub ecosystem on the root directory only — a deliberate exclusion, since the members resolve through `path` overrides to sibling checkouts (including a `zuraffa` override outside the repo) that Dependabot's update environment cannot resolve, and their external surface is essentially the Flutter SDK plus fleet-internal packages.

One verifiable gap: the freshness workflow invokes `dart run tool/check_dependency_freshness.dart` and its header cites a unit test at `test/dependency_hygiene_test.dart`, but neither file exists in the tree — `tool/` contains only `check_coverage.dart` and `generate_third_party_notices.dart`, and `test/` has no hygiene suite. As committed, that scheduled job fails at the gate step rather than reporting majors-behind; the policy is documented and wired but not executable.
Sources: [dependency-freshness.yml](.github/workflows/dependency-freshness.yml#L1-L43), [dependabot.yml](.github/dependabot.yml#L1-L18)

## Third-Party Notices as a Generated Artifact

Attribution is treated as a build product, not a document. `tool/generate_third_party_notices.dart` parses the committed `pubspec.lock`, downloads each locked package's archive from its hosted URL, extracts license files from the tarball, and renders a deterministic, alphabetically sorted `THIRD_PARTY_NOTICES.txt` (currently 3,597 lines) at the repo root. Determinism is a design constraint — no timestamps, stable sort, stable wording — so two runs over the same lockfile are byte-identical and a CI diff is meaningful. The generator's contract is explicit about failure: exit `0` written, `1` lockfile missing or empty, `2` at least one license fetch failed after three attempts with exponential backoff, in which case **nothing is written** so a partial notices file can never be committed.

| Property | Behavior |
|---|---|
| Input | committed `pubspec.lock` (direct, dev, transitive — over-inclusion is the safe direction) |
| Fetch | 6 concurrent workers, 3 attempts, 90 s connect + 90 s stream timeouts |
| License choice | filename priority (`LICENSE` → `COPYING` → `NOTICE` …), ties broken to shallowest path |
| Unresolved | explicit `UNKNOWN` marker with a resolution URL, never a silent drop |
| Non-hosted deps | `Source: <kind> dependency (archive not fetched)` + `UNKNOWN` |

The `third-party-notices` job in `pipeline.yml` closes the loop on every pull request: pinned SDK, `--enforce-lockfile`, regenerate, then fail if `git status --porcelain THIRD_PARTY_NOTICES.txt` is non-empty — porcelain rather than a diff so both a modified and a missing (untracked, recreated) file are caught. A dependency bump that forgets the notices cannot merge. A separate, softer attribution check in the `verify` job emits a warning when no ported-source markers are found under `lib/`.
Sources: [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L1-L32), [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L212-L311), [generate_third_party_notices.dart](tool/generate_third_party_notices.dart#L378-L473), [pipeline.yml](.github/workflows/pipeline.yml#L155-L183), [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt#L1-L21)

## Archive Hygiene: What Actually Ships

The published archive is governed by `.pubignore` plus pub's own exclusions, and both exist because of concrete incidents. The ignore file keeps out `/specs/`, `/handoffs/`, `/scripts/`, `/tool/`, PR working documents, `/build/`, `/.zfa/`, `/.workflow/`, and `/docs/` — the last with a note that pub's layout convention requires top-level `doc/`, so the directory stays in-repo only. The workflow comments record the complementary hazard: `build/`, `.dart_tool/` and gitignored paths never reach the archive, and the tracked `build/test_cache` dills are excluded by the publisher itself, leaving an archive of roughly 635 KB; the release notes record a 47 MB test dill once committed and uploaded.

The subtler hazard is `dependency_overrides`. Every member commits `dependency_overrides: xml: 7.1.0` as fleet-wide policy against a transitively pulled abandoned `minio` (xml 6.x). Pub ignores overrides when *consuming* a hosted package but does not strip them from the archive, so a committed `path:` override would ship as polluted metadata — which is why the release procedure forbids committing development overrides and why the dry-run gate tolerates the override hint rather than treating it as a warning.
Sources: [.pubignore](.pubignore#L1-L23), [publish.yml](.github/workflows/publish.yml#L93-L100), [PUBLISH.md](PUBLISH.md#L40-L59), [zuraffa_agent_macos/pubspec.yaml](packages/zuraffa_agent_macos/pubspec.yaml#L26-L30)

## Credentials, Approval, and Partial-Release Recovery

The publish job runs in the `pub-dev` GitHub environment so a human approves the release before any upload, with a tag/branch policy recommended to stop a tag push from releasing arbitrary code; workflow-level permissions are `contents: read`. Authentication is pub.dev's OAuth credential file, not a GitHub PAT: the `PUB_CREDENTIALS_JSON` secret holds the contents of `~/.pub-cache/credentials.json` minted by one local browser-flow publish, is written to `$PUB_CACHE/credentials.json` with mode `600`, and the legacy `PUB_DEV_PAT` name is still read as a fallback. A missing secret fails with the minting instructions rather than a generic auth error.

Recovery from a partial release is a first-class path. Re-running a tag workflow would re-attempt `1/5`, which pub.dev rejects because the root version is already immutable, so `workflow_dispatch(resume_from=<package>)` ranks the named package against the publish order and starts *after* it; an unknown name is a hard error listing the valid five. Between dependent publishes the job polls `https://pub.dev/api/packages/<name>/versions/<version>` up to 60 times at 10-second intervals — a per-version endpoint that answers 2xx only once that version is resolvable, chosen over grepping the package document because a `"version":"<v>"` substring match can silently stop matching.
Sources: [publish.yml](.github/workflows/publish.yml#L113-L126), [publish.yml](.github/workflows/publish.yml#L142-L210), [publish.yml](.github/workflows/publish.yml#L247-L290), [PUBLISH.md](PUBLISH.md#L23-L33)

## Documentation Publishing as a Second Channel

The same `v*` tag also drives a documentation release, kept in a separate workflow with least-privilege defaults (`contents: read` at workflow level; `pages: write` / `id-token: write` only on the publishing job, in the `github-pages` environment). The pull-request gate runs `dart doc --dry-run` and fails on *any* dartdoc warning — including the `Found N warnings` summary line, not just per-line prefixes — and the tag job applies the identical predicate before uploading, so a tag pushed straight at `main` cannot publish a broken reference. Both jobs pin SDK `3.13.7` for the same reason the format gate does: dartdoc ships inside the SDK, and a moving channel would flip the gate with zero code changes.
Sources: [docs.yml](.github/workflows/docs.yml#L1-L52), [docs.yml](.github/workflows/docs.yml#L70-L118)

## Release Verification Checklist

| Check | Command / gate | Fails when |
|---|---|---|
| Lockfile agrees with manifest | `dart pub get --enforce-lockfile` (every job) | `pubspec.yaml` and `pubspec.lock` drifted |
| Packaging is warning-free | matrix `pub publish --dry-run` per package | output lacks `Package has 0 warnings` |
| Fleet versions agree | mono-version step over 5 pubspecs | any manifest differs from the tag |
| Notices in sync | regenerate + `git status --porcelain` | dependency changed without regenerating |
| No stray `publish_to: none` | manual step 3 of the release procedure | a member would not upload |
| Archive is lean | dry-run packaging note (~635 KB) | build artifacts re-enter the tree |
| Freshness | weekly `dependency-freshness` | direct dependency a major behind (gate script currently absent) |

Cut releases in the documented order, resume rather than retry, and treat any red packaging gate as a fleet-wide signal rather than a single-package problem. For the surrounding lifecycle, continue with [Local Development and CI Verification](7-local-development-and-ci-verification) for the PR gate matrix and [Spec-Driven Delivery and Agent Workflow](8-spec-driven-delivery-and-agent-workflow) for how release-adjacent specs are proposed; the member packages themselves are covered in [Integrating Federated Platform Packages](6-integrating-federated-platform-packages) and [Federated Method-Channel Platform Bridge](23-federated-method-channel-platform-bridge), and the privacy posture behind the notices file in [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls).