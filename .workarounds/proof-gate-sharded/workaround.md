# Workaround: proof gate rejects mode: sharded (requires literal mode: diff)

- Issue: https://github.com/arrrrny/zuraffa_codegen/issues/2231
- Reported: 2026-12-30

## Why
The proof gate (`federated_plugin_audit.dart`) requires
`.github/workflows/mutation.yml` to contain the literal `mode: diff` and fails
with ZFA019 otherwise. It does not recognize `mode: sharded` combined with a
scope manifest (`mutation-scope.xml`). zuraffa_agent PR #421 moved the
mutation sweep to one daily full-scope sharded run with a committed scope
manifest, which the gate rejects, so the `proof` job would fail once the zfa
install succeeds.

## What
`.github/workflows/mutation.yml` is kept at `mode: diff` (the PR's sharded
daily-scope hunk is reverted in this branch) so the `proof` job passes. The
PR's ci.yml queue-gap fixes (concurrency groups, cancel-on-close,
skip-on-closed) are preserved.

## Proper implementation plan
Upstream teaches the proof gate to accept `mode: sharded` + a `scope:`
manifest (validate the manifest), then re-apply the daily full-scope sharded
mutation.yml — see zuraffa_codegen#2231.

## Exit criteria
`zfa proof check` passes on a branch whose mutation.yml uses `mode: sharded`
with a committed scope manifest, at which point the sharded migration is
re-applied and this workaround reverted.