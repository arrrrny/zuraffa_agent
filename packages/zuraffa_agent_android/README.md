# zuraffa_agent_android

Android implementation of the `zuraffa_agent` federated plugin:
`filesDir` home + Android Keystore (AES/GCM) secure store.

The Flutter plugin registrant calls `ZuraffaAgentAndroid.registerWith()`
on startup; it installs this adapter into `ZuraffaAgentPlatform.registry`,
the `zuraffa_core` `ZfaPlatformPortRegistry` that owns the live port.
