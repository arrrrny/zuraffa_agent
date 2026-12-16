# zuraffa_agent_platform_interface

The platform contract of the `zuraffa_agent` federated plugin (spec 115):
a token-verified `PlatformInterface` over the `dev.zuraffa/agent_platform`
method channel, held in a resettable `ZfaPlatformPortRegistry`
(`zuraffa_core#362`), plus the certified fake and conformance checks in
`testing.dart`.

Host apps normally depend on the app-facing `zuraffa_agent` package, and
the Flutter plugin registrant endorses the OS package for their platform;
this package is the shared contract those adapters implement.
