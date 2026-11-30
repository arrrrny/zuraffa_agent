This page documents how `zuraffa_agent` is built: not by hand, but by an automated, gate-driven delivery pipeline that turns a specification into a reviewed pull request. It is written for intermediate developers who need to understand the moving parts — the stage chain, the agent skills that execute each stage, the extension hooks that inject discipline, and the constitution that governs it all. The scope is the *delivery mechanism itself*; the runtime engine's architecture is covered separately in [Architecture & Runtime Design](10-architecture-and-runtime-design).

## The Delivery Chain and Its Stage Gates

The system's organizing principle is a single linear chain — `spec → plan → tasks → implement → test → review → patch → test → merge` — where each stage advances only when its gate passes. A stage is executed by a headless `kimi -p` invocation carrying a stage-specific prompt, and its output is validated by a shell gate function before the driver appends the stage name to `stages.done`. The chain is resumable: state lives under `.workflow/state/<slug>/`, and `--from <stage>` skips already-completed stages. This embodies the constitution's core stance that "a halted pipeline is the system working as designed."

```mermaid
flowchart LR
    A[spec] --> B[plan] --> C[tasks] --> D[implement]
    D --> E[test] --> F[review] --> G[patch] --> H[test 2nd] --> I[merge]
    E -. gate fails .-> X[HALT + postmortem]
    F -. CRITICAL/MAJOR .-> G
    I --> J[(PR open\nnever auto-merged)]
```

The gate for each stage is a concrete, executable predicate rather than a subjective judgment, which is what makes the chain deterministic and auditable.

| Stage | Executor prompt | Gate predicate |
|---|---|---|
| spec | `speckit-specify` | `spec.md` exists, no `[FEATURE NAME]` placeholder |
| plan | `speckit-plan` | `plan.md` exists, no placeholder/bracket lines |
| tasks | `speckit-tasks` | `tasks.md` has checkbox tasks |
| implement | `speckit-implement` | all tasks `[x]`, `.zfa.json` present, a `*.zorphy.dart` exists, `dart analyze` clean |
| test | verification | `dart analyze --fatal-infos` clean + `dart test` green |
| review | `/coderabbit` skill | `review.md` carries an `APPROVE`/`PASS` verdict |
| patch | fixer | no unaddressed 🔴 Critical/Blocker, working tree clean |
| merge | finisher | PR is `OPEN` (finalized, not auto-merged) |

Sources: [WORKFLOW.md](.workflow/WORKFLOW.md#L1-L27), [pipeline.sh](scripts/pipeline.sh#L68-L94)

## The Constitution: The Contract That Governs Every Stage

Before any stage runs, the skills load `.specify/memory/constitution.md`, which is the non-negotiable governance layer. Its ten principles translate directly into gate behavior: **CLI-Built Only** (I) means all scaffolding flows through the `zfa` CLI; **Stop on First Misfire** (II) means a failed gate halts the chain; **Engine Purity** (VII) forbids Flutter dependencies and `dart:io` in runtime paths; and **Zorphy Is the Model Layer** (IX) mandates that every entity be a `@Zorphy`-annotated generated type. The `gate_impl` function is the mechanical enforcement of several of these — it fails unless `.zfa.json` exists and at least one `*.zorphy.dart` is present under `lib/`.

| Principle | Name | Enforcement point |
|---|---|---|
| I | CLI-Built Only | implement prompt + `gate_impl` (`.zfa.json`, `*.zorphy.dart`) |
| II | Stop on First Misfire | `run_stage` returns non-zero → driver `exit 1` |
| V | Gates Are Non-Negotiable | every stage's `gate_*` predicate; PRs never auto-merged |
| VII | Engine Purity | CI purity gate (no `dart:io` outside allowlist) |
| IX | Zorphy Is the Model Layer | `gate_impl` requires generated `.zorphy.dart` |

Sources: [constitution.md](.specify/memory/constitution.md#L21-L73), [pipeline.sh](scripts/pipeline.sh#L87-L94)

## Agent Skills: The Executors Behind Each Stage

Each stage's prompt names a **speckit skill** — a Markdown instruction file under `.agents/skills/` that the headless agent loads. The skill defines pre-execution hook checks, an execution outline, and post-execution hooks. `speckit-specify`, for example, resolves the feature directory, copies a template into `spec.md`, loads the constitution, generates functional requirements and success criteria, and then writes a spec-quality checklist under `checklists/requirements.md`. `speckit-tasks` produces a strictly-formatted, dependency-ordered `tasks.md` where every task follows `- [ ] T001 [P?] [US1?] description with file path`, and `speckit-implement` executes those tasks phase by phase, honoring `[P]` parallel markers and halting on any non-parallel failure.

```mermaid
flowchart TD
    P["/speckit-specify"] --> SPEC["specs/<slug>/spec.md\n+ checklists/requirements.md"]
    SPEC --> PL["/speckit-plan"] --> PLAN["plan.md"]
    PLAN --> TK["/speckit-tasks"] --> TASKS["tasks.md\ncheckbox tasks"]
    TASKS --> IM["/speckit-implement"] --> CODE["lib/ + tests\nall tasks [x]"]
```

The skills are the unit of reuse: the same `speckit-specify` that seeds a greenfield feature also finalizes an epic-drafted spec, and the driver's prompt simply points the skill at the right slug.

Sources: [speckit-specify/SKILL.md](.agents/skills/speckit-specify/SKILL.md#L55-L145), [speckit-tasks/SKILL.md](.agents/skills/speckit-tasks/SKILL.md#L138-L174), [speckit-implement/SKILL.md](.agents/skills/speckit-implement/SKILL.md#L146-L172)

## Extension Hooks: Deterministic Discipline Injected Around Stages

The spec-kit runtime is extended by seven installed extensions declared in `.specify/extensions.yml`, each contributing commands and lifecycle hooks. Hooks fire at named lifecycle points (`before_implement`, `after_tasks`, `after_implement`, and so on) and are marked `optional: true` or `optional: false`. The critical design choice is that **mandatory hooks (`optional: false`) block**: spec-kit only waits for a hook whose optional flag is false, which is why the TDD `before_implement` hook is deliberately non-optional — an optional pre-hook would merely print an offer while `/speckit.implement` writes the whole feature in the same run, the exact failure the hook exists to prevent.

| Hook point | Extension.command | Optional | Effect |
|---|---|---|---|
| before_specify | `git.feature` | false | create feature branch before spec |
| after_tasks | `tdd.plan` | true | derive `tdd/test-list.md`, make test tasks mandatory |
| before_implement | `gym.gate` | true | block until operator clears GYM gate |
| before_implement | `tdd.run` | **false** | drive red-green-refactor before any code |
| after_implement | `tdd.verify` | true | audit discipline, write `tdd/verification.md` |

Sources: [extensions.yml](.specify/extensions.yml#L11-L75), [tdd/extension.yml](.specify/extensions/tdd/extension.yml#L35-L54), [git/extension.yml](.specify/extensions/git/extension.yml#L42-L50)

## TDD as a Deterministic, zfa-Delegated Loop

The TDD extension is the enforcement engine for test-first discipline, and in a zuraffa-wired project it is **deterministic**: the `speckit-tdd-run` skill detects the engine (`zfa --version` + `.zfa.json`), then dispatches `zfa tdd run <slug>` rather than free-forming the loop. The LLM's role narrows to handling honest stops — a `verify-red` compile error, a `make` generation error, or a `refactor` that went red — after which it must re-dispatch rather than continue by hand past a gate. Each cycle appends evidence to `tdd/cycle-log.md`, and every `zfa` invocation writes a proof receipt under `.zfa/receipts/` recording the command, target behavior, generator version, touched files, and their SHA-256 hashes.

```mermaid
sequenceDiagram
    participant Skill as speckit-tdd-run
    participant ZFA as zfa tdd run
    participant Log as cycle-log.md
    participant Tasks as tasks.md
    Skill->>ZFA: dispatch (deterministic loop)
    loop each behavior
        ZFA->>Log: record red → green evidence
        ZFA->>ZFA: write proof receipt (.zfa/receipts)
    end
    ZFA-->>Skill: result=complete OR stopped_at=<b>:<step>
    Skill->>Tasks: tick [behavior: <id>] tasks
```

The verify phase (`speckit-tdd-verify`) dispatches `zfa tdd verify`, which writes `tdd/verification.md` with a gate verdict — `passed`, `preflight_red` (suite red, refuse to audit), or mutation-survived (a weak test, exit 1) — and drives a capped remediation loop of up to three passes. The traceability artifact binds every acceptance criterion and functional requirement to a behavior row and pins a `spec-hash`, so editing the spec after planning is detected as drift requiring a re-plan.

Sources: [speckit-tdd-run/SKILL.md](.agents/skills/speckit-tdd-run/SKILL.md#L27-L90), [speckit-tdd-verify/SKILL.md](.agents/skills/speckit-tdd-verify/SKILL.md#L37-L73), [tdd_make-U1.json](.zfa/receipts/2026-09-11T18-51-42.273904Z-tdd_make-U1.json#L1-L22), [traceability.md](specs/001-state-and-sessions/tdd/traceability.md#L1-L11)

## Bug and Chore Sub-Workflows

Not all delivery is greenfield. The `bug` extension provides a parallel triage chain — `assess → issue/fetch → fix → test → pr` — storing per-bug reports under `.specify/bugs/<slug>/`. A bug spec captures acceptance criteria and functional requirements exactly like a feature spec, and when `tdd_enabled` is true (the default) the fix and verify phases route through the same TDD extension commands, so a bug fix inherits the same red-green evidence and mutation audit as a feature. The `chore` extension mirrors this shape for maintenance work, and `gh-triage` and `spec-stats` round out the extension set.

| Extension | Purpose | Key artifacts |
|---|---|---|
| bug | assess / report / fix / verify a defect | `.specify/bugs/<slug>/{spec,assessment,fix,test}.md` |
| chore | maintenance tasks with the same rigor | `.specify/` chore reports |
| gh-triage | GitHub issue triage | extension scripts |
| spec-stats | spec/roll-up reporting | reports under `.specify/` |

Sources: [bug/extension.yml](.specify/extensions/bug/extension.yml#L25-L50), [bug spec.md](.specify/bugs/tool-result-identity-loss/spec.md#L1-L19)

## Preflight, Misfire Halting, and CI Enforcement

Two safety layers wrap the chain. Locally, `preflight` validates the executor contract before any real run — `kimi`, `dart`, and `gh` must be present, and a cheap headless round-trip must return `PREFLIGHT_OK` within three retries, with every attempt's output persisted as evidence. If a `zfa` misfire occurs, the driver detects `.workflow/state/<spec>/misfire.md` and halts everything, per constitution I/II, escalating upstream rather than working around the defect. On the remote side, `.github/workflows/pipeline.yml` re-runs the same discipline as CI gates — a pinned-SDK format check, a `stable`/`beta` analyze-and-test matrix, the `dart:io` purity allowlist, an attribution check, a third-party-notices freshness check, and coverage — so a PR cannot merge unless it satisfies the same contract the local chain enforces.

```mermaid
flowchart TD
    RUN["pipeline.sh <slug>"] --> PF{preflight\nkimi+dart+gh+roundtrip}
    PF -- fail --> HALT1[halt: exit 1]
    PF -- ok --> STAGES[run stage chain]
    STAGES --> MIS{misfire.md?}
    MIS -- yes --> HALT2[halt: escalate upstream]
    MIS -- no --> PR[PR opened at review]
    PR --> CI["GitHub Actions\nformat + verify + purity + notices + coverage"]
    CI -- green --> HUMAN[human approval → merge]
```

Sources: [pipeline.sh](scripts/pipeline.sh#L46-L66), [pipeline.sh](scripts/pipeline.sh#L117-L140), [pipeline.yml](.github/workflows/pipeline.yml#L18-L76), [WORKFLOW.md](.workflow/WORKFLOW.md#L50-L66)

## Driving a Spec End to End

To run a feature through the pipeline, invoke the driver with a slug; it creates the state directory, runs preflight, and walks the chain, halting at the first failed gate. To bootstrap the whole product in dependency order, `bootstrap.sh` runs the six founding specs sequentially (`001` seed types → `002` loop → `003` tools/MCP → `004` providers → `005` sub-agents → `006` evals). Because PRs are never auto-merged, the terminal state is an open PR whose body carries the spec link, review verdict, and test summary — finalization only, with the actual merge gated on CI green plus human approval.

| Command | Effect |
|---|---|
| `./scripts/pipeline.sh <slug>` | run the full chain for one spec |
| `./scripts/pipeline.sh <slug> --from <stage>` | resume from a stage, skipping completed ones |
| `./scripts/pipeline.sh <slug> --dry-run` | print stages/gates without executing |
| `./scripts/bootstrap.sh` | run all six founding specs in dependency order |

Sources: [pipeline.sh](scripts/pipeline.sh#L1-L26), [bootstrap.sh](scripts/bootstrap.sh#L1-L13), [WORKFLOW.md](.workflow/WORKFLOW.md#L40-L54)

## Where to Go Next

Having followed the delivery mechanism, continue into the runtime it produces. Read [Architecture & Runtime Design](10-architecture-and-runtime-design) for the engine the pipeline builds, then [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration) for how a `pi` runtime is composed. For the verification discipline that runs just before delivery, see [Local Development and CI Verification](7-local-development-and-ci-verification), and for what happens to a finished artifact, see [Publishing and Dependency Integrity](9-publishing-and-dependency-integrity).