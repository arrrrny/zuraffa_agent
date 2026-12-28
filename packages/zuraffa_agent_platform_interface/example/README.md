# zuraffa_agent_platform_interface example

Offline, self-verifying tour of `zuraffa_agent_platform_interface`
([`EXAMPLE_PLAN.md`](../../../EXAMPLE_PLAN.md) REQ-21): the unimplemented
port, key validation, the method-channel platform over a fake channel invoke,
the platform registry, the certified `AgentPlatformFake`, and the full
`ZfaPlatformConformanceSuite` — all without Flutter or a device.

`example/` is its own pub package (`publish_to: none`) depending on the
working copy through `zuraffa_agent_platform_interface: path: ../`.

## Run

```sh
cd packages/zuraffa_agent_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_agent_platform_interface_example.dart
```

Prints `[PASS] REQ-21: Platform Interface & Conformance Testing`, a `[NOTE]`
with the conformance check count, and `ALL CHECKS PASSED` (exit 0). Any
failed check prints `[FAIL] REQ-21: …` with its message and exits 1.

The same check also runs under `package:test` (`dart test -j 2`, which the
workspace gate runs for every package below `example/`): `test/req_21_test.dart`
calls `runReq21()` directly.

## Feature × surface × assertion

| Public surface | Asserted |
| --- | --- |
| `UnimplementedZuraffaAgentPlatform` | Every operation reports an unimplemented failure |
| `validateSecureStoreKey` | Accepts a regular key; rejects empty, whitespace-only and control-character keys before any channel call |
| `ZuraffaAgentMethodChannelPlatform` over a fake `ZfaAgentChannelInvoke` | Dispatches `getAgentHome` (no arguments), `secureWrite` `{key, value}`, `secureRead` `{key}`, `secureDelete` `{key}` on `dev.zuraffa/agent_platform` |
| Channel failures | A `PlatformException` and a `MissingPluginException` both map to typed failures |
| `zuraffaAgentPlatformRegistry` | Serves the registered port; `resetForTesting()` disposes it, forgets it and restores the unimplemented port |
| A cancelled `ZfaContext` | Answers a typed `CancelledFailure`; the channel is never invoked |
| `AgentPlatformFake` | Logs `secureWrite:…`/`secureRead:…`/`secureDelete:…` calls, deleted keys read null, honours cancellation |
| `ZuraffaAgentPlatformConformanceSubject` + `ZfaPlatformConformanceSuite` (`zuraffa_core/testing.dart`) | 4 checks pass through a script-driven `ZfaConformanceHarness`; the registry is released afterwards |
| Both barrels (`zuraffa_agent_platform_interface.dart`, `testing.dart`) | Imported side by side with no symbol clash |

## Notes

- The conformance suite is written against `package:test`'s `group`/`test`
  vocabulary; `lib/src/req_21_platform_interface.dart` supplies a sequential
  `ScriptHarness` so it runs from a plain script.
- `PlatformException`/`MissingPluginException` belong to Flutter, which this
  pure-Dart package does not depend on; the example declares local stand-ins
  with those exact type names, which is how `ZfaPlatformFailureMapper`
  recognises them.
