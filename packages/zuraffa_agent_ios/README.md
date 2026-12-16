# zuraffa_agent_ios

iOS implementation of the `zuraffa_agent` federated plugin:
Application Support home + Keychain secure store.

The Flutter plugin registrant calls `ZuraffaAgentIos.registerWith()`
on startup; it installs this adapter into `ZuraffaAgentPlatform.registry`,
the `zuraffa_core` `ZfaPlatformPortRegistry` that owns the live port.

macOS hosts need the App Sandbox Keychain-sharing (or keychain-access)
entitlement.
