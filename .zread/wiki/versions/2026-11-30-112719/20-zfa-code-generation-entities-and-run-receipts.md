Every file in this repository is built through **`zfa`**, an external spec-driven CLI (generator version 6.2.2) that this repo consumes rather than vendors — it is not a dependency in `pubspec.yaml`, it is the build system the constitution mandates. The CLI leaves three durable artifact families behind: **generated code** (Zorphy-annotated entities and their generated parts), **plan snapshots** (what architecture generation would change), and **run receipts** (per-command proof records with file hashes). This page documents each family, the configuration surfaces that steer them, and the per-feature state the TDD engine accumulates alongside them.

Sources: [zfa.yaml](zfa.yaml#L1-L13), [.specify/memory/constitution.md](.specify/memory/constitution.md#L23-L27)

## The zfa Workspace Contract

The `zfa` binary lives outside the repository (the TDD journal records it at `~/.local/bin/zfa`), and a project is considered "zuraffa-wired" when two conditions hold: `zfa --version` succeeds **and** a `.zfa.json` file exists at the repo root. Every speckit TDD skill opens with exactly this detection step, branching to a deterministic zfa dispatch when `ZFA_OK` and to an LLM-guided fallback only when `ZFA_MISSING` — the fallback exists solely for non-zuraffa projects. This contract is what makes the loop deterministic: the LLM never re-derives what zfa already derives.

Sources: [.agents/skills/speckit-tdd-plan/SKILL.md](.agents/skills/speckit-tdd-plan/SKILL.md#L23-L33), [.agents/skills/speckit-tdd-run/SKILL.md](.agents/skills/speckit-tdd-run/SKILL.md#L27-L35)

The constitution binds the workspace together with three non-negotiable principles: the repo is **CLI-built only** (no manual scaffolding, no structural edits outside generated extension points), **Zorphy is the model layer** (all entities, enums, and value objects are `@Zorphy`-annotated — no hand-written model classes or hand-rolled JSON), and **post-build analysis must be pristine** (after every `zfa build`, `dart analyze` must report zero errors and zero warnings, or the pipeline halts as a misfire). The spec-driven pipeline enforces the CLI-only mandate operationally: the implement stage runs `zfa initialize`, `zfa entity create`, `zfa make`, `zfa build`, and `zfa mock data`, and the impl gate additionally requires `.zfa.json` plus at least one `*.zorphy.dart` under `lib/`.

Sources: [.specify/memory/constitution.md](.specify/memory/constitution.md#L60-L73), [.workflow/WORKFLOW.md](.workflow/WORKFLOW.md#L60-L66)

Not everything under `.zfa/` belongs in version control. The repository draws a sharp line between **source** (a fresh clone needs it), **kept** (deliberately retained records), and **generated** (rewritten on every run, gitignored):

| Path | Class | What it is |
|---|---|---|
| `.zfa/context.json` | **Source — commit** | Agent configuration: domain root, generated/manual zones, workflow commands |
| `.zfa/corpus/`, `.zfa/manifests/` | **Source — commit** | Eval-harness baseline corpus and its manifest |
| `.zfa/receipts/` | **Kept — commit** | `proof.v1` receipts retained deliberately for traceability |
| `.zfa/plans/plan_<id>.json` | **Kept — commit** | Individual plan snapshots retained as records |
| `.zfa/plans/last_run_*` | **Generated — never commit** | Last-executed plan per capability, rewritten every run |
| `.zfa/runs/` | **Generated — never commit** | Per-run records (turns, tool invocations, usage ledger) |

Sources: [CONTRIBUTING.md](CONTRIBUTING.md#L50-L72), [.gitignore](.gitignore#L25-L27)

## Configuration Surfaces: Three Files, Three Jobs

zfa's behavior is steered by three distinct configuration files, each answering a different question. The separation matters because they are read at different phases and owned by different actors.

**`zfa.yaml`** is the package-mode marker. A single flag, `package_mode: true`, tells the pipeline to suppress app-specific codegen (routes, app service locator, presentation) and emit a package registrar instead of an app locator. The file's header documents *why* it lives here rather than in `build.yaml`: build_runner strictly validates `build.yaml`'s schema and rejects unknown top-level keys, which would break every subsequent build. The same `zfa make` / `zfa build` commands work in a package and in an app — only the emission shape differs.

Sources: [zfa.yaml](zfa.yaml#L1-L13)

**`.zfa.json`** is the generation policy: a plugin matrix (twenty-two generators — `cache`, `controller`, `datasource`, `route`, `service`, `usecase`, `view`, and so on — all `false` by default, with a `disabled` list), planning presets and aliases, UI layout targets, and the **entity defaults** that shape every generated model: `entityFirst: true`, `jsonByDefault: true`, `compareByDefault: true`, `filterByDefault: false`. It also carries `buildByDefault` and `formatByDefault` (both `false`), keeping build and format as explicit pipeline steps rather than implicit side effects.

Sources: [.zfa.json](.zfa.json#L1-L50)

**`.zfa/context.json`** is the spatial contract — where code may and may not be generated. It pins `domain_root` to `lib/src/domain`, `entity_output` to `lib/src/domain/entities`, and enumerates ten **generated zones** (entities, usecases, repositories, datasources, providers, services, controllers, presenters, state, DI) versus four **manual zones** (page layouts, page widgets, shells, app) where hand-written UI composition belongs. Its `workflow` array encodes the canonical three-command sequence — `zfa entity create` → `zfa make` → `zfa build` — and its notes declare that all entities must use Zorphy annotations.

Sources: [.zfa/context.json](.zfa/context.json#L1-L35)

| File | Question it answers | Read when | Commit status |
|---|---|---|---|
| `zfa.yaml` | App or package shape? | Every codegen run | Source |
| `.zfa.json` | Which generators and entity defaults? | `zfa make` / `zfa build` | Source |
| `.zfa/context.json` | Where may generated code live? | All codegen | Source |

## Entity Code Generation: The Zorphy Pipeline

Entity generation is a two-phase, three-file affair. Phase one, `zfa entity create`, writes the **declaration file** — an abstract class whose getters define the entity's shape, annotated with `@Zorphy(generateJson: true, generateCompareTo: true)` and carrying two `part` directives pointing at the files phase two will produce. The checked-in `AgentRuntimeConfig` is the canonical example: five fields (`modelProvider`, `modelId`, `systemPrompt`, `thinkingLevel`, `toolNames`), a header comment recording the generator and timestamp.

Sources: [agent_runtime_config.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.dart#L1-L17)

Phase two, `zfa build`, runs build_runner. `build.yaml` wires three builders over `lib/src/**` and `test/**`: the **zorphy** builder (which generates the `.zorphy.dart` part), **json_serializable** (the `.g.dart` part), and a combining builder — with a pointed exclusion for `lib/src/engine/events/engine_event.dart`, whose hand-authored placeholder `.g.dart` would be deleted by a build that claims the part as an empty output. This exclusion is itself a documented artifact of the codegen contract.

Sources: [build.yaml](build.yaml#L1-L32)

```mermaid
sequenceDiagram
    participant Dev as Developer / speckit skill
    participant ZFA as zfa CLI
    participant FS as lib/src/domain/entities
    participant BR as build_runner (zfa build)

    Dev->>ZFA: zfa entity create <Name>
    ZFA->>FS: declaration file — @Zorphy abstract class + part directives
    Dev->>ZFA: zfa build
    ZFA->>BR: dart run build_runner build
    BR->>FS: <name>.zorphy.dart (ZorphyGenerator part)
    BR->>FS: <name>.g.dart (json_serializable part)
    BR-->>Dev: exit 0 → dart analyze must be pristine
```

The generated `.zorphy.dart` part is where the entity contract becomes concrete. Beyond the obvious `fromJson`/`toJson` factories, the generator emits a full value-object surface: `copyWith` and a typed `copyWithField<T>(Field, T)` that switches on field name and throws `ArgumentError.value` for unknown fields; a `patchWith` that accepts either a patch map of values, functions, or `Patch` objects; structural `==` and `hashCode` over every field; a positional `toString`; and a `toJsonLean` that sanitizes the JSON map. The `.g.dart` part completes the `json_serializable` half. The `.zfa.json` entity defaults (`jsonByDefault`, `compareByDefault`) are what turn these members on — the generator's shape is policy, not accident.

Sources: [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L1-L48), [agent_runtime_config.zorphy.dart](lib/src/domain/entities/agent_runtime_config/agent_runtime_config.zorphy.dart#L159-L199)

Because this repo is `package_mode: true`, the DI emission is not an app locator but a **package registrar** — `registerZuraffaAgentPackage(ZuraffaDIContainer di)`, generated by `zfa package create` and regenerated by `zfa make <Entity> ... --di` with every contributed registration. Until entities are generated it registers nothing, which the file itself documents as a valid module-only package state. The registrar is the seam through which consuming apps merge this package's datasources, repositories, and usecases into their own container.

Sources: [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L1-L18)

## Architecture Generation and Plan Snapshots

`zfa make` is the architecture generator: it applies a **plugin** and **capability** to the codebase — `plugin_id: "test"`, `capability_name: "create"`, with a `name` argument — and records what it *would* do as a plan snapshot under `.zfa/plans/`. The checked-in snapshot is a dry run (`"dryRun": true`): it declares `"valid": true` and lists one change with `"action": "skipped"`, proving the plan/apply split — a plan is a preview object, and application is a separate, gated step. The plan ID (`plan_1787080337915`) is a timestamped identifier, and the distinction between `plan_<id>.json` (kept) and `last_run_*` (generated) is exactly the source-vs-generated boundary from the workspace contract.

Sources: [plan_1787080337915.json](.zfa/plans/plan_1787080337915.json#L1), [CONTRIBUTING.md](CONTRIBUTING.md#L63-L64)

The `.zfa.json` plugin matrix is what `zfa make` consults: with all twenty-two plugins disabled by default, architecture generation is opt-in per invocation rather than ambient — a deliberate contrast with the entity pipeline, which is always on.

Sources: [.zfa.json](.zfa.json#L2-L30)

## The Deterministic TDD Engine

The busiest zfa surface is the TDD engine, driven by `zfa tdd <step>` and orchestrated by the speckit TDD skills. The engine replaces the LLM-guided red-green-refactor loop with a deterministic state machine over a feature's **test list**; the LLM's role narrows to fixing genuine reds and handling honest stops — never re-driving what zfa drives.

```mermaid
flowchart LR
    A[tdd plan] --> B[tdd gen]
    B --> C[tdd verify-red]
    C -->|certified RED| D[tdd make / tdd compose]
    D -->|GREEN| E[tdd func / tdd refactor]
    E --> F[behavior done]
    C -->|compile-error| X[honest stop: LLM fixes test]
    D -->|generation-error / not-certified-red| Y[honest stop: LLM implements]
    E -->|not-green| Z[honest stop: LLM repairs]
    X --> C
    Y --> D
    Z --> E
```

The engine's exit-code semantics are the contract between skill and CLI: `0` means the step's artifact was written; `1` means the derivation stopped honestly on a gap (report it verbatim, never paper over); `2` is a grammar/parse error in the spec; `3` is template version drift. The run skill adds the per-step honest stops — a `verify-red` that fails with `classification=compile-error` is a generator bug the LLM fixes *without touching the test's assertions*; a `make` with `outcome=not-certified-red` means the subject needs a minimal real implementation. After any fix, the rule is re-dispatch, never continue by hand past a gate.

Sources: [.agents/skills/speckit-tdd-plan/SKILL.md](.agents/skills/speckit-tdd-plan/SKILL.md#L45-L59), [.agents/skills/speckit-tdd-run/SKILL.md](.agents/skills/speckit-tdd-run/SKILL.md#L51-L83)

The verify step is the audit gate: `zfa tdd verify` refuses to audit a red suite (`preflight_red`), runs mutation testing, and writes `tdd/verification.md` with a gate verdict. A `fail_survived` verdict — as in feature 112's verification, with 38 mutants killed and 14 survived — appends one remediation task per surviving mutant to `tasks.md`, capped at three remediation passes.

Sources: [.agents/skills/speckit-tdd-verify/SKILL.md](.agents/skills/speckit-tdd-verify/SKILL.md#L43-L73), [verification.md](specs/112-structured-logging/tdd/verification.md#L1-L15)

## Run Receipts: The proof.v1 Record

Every zfa command that touches files writes a **receipt** to `.zfa/receipts/`, named `<ISO-8601 timestamp>-<command with underscores>-<target>.json`. The receipt is a reproducibility record: it names the command, the exact `repro` invocation, the timestamp, the generator version, the input feature, and — critically — every file the command touched, with `path`, `action` (`create`/`update`), `sha256`, `bytes`, and often a full `snapshot` of the new content. Two version fields, `receipt_version` and `min_core_version`, plus `generated_against_core`, make receipt compatibility auditable across zfa upgrades.

Sources: [2026-09-11T18-37-44.223430Z-tdd_gen-A1.json](.zfa/receipts/2026-09-11T18-37-44.223430Z-tdd_gen-A1.json#L1-L28)

The receipt taxonomy in this repo, as a snapshot of the directory, shows where the engine's weight lies:

| Command | Receipts | What it proves |
|---|---|---|
| `tdd plan` | ~451 | Test list, traceability, UI ledger derived from the spec |
| `tdd gen` | 67 | Test + subject pair created (the RED artifact) |
| `tdd make` (+`--born-green`) | 69 | Subject updated toward GREEN; cycle-log appended |
| `tdd verify-red` (+`--re-certify`) | 54 | Test certified to fail for the right reason |
| `tdd compose` | 17 | Subject updated with content snapshot |
| `tdd refactor` | 6 | Refactor step while green |
| `tdd func` | 3 | Inner-loop (unit) behavior driven |
| `contract-blocked.v1` | 7 | A contract behavior failed and blocked the cycle |

The `tdd gen` receipt for behavior A1 of spec 112 shows the shape concretely: two files created — the test at `test/tdd/112-structured-logging/a1_test.dart` and its acceptance subject at `lib/tdd/112-structured-logging/a1_subject.dart` — each with hash and byte count. The `tdd compose` receipt for the same behavior shows the snapshot field in action: the subject's full Dart source embedded in the receipt, so the exact state of the file at that moment is recoverable from the receipt alone.

Sources: [2026-09-11T18-52-49.376993Z-tdd_compose-A1.json](.zfa/receipts/2026-09-11T18-52-49.376993Z-tdd_compose-A1.json#L11-L18)

A parallel schema, **`contract-blocked.v1`**, records the failure path. When a contract behavior's declared signature is not satisfied by the implementation, zfa writes a receipt carrying the contract name (`AgentLog.logger`), the classification (`blocked`), the exact `dart test` command and its exit code, an output excerpt, and the reason: *the cycle is BLOCKED and cannot proceed to GREEN*. These seven receipts are the audit trail of contracts that had to be renegotiated — evidence, not silence.

Sources: [contract-blocked.A7.json](.zfa/receipts/contract-blocked.A7.json#L1-L13)

## Per-Feature TDD State and the Corpus

Beyond receipts, the engine maintains rich per-feature state under `specs/<feature>/tdd/`. The **plan** step writes `test-list.md` (one row per behavior, acceptance `A<n>` and unit `U<n>`), `traceability.md` (every FR/AC mapped to a behavior row — verify re-checks its hash, so a spec edited after plan is drift requiring re-plan), and the UI ledger pair. The **loop** state is a set of JSON entities: `run-state.json` (per-behavior state machine: `pending → red → green → done`, plus contract behaviors), `journal.json` (append-only cycle log with gate states, violations, and the exact failing commands), `provenance-ledger.json` (`realize-ledger.v1` — which adapter generated which file, with diff hashes), `artifacts.json` (behavior → test/subject path registry with runnable test names), `pass-registry.json` (green-suite captures with the command and files), and `04-engine-receipt.json` (the engine lane's verdict with counts).

Sources: [2026-09-12T00-25-23.648228Z-tdd_plan-001-state-and-sessions.json](.zfa/receipts/2026-09-12T00-25-23.648228Z-tdd_plan-001-state-and-sessions.json#L11-L40), [run-state.json](specs/112-structured-logging/tdd/run-state.json#L1-L26), [04-engine-receipt.json](specs/112-structured-logging/tdd/04-engine-receipt.json#L1-L37)

The repo-root `.zfa/corpus/` and `.zfa/manifests/` form the eval-harness baseline: `run-baseline.json` captures a `dart test` run (exit code, failed tests, parseability, and a dependency fingerprint), and `corpus-manifest.json` inventories every spec feature with a `ready` flag — the corpus the evals run against. Both are committed source, because a fresh clone needs them for the eval baseline to work.

Sources: [run-baseline.json](.zfa/corpus/run-baseline.json#L1), [corpus-manifest.json](.zfa/manifests/corpus-manifest.json#L1-L10)

## Working With zfa Day-to-Day

The practical command surface, as the skills and constitution define it:

| Command | Purpose | Gate / evidence |
|---|---|---|
| `zfa tdd init` | Idempotent TDD baseline | Proven during setup |
| `zfa tdd plan <feature>` | Derive test list + traceability | Exit 0; drift = exit 3 |
| `zfa tdd gen <behavior>` | Generate test + subject pair | `proof.v1` receipt |
| `zfa tdd verify-red <behavior>` | Certify honest RED | Exit 1 = honest gap |
| `zfa tdd make` / `compose` | Drive toward GREEN | Cycle-log + receipt |
| `zfa tdd run <feature> --timeout 25` | Full deterministic loop | Engine receipt + journal |
| `zfa tdd verify --feature <f>` | Mutation audit | `verification.md` verdict |
| `zfa entity create` → `zfa build` | Zorphy entity + parts | `dart analyze` pristine |

Three rules govern daily use. **Never bypass a gate** — a halted pipeline is the system working as designed, and the first zfa misfire halts everything with a `misfire.md` record. **Never hand-implement what the generator owns** — the implement stage is zfa-CLI-only, and the first manual scaffold is a constitution violation. **Treat receipts as the source of truth for what happened** — they are deliberately committed, hash-stamped, and are the only evidence `tdd verify` accepts without penalty.

Sources: [.workflow/WORKFLOW.md](.workflow/WORKFLOW.md#L50-L66), [.agents/skills/speckit-tdd-setup/SKILL.md](.agents/skills/speckit-tdd-setup/SKILL.md#L38-L54), [.agents/skills/speckit-tdd-run/SKILL.md](.agents/skills/speckit-tdd-run/SKILL.md#L91-L100)

## Where to Go Next

The zfa pipeline is the "how" of delivery; the **spec-driven pipeline** ([The Spec-Driven Delivery Pipeline](19-the-spec-driven-delivery-pipeline)) is the "what and when" — how specs become plans, tasks, and PRs through the six-stage gated chain. For how the generated and hand-written code is verified beyond zfa's own gates, continue to [Testing Strategy and Architecture Guardrails](21-testing-strategy-and-architecture-guardrails), and for how the receipts and green suites feed the quality gates, see [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing). To understand why the model layer is non-negotiable, the architectural context is in [The Wrapper-over-pi Architecture: What This Package Owns vs. What pi Owns](5-the-wrapper-over-pi-architecture-what-this-package-owns-vs-what-pi-owns).