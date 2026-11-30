This page is the operational half of getting started: what a change set must look like before you open a pull request, what the automation does to it after you open it, and which files you are allowed to commit at all. It assumes you already have a working toolchain from [Setting Up the Development Environment](3-setting-up-the-development-environment) and that you understand what the package is from [Overview: What zuraffa_agent Is and Why It Exists](1-overview-what-zuraffa_agent-is-and-why-it-exists). The single most important thing to internalise up front: **you never merge your own pull request.** A separate review pipeline owns that, and this page explains how to read its state instead of guessing.

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L1-L20), [AGENTS.md](AGENTS.md#L39-L59)

## The Local Gate You Must Pass Before Pushing

Three commands are the whole pre-push contract, and they are the same three the CI `verify` job runs. Run the suite with an explicit concurrency cap — `dart test -j 2` — because an uncapped fan-out has starved the shared host before; `dart_test.yaml` defaults to `4`, so passing the flag is not redundant, it is the fleet rule. Then `dart format .` must produce no diff, and `dart analyze` must be clean under `--fatal-infos`, which means an *info*-level lint fails your PR just as an error would. Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L22-L28), [AGENTS.md](AGENTS.md#L261-L281), [dart_test.yaml](dart_test.yaml#L1-L25)

Because the analyzer runs with `--fatal-infos`, the lint configuration is effectively part of the contribution contract: `strict-casts`, `strict-inference` and `strict-raw-types` are all on, `unused_import` is a warning (and therefore fatal), and `packages/**` is excluded because each federated subpackage analyses in its own context. If you touch `lib/`, read the top of `analysis_options.yaml` before you fight a lint you did not expect. Sources: [analysis_options.yaml](analysis_options.yaml#L1-L33)

There is one more local gate worth knowing about, because it is cheap and it catches things a green test suite will not: `./scripts/local_ci.sh`. It parses `.github/workflows/*` at run time and executes the jobs and steps in order, so it cannot drift from CI — you edit the workflow and the local run changes with it. Use `--plan` to print what would run without running anything, `--job <id>` for one job, and `--list` to see triggers and job ids. It is explicit about what it cannot reproduce (Linux, GitHub secrets and context, `uses:` actions, containers) and prints those as skips rather than pretending they passed. Sources: [scripts/local_ci.sh](scripts/local_ci.sh#L1-L24), [AGENTS.md](AGENTS.md#L197-L259)

## Branches, Commits, and the PR Body

Branch off `master` with a type-prefixed name that carries the issue number — the documented form is `fix/<issue>-<short-slug>`, and the remote branch list shows the same convention in practice (`fix/issue-204`, `feat/issue-205`). Commit subjects in this repo follow Conventional Commits: `feat: implement #205 — …`, `fix: address review comments on #230`, `style: dart format …`, `chore: regenerate …`. A commit that only reformats is its own commit; do not bury a format sweep inside a behaviour change. Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L7-L16), [CONTRIBUTING.md](CONTRIBUTING.md#L86-L93)

The pull request itself is tightly scoped: one PR per issue, `Closes #<n>` in the body so GitHub links and auto-closes it, and green local checks before you push. When the change came out of the bug workflow, the body is assembled from the recorded fix summary, the changed-files table, the local verification result, and a link to the assessment, with the `Closes #<n>` line appended when an issue exists. Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L86-L93), [.agents/skills/speckit-bug-pr/SKILL.md](.agents/skills/speckit-bug-pr/SKILL.md#L56-L70)

Do your work in a throwaway clone under `/tmp`, never in `~/Developer` and never inside another checkout. The clone dies with the task, which is what keeps stray worktrees from accumulating where nobody can tell them apart from a primary checkout. Sources: [AGENTS.md](AGENTS.md#L135-L151)

## The Lifecycle: From Branch to Merge

The chain below is the only sanctioned path from "PR opened" to "PR merged". The forklift pool mints three tasks in a fixed order, and each one is a row on a local board you can poll. Your job ends at the first row; everything after that belongs to the pool.

```mermaid
flowchart TD
    A["Branch off master<br/>fix/&lt;issue&gt;-&lt;slug&gt;"] --> B["dart test -j 2<br/>dart format .<br/>dart analyze --fatal-infos"]
    B --> C["Open PR<br/>Closes #&lt;n&gt;"]
    C --> D["PR review repo#n<br/>pool posts findings"]
    D --> E["Apply review fixes repo#n<br/>one round, pushed to branch"]
    E --> F["Merge PR repo#n<br/>refuses while findings open"]
    F --> G["Row reads done — merged"]
    C -.-> H["CI: spec-pipeline + docs + publish dry-run"]
    H -.-> D
```

Sources: [AGENTS.md](AGENTS.md#L39-L81)

The failure mode this design exists to prevent is worth stating plainly, because it is the mistake an eager contributor makes: if you merge by hand because the PR "looks finished", the pool's fixes task is killed by its closed-PR guard, the dispatcher log records that the PR is closed and no agent started, and every finding the review posted is dropped with nobody owning it. Waiting is not politeness, it is the mechanism. Sources: [AGENTS.md](AGENTS.md#L54-L80)

## Reading the Pool Instead of the PR Page

The three task rows are the source of truth for state, not the GitHub PR page. Poll the board over loopback IPv4 — never `localhost` — and filter to the three titles. Each row's `status` is one of `queued`, `running`, `done`, `failed`, `needsInput`, `cancelled`, `paused`, and the PR is finished only when the `Merge PR <repo>#<n>` row reads `done`. Sources: [AGENTS.md](AGENTS.md#L61-L76)

| What you see | What it means | What you do |
|---|---|---|
| `Merge PR` row `done` | Merged | Nothing — move to the next issue |
| `Apply review fixes` row `failed` / `cancelled` | The PR was not reviewed-and-fixed | Read the row's `errorMessage`, fix the cause, let the pipeline requeue it |
| Row `locked` with `dependency lock: …` | A declared prerequisite has not landed | Nothing. Do not force-start, do not cancel |
| No rows at all | The pool has not picked the PR up yet | Wait |

Requeuing a failed task is a relabel: `POST /tasks/<id>/label` puts it back in the same call. And when your issue unblocks someone else's, declare it at issue time with a `Depends on: owner/repo#123` line in the body so the minted task is born `locked` — there is then no window in which an agent can claim work whose prerequisite is missing. The lock is structural: only the dependency sweep's release or an explicit empty `POST /tasks/<id>/dependencies` moves a `locked` row. Sources: [AGENTS.md](AGENTS.md#L83-L115)

## What CI Actually Runs on Your PR

Four workflows trigger on `pull_request` against `main`/`master`, and they do not all block. This table is derived from the workflow triggers and job-level `continue-on-error` flags, so it is what actually happens rather than what any single document claims.

| Job | Workflow | Blocking? | What it asserts |
|---|---|---|---|
| `format` | spec-pipeline | yes | `dart format` no-diff over `lib test tool example`, SDK pinned to 3.13.7 |
| `verify` | spec-pipeline | yes | `analyze --fatal-infos` + `dart test -j 2` on stable and beta, runtime-purity gate, attribution gate |
| `coverage` | spec-pipeline | yes | ≥ 80% line coverage over hand-written `lib/`, lcov uploaded as an artifact |
| `third-party-notices` | spec-pipeline | yes | `THIRD_PARTY_NOTICES.txt` regenerates byte-identically from the committed lockfile |
| `eval` | spec-pipeline | yes (skips) | Golden suites vs real models; exits 0 when `LLM_API_KEY` is unset |
| `pana` | spec-pipeline | no | pub.dev score parity, advisory |
| `osv-scanner` | spec-pipeline | no | Vulnerability scan of the committed `pubspec.lock`, advisory |
| `docs-dry-run` | docs | yes | `dart doc --dry-run` fails on *any* dartdoc warning |
| `dry-run` | publish | yes | `pub publish --dry-run` over all five packages, asserts "Package has 0 warnings" |

Sources: [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L18-L43), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L45-L76), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L155-L183), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L255-L299), [.github/workflows/docs.yml](.github/workflows/docs.yml#L25-L68), [.github/workflows/publish.yml](.github/workflows/publish.yml#L55-L111)

Three of these surprise first-time contributors. The **coverage floor is measured over hand-written `lib/`, not all of `lib/`** — generated `*.g.dart` and `*.zorphy.dart` are reported for visibility but do not gate, and the baseline lives in one place, the header of `tool/check_coverage.dart`, precisely so nobody quotes a stale copy. The **notices gate is a real merge blocker**: change a dependency and forget to run `dart run tool/generate_third_party_notices.dart`, and the PR cannot merge. And the **docs gate fails on warnings, not errors**, because an unresolved `[bracket]` reference in the public API is documentation breakage. Sources: [tool/check_coverage.dart](tool/check_coverage.dart#L19-L33), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L155-L183), [.github/workflows/docs.yml](.github/workflows/docs.yml#L53-L68)

The `pipeline` job in the same workflow is *not* part of your PR: it is gated on `workflow_dispatch` with a non-empty spec input and runs the full spec chain for one spec. The nightly workflows (mutation, load, fixture drift, and the `-P integration` live-LLM lane) run on a schedule, carry `continue-on-error: true` throughout, and stay advisory — the integration tier is exercised nowhere else, since PR runs have no secrets and those tests self-skip with a stated reason. Sources: [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L331-L355), [.github/workflows/nightly.yml](.github/workflows/nightly.yml#L1-L29), [.github/workflows/nightly.yml](.github/workflows/nightly.yml#L121-L153)

Note that `CONTRIBUTING.md`'s required-checks table lists six `spec-pipeline` checks, while the workflow as committed also gates on `third-party-notices`, plus `docs-dry-run` and the publish `dry-run` from their own workflows. The file itself asks you to keep the table in sync when jobs are added, removed or renamed — if you touch a workflow, that table edit is part of your change. Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L30-L48)

## Source vs Generated: The `.zfa/` and `.workflow/` Rule

This is the part of contributing that is specific to this repository, and it is where a well-meaning PR most often goes wrong. The agent engine and the delivery pipeline write runtime state into `.zfa/` and `.workflow/`; some of that is deliberately committed and some is generated on every run. Committing a generated file is not a style problem, it is noise every future reviewer has to see through. Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L50-L56)

| Path | Class | What it is |
|---|---|---|
| `.zfa/context.json` | Source — commit | Checked-in agent configuration |
| `.zfa/corpus/` | Source — commit | Eval-harness baseline corpus (golden inputs) |
| `.zfa/manifests/` | Source — commit | Manifest describing the eval baseline |
| `.zfa/receipts/` | Kept — commit | `proof.v1` reproducibility records, retained for traceability |
| `.zfa/plans/plan_<id>.json` | Kept — commit | Individual plan snapshots, retained as records |
| `.zfa/plans/last_run_*` | Generated — never commit | Last-executed plan per capability, rewritten every run |
| `.zfa/runs/` | Generated — never commit | Per-run turns, tool invocations, usage ledger |
| `.workflow/WORKFLOW.md` | Source — commit | The delivery-workflow documentation |
| `.workflow/state/` | Generated — never commit | Live pipeline state: stage logs, `stages.done`, review notes |
| `.workflow/state-archive/` | Generated — never commit | Archived state from completed runs |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L57-L68)

The rule of thumb resolves every case you have not memorised: **if a fresh clone needs the file for the tool, the evals or the config to work, it is source; if an agent run or a pipeline stage produced it, it is generated.** The ignore rules themselves live in `.gitignore` and carry the same reasoning inline, including the deliberately narrow `.specify/*` exceptions — the fleet extension set *is* committed so a cloud lane's fresh clone already carries it, while `.specify/memory/*` is ignored except `constitution.md`. Coverage output is ignored for the same reason: it is regenerated per run and uploaded as an artifact. Sources: [.gitignore](.gitignore#L1-L33)

## When Generated Artifacts Get Committed Anyway

It happens. The fix is to untrack without deleting your local copies, and to confirm the ignore pattern exists first — otherwise the file simply reappears as untracked on the next run.

| Before | After |
|---|---|
| `git add .` swept `.zfa/runs/**` into the commit | `git rm --cached -r .zfa/runs/` |
| `.zfa/plans/last_run_*` tracked and churning every run | `git rm --cached .zfa/plans/last_run_*` |
| `.workflow/state-archive/` tracked | `git rm --cached -r .workflow/state-archive/` |
| — | `git commit -m "chore: untrack generated .zfa/.workflow artifacts"` |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L74-L84)

## Two Rules That Override Your Instincts

The first is the **misfire rule**, and it is the hardcoded top rule of the repo's agent guidelines. On any test failure, compilation error, crash or unexpected output, you stop at the first occurrence, report it upstream with the failing command and expected-vs-actual, continue with a documented workaround so the task can pass, and leave a code comment naming the workaround. "I'll fix it later" and "that failure is pre-existing so it does not count" are both prohibited. The delivery driver enforces the same thing structurally: a recorded misfire halts the pipeline and no stage may proceed past it. Sources: [AGENTS.md](AGENTS.md#L20-L37), [scripts/pipeline.sh](scripts/pipeline.sh#L131-L135)

The second is **fix it once, at the package level**. A defect in a shared package is fixed in the package that owns the behaviour, not patched around in each consumer; a fix that lands in only one app is an incomplete fix. When a change spans repos, that is exactly what the `Depends on:` declaration is for — the consumer's task stays `locked` until the package PR merges. Sources: [AGENTS.md](AGENTS.md#L117-L132)

Also note what does *not* go through the issue tracker: anything you believe is exploitable goes to GitHub Security Advisories as a private disclosure, never a public issue. Ordinary bugs use the issue tracker. Sources: [.github/SECURITY.md](.github/SECURITY.md#L1-L13), [SECURITY.md](SECURITY.md#L14-L21)

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `pub get` resolves paths that do not exist | A committed `dependency_overrides:` with `path:` entries pointing at the maintainer's machine | Remove them before `pub get` on a fresh clone; never commit them |
| `dart analyze` fails on an info you did not write | `--fatal-infos` promotes infos; `unused_import` is a warning | Fix the lint, do not silence it |
| Test run saturates the machine | Concurrency left at the file default of 4 | Pass `-j 2` every time |
| Coverage gate red though tests pass | Floor is 80% over *hand-written* `lib/` only | Read the live numbers the tool prints; never lower the floor |
| `THIRD_PARTY_NOTICES.txt is stale` | A dependency changed without regenerating | `dart run tool/generate_third_party_notices.dart` and commit the result |
| `dartdoc emitted warnings` | An unresolved `[bracket]` reference in the public API | Link only in-scope targets; backtick cross-library names |
| `local_ci.sh` reports LOCAL-ONLY failure | Your checkout has untracked/gitignored paths CI never sees | Fix if it is yours; `--strict` counts it anyway |
| A pool task sits at `locked` | A declared dependency has not landed | Wait — force-starting is impossible by design |
| The `format` step errors on a missing path | The job formats `lib test tool example` and this tree has no top-level `example/` | Check whether the path still exists before assuming your formatting is wrong |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L18-L28), [analysis_options.yaml](analysis_options.yaml#L19-L25), [AGENTS.md](AGENTS.md#L261-L281), [tool/check_coverage.dart](tool/check_coverage.dart#L14-L33), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L37-L43), [.github/workflows/pipeline.yml](.github/workflows/pipeline.yml#L174-L183), [.github/workflows/docs.yml](.github/workflows/docs.yml#L64-L68), [scripts/local_ci.sh](scripts/local_ci.sh#L26-L56), [AGENTS.md](AGENTS.md#L92-L103)

## Where to Go Next

Now that you know how a change lands, the natural next step is understanding *what* you are changing. Read [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns) to see why the package is deliberately thin, then [The Extension Seam: Composing Hooks into pi's AgentOptions](8-the-extension-seam-composing-hooks-into-pis-agentoptions) for the one place your code actually plugs in. Before you write tests, read [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails) — the forbidden-import guard is a test, and it will fail your PR if you reintroduce a parallel runtime. The pipeline you just saw gating your PR is described end to end in [The Spec-Driven Delivery Pipeline](19-the-spec-driven-delivery-pipeline), and [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing) covers what happens after merge, when a `v*` tag turns the advisory packaging gate into a real release.