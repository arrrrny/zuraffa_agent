# Workaround: zuraffa_codegen 8.0.0-dev.53 does not compile against zorphy_annotation 3.11.8

- Issue: https://github.com/arrrrny/zuraffa_codegen/issues/2230
- Reported: 2026-12-30

## Why
`dart pub global activate zuraffa_codegen 8.0.0-dev.53` (the version the
zuraffa_agent CI pins for its `zfa tdd verify` / `zfa proof check` steps)
fails to build the `zfa` executable: zuraffa_codegen 8.0.0-dev.53's
`lib/src/self_host/*` and `lib/src/core/builder/factories/*` import both
`package:code_builder/src/specs/field.dart` and
`package:zorphy_annotation/src/query/field.dart`, and under zorphy_annotation
3.11.8 the latter exports `Field`, so the two names collide and every such
file fails to compile. The activate resolves zorphy_annotation fresh (3.11.8),
so the install step fails and the `proof`/`tdd-verify` CI jobs never start.

## What
`.github/workflows/ci.yml` pins the zfa install to `8.0.0-dev.71` instead of
`8.0.0-dev.53` (both the `proof` and `tdd-verify` jobs). 8.0.0-dev.71 compiles
against zorphy_annotation 3.11.8 and still carries the workspace-root
membership fix (#1262) the repo pinned 53 for; verified: the 71 binary builds,
`zfa tdd verify --branch` passes (with test-after waivers for the import-only
analyze fixes), and `zfa proof check` passes with `mode: diff`.

## Proper implementation plan
Upstream fixes the `Field` collision in 8.0.0-dev.53 (or ships a patch
release that compiles against zorphy_annotation 3.x), then this pin moves
back to 53 (or to a stable) — see zuraffa_codegen#2230.

## Exit criteria
`dart pub global activate zuraffa_codegen 8.0.0-dev.53` builds the `zfa`
executable against the current zorphy_annotation, at which point this
workaround is reverted and the pin returns to 53.