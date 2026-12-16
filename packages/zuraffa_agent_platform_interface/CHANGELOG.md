## 8.0.0-dev.5 - 2026-12-16

- v8 lockstep: `sdk: ^3.14.0`, `zuraffa_core: ^8.0.0-dev.41`, and the canonical
  `zfa plugin` federated layout (zuraffa_codegen#751): a token-verified
  `PlatformInterface` contract held in a `ZfaPlatformPortRegistry`
  (zuraffa_core#362), a typed platform failure with a kernel-classified
  mapper, and the certified fake + conformance checks in `testing.dart`.

## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

## 7.5.0 - 2026-11-19

Mono-version fleet alignment to 7.5.0: the whole family ships at one version.

## 7.4.2 - 2026-11-13

Mono-version fleet alignment to 7.4.2: the whole family ships at one version.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 0.1.1

- Widen the `zuraffa_agent` constraint to `^0.6.0` so the package resolves
  alongside the 0.6.0 core release. No API changes.

## 0.1.0

- Initial release: the federated method-channel implementation of the
  `zuraffa_agent` `AgentPlatform` seam (method-channel port, spec 115).
