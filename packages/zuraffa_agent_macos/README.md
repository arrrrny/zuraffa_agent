# zuraffa_agent_macos

macOS implementation of the `zuraffa_agent` federated plugin:
Application Support home + Keychain secure store.

The Flutter plugin registrant calls `ZuraffaAgentMacos.registerWith()`
on startup; it installs this adapter into `ZuraffaAgentPlatform.registry`,
the `zuraffa_core` `ZfaPlatformPortRegistry` that owns the live port.

macOS hosts need the App Sandbox Keychain-sharing (or keychain-access)
entitlement.
