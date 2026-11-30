The `zuraffa_agent` core is **pure Dart**: it declares no Flutter dependency and touches no platform API, which means a Flutter host on Android, iOS, or macOS cannot simply call into the engine for the two facts only the host knows — *where the agent's files live* and *where the provider API keys are kept*. The federated method-channel bridge is the structure that supplies those two facts without polluting the core: a Dart-side codec that speaks a pinned `MethodChannel` protocol, and one thin native package per platform that answers it. This page explains how the three layers relate, why the federation is shaped this way, what each layer is allowed to decide, and what the current tree state means for anyone maintaining or extending the bridge. The step-by-step host integration procedure lives in [Integrating Federated Platform Packages](6-integrating-federated-platform-packages); here the concern is the architecture.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L16-L37), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13)

## The Three-Layer Seam

The bridge is best understood as three layers with a **single narrow contract between each pair**, so that a change on one side is invisible to the other as long as the contract holds. The engine layer defines an abstract interface and a mutable global binding; the codec layer implements that interface by encoding four method calls onto one named channel; the native layer decodes those calls into Keystore, Keychain, and directory APIs. Nothing above the channel knows which platform answered, and nothing below it knows what the agent does with the answer.

```mermaid
flowchart TB
    subgraph Engine["Engine layer — pure Dart, no Flutter"]
        AP["AgentPlatform<br/>getAgentHome / secureRead<br/>secureWrite / secureDelete"]
        BIND["AgentPlatformBinding.instance<br/>mutable static seam"]
        VAL["SecureStore.validate / map<br/>AgentHomeResolver.compose"]
    end
    subgraph Codec["Codec layer — package:zuraffa_agent_platform_interface"]
        MC["ZuraffaAgentMethodChannelPlatform<br/>encodes calls, maps PlatformException"]
        FAKE["AgentPlatformFake<br/>certified in-memory double"]
    end
    subgraph Native["Native layer — one package per platform"]
        AND["zuraffa_agent_android<br/>Kotlin: filesDir + Keystore AES/GCM"]
        IOS["zuraffa_agent_ios<br/>Swift: App Support + Keychain"]
        MAC["zuraffa_agent_macos<br/>Swift: App Support + Keychain"]
    end
    BIND --> AP
    MC -.implements.-> AP
    FAKE -.implements.-> AP
    AP -->|"dev.zuraffa/agent_platform"| AND
    AP -->|"dev.zuraffa/agent_platform"| IOS
    AP -->|"dev.zuraffa/agent_platform"| MAC
    VAL --> AP
```

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L12-L24), [agent_platform_fake.dart](packages/zuraffa_agent_platform_interface/lib/src/agent_platform_fake.dart#L7-L19), [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L1-L12)

The dependency direction is strictly one-way, and that is the whole point of the federation. The **interface package depends on the engine** (`zuraffa_agent: ^7.6.1`) and on `package:flutter/services`; each **platform package depends on both** the engine and the interface; the **engine depends on neither**. Because the arrow never reverses, the core stays testable on the plain Dart VM, and the Flutter SDK enters the graph only under `packages/`, which the spec states as a non-functional requirement rather than an accident of layout.

| Package | Version | Plugin declaration | Depends on | Native artifact |
|---|---|---|---|---|
| `zuraffa_agent_platform_interface` | 7.6.1 | none — `flutter:` block carries only a comment | `flutter`, `zuraffa_agent: ^7.6.1` | none (channel client + fake) |
| `zuraffa_agent_android` | 7.6.1 | `android: package dev.zuraffa.zuraffa_agent_android, pluginClass ZuraffaAgentAndroidPlugin` | `flutter`, `zuraffa_agent`, interface | `android/build.gradle` |
| `zuraffa_agent_ios` | 7.6.1 | `ios: pluginClass ZuraffaAgentPlugin, podspec ios/zuraffa_agent_ios.podspec` | `flutter`, `zuraffa_agent`, interface | `zuraffa_agent_ios.podspec` |
| `zuraffa_agent_macos` | 7.6.1 | `macos: pluginClass ZuraffaAgentPlugin, podspec macos/zuraffa_agent_macos.podspec` | `flutter`, `zuraffa_agent`, interface | `zuraffa_agent_macos.podspec` |

Sources: [pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L13-L20), [pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L13-L24), [pubspec.yaml](packages/zuraffa_agent_ios/pubspec.yaml#L13-L24), [pubspec.yaml](packages/zuraffa_agent_macos/pubspec.yaml#L13-L24), [spec.md](specs/115-agent-platform-packages/spec.md#L165-L169)

## Layer One: The Engine-Side Contract

The engine contributes four pure-Dart types, each with a single reason to exist. `AgentPlatform` is the abstract seam with four asynchronous members. `AgentPlatformBinding` holds a mutable static `instance`, defaulting to a private stub whose every method throws `UnimplementedError` naming the missing host binding — a **loud refusal rather than a silent no-op**, so an unregistered host fails at the point of use with a diagnosable message. `SecureStore` contributes `validate(key)` as a pre-flight check and `map(key, operation:, cause:)` as the translator from platform rejections into a named engine exception. `AgentHomeResolver` composes `<home>/sessions|memory|artifacts` with normalized separators and refuses an empty home with a `StateError` instead of emitting a relative path.

| Type | Responsibility | Failure mode |
|---|---|---|
| `AgentPlatform` | The four host operations | — |
| `AgentPlatformBinding` | Holds the bound implementation; `reset()` restores the default for tests | `UnimplementedError` naming the operation |
| `SecureStore` | `validate(key)` pre-flight, `map(...)` translation | `ArgumentError` / `SecureStoreException(key, operation, cause)` |
| `AgentHomeResolver` | `compose(home) -> AgentHomeLayout(sessions, memory, artifacts)` | `StateError` on empty/whitespace home |

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L136-L149), [spec.md](specs/115-agent-platform-packages/spec.md#L171-L185)

A structural finding matters here: **these four types are not present in the current tree**. There is no `lib/src/platform/` directory, and the package barrel ends its export list with pi's re-exported types, containing no platform symbol at all. The three platform shims nevertheless import `package:zuraffa_agent/zuraffa_agent.dart` and reference `AgentPlatformBinding`, which means their compilation target is the *published* 7.6.1 engine, not this working copy. The contract is fully specified and was fully implemented; the 8.0.0 clean break removed the implementation without removing the consumers.

Sources: [zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L76), [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L6-L12), [spec.md](specs/115-agent-platform-packages/spec.md#L41-L47)

## Layer Two: The Codec and Its Pinned Wire Contract

`ZuraffaAgentMethodChannelPlatform` is the only class that knows the channel exists. It exposes a default constructor that builds `const MethodChannel('dev.zuraffa/agent_platform')` and a `forChannel` constructor that accepts an injected channel, which is what makes the contract testable without a device. The wire contract is pinned by the spec (FR-005) and asserted by a test, so both sides may depend on it: one channel name, four method names, two argument shapes, and `null` as the legal encoding of "absent".

| Method | Arguments | Returns | Dart-side pre-check |
|---|---|---|---|
| `getAgentHome` | none | absolute path `String` | none (no key involved) |
| `secureRead` | `{key}` | `String?` — `null` means absent | `SecureStore.validate(key)` |
| `secureWrite` | `{key, value}` | `null` | `SecureStore.validate(key)` |
| `secureDelete` | `{key}` | `null` (deleting a missing key succeeds) | `SecureStore.validate(key)` |

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L1-L5), [spec.md](specs/115-agent-platform-packages/spec.md#L158-L163)

Two design decisions in the codec carry most of the architectural weight. First, **validation precedes the channel**: each keyed method calls `SecureStore.validate(key)` before `invokeMethod`, so an empty, whitespace-only, or NUL-bearing key raises `ArgumentError` in host code and no IPC traffic occurs — the codec test asserts the channel call count is exactly zero after two invalid attempts. Second, **every `PlatformException` is translated, never propagated**: each method catches and rethrows through `SecureStore.map(key, operation:, cause:)`, which yields a `SecureStoreException` carrying the key, the operation, and the original cause, so a host reads `operation: 'read'` rather than a raw `MissingPluginException`. `getAgentHome` follows the same discipline with the synthetic key `'agentHome'` and operation `'getAgentHome'`.

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L26-L70), [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L64-L78)

## Layer Three: Native Providers Behind One Contract

The three native implementations differ substantially in backend and agree precisely on observable semantics, which is what makes the codec portable. **Android** generates a 256-bit AES key inside `AndroidKeyStore` under alias `zuraffa_agent_master` (GCM, no padding), encrypts the value, and persists `Base64(IV) + ":" + Base64(ciphertext)` in a private preferences file named `zuraffa_agent_secure`; key material never leaves the Keystore. **iOS and macOS** store a generic-password Keychain item keyed by service `dev.zuraffa.zuraffa_agent` and account = key, with `kSecAttrAccessibleAfterFirstUnlock`, and implement writes as delete-then-add upserts.

| Concern | Android | iOS | macOS |
|---|---|---|---|
| Home | `context.filesDir/zuraffa_agent`, created if missing | `applicationSupportDirectory/zuraffa_agent` | identical to iOS |
| Secret backend | Keystore AES-256/GCM + encrypted prefs | Keychain generic password | Keychain generic password |
| Missing key read | `null` | `null` on `errSecItemNotFound` | identical to iOS |
| Missing key delete | success | success on `errSecItemNotFound` | identical to iOS |
| Detached engine | `result.error("unavailable", "engine not attached")` | n/a | n/a |
| Data-protection keychain | n/a | `kSecUseDataProtectionKeychain = true` | not set |

Sources: [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L92-L139), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L41-L94), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_macos/macos/Classes/ZuraffaAgentPlugin.swift#L96-L102)

The following sequence shows the full round trip for a key read, including the two places where the layers diverge in vocabulary but not in meaning — the native layer's `badArgs` and the engine layer's `ArgumentError` are the same refusal expressed at different altitudes.

```mermaid
sequenceDiagram
    participant Host
    participant Codec as ZuraffaAgentMethodChannelPlatform
    participant Native as Native plugin (Kotlin / Swift)
    participant Store as Keystore / Keychain
    Host->>Codec: secureRead('openai')
    Codec->>Codec: SecureStore.validate('openai')
    Note over Codec: blank or NUL key -> ArgumentError, no IPC
    Codec->>Native: invokeMethod('secureRead', {key})
    Native->>Store: lookup(service, account=key)
    alt item present
        Store-->>Native: ciphertext / Data
        Native-->>Codec: String value
    else item absent
        Store-->>Native: not found
        Native-->>Codec: null
    else backend failure
        Store-->>Native: OSStatus / Exception
        Native-->>Codec: PlatformException('secureStoreFailure')
        Codec-->>Host: SecureStoreException(key, 'read', cause)
    end
```

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L35-L45), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L56-L74), [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L124-L135)

