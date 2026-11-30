The `zuraffa_agent` core is **pure Dart** — it contains no Flutter import and no `dart:io` platform access — so a Flutter host on Android, iOS, or macOS must obtain two things from outside the package: a writable **agent home directory** (where sessions, memory, and artifacts live) and a **secure key-value store** for provider API keys. The federated package set under `packages/` supplies exactly those two seams over one method channel, and this page is the practical guide to wiring them into a host application: which package to depend on, what to call at startup, what the wire contract guarantees, how to verify the bridge without a device, and what the current version state of the tree implies for a fresh integration.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L17-L37), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L13)

## The Federated Layout at a Glance

The design follows the ecosystem's standard federated pattern: one **platform interface** package carries the Dart-side channel implementation, and one thin package per platform carries only the native plugin plus a one-line endorsement function. The engine never learns about Flutter; the dependency direction is strictly *host → platform package → platform interface → engine seam*, with the native plugin answering the channel from the other side.

```mermaid
flowchart TB
    subgraph App["Flutter host application"]
        R["registerZuraffaAgentAndroid()\nregisterZuraffaAgentiOS()\nregisterZuraffaAgentmacOS()"]
    end
    subgraph Fed["packages/ (Flutter only)"]
        A["zuraffa_agent_android\nKotlin plugin"]
        I["zuraffa_agent_ios\nSwift plugin"]
        M["zuraffa_agent_macos\nSwift plugin"]
        PI["zuraffa_agent_platform_interface\nZuraffaAgentMethodChannelPlatform\n+ AgentPlatformFake"]
    end
    subgraph Core["zuraffa_agent (pure Dart)"]
        S["AgentPlatform seam\nAgentPlatformBinding.instance\nSecureStore / AgentHomeResolver"]
    end
    subgraph Native["Host platform"]
        KS["Android Keystore\n(filesDir home)"]
        KC["Keychain\n(Application Support home)"]
    end
    R --> PI
    PI -->|"dev.zuraffa/agent_platform"| A
    PI -->|"dev.zuraffa/agent_platform"| I
    PI -->|"dev.zuraffa/agent_platform"| M
    A --> KS
    I --> KC
    M --> KC
    PI --> S
```

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L1-L12), [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L1-L21), [spec.md](specs/115-agent-platform-packages/spec.md#L20-L37)

The four packages divide responsibility so that no platform package contains logic and no logic package contains a platform dependency. **The interface package is Dart-only** — its pubspec declares `flutter: {sdk: flutter}` but no `plugin:` block, because the native declarations live in the three member packages; the members in turn declare `zuraffa_agent` *and* the interface as dependencies, and each declares a plugin for exactly one platform folder.

| Package | Version | Kind | Declares | Native artifact | Home directory | Secret backend |
|---|---|---|---|---|---|---|
| `zuraffa_agent_platform_interface` | 7.6.1 | Dart-only interface | `flutter`, `zuraffa_agent: ^7.6.1` | none (channel client + test fake) | n/a | n/a |
| `zuraffa_agent_android` | 7.6.1 | Android plugin | `android: package dev.zuraffa.zuraffa_agent_android, pluginClass ZuraffaAgentAndroidPlugin` | `android/build.gradle` (Kotlin 2.1.0, minSdk 24, compileSdk 35) | `filesDir/zuraffa_agent` | Android Keystore AES-256/GCM |
| `zuraffa_agent_ios` | 7.6.1 | iOS plugin | `ios: pluginClass ZuraffaAgentPlugin, podspec ios/zuraffa_agent_ios.podspec` | Podspec, iOS 13.0 | Application Support/zuraffa_agent | Keychain (generic password) |
| `zuraffa_agent_macos` | 7.6.1 | macOS plugin | `macos: pluginClass ZuraffaAgentPlugin, podspec macos/zuraffa_agent_macos.podspec` | Podspec, macOS 10.15 | Application Support/zuraffa_agent | Keychain (generic password) |

Sources: [pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L13-L20), [pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L13-L24), [pubspec.yaml](packages/zuraffa_agent_ios/pubspec.yaml#L13-L24), [pubspec.yaml](packages/zuraffa_agent_macos/pubspec.yaml#L13-L24), [build.gradle](packages/zuraffa_agent_android/android/build.gradle#L1-L41), [zuraffa_agent_ios.podspec](packages/zuraffa_agent_ios/ios/zuraffa_agent_ios.podspec#L1-L11), [zuraffa_agent_macos.podspec](packages/zuraffa_agent_macos/macos/zuraffa_agent_macos.podspec#L1-L12)

## The Channel Contract

Everything the host and the native side agree on is four method names on one channel. The contract is **pinned by spec** (FR-005) and asserted by a test, so it is safe to depend on: channel `dev.zuraffa/agent_platform`; methods `getAgentHome`, `secureRead`, `secureWrite`, `secureDelete`; argument maps `{key}` and `{key, value}`; a `null` return from a read means *absent*, not *error*.

| Method | Arguments | Returns | Native error codes |
|---|---|---|---|
| `getAgentHome` | none | absolute path `String` | `unavailable` (no directory / creation failed / engine detached) |
| `secureRead` | `{key}` | `String?` — `null` = absent | `badArgs`, `secureStoreFailure` |
| `secureWrite` | `{key, value}` | `null` | `badArgs`, `secureStoreFailure` |
| `secureDelete` | `{key}` | `null` (deleting a missing key is success) | `badArgs`, `secureStoreFailure` |

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L1-L5), [spec.md](specs/115-agent-platform-packages/spec.md#L158-L163), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L17-L23), [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L50-L84)

Two behaviors are worth internalizing before writing host code. First, **key validation happens on the Dart side before the channel is touched**: `secureRead`, `secureWrite`, and `secureDelete` each call `SecureStore.validate(key)` first, so an empty, whitespace-only, or NUL-bearing key raises `ArgumentError` with zero channel traffic. Second, **every `PlatformException` is mapped** into a `SecureStoreException` carrying the key, the operation (`read`/`write`/`delete`, or `getAgentHome` with the literal key `agentHome`), and the original cause — the host code therefore never has to interpret raw platform error strings.

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L36-L70), [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L64-L79)

## Integration Walkthrough

The sequence is fixed: declare the dependency, register the platform at startup (before any agent runs), then resolve the home and use the secure store. Registration is a plain function call that assigns the channel implementation to the engine's mutable static binding — there is no `FlutterPlatform` class to instantiate and no `GeneratedPluginRegistrant` hook to add.

```mermaid
flowchart LR
    S1["1. Add dependency\nzuraffa_agent_<platform>"] --> S2["2. main() before runApp:\nregisterZuraffaAgent<Platform>()"]
    S2 --> S3["3. AgentHomeResolver.compose(\nawait AgentPlatformBinding.instance.getAgentHome())"]
    S3 --> S4["4. secureWrite('openai', key)\nsecureRead / secureDelete"]
    S4 --> S5["5. Open the runtime with\nAgentRuntimeFactory / ZuraffaAgent"]
```

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L10-L12), [zuraffa_agent_ios.dart](packages/zuraffa_agent_ios/lib/zuraffa_agent_ios.dart#L9-L11), [zuraffa_agent_macos.dart](packages/zuraffa_agent_macos/lib/zuraffa_agent_macos.dart#L9-L11), [spec.md](specs/115-agent-platform-packages/spec.md#L100-L110)

**Step 1 — depend on your platform's package.** Only one member package belongs in a host's pubspec; it transitively pulls the interface and the engine. The three members are mutually exclusive by construction (each declares a plugin for a single platform folder), so a cross-platform app depends on all three and calls the matching register function per platform.

**Step 2 — register at startup.** The register function is the entire endorsement: it constructs `ZuraffaAgentMethodChannelPlatform()` and assigns it to `AgentPlatformBinding.instance`. Call it before the first agent runs; the default binding is a named refusal, not a silent no-op, so an unregistered host fails loudly with `UnimplementedError` naming the missing binding and the attempted operation.

```dart
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  registerZuraffaAgentAndroid();          // binds AgentPlatformBinding.instance
  runApp(const MyApp());
}
```

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L6-L12), [README.md](packages/zuraffa_agent_android/README.md#L1-L7), [spec.md](specs/115-agent-platform-packages/spec.md#L139-L145)

**Step 3 — compose the agent home.** `AgentHomeResolver.compose` turns the platform home into the three canonical subdirectories with normalized separators (`sessions`, `memory`, `artifacts`), and refuses a null/empty/whitespace home with a `StateError` rather than emitting a relative path that would scatter agent data into the process working directory.

**Step 4 — store provider keys.** Write once at first launch, read on demand, delete on logout. Because validation precedes the channel, an accidental empty key surfaces as an `ArgumentError` in host code, and a genuine platform rejection (locked Keychain, Keystore failure) surfaces as `SecureStoreException`.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L171-L185), [spec.md](specs/115-agent-platform-packages/spec.md#L96-L110)

## What the Engine Side Contributes

The engine-side half of the seam is four pure-Dart types, all of which are deliberately free of Flutter and `dart:io` so the core stays testable on the VM. The **interface** is `AgentPlatform` with four async members; the **binding** is a mutable static `AgentPlatformBinding.instance` defaulting to a private `_UnboundAgentPlatform` whose every method throws a descriptive `UnimplementedError`; the **validator** is `SecureStore.validate` plus `SecureStore.map` and the `SecureStoreException` value type; the **composer** is `AgentHomeResolver.compose` returning an `AgentHomeLayout` of three strings with value equality.

| Type | Responsibility | Failure mode |
|---|---|---|
| `AgentPlatform` (interface) | The four host operations | — |
| `AgentPlatformBinding` | Holds the bound implementation; `reset()` restores the unbound default for tests | `UnimplementedError` naming the operation |
| `SecureStore` | `validate(key)` pre-flight; `map(key, operation:, cause:)` | `ArgumentError` / `SecureStoreException` |
| `AgentHomeResolver` | `compose(home) -> AgentHomeLayout(sessions, memory, artifacts)` | `StateError` on empty home |

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L139-L149), [spec.md](specs/115-agent-platform-packages/spec.md#L171-L185)

## Current Compatibility Status — Read Before You Integrate

The tree is mid-transition, and this materially affects a fresh integration. The federated packages were built against the **7.6.1** engine, whose `lib/src/platform/` directory held `agent_platform.dart`, `agent_home_resolver.dart`, and `secure_store.dart`. The 8.0.0 clean break (commit `6d8e3d5`, "rebuild zuraffa_agent as a thin pi wrapper") **deleted all three files**, and the current barrel file exports no platform symbols at all — while the four member packages still `import 'package:zuraffa_agent/zuraffa_agent.dart'` and reference `AgentPlatform`, `AgentPlatformBinding`, and `SecureStore`, and still constrain `zuraffa_agent: ^7.6.1`.

| Artifact | Declared state | Consequence for a host today |
|---|---|---|
| Root `zuraffa_agent` | `version: 8.0.0`, no `lib/src/platform/`, no platform exports | The seam types the members compile against are absent |
| Member packages | `version: 7.6.1`, `zuraffa_agent: ^7.6.1` | A caret constraint on major 7 does not admit 8.0.0 — the members resolve against the *published* 7.6.1, not this tree |
| Member `pubspec.lock` files | Resolve `zuraffa_agent` 7.6.1 from pub.dev | Local builds of the members do not exercise the working tree's core |
| `CHANGELOG.md` 8.0.0 entry | Describes the wrapper rebuild; silent on the platform seam | The removal is discoverable only from the diff |

Sources: [pubspec.yaml](pubspec.yaml#L15-L15), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L15-L77), [pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L23-L24), [pubspec.lock](packages/zuraffa_agent_android/pubspec.lock#L470-L483), [CHANGELOG.md](CHANGELOG.md#L1-L3)

The practical guidance follows directly. To integrate **today against a working seam**, pin the host to the published 7.6.1 line (or vendor the three deleted files, whose full contract is preserved in the spec's Layer Contracts section). To integrate **against 8.0.0**, the seam must be re-landed in the core package first — the four member packages cannot compile without it, and no amount of host-side configuration substitutes for the missing types. The [Evolution from Standalone Engine to pi Wrapper](25-evolution-from-standalone-engine-to-pi-wrapper) page explains why the core was reduced this way; the [Federated Method-Channel Platform Bridge](23-federated-method-channel-platform-bridge) page covers the bridge internals in depth.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L171-L185), [CHANGELOG.md](CHANGELOG.md#L1-L3)

## Native Behavior You Can Rely On

The two native implementations differ in backend but agree on observable semantics, which is what makes the Dart-side contract portable. **Android** generates a 256-bit AES key inside `AndroidKeyStore` under alias `zuraffa_agent_master` (GCM, no padding), encrypts the value, and persists `Base64(IV):Base64(ciphertext)` into `SharedPreferences` (`zuraffa_agent_secure`) — key material never leaves the Keystore. **iOS and macOS** store the UTF-8 value as a `kSecClassGenericPassword` item with service `dev.zuraffa.zuraffa_agent` and account = key, accessible `AfterFirstUnlock`, replacing any existing item before add; iOS additionally sets `kSecUseDataProtectionKeychain`, and the macOS source is the same file minus that one line.

| Concern | Android | iOS | macOS |
|---|---|---|---|
| Home | `context.filesDir/zuraffa_agent` (created if missing) | `applicationSupportDirectory/zuraffa_agent` | same as iOS |
| Secret storage | Keystore AES/GCM + encrypted prefs | Keychain generic password | Keychain generic password |
| Key validation (native) | non-blank, no `\u0000` | non-blank after trimming | same as iOS |
| Read of missing key | `null` | `null` on `errSecItemNotFound` | same as iOS |
| Delete of missing key | success | success on `errSecItemNotFound` | same as iOS |
| Detach safety | `result.error("unavailable", "engine not attached")` when context is gone | n/a | n/a |

Sources: [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L29-L48), [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L92-L139), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L41-L105)

One host-side obligation is documented but not automated: **macOS needs the App Sandbox Keychain-sharing (or `keychain-access`) entitlement**, otherwise `SecItemAdd` fails and the channel returns `secureStoreFailure`. The spec explicitly places desktop signing and entitlement automation out of scope, so this remains a manual host step.

Sources: [README.md](packages/zuraffa_agent_ios/README.md#L1-L7), [spec.md](specs/115-agent-platform-packages/spec.md#L35-L37)

## Verifying the Bridge Without a Device

The Dart side of the contract is fully testable off-device, and the interface package ships both the harness and a **certified fake**. `AgentPlatformFake` is an in-memory implementation that returns a fixed home (default `/support`) and records every call as a string (`getAgentHome`, `secureWrite:key`, …) so tests can assert ordering as well as values. The channel test installs a mock method-call handler on `dev.zuraffa/agent_platform` and asserts the exact method sequence and argument maps, then separately proves that an invalid key produces zero channel invocations.

| Check | Command | Proves |
|---|---|---|
| Channel contract + fake round-trip + pre-validation | `flutter test` inside `packages/zuraffa_agent_platform_interface` | FR-005 method names/argument shapes; US2 round-trip; FR-003 pre-validation |
| Host-side logic (resolver, validator) | `dart test test/tdd/115-agent-platform-packages/` | Composition and refusal semantics (7.6.1 tree) |
| Packaging of all five packages | `flutter pub publish --dry-run` per package | Native plugin layouts, per-package LICENSE/README/CHANGELOG |

Sources: [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L13-L79), [agent_platform_fake.dart](packages/zuraffa_agent_platform_interface/lib/src/agent_platform_fake.dart#L8-L45), [cycle-log.md](specs/115-agent-platform-packages/tdd/cycle-log.md#L1-L20)

Be aware of a **coverage gap**: the pure-Dart pipeline deliberately excludes `packages/**` from the format, analyze, and test gates because the members cannot resolve without Flutter and a sibling path checkout, so the only automated gate over the federated set is the publish dry-run matrix. The native sides (Kotlin/Swift) have no automated test at all — the spec records them as requiring on-device runs. If you change a native plugin, budget for a manual device run.

Sources: [pipeline.yml](.github/workflows/pipeline.yml#L36-L43), [publish.yml](.github/workflows/publish.yml#L58-L111), [spec.md](specs/115-agent-platform-packages/spec.md#L131-L137)

## Versioning and Release Order

All five packages share **one version number** (the fleet mono-version policy), and the publish workflow enforces it mechanically: before anything uploads, every `pubspec.yaml` in the root and `packages/*` must declare the release version, otherwise the run fails with the offending file named. Release order is dependency order — root first, then the platform interface, then android/ios/macos — with a pub.dev propagation wait after each package the next one depends on, and a pre-flight validation of every package still to be published so a member-side packaging error cannot abort the run *after* the immutable root is already live.

| Stage | Gate | Failure it prevents |
|---|---|---|
| Every PR | dry-run matrix over all five, asserting `Package has 0 warnings` (not merely exit 0) | Packaging drift in a member going unnoticed until tag day |
| Tag push | all five pubspecs agree with the tag version | A stale member publishing under the new tag, or failing its own constraint after the root is uploaded |
| Tag push | pre-flight validate all remaining packages | A half-released fleet whose root advertises packages that will never serve |
| Tag push | `pub-dev` environment with required reviewers | A tag push alone releasing code |
| Partial release | `workflow_dispatch(resume_from=<package>)` | Re-attempting an already-immutable version |

Sources: [PUBLISH.md](PUBLISH.md#L5-L11), [PUBLISH.md](PUBLISH.md#L66-L66), [publish.yml](.github/workflows/publish.yml#L165-L190), [publish.yml](.github/workflows/publish.yml#L215-L239), [README.md](README.md#L84-L95)

Note the current drift against that policy: the root is at 8.0.0 while all four members remain at 7.6.1, which the tag job would reject today. Treat the next fleet bump as the moment to reconcile the seam (see [Publishing and Dependency Integrity](9-publishing-and-dependency-integrity)).

Sources: [pubspec.yaml](pubspec.yaml#L15-L15), [pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L5-L5), [publish.yml](.github/workflows/publish.yml#L176-L188)

## Troubleshooting

| Symptom | Likely cause | Resolution |
|---|---|---|
| `UnimplementedError: AgentPlatform is not bound on this host` | No register call ran before the first agent action | Call `registerZuraffaAgent<Platform>()` in `main()` before `runApp` |
| `ArgumentError: key must be non-empty` / `must not contain NUL bytes` | Host passed a blank or NUL-bearing key | Fix the caller — no channel traffic occurred, by design |
| `SecureStoreException(key: …, operation: read, cause: PlatformException(secureStoreFailure))` on macOS | Missing App Sandbox keychain entitlement | Add the keychain-sharing / `keychain-access` entitlement |
| `SecureStoreException(… operation: getAgentHome, cause: unavailable)` on Android | Plugin detached from the engine, or `filesDir` unavailable | Ensure registration precedes use; check the engine is attached |
| Reads return `null` unexpectedly | Absent key is a legal `null`, not an error | Distinguish "absent" from "failure" — only failures throw |
| The members fail to resolve / analyze | `zuraffa_agent: ^7.6.1` vs an 8.0.0 core with no platform seam | Pin the 7.6.1 line or re-land the seam before upgrading (see status section) |
| `dart format`/`dart analyze` in CI never mentions `packages/` | Intentional exclusion from the pure-Dart gates | Run `flutter analyze` / `flutter test` inside the member package locally |

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L27-L70), [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L50-L56), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L56-L74), [pipeline.yml](.github/workflows/pipeline.yml#L36-L43)

## Where to Go Next

With the platform seams bound, the natural next step is composing the host's capability ports and runtime options — see [Injecting Host Adapters and Configuring Runtime Options](4-injecting-host-adapters-and-configuring-runtime-options) and [The Seven Host-Injection Ports and Contract Model](12-the-seven-host-injection-ports-and-contract-model) — followed by [Opening a pi Runtime and Running Conversations](3-opening-a-pi-runtime-and-running-conversations) for the first turn. For the internals of the channel bridge and its governance taps, continue to [Federated Method-Channel Platform Bridge](23-federated-method-channel-platform-bridge); for what the secure store protects and where data may reside, see [Threat Model and Data Residency Controls](24-threat-model-and-data-residency-controls).