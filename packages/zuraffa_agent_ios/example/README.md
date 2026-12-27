# zuraffa_agent_ios example

iOS implementation of the zuraffa_agent AgentPlatform seam: Application Support home + Keychain secure store.

This is the pub.dev example for `EXAMPLE_PLAN.md` REQ-22, in two parts:

- `lib/main.dart` — a minimal showcase app: `flutter run` it on an iOS device or simulator and
  it registers the port with `ZuraffaAgentIos.registerWith()`, reads the agent home and
  runs a secure-store write/read/delete round trip through
  `zuraffaAgentPlatform`, printing each result on screen.
- `test/example_verification_test.dart` — the headless verification: the
  `MethodChannel` is answered by a mock handler on the test binding, so the
  real `ZuraffaAgentIos` port is exercised without a device, emulator or simulator.

## Run the headless gate

```sh
cd packages/zuraffa_agent_ios/example
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

Eleven tests pass: seven port/showcase checks and the four
`ZfaPlatformConformanceSuite` checks. Nothing touches the network or a real
keystore; the mocked native side answers `getAgentHome` with
`/var/mobile/Containers/Data/Application/<uuid>/Library/Application Support` and `secureRead` with a placeholder value for `example.token`.

## Feature × surface × assertion

| Public surface | Asserted |
| --- | --- |
| `ZuraffaAgentIos.registerWith()` | Binds the port into `zuraffaAgentPlatformRegistry` (`isA<ZuraffaAgentIos>()` and `isA<ZuraffaAgentMethodChannelPlatform>()`) |
| `ZuraffaAgentIos()` operations | Dispatch `getAgentHome` (null arguments), `secureWrite` `{key, value}`, `secureRead` `{key}`, `secureDelete` `{key}` over `dev.zuraffa/agent_platform`, in call order |
| `PlatformException` from the native side | Fails with code `zfaPlatformChannelErrorCode` |
| `MissingPluginException` | Fails with code `zfaPlatformMissingPluginCode` |
| Key validation | Empty, whitespace-only and control-character keys throw `ArgumentError` before any channel call |
| Cancelled `ZfaContext` | Answers `CancelledFailure`; the channel is never invoked |
| `ZfaPlatformConformanceSuite` (via `ZfaConformanceHarness`) | `registerWith()` binds a port, cancelled context is typed, every platform error maps to a typed failure, `ZfaModule.stop()` is idempotent and leaks no timers |
| `ExampleApp` (`lib/main.dart`) | A `testWidgets` pumps the real app against the mocked channel and renders the probed home/secure-store status |

## How it resolves

The plugin is consumed from the working copy (`zuraffa_agent_ios: path: ../`), so the
example exercises the sources in this checkout. `zuraffa_agent_platform_interface`
carries the same hosted constraint the plugin declares (`^8.0.0-dev.66`) and
resolves from pub.dev — no `dependency_overrides` (the fleet's registry rule
forbids overriding `zuraffa*` packages). `publish_to: none` keeps the example
off pub.dev, and `example/pubspec.lock` is committed so CI enforces the exact
graph the gate was verified against.

## Usage from an app

```dart
import 'package:zuraffa_agent_ios/zuraffa_agent_ios.dart';

void main() {
  ZuraffaAgentIos.registerWith();
}
```
