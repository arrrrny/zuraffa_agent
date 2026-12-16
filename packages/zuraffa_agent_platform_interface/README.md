# zuraffa_agent_platform_interface

The platform contract of the `zuraffa_agent` federated plugin (spec 115):
a typed `ZfaPlatformPort` registry from `zuraffa_core` that bridges the
federated platform packages (`zuraffa_agent_android`, `zuraffa_agent_ios`,
`zuraffa_agent_macos`) to the shared `dev.zuraffa/agent_platform` channel
contract.

`ZuraffaAgentPlatformPort` implements `ZfaPlatformPort` with the agent domain
operations (`getAgentHome`, `secureRead`, `secureWrite`, `secureDelete`), each
answering a typed `Result` under the caller's `ZfaContext`. OS implementations
bind into `zuraffaAgentPlatformRegistry`; `testing.dart` carries the in-memory
fake and the conformance-suite subject.

Host apps depend on an OS package (or call its `registerWith()`) and read the
bound port through `zuraffaAgentPlatform`.
