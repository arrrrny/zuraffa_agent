## 8.0.0-dev.82 - 2027-01-02

- Lockstep 8.0.0-dev.82 release: `zorphy`/`zorphy_annotation ^5.0.1`, `zuraffa_core ^8.0.0-dev.82`, `zuraffa_ci ^1.5.16`, `zuraffa_mutation_gate ^0.20.7`, `zuraffa_mutation_test ^2.0.13`, Dart `^3.14.0`.

## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.59 - 2026-12-22

dev.59 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

8.0.0-dev.58: mono-version alignment with the family.

## 8.0.0-dev.51 - 2026-12-20

8.0.0-dev.51: mono-version alignment with the family.

## 8.0.0-dev.49 - 2026-12-18

8.0.0-dev.49: mirror the newer host error spellings (`PlatformError`, `MissingPluginError`) in the conformance subject; `dependency_overrides` moved to the workspace root.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.5 - 2026-12-16

- v8 lockstep migration (arrrrny/zuraffa_agent#282): the platform contract is
  now a `ZfaPlatformPort` registry from `zuraffa_core` 8.0.0-dev.41
  (arrrrny/zuraffa_core#362) instead of the removed v7 `AgentPlatformBinding`.
  Every operation answers a typed `Result` under a `ZfaContext`, calls run
  through `ZfaPlatformCallGuard`, and the package ships the kernel's
  conformance-suite subject plus the in-memory fake. The federated family
  resolves through one `packages/` pub workspace and the committed `xml`
  dependency override is gone.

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
