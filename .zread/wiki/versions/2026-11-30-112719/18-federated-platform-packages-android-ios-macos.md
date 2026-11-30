The engine in `lib/` is pure Dart and deliberately knows nothing about Flutter, Keychains, or Keystores. Everything a mobile or desktop host must supply — **where agent data lives on disk** and **where provider API keys are kept secret** — arrives through a single host seam, and a family of four federated packages under `packages/` is what implements that seam on real operating systems. This page documents the wire contract those packages pin, the native storage strategy behind each platform, how a host binds the seam at startup, and the release machinery that keeps the five-package fleet version-aligned.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L14-L37), [zuraffa_agent.dart](lib/zuraffa_agent.dart#L1-L12)

## Why the Seam Is Federated

The design problem is narrow but unavoidable: an agent engine that persists sessions, episodic memory, and run artifacts needs a writable, OS-assigned directory, and it needs somewhere other than a plaintext file to put credentials. Neither concern can be expressed in `dart:io`-free pure Dart, and neither belongs in the engine. The resolution is a **contract-and-implementation split**: the engine (historically) shipped the abstract interface plus pure-Dart composition and validation logic, while the platform-specific behavior lives in one Flutter package per platform, all bridged through a shared MethodChannel implementation. Windows, Linux, web, biometric-gated access, and secure-store sync are explicitly out of scope, as is macOS entitlement automation — the App Sandbox requirement is documented in prose only.

Sources: [spec.md](specs/115-agent-platform-packages/spec.md#L16-L37), [README.md](packages/zuraffa_agent_macos/README.md#L1-L7)

```mermaid
flowchart TD
    Host["Flutter host app<br/>(Android / iOS / macOS)"]
    Reg["registerZuraffaAgentAndroid()<br/>registerZuraffaAgentiOS()<br/>registerZuraffaAgentmacOS()"]
    Plat["zuraffa_agent_android / _ios / _macos<br/>Dart endorsement shim"]
    IFace["zuraffa_agent_platform_interface<br/>ZuraffaAgentMethodChannelPlatform"]
    Native["Native plugin<br/>Kotlin (Android) / Swift (Apple)"]
    OS["OS-assigned storage<br/>filesDir+Keystore / App Support+Keychain"]
    Engine["zuraffa_agent engine<br/>AgentPlatformBinding.instance"]

    Host --> Reg --> Plat --> IFace
    IFace -->|"MethodChannel<br/>dev.zuraffa/agent_platform"| Native --> OS
    Plat -.->|"binds seam"| Engine
    Engine -.->|"getAgentHome / secureRead<br/>secureWrite / secureDelete"| IFace
```

The arrows above are the whole architecture: the engine only ever talks to an `AgentPlatform` value, the interface package turns that value into channel calls, and the native plugin turns channel calls into platform API calls. Nothing in the chain is a service locator — binding is an explicit, single assignment performed by the host.

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L1-L13), [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L12-L24)

## The Pinned Wire Contract

The channel contract is not negotiable and is asserted from both ends — the Dart implementation and a certified test that replays host responses through a mock messenger. **Channel** `dev.zuraffa/agent_platform`; **methods** `getAgentHome`, `secureRead`, `secureWrite`, `secureDelete`; **arguments** `{key}` or `{key, value}`; and a `null` return from a read is legal and means "absent" rather than "error". Any deviation is a breaking change to three native plugins at once, which is why the contract lives in the spec as FR-005 and is re-verified by a test that records the outgoing `MethodCall` list and compares method names and argument maps element by element.

| Method | Arguments | Return | Meaning of `null` |
| --- | --- | --- | --- |
| `getAgentHome` | none | `String` | No home available (error path, not "absent") |
| `secureRead` | `{key}` | `String?` | The key is absent from the store |
| `secureWrite` | `{key, value}` | `void` | n/a |
| `secureDelete` | `{key}` | `void` | n/a (deleting an absent key succeeds) |

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L1-L5), [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L13-L46), [spec.md](specs/115-agent-platform-packages/spec.md#L158-L163)

## Package Anatomy

Four packages make up the federation, and their responsibilities are strictly non-overlapping. The **platform interface** is Dart-only — it carries no `android/`, `ios/`, or `macos/` folder and no plugin declaration, because it is the shared implementation the three platform packages ship through. Each platform package declares exactly one plugin platform, depends on both `zuraffa_agent` and the interface package, and contains a single Dart file whose only job is endorsement.

| Package | Plugin declaration | Native implementation | Home directory | Secret storage |
| --- | --- | --- | --- | --- |
| `zuraffa_agent_platform_interface` | none (Dart-only) | — | — | — |
| `zuraffa_agent_android` | `package: dev.zuraffa.zuraffa_agent_android`, `pluginClass: ZuraffaAgentAndroidPlugin` | Kotlin, minSdk 24 / compileSdk 35 | `filesDir/zuraffa_agent` | Android Keystore AES-256/GCM |
| `zuraffa_agent_ios` | `pluginClass: ZuraffaAgentPlugin`, podspec `ios/zuraffa_agent_ios.podspec` (iOS 13.0) | Swift | `applicationSupportDirectory/zuraffa_agent` | Keychain (`kSecClassGenericPassword`) |
| `zuraffa_agent_macos` | `pluginClass: ZuraffaAgentPlugin`, podspec `macos/zuraffa_agent_macos.podspec` (macOS 10.15) | Swift | `applicationSupportDirectory/zuraffa_agent` | Keychain (`kSecClassGenericPassword`) |

Sources: [pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L13-L20), [pubspec.yaml](packages/zuraffa_agent_android/pubspec.yaml#L13-L24), [build.gradle](packages/zuraffa_agent_android/android/build.gradle#L1-L45), [zuraffa_agent_ios.podspec](packages/zuraffa_agent_ios/ios/zuraffa_agent_ios.podspec#L1-L12), [zuraffa_agent_macos.podspec](packages/zuraffa_agent_macos/macos/zuraffa_agent_macos.podspec#L1-L13)

## The Dart Side: Validation Before the Channel

`ZuraffaAgentMethodChannelPlatform` is the only class that touches the channel, and it is constructed in two ways: the default constructor builds `const MethodChannel('dev.zuraffa/agent_platform')`, while `ZuraffaAgentMethodChannelPlatform.forChannel(channel)` accepts an injected channel so tests can substitute a mock messenger without touching native code. Every secure operation calls `SecureStore.validate(key)` **before** `invokeMethod`, which means an empty, whitespace-only, or NUL-bearing key fails with `ArgumentError` on the Dart side and the channel is never invoked — a guarantee the test asserts by counting channel calls and expecting zero. Every `PlatformException` is caught and re-mapped through `SecureStore.map(...)` into a `SecureStoreException` that names the offending key and the operation (`read`, `write`, `delete`, or `agentHome`), so hosts catch one engine-level type instead of platform error codes.

Sources: [method_channel_platform.dart](packages/zuraffa_agent_platform_interface/lib/src/method_channel_platform.dart#L26-L71), [channel_test.dart](packages/zuraffa_agent_platform_interface/test/channel_test.dart#L64-L78)

Alongside the real implementation, the interface package ships `AgentPlatformFake` — an in-memory `AgentPlatform` with a fixed home (default `/support`) and a `calls` log that records `getAgentHome`, `secureRead:<key>`, `secureWrite:<key>`, and `secureDelete:<key>`. This is the certified fake used to prove engine-side behavior without a device, and it mirrors the `zfa tdd fake` pattern used elsewhere in the fleet.

Sources: [agent_platform_fake.dart](packages/zuraffa_agent_platform_interface/lib/src/agent_platform_fake.dart#L1-L44)

## Native Storage Strategies

The two native families solve the same two problems with their OS's primitives, and the difference in threat model is worth understanding before you ship on either. On **Android**, the plugin generates (or reuses) a 256-bit AES key inside `AndroidKeyStore` under the alias `zuraffa_agent_master`, encrypts each value with `AES/GCM/NoPadding`, and persists `Base64(IV):Base64(ciphertext)` into a private `SharedPreferences` file named `zuraffa_agent_secure`. The key material never leaves the Keystore; only the IV and ciphertext touch disk. On **Apple platforms**, the Swift plugin stores values directly as generic-password Keychain items keyed by `kSecAttrService = dev.zuraffa.zuraffa_agent` and `kSecAttrAccount = <key>`, with `kSecAttrAccessibleAfterFirstUnlock` and `kSecUseDataProtectionKeychain` set, and it treats `errSecItemNotFound` as an absent value rather than a failure.

| Concern | Android | iOS / macOS |
| --- | --- | --- |
| Key protection | Keystore-resident AES-256, GCM tag 128 bits | Keychain item, data-protection keychain |
| Ciphertext location | `SharedPreferences` (`zuraffa_agent_secure`) | Keychain database |
| Absent read | `null` when preference missing or malformed | `null` on `errSecItemNotFound` |
| Write semantics | Encrypt then `putString` | `SecItemDelete` then `SecItemAdd` (upsert) |
| Delete of absent key | `remove` (no-op success) | success on `errSecSuccess` or `errSecItemNotFound` |
| Failure surface | `FlutterError(code: "secureStoreFailure")` | `FlutterError(code: "secureStoreFailure")` |
| Engine-not-attached | `FlutterError(code: "unavailable")` | home creation failure → `code: "unavailable"` |

Sources: [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L18-L139), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L26-L105)

Both native sides independently re-validate the key (`require(!key.isNullOrBlank() && !key.contains('\u0000'))` in Kotlin, a whitespace-trimmed non-empty check in Swift) and both answer unknown methods with `notImplemented` / `FlutterMethodNotImplemented`. That redundancy is intentional defense in depth: the Dart-side `ArgumentError` protects the common path, while the native check protects against any other channel client.

Sources: [ZuraffaAgentAndroidPlugin.kt](packages/zuraffa_agent_android/android/src/main/kotlin/dev/zuraffa/zuraffa_agent_android/ZuraffaAgentAndroidPlugin.kt#L50-L90), [ZuraffaAgentPlugin.swift](packages/zuraffa_agent_ios/ios/Classes/ZuraffaAgentPlugin.swift#L16-L24)

## Binding the Seam at Startup

Registration is one function call per platform, and each function does exactly one thing: assign a fresh `ZuraffaAgentMethodChannelPlatform` to `AgentPlatformBinding.instance`. The three shims are byte-for-byte identical apart from the function name, which is what makes the federation cheap to maintain — adding a platform means adding a podspec or Gradle module plus a three-line Dart file.

```dart
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';

void main() {
  registerZuraffaAgentAndroid(); // binds AgentPlatformBinding.instance
  runApp(MyApp());
}
```

Sources: [zuraffa_agent_android.dart](packages/zuraffa_agent_android/lib/zuraffa_agent_android.dart#L9-L12), [zuraffa_agent_ios.dart](packages/zuraffa_agent_ios/lib/zuraffa_agent_ios.dart#L9-L12), [zuraffa_agent_macos.dart](packages/zuraffa_agent_macos/lib/zuraffa_agent_macos.dart#L9-L12)

## The Engine-Side Contract These Packages Depend On

The federation is only half the story; the other half is the pure-Dart surface the packages import from `package:zuraffa_agent/zuraffa_agent.dart`. Three pieces make up that surface, and each has a distinct failure philosophy. `AgentPlatform` is the four-method interface whose default binding (`_UnboundAgentPlatform`) throws a **named** `UnimplementedError` on every call, instructing the developer to install and register a platform package — a refusal, never a silent no-op. `AgentHomeResolver.compose(home)` turns a platform home into an `AgentHomeLayout` of `sessions`, `memory`, and `artifacts`, normalizing backslashes to forward slashes and stripping trailing separators, and throws `StateError` on an empty or whitespace home so agent data can never scatter into the process working directory. `SecureStore` contributes the key validation and the `SecureStoreException` mapping described above.

| Entity | Shape | Failure mode |
| --- | --- | --- |
| `AgentPlatform` | `getAgentHome()`, `secureRead`, `secureWrite`, `secureDelete` | `UnimplementedError` when unbound |
| `AgentPlatformBinding` | mutable static `instance` + `reset()` test seam | n/a |
| `AgentHomeLayout` | `sessions`, `memory`, `artifacts` (value equality) | n/a |
| `AgentHomeResolver` | `compose(home)`, pinned dir names | `StateError` on empty home |
| `SecureStore` / `SecureStoreException` | `validate(key)`, `map(key, operation, cause)` | `ArgumentError` / named exception |

Sources: [agent_platform.dart](lib/src/platform/agent_platform.dart#L1-L71), [agent_home_resolver.dart](lib/src/platform/agent_home_resolver.dart#L1-L78), [secure_store.dart](lib/src/platform/secure_store.dart#L1-L48)

> **Current-state caveat (verified, not inferred).** The three engine-side files above are the contract as specified and as the packages import it, but they are **not present in the working tree's `lib/`** — a repository-wide search for `AgentPlatform`, `SecureStore`, and `AgentHomeResolver` across `lib/` and `test/` returns nothing, and commit `6d8e3d5` ("rebuild zuraffa_agent as a thin pi wrapper", v8.0.0) records the deletion of `lib/src/platform/agent_platform.dart`, `agent_home_resolver.dart`, `secure_store.dart` along with the `test/tdd/115-agent-platform-packages/` suite. The root package is now `version: 8.0.0` while all four federated members still declare `zuraffa_agent: ^7.6.1`. Treat the seam contract on this page as the specified and historically implemented target, and expect the federated packages to require re-endorsement against whatever host seam the v8 wrapper settles on.

Sources: [pubspec.yaml](pubspec.yaml#L8-L15), [pubspec.yaml](packages/zuraffa_agent_platform_interface/pubspec.yaml#L17-L20), [no_forbidden_imports_test.dart](test/no_forbidden_imports_test.dart#L1-L17)

## Release and Quality Gates

The four packages are not independent releases — they move as a **mono-version fleet** with the root, and the publish workflow encodes that as a strict dependency order: root first, then the platform interface, then android, ios, and macOS, with a poll of the pub.dev version document after each publish so dependents never resolve against a version the index does not yet serve. Every pull request runs `pub publish --dry-run` across all five packages in a `fail-fast: false` matrix and fails on any packaging warning, which is what keeps the fleet from drifting into an unpublishable state. Note the deliberate asymmetry in the gates: `packages/**` is excluded from the root's pure-Dart `dart format` and analyze scope because each member resolves in its own Flutter context, so the members are validated by the publish workflow rather than the engine pipeline.

Sources: [publish.yml](.github/workflows/publish.yml#L55-L100), [publish.yml](.github/workflows/publish.yml#L235-L311), [pipeline.yml](.github/workflows/pipeline.yml#L37-L43), [README.md](README.md#L82-L99)

## Security and Data Residency Posture

Because the agent home is resolved through `AgentPlatform.getAgentHome()`, at-rest agent data lands in the OS-assigned app sandbox on the device — Application Support on iOS/macOS, `filesDir` on Android — and never in a path the engine invents. API keys are never persisted by the engine itself; they live only in the host-owned secure store the platform packages implement, and appear in requests as headers only. The one operational obligation the packages cannot discharge for you is the macOS/iOS App Sandbox Keychain-sharing (or `keychain-access`) entitlement, which each Apple package's README calls out explicitly.

Sources: [DATA_RESIDENCY.md](docs/DATA_RESIDENCY.md#L22-L28), [README.md](packages/zuraffa_agent_ios/README.md#L1-L7), [README.md](packages/zuraffa_agent_macos/README.md#L1-L7)

## Where to Go Next

The platform seam is one of several host-injection surfaces; the general pattern — required, non-nullable ports resolved at a composition root rather than through a service locator — is covered in [Host-Injection Ports and the Composition Root](6-host-injection-ports-and-the-composition-root), and how those ports reach pi's `AgentOptions` is covered in [Runtime Construction: Facade, Factory, and the pi Runtime Adapter](7-runtime-construction-facade-factory-and-the-pi-runtime-adapter). For the other delegated capability that crosses a process boundary, see [MCP Tool Delegation via pi-mcp](16-mcp-tool-delegation-via-pi-mcp). The release mechanics summarized here are documented end to end in [Continuous Integration, Quality Gates, and Publishing](22-continuous-integration-quality-gates-and-publishing), the residency and secret-handling analysis in [Security, Privacy, and Data Residency](23-security-privacy-and-data-residency), and the fleet-wide `dependency_overrides` policy in [Dependency and Supply-Chain Integrity](24-dependency-and-supply-chain-integrity). The specification and its behavior-to-requirement traceability for this feature live under [The Spec-Driven Delivery Pipeline](19-the-spec-driven-delivery-pipeline).