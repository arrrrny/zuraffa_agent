The zuraffa_agent engine is not hand-written; it is **built by automation, halted by gates, and fixed by postmortem**. The Spec-Driven Delivery Pipeline is the machinery that enforces that claim: a chain of discrete stages, each guarded by a machine-checkable gate, that carries a feature from a one-line idea to an open pull request without ever letting a failing stage advance. This page explains the chain itself, the bash driver that executes it, the speckit skill layer and extension hooks that give each stage its behavior, and the constitution that acts as the contract every gate enforces. It is the operational counterpart to the architecture described in [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns) and the codegen layer covered in [zfa Code Generation, Entities, and Run Receipts](20-zfa-code-generation-entities-and-run-receipts).

Sources: [WORKFLOW.md](.workflow/WORKFLOW.md#L1-L10), [constitution.md](.specify/memory/constitution.md#L16-L19)

## The Delivery Chain

The pipeline is a single linear chain executed once per spec, where each stage produces an artifact and the next stage consumes it. The canonical shape is `spec → plan → tasks → implement → test → review → patch → test → merge`, with the second `test` stage re-running the same gate after patches land. The design intent is that the **spec is the contract**: the review stage checks the implementation against `spec.md`, not against the reviewer's intuition, so every downstream decision traces back to a written, versioned artifact.

```mermaid
flowchart LR
    A[spec<br/>draft spec.md] --> B[plan<br/>design doc]
    B --> C[tasks<br/>checkbox tasks]
    C --> D[implement<br/>code + tests]
    D --> E[test<br/>green gates]
    E --> F[review<br/>verdict + findings]
    F --> G[patch<br/>fixes apply]
    G --> H[test<br/>green again]
    H --> I[merge<br/>PR opened]
```

Each stage is executed by a headless `kimi -p` invocation carrying a stage-specific prompt, and a stage advances only when its gate function returns success. The prompts are declared in an associative array in the driver, and the gates in a parallel array, so the chain is data-driven rather than hard-coded control flow.

Sources: [WORKFLOW.md](.workflow/WORKFLOW.md#L3-L10), [pipeline.sh](scripts/pipeline.sh#L98-L115)

## Stage Gates

A gate is a shell predicate that inspects the artifact the stage was supposed to produce. The table below maps each stage to its executor and the objective condition that must hold before the chain advances; the right column is the literal predicate the driver evaluates.

| Stage | Executor | Gate condition |
|---|---|---|
| spec | `speckit-specify` | `specs/<slug>/spec.md` exists with no `[FEATURE NAME]` placeholder |
| plan | `speckit-plan` | `plan.md` exists with no `[...]`/`PLACEHOLDER` lines |
| tasks | `speckit-tasks` | `tasks.md` contains at least one `- [ ]`/`- [x]` checkbox |
| implement | `speckit-implement` (zfa CLI) | all tasks `[x]`, `.zfa.json` present, a `*.zorphy.dart` exists, `dart analyze` clean |
| test | verification | `dart analyze --fatal-infos` clean **and** `dart test` reports all-passed |
| review | `/coderabbit` + GitHub MCP | `review.md` carries an `APPROVE`/`PASS`/`LGTM` verdict line |
| patch | fixer | no unaddressed `🔴 Critical/Blocker` findings and a clean `git diff` over `lib test example pubspec.yaml` |
| merge | finisher | the PR is `OPEN` (never auto-merged) |

The `gate_impl` predicate is the densest: it simultaneously requires that every task is checked, that no task is left unchecked, that the zfa configuration file exists, that at least one Zorphy-generated file is present under `lib/`, and that the analyzer reports no errors or warnings. This single predicate encodes Constitution articles I, IX, and X at once.

Sources: [pipeline.sh](scripts/pipeline.sh#L87-L94), [WORKFLOW.md](.workflow/WORKFLOW.md#L12-L24)

## The Driver: preflight, execution, and resumability

The driver `scripts/pipeline.sh` is deliberately defensive. Before any stage runs it executes a **preflight** that validates the executor contract: `kimi`, `dart`, and `gh` must be on `PATH`, and a cheap headless round-trip (`Reply with exactly: PREFLIGHT_OK`) must succeed. That round-trip retries up to three times with escalating backoff, and every attempt's stdout and stderr are persisted to `preflight-attempt-<n>.{out,err}` so a transient auth/quota/network failure never silently kills a run and never gates the pipeline blind — a direct implementation of Constitution article VI.

```mermaid
flowchart TD
    S([start]) --> P{preflight<br/>kimi+dart+gh+round-trip}
    P -- fail --> X[halt, evidence in state dir]
    P -- ok --> L[for each stage in chain]
    L --> D{skip_if_done<br/>marker in stages.done?}
    D -- yes --> L
    D -- no --> R[run_stage: kimi -p prompt]
    R --> G{gate predicate passes?}
    G -- no --> X2[halt at stage]
    G -- yes --> M{misfire.md present?}
    M -- yes --> X3[halt: constitution I/II]
    M -- no --> N{stage == merge?}
    N -- yes --> C([PR opened])
    N -- no --> L
```

Execution is resumable by design. Completed stage names are appended to `.workflow/state/<slug>/stages.done`, and `--from <stage>` skips everything before a given stage, so a pipeline halted at `review` can be resumed without re-running `spec`. A second safety interlock sits after every stage: if a `misfire.md` file appears in the state directory, the driver halts immediately regardless of the gate result, because a recorded zfa misfire must be escalated upstream and waited on rather than worked around.

Sources: [pipeline.sh](scripts/pipeline.sh#L46-L66), [pipeline.sh](scripts/pipeline.sh#L121-L140), [WORKFLOW.md](.workflow/WORKFLOW.md#L26-L27)

## Bootstrap and Dependency Order

Individual specs are not independent — later specs consume the types and seams earlier ones establish. `scripts/bootstrap.sh` encodes that dependency order as a fixed array (`001 → 002 → 003 → 004 → 005 → 006`) and simply invokes `pipeline.sh` for each slug in turn, forwarding `--dry-run` and other flags. The workflow document records the finer-grained parallelism the order permits: 004 (providers) can begin after 001, and 006 (evals) needs both 001 and 003, while the CI workflow triggers the same driver per pull request so the automated and local paths stay identical.

Sources: [bootstrap.sh](scripts/bootstrap.sh#L1-L12), [WORKFLOW.md](.workflow/WORKFLOW.md#L40-L48)

## The Skill Layer and Extension Hooks

Each stage's prompt names a **speckit skill** (for example `Use the speckit-specify skill`), and those skills live under `.agents/skills/`. A skill such as `speckit-specify` is itself a small program: it reads the feature description, generates a 2–4 word short name, resolves the feature directory (sequential `NNN` or timestamp prefix), copies the resolved spec template into `spec.md`, and then runs a self-validation loop that produces `checklists/requirements.md` and iterates up to three times until the quality checklist passes. This is why the `spec` gate can simply check for a placeholder-free `spec.md` — the skill has already guaranteed the file's structural completeness before the gate ever inspects it.

```mermaid
flowchart TB
    subgraph Skills[speckit skills - .agents/skills]
        SP[speckit-specify]
        PL[speckit-plan]
        TA[speckit-tasks]
        IM[speckit-implement]
        TR[speckit-tdd-run]
        VF[speckit-tdd-verify]
    end
    subgraph Ext[extensions.yml hooks]
        H1[before_specify: git.feature]
        H2[after_tasks: tdd.plan]
        H3[before_implement: tdd.run MANDATORY]
        H4[after_implement: tdd.verify]
    end
    SP --- H1
    TA --- H2
    IM --- H3
    IM --- H4
    H3 --> TR
    H4 --> VF
```

The behavior of these skills is modulated by **extension hooks** declared in `.specify/extensions.yml`. The installed extension set (`bug`, `chore`, `gh-triage`, `git`, `gym`, `spec-stats`, `tdd`) registers commands and hook bindings; the registry records each extension's version, manifest hash, and per-agent command list. The hooks fire at defined lifecycle points: `git.feature` runs before `specify` to cut a feature branch, `tdd.plan` runs after `tasks` to derive the test list, `tdd.run` runs before `implement`, and `tdd.verify` runs after. Hook semantics are precise — a hook with `optional: false` (like `tdd.run`) is executed and waited on, whereas an optional hook merely prints an offer, a distinction the TDD extension deliberately relies on to stop `/speckit.implement` from writing a whole feature in one shot.

Sources: [speckit-specify/SKILL.md](.agents/skills/speckit-specify/SKILL.md#L55-L141), [extensions.yml](.specify/extensions.yml#L1-L75), [tdd/extension.yml](.specify/extensions/tdd/extension.yml#L35-L54), [.registry](.specify/extensions/.registry#L126-L154)

## The TDD Inner Loop

The `before_implement` hook is where the pipeline's "test" discipline is actually manufactured. When a project is zuraffa-wired (`zfa --version` succeeds and `.zfa.json` exists), `speckit-tdd-run` does not drive the loop itself — it **delegates to the deterministic `zfa tdd run` engine** and narrows the LLM's role to handling honest stops: a `verify-red` that fails to compile (a generator bug to fix without touching assertions), a `make` that returns `generation-error`, or a `refactor` that goes `not-green`. After any fix the rule is to re-dispatch to `zfa`, never to continue by hand past a gate. The companion `speckit-tdd-verify` delegates to `zfa tdd verify`, which runs mutation testing and writes `tdd/verification.md` with a pass/fail gate, a mutation score, survived-mutant locations, and evidence binding (spec hash plus per-subject SHA-256 hashes).

The test list that drives this loop is a structured artifact, not prose. It partitions behaviors into an **outer acceptance loop** (one row per acceptance criterion), a **widget loop** for UI scenarios, an **inner unit loop** (one row per functional requirement), and a **contract loop** (one row per declared entity/usecase method, where a failing contract test is `BLOCKED` rather than `RED`). Each behavior carries a stable id (`A1`, `U1`, `contract:A1`) and a `traces` column linking it back to the spec, so coverage is auditable in both directions. Every `zfa tdd` invocation emits a signed receipt under `.zfa/receipts/` recording the command, target behavior, generator version, and the SHA-256 of each file it created — the tamper-evident evidence trail the verify stage later audits.

Sources: [speckit-tdd-run/SKILL.md](.agents/skills/speckit-tdd-run/SKILL.md#L12-L100), [test-list.md](specs/116-runnable-example/tdd/test-list.md#L1-L64), [verification.md](specs/116-runnable-example/tdd/verification.md#L1-L104), [tdd_gen-A1 receipt](.zfa/receipts/2026-09-11T18-37-44.223430Z-tdd_gen-A1.json#L1-L28)

## The Constitution as Contract

Every gate ultimately enforces the **constitution** at `.specify/memory/constitution.md`, a versioned document (currently 1.2.0) whose ten principles are the non-negotiable rules the pipeline mechanizes. Principle I (CLI-Built Only) and Principle IX (Zorphy Is the Model Layer) are why `gate_impl` demands a `.zorphy.dart` file and a `.zfa.json`; Principle V (Gates Are Non-Negotiable) is why the merge stage only finalizes an open PR and never auto-merges; Principle VII (Engine Purity) is why a separate CI job forbids `dart:io` outside an allowlist of interface-backed adapters; and Principles II–IV (stop on first misfire, escalate upstream and wait, postmortem every misfire) are the reason a `misfire.md` file halts the whole chain. Amendments themselves go through the `speckit-constitution` skill under semantic-version rules, so the contract evolves through the same spec-driven machinery it governs.

| Principle | Mechanized by |
|---|---|
| I — CLI-Built Only | `gate_impl` requires `.zfa.json` + `*.zorphy.dart` |
| II — Stop on First Misfire | driver halts on any failed gate; `misfire.md` interlock |
| V — Gates Non-Negotiable | `gate_merge` requires an OPEN PR; no auto-merge |
| VI — Probes Retain Evidence | preflight persists every attempt's out/err |
| VII — Engine Purity | CI purity gate over `dart:io` allowlist |
| IX — Zorphy Model Layer | `gate_impl` + implement-stage prompt mandate |

Sources: [constitution.md](.specify/memory/constitution.md#L21-L73), [constitution.md](.specify/memory/constitution.md#L85-L93), [pipeline.yml](.github/workflows/pipeline.yml#L77-L148)

## Verifying a Run Locally

Because the pipeline's `test` and `merge` gates depend on CI being green, and because GitHub Actions is billing-blocked on the private repositories (every run ends in seconds with zero steps executed), the repo ships `scripts/local_ci.sh` to give "is CI green?" a real answer. It does not duplicate the workflow — it parses `.github/workflows/*` at run time, selects the workflow matching the simulated event, and executes its jobs and steps in order, so editing the workflow changes the local run with no second copy to drift. The full CI job topology, quality gates, and publishing flow are documented separately in [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing); the pipeline-relevant fact here is that the local runner is what makes the `test` gate trustworthy on a machine without CI budget.

Sources: [local_ci.sh](scripts/local_ci.sh#L1-L57), [AGENTS.md](AGENTS.md#L197-L217)

## Where to Go Next

To understand what the implement stage actually generates, continue to [zfa Code Generation, Entities, and Run Receipts](20-zfa-code-generation-entities-and-run-receipts), which opens the `.zfa.json` / Zorphy / receipt machinery this page only referenced. For the architecture that the generated engine code plugs into, read [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter). For the full set of CI jobs and quality gates that the `test` and `merge` stages lean on, see [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing), and for the testing philosophy behind the TDD inner loop, see [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails).