The `zuraffa_agent` package exposes **two distinct composition paths** into a host application, and this page documents the second of them: the additive, lifecycle-participating **PackageModule + DI registrar** seam. Where the runtime facade path (covered in [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations) and [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration)) lets a host explicitly construct the engine from injected ports, the module seam lets a host instead **register the package into a running Zuraffa engine's dependency container** with zero manual wiring. The seam is intentionally thin — it is generated scaffolding, not hand-authored runtime logic — and understanding its boundaries is the key to using it correctly.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L17), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L12)

## Two Composition Paths and Where the Module Fits
The package's public library doc states the choice plainly: a host either composes the package through **explicit dependency injection** (`AgentPortRegistry` + `AgentRuntimeConfig` → `ZuraffaAgent` / `AgentRuntimeFactory`), **or** registers it **additively** via `ZuraffaAgentPackageModule`. These are not competing mechanisms for the same job — the factory path *opens pi runtimes*, while the module path *merges contributed registrations into the host's DI container and hooks into the engine lifecycle*. The module never touches the pi construction boundary; that boundary remains solely the concern of `PiRuntimeAdapter`, which is the only file that constructs pi's runtime. This separation is what keeps the module a pure registration/lifecycle participant rather than a runtime constructor.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L21), [pi_runtime_adapter.dart](lib/src/pi/pi_runtime_adapter.dart#L1-L13)

```mermaid
graph TD
    Host["Consuming Flutter/Dart App"]

    subgraph Explicit["Explicit DI Path"]
        Reg["AgentPortRegistry + AgentRuntimeConfig"]
        Facade["ZuraffaAgent / AgentRuntimeFactory"]
        Adapter["PiRuntimeAdapter (constructs pi)"]
        Reg --> Facade --> Adapter
    end

    subgraph Additive["Additive Module Path"]
        Module["ZuraffaAgentPackageModule"]
        Registrar["registerZuraffaAgentPackage(di)"]
        Engine["ZuraffaEngine.registerPackage"]
        Engine --> Module --> Registrar
    end

    Host --> Explicit
    Host --> Additive
```

The diagram above shows the two paths as siblings: the left branch is the runtime-open path, the right branch is the module/registrar seam this page covers. Note that the module branch terminates at the DI container, never at the pi adapter.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L10-L21), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L22-L28)

## The PackageModule: A Lifecycle Participant, Not a Runtime
`ZuraffaAgentPackageModule` extends `PackageModule` — a base type supplied by the external `package:zuraffa` dependency (`zuraffa: ^7.6.1`), not defined within this repository. The module is a thin override surface: it declares its **plugin identity** (`pluginId => 'zuraffa_agent'`), its **SDK constraint** (`zuraffaSdkConstraint => '^7.6.1'`), an **empty route table** (`routes => const {}`), and four lifecycle hooks. Its `registerDependencies` override does exactly one thing — delegate to the package registrar — which is the sole bridge from the module into the DI container. The module carries no agent loop, no policy, and no result model; it is a registration and lifecycle shell.

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L40), [pubspec.yaml](pubspec.yaml#L30-L36)

| Member | Value / Behavior | Role |
|--------|------------------|------|
| `pluginId` | `'zuraffa_agent'` | Stable package identity within the host engine |
| `zuraffaSdkConstraint` | `'^7.6.1'` | Version gate validated at registration (FR-015) |
| `routes` | `const {}` | No HTTP route handlers contributed |
| `registerDependencies(di)` | calls `registerZuraffaAgentPackage(di)` | The DI bridge |
| `onReady(di)` | empty async | Runs after every module's `onInit` |
| `onDispose(di)` | empty async | Runs in reverse registration order at shutdown |

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L19-L39)

## The Engine Lifecycle Contract
The module participates in a fixed four-phase engine lifecycle, documented in the class doc and enforced by the host `ZuraffaEngine`. The ordering is significant: `registerDependencies` runs first so the container is populated before any module initializes; `onInit` (inherited) runs per module; `onReady` runs only **after every** registered module has finished `onInit`; and `onDispose` runs in **reverse registration order** at shutdown, giving teardown a symmetric unwind. Because `zuraffa_agent`'s module leaves `onReady` and `onDispose` empty, it currently participates only in the registration and inherited-init phases — but the hooks are present so generated entities can later attach readiness or teardown work without changing the module's shape.

```mermaid
sequenceDiagram
    participant Engine as ZuraffaEngine
    participant Module as ZuraffaAgentPackageModule
    participant DI as ZuraffaDIContainer
    participant Reg as registerZuraffaAgentPackage

    Engine->>Module: registerDependencies(di)
    Module->>Reg: delegate
    Reg->>DI: register datasources/repos/usecases
    Engine->>Module: onInit(di) (inherited)
    Note over Engine: wait for ALL modules onInit
    Engine->>Module: onReady(di)
    Note over Engine: shutdown (reverse order)
    Engine->>Module: onDispose(di)
```

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L6-L39)

## The DI Registrar: An Import-Scoped, Regenerable Unit
The registrar file defines a single top-level function, `registerZuraffaAgentPackage(ZuraffaDIContainer di)`, and is the **standalone registration unit** a consuming app merges into its container via the module. Two properties define its behavior. First, registration is **strictly import-scoped** (FR-005): the function only contributes what its own package imports, so merging it cannot leak or duplicate another package's registrations. Second, it is **regenerable** — `zfa make <Entity> ... --di` rewrites this file with every contributed registration, and a single pass handles multiple entities (FR-012, one registrar per package). Until entities are generated the body is empty, which the file explicitly notes is a **valid module-only package** (a spec edge case), so an empty registrar is a supported state rather than an error.

Sources: [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L1-L18), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L25-L28)

| Property | Consequence |
|----------|-------------|
| One function per package | A single merge point; no per-entity wiring for hosts |
| Import-scoped (FR-005) | No cross-package leakage or duplicate registration |
| Regenerated by `zfa make ... --di` | Entity additions never require hand-editing the module |
| Empty body is valid | Module-only packages are a supported edge case |

Sources: [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L9-L17)

## The SDK Constraint Gate
The `zuraffaSdkConstraint` getter is more than metadata — it is a **compatibility gate**. When a host calls `ZuraffaEngine.registerPackage`, the engine validates the module's constraint against the running Zuraffa version and **rejects major mismatches with a clear error**. The value is deliberately stamped from the **published constraint the pubspec declares** (`^7.6.1`) rather than a dev checkout's version constant; the code comment explains why: a dev checkout's version const would make a generated package unloadable on a clean machine (issue #1615). This is a subtle but important design decision — the constraint tracks what the package *publishes against*, not what a local build happens to be, keeping generated packages portable across environments.

Sources: [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L13-L20), [pubspec.yaml](pubspec.yaml#L30-L33)

## How the Seam Is Exported and Consumed
Both files are re-exported from the package's public library under a single comment — "Runtime module + DI registrar (the scaffolded PackageModule seam, FR-007)" — so a host imports one library (`package:zuraffa_agent/zuraffa_agent.dart`) and receives both `ZuraffaAgentPackageModule` and `registerZuraffaAgentPackage`. This co-export is what makes the additive path a genuine alternative to the explicit factory path: the host does not need to know the internal `src/module` and `src/di` layout, only that the module type and registrar function are available at the top level. The seam is thus **scaffolded and generated** (both files carry `Generated by zfa package create` headers), signaling that its shape is owned by the Zuraffa tooling contract rather than by hand-maintained code in this repository.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L21), [zuraffa_agent_package_module.dart](lib/src/module/zuraffa_agent_package_module.dart#L1-L4), [zuraffa_agent_package_registrar.dart](lib/src/di/zuraffa_agent_package_registrar.dart#L1-L6)

## Reading Next
Having established how the package registers itself into a host engine, the natural next step is to see the **explicit** composition path in depth — how the factory validates config, composes extension hooks, and drives the lifecycle port before constructing pi. Continue with [Runtime Factory and Lifecycle Orchestration](11-runtime-factory-and-lifecycle-orchestration), then the port contract in [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model), and finally the pi construction boundary in [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports). For the broader evolution that produced this wrapper-over-pi design, see [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper).