# Workaround: composite `principalKey` record rejected by `ZfaStore.read`

## Why

**Misfire.** `EXAMPLE_PLAN.md` REQ-03 requires `AgentTurnRecord` and
`ToolExecutionRecord` (composite identities, `principalKey: [#sessionId,
#turnIndex]` / `[#sessionId, #toolCallId]`) to "persist with typed
`Key`/`KeyField`". Passing the entity's own typed key back to the store fails:

```dart
store.upsert(AgentTurnRecord.descriptor, turn);            // OK
store.read(AgentTurnRecord.descriptor, turn.principalKey); // throws
```

```
BoundaryViolationFailure(
  message: A principal key of runtime type ({String sessionId, int turnIndex})
           has no canonical form; a key must be null, a String, num, bool,
           DateTime, enum, List or Map<String, Object?>,
  code: key.unsupported)
  zfaEncodePrincipalKey (zuraffa_core/src/durable/store/zfa_principal_key.dart:195)
  ZfaStore.read          (zuraffa_core/src/durable/store/zfa_store.dart:252)
```

**Root cause.** Two Zorphy-generated surfaces disagree on the composite key's
shape. `ZorphyEntityDescriptor.encodeKey(entity)` is the components
`Map<String, Object?>` (zorphy#843) and is what `zuraffa_core` envelopes and
what `upsert` derives through `ZfaDescriptorPrincipalKey.zfaPrincipalKeyOf`.
Since zorphy#997 the entity-level `typedef <Root>Key = ({...})` and
`<Root>.principalKey` return a **record**, which the store refuses. A Dart
record cannot be enumerated at runtime without `dart:mirrors`, so the bridge
has to be emitted by `zorphy`.

**Tracking issue:** https://github.com/arrrrny/zorphy/issues/1392
(owner: `arrrrny/zorphy`; found from `zuraffa_agent@8.0.0-dev.66` `c13c3c3`
against `zuraffa_core 8.0.0-dev.68`, `zorphy_annotation 3.11.6`).

## What

Example-only; no package source touched.

- `example/lib/src/req_03_domain_records.dart` (`_durableRecords`):
  - The store is addressed with the components map
    (`{'sessionId': …, 'turnIndex': …}`) and with
    `descriptor.zfaPrincipalKeyOf(entity)` (public `zuraffa_core` extension),
    both of which are the documented composite-key form.
  - The typed key is still exercised where it is designed to be used: the
    predicate `AgentTurnRecord.key.equals(sessionId:, turnIndex:)` /
    `ToolExecutionRecord.key.equals(sessionId:, toolCallId:)` through
    `store.query(...).where(...).all()`.
  - Inline marker at the site:
    `WORKAROUND(composite-principal-key-record): https://github.com/arrrrny/zorphy/issues/1392 — .workarounds/composite-principal-key-record/workaround.md`
- `EXAMPLE_PLAN.md` §6 row appended; REQ-03 status `WORKAROUND(#1392)`.

## Proper implementation plan

In `arrrrny/zorphy` (maintainers' call):

1. Emit the composite `principalKey` getter as the components map so it equals
   `encodeKey`/`zfaPrincipalKeyOf` exactly, keeping the record typedef and
   `KeyField` for predicates; **or** add `toMap()` on the key path plus a
   `principalKeyMap` getter and document `principalKey` as predicate-only.
2. Regenerate `*.zorphy.dart` in this repo (`dart run build_runner build`).
3. Revert this workaround: address the store with `entity.principalKey` again
   and drop the marker.

## Exit criteria

- [ ] zorphy#1392 closed and a `zorphy` release carrying the fix is published.
- [ ] This repo's generated entities are regenerated from that release.
- [ ] `store.read(AgentTurnRecord.descriptor, turn.principalKey)` and
      `store.read(ToolExecutionRecord.descriptor, tool.principalKey)` return
      the upserted rows (REQ-03 asserts this directly, no map).
- [ ] Zero `WORKAROUND(composite-principal-key-record)` markers remain.
- [ ] `dart run bin/zuraffa_agent_example.dart` prints `ALL CHECKS PASSED`.
