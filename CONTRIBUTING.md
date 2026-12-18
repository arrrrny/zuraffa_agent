# Contributing to zuraffa_agent

Thanks for contributing! This guide covers the basics of getting a change in,
and — importantly for this repo — which files under `.zfa/` and `.workflow/`
are source you should commit versus generated artifacts you never commit.

## Getting started

This is a pure Dart package (Dart SDK `^3.8.0`, see `pubspec.yaml`):

```bash
git clone https://github.com/arrrrny/zuraffa_agent.git
cd zuraffa_agent
git checkout -b fix/<issue>-<short-slug>
dart pub get
```

Optional git hooks (format the staged files on commit; analyze + unit lane on
push) are managed by `hooksman`:

```bash
dart run hooksman register   # after clone; HOOKSMAN=0 skips a hook
```

> If `pubspec.yaml` carries a `dependency_overrides:` section with `path:`
> entries, those point at local copies that only exist on the maintainer's
> machine — remove them before `pub get` on a fresh clone.

## Tests, format, analyze

- Always run the suite with a **concurrency cap** — an uncapped suite can
  saturate the host: `dart test -j 2`.
- `dart format .` must produce no diffs.
- `dart analyze` must be clean (the pipeline gate runs
  `dart analyze --fatal-infos`).

### Real-provider e2e lane

`test/e2e/` drives the real SUBQ endpoint (the pi loop, the wrapper runtime
and session, isolate/supervisor/daemon/CLI, resilience). Every test there is
tagged `integration`, so it runs only through the preset — which is serial
(concurrency 1) on purpose, so the lane never turns into a load test:

```bash
dart test -P integration test/e2e
```

Credentials are resolved at run time by `test/e2e/support/subq_e2e.dart` and
never live in the repo. Either:

- export them: `SUBQ_API_KEY`, plus optional `SUBQ_BASE_URL`, `SUBQ_MODEL`
  and `SUBQ_CONTEXT_WINDOW`; or
- rely on `~/.kimi-code/config.toml` — the `[providers.SUBQ]` section, its
  active API key, and the default model's metadata.

Without either source the tests skip with a stated reason. The nightly
`integration` job exports the SUBQ secrets (falling back to
`LLM_BASE_URL` / `LLM_MODEL` / `KIMI_API_KEY`) and runs the same preset
serially.

## Required status checks

Branch protection on `master` mirrors the CI workflows — a PR is
mergeable only when all of these status checks are green (issue #140):

| Check | What it gates |
|---|---|
| `ci / dart` | shared `reusable-dart.yml`: `dart analyze --fatal-infos`, `dart format`, `zci manifest-check --profile ecosystem-dart`, `dart test -j 2` |
| `ci / mutation` | shared `reusable-mutation.yml`: `zmutation_gate` in diff mode over the committed `mutation-scope.xml` (auto-scope stays off until the runner inference is released), 100% kill floor |
| `spec-pipeline / format` | `dart format .` produces no diff |
| `spec-pipeline / verify` | `dart analyze --fatal-infos`, `dart test -j 2` (unit lane), runtime-purity and attribution gates |
| `spec-pipeline / coverage` | `zci coverage` over this package's own `lib/`, at the committed floor in `coverage-floor.txt` (ratchet: `test/coverage_floor_ratchet_test.dart`) |
| `spec-pipeline / pana` | pub.dev package score |
| `spec-pipeline / osv-scanner` | dependency vulnerability scan |
| `spec-pipeline / pipeline` | aggregate pipeline gate |

The `nightly-verification` workflow (mutation, load, fixture-drift, and the
`dart test -P integration` integration lane) runs on a schedule; it is the
only lane that exercises the integration tier and stays advisory for PRs.
Keep this table in sync with `.github/workflows/` when jobs are added,
removed, or renamed. `reusable-federated-plugin.yml` is not wired into
`ci.yml` yet: the published `zuraffa_ci` does not carry the `federated-plugin`
manifest profile, so the `packages/` workspace keeps its `spec-pipeline /
federated` job instead.

## `.zfa/` and `.workflow/`: source vs generated

The agent engine and the spec-driven delivery pipeline write runtime state
into `.zfa/` and `.workflow/`. Only the deliberately-committed parts below
belong in version control; everything listed as **generated** is ignored via
`.gitignore` and must never be committed.

| Path | Class | What it is |
|---|---|---|
| `.zfa/context.json` | **Source — commit** | Checked-in agent configuration (domain root, generated/manual zones, workflow commands). |
| `.zfa/corpus/` | **Source — commit** | Eval-harness baseline corpus (golden inputs the evals run against). |
| `.zfa/manifests/` | **Source — commit** | Corpus manifest describing what the eval baseline contains. |
| `.zfa/receipts/` | **Kept — commit** | `proof.v2` attestations for committed generated `*.zfa.dart` artifacts (artifact path + SHA-256), written by `scripts/attest_generated_receipts.sh`. |
| `.zfa/receipts/archive/` | **Kept — commit** | Superseded `proof.v1` receipts from the zfa 6.x TDD pipeline, retained for traceability. `zfa proof check` cannot verify them; do not move them back. |
| `.zfa/plans/plan_<id>.json` | **Kept — commit** | Individual plan snapshots retained as records. |
| `.zfa/plans/last_run_*` | **Generated — never commit** | Snapshot of the last executed plan per capability; rewritten on every run. |
| `.zfa/runs/` | **Generated — never commit** | Per-run records (turns, tool invocations, usage ledger), including generated file contents. |
| `.workflow/WORKFLOW.md` | **Source — commit** | The spec-driven delivery workflow documentation. |
| `.workflow/state/` | **Generated — never commit** | Live pipeline state for the current run (stage logs, `stages.done`, review notes). |
| `.workflow/state-archive/` | **Generated — never commit** | Archived pipeline state from completed runs. |

Rule of thumb: if the file is produced by an agent run or a pipeline stage
(`zfa` run output, `scripts/pipeline.sh` state), it is generated. If a fresh
clone needs the file for the tool, evals or config to work, it is source.

### `zfa proof check` and generated artifacts

`zfa proof check` requires one `proof.v2` receipt per committed generated
`*.zfa.dart` artifact. No `zfa` command writes that receipt shape yet
(arrrrny/zuraffa_codegen#726), so `scripts/attest_generated_receipts.sh`
writes them from the committed artifacts, and `--check` re-verifies them
without writing. Run it after regenerating anything under `lib/`:

```bash
./scripts/attest_generated_receipts.sh          # rewrite receipts
./scripts/attest_generated_receipts.sh --check  # verify, exit 1 on drift
zfa proof check
```

### If generated artifacts end up committed anyway

Untrack them without deleting the local copies, and make sure the pattern is
in `.gitignore` first:

```bash
git rm --cached -r .zfa/runs/
git rm --cached .zfa/plans/last_run_*
git rm --cached -r .workflow/state-archive/
git commit -m "chore: untrack generated .zfa/.workflow artifacts"
```

## Pull requests

- One PR per issue, kept tightly scoped to what the issue describes.
- Reference the issue with `Closes #<n>` in the PR body.
- Tests green (`dart test -j 2`), `dart format .` and `dart analyze` clean
  before you push.
- PRs are reviewed by the forklift review pool — never merge a PR yourself,
  even if it looks finished (see `AGENTS.md`).