One asymmetry is worth internalizing because it is invisible from the Dart side. On Apple platforms a blank key is rejected by `key(of:)` returning `nil`, which the plugin reports as `badArgs`; on Android the same blank key fails `require(...)` inside `requiredKey`, and because that `require` sits inside the method-call `try` block, it is caught by the generic handler and reported as `secureStoreFailure` rather than `badArgs`. The engine-visible outcome is identical either way — a `SecureStoreException` naming the key and operation — but a maintainer adding a new native backend should know that `badArgs` on Android is reserved for a missing `value`, not for a bad key.

Sources: [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L50-L90), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L41-L45), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L85-L90)

## Endorsement: How a Platform Package Binds the Seam

Each platform package ships exactly one Dart file whose entire content is a single function. `registerZuraffaAgentAndroid()`, `registerZuraffaAgentiOS()`, and `registerZuraffaAgentmacOS()` are byte-for-byte identical apart from the identifier: construct a `ZuraffaAgentMethodChannelPlatform` and assign it to `AgentPlatformBinding.instance`. This is the **endorsement** step of the federated pattern, reduced to its minimum — there is no `FlutterPlatform` registry, no `registerWith` static, and no platform-conditional branch in the engine, because the mutable static binding *is* the registry.

| Platform package | Registration function | Body |
|---|---|---|
| `zuraffa_agent_android` | `registerZuraffaAgentAndroid()` | `AgentPlatformBinding.instance = ZuraffaAgentMethodChannelPlatform();` |
| `zuraffa_agent_ios` | `registerZuraffaAgentiOS()` | identical |
| `zuraffa_agent_macos` | `registerZuraffaAgentmacOS()` | identical |

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L8-L12), [zuraffa_agent_ios.dart](packages/zuraffa_agent_ios/lib/zuraffa_agent_ios.dart#L8-L11), [zuraffa_agent_macos.dart](packages/zuraffa_agent_macos/lib/zuraffa_agent_macos.dart#L8-L11)

The consequence of using a mutable static rather than a constructor argument is a **process-wide singleton with a test seam**: the last registration wins, `reset()` restores the unbound default, and any code holding no reference to the platform still observes the bound implementation. That is precisely what the engine wants — the resolver, the secure-store callers, and the runtime factory all reach the host through `AgentPlatformBinding.instance` without threading a parameter through every constructor. The cost is that binding order becomes semantically meaningful, which is why the registration call must precede the first agent action.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L136-L140), [spec.md](specs/115-agent-platform-packages/spec.md#L154-L156)

## Verifying the Bridge Without a Device

The bridge is deliberately structured so that its **Dart half is provable off-device** while its native half is not, and the test suite reflects that split honestly. `AgentPlatformFake` is the certified double: an in-memory `Map<String, String>` store plus a fixed home (default `/support`), recording every observed call as a string such as `secureWrite:openai` so assertions can prove ordering as well as values. The channel test then installs a mock method-call handler on the real channel name and asserts the exact method sequence and argument maps, which is what upgrades the contract from "documented" to "pinned".

| Check | Where | What it proves |
|---|---|---|
| Method names and argument shapes | `channel_test.dart` first case | FR-005: sequence `getAgentHome, secureRead, secureWrite, secureDelete`; `{key}` and `{key, value}` |
| Fake round trip and call log | `channel_test.dart` second case | US2 semantics: write/read/delete, `null` after delete, exact call ordering |
| Validation before the channel | `channel_test.dart` third case | FR-003: `ArgumentError` on blank key with a channel call count of zero |
| Host-side composition and refusal | engine-side TDD suite for spec 115 | FR-002: subdirectory composition, `StateError` on empty home |
| Packaging of all five packages | `publish.yml` dry-run matrix | Native plugin layouts and per-package metadata |

Sources: [agent_platform_fake.dart](packages/zuraffa_agent_platform_interface/lib/src/agent_platform_fake.dart#L8-L44), [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L13-L78), [traceability.md](specs/115-agent-platform-packages/tdd/traceability.md#L14-L24)

The native halves are covered by no automated gate at all, and the reason is structural rather than negligent: the members require the Flutter SDK and a sibling path checkout, so the pure-Dart pipeline **deliberately excludes `packages/**`** from its format scope, and the only CI lane that touches them is the publish dry-run matrix. Device behavior — Keychain entitlement on macOS, Keystore attestation on Android — remains a manual verification obligation recorded in the spec's out-of-scope list.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L37-L43), [publish.yml](.github/workflows/publish.yml#L55-L111), [spec.md](specs/115-agent-platform-packages/spec.md#L35-L37)

## Structural Integrity and the Current Drift

Three invariants hold the federation together, and each is enforced somewhere in the repo. **One version across the fleet**: the publish workflow loops over the root and every `packages/*/pubspec.yaml` and fails the release if any declares a different version, because a stale member would either publish under the wrong tag or violate its own `zuraffa_agent: ^<version>` constraint after the root is already immutable. **Zero packaging warnings**: the per-PR dry-run matrix asserts the literal sentence `Package has 0 warnings` rather than trusting the exit code. **Purity of the core**: the engine's `lib/` is guarded against forbidden imports, and the Flutter dependency is confined to `packages/` by the spec's NFR-001.

Sources: [publish.yml](.github/workflows/publish.yml#L165-L190), [publish.yml](.github/workflows/publish.yml#L93-L111), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L17)

Against those invariants, the tree currently violates the first one, and the violation is the single most important fact for a maintainer. The root is at **8.0.0** while all four members remain at **7.6.1** with a caret constraint on major 7 — a constraint that does not admit 8.0.0. The members' committed lockfiles resolve `zuraffa_agent` 7.6.1 from pub.dev, so local builds of the members never exercise the working tree's core, and the tag-time mono-version check would reject the fleet today. Compounding this, the seam types the shims compile against were deleted in the 8.0.0 rebuild, so the bridge is presently **structurally intact but semantically severed**: the packages exist, the channel contract is unchanged, and the engine-side binding they target is absent.

| Artifact | Declared state | Consequence |
|---|---|---|
| Root `zuraffa_agent` | `version: 8.0.0`, no `lib/src/platform/`, no platform exports | The seam types the members reference are gone |
| Four member packages | `version: 7.6.1`, `zuraffa_agent: ^7.6.1` | Resolve against published 7.6.1, not this tree |
| Member `pubspec.lock` files | `zuraffa_agent` 7.6.1 hosted from pub.dev | Member builds do not compile the local core |
| Root `CHANGELOG.md` 8.0.0 entry | Describes the pi-wrapper rebuild, silent on the platform seam | The removal is discoverable only from the diff |

Sources: [pubspec.yaml](pubspec.yaml#L15-L15), [pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L5-L5), [pubspec.lock](packages/zuraffa_agent_android/pubspec.lock#L470-L485), [CHANGELOG.md](CHANGELOG.md#L1-L3)

The maintenance implication is a sequencing decision, not a code decision. Reconciling the fleet at the next mono-version bump requires the seam to be re-landed in the engine first — `AgentPlatform`, `AgentPlatformBinding`, `SecureStore` with `validate`/`map`, and `AgentHomeResolver` — because the members cannot be version-bumped past the point where their imports resolve. Until then, a host integrating against a working bridge must pin the published 7.6.1 line, whose full contract is preserved verbatim in the spec's Layer Contracts section.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L171-L185), [publish.yml](.github/workflows/publish.yml#L176-L188)

## Where to Go Next

For the host-facing procedure — dependency choice, the registration call in `main()`, home composition, and a troubleshooting table keyed by exception message — continue to [Integrating Federated Platform Packages](6-integrating-federated-platform-packages). For the release mechanics that the mono-version invariant belongs to, including resume semantics and environment gating, see [Publishing and Dependency Integrity](9-publishing-and-dependency-integrity), and for why `packages/**` sits outside the pure-Dart gates, see [Local Development and CI Verification](7-local-development-and-ci-verification). The seam that the platform binding feeds, and the reason the engine can afford a mutable static at all, is the seven-port injection model in [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model); the boundary that keeps Flutter out of `lib/` is described in [pi Construction Boundary and Type Re-Exports](13-pi-construction-boundary-and-type-re-exports). Since the secure store holds provider credentials, the privacy and residency consequences are traced in [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls), and the reason the engine-side seam vanished in 8.0.0 is the subject of [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper).