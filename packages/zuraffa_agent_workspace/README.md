# zuraffa_agent_workspace

Flutter contract-test host for the dynamic agent workspace document
(`lib/src/presentation/dynamic_ui/agent_workspace_screen.json`).

The root package is pure Dart, while `zuraffa_ui` is Flutter-only, so the
document's validation through `UiScreenBoundaryParser`, its `testContractId`
receipts, its rendering, its 1-leaf streaming rebuilds and its approve/reject
intent dispatch live in this nested Flutter package.

The entity under `lib/src/` mirrors only the fields the document binds to; the
real `AgentSessionDocument` cannot be imported here because `zuraffa_ui` pins
`zorphy_annotation` 3.3.5 while the root package tracks the 3.8 line.

```bash
cd packages/zuraffa_agent_workspace
flutter pub get
flutter test
```
