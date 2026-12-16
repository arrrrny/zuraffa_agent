# zuraffa_agent_android

Android implementation of the `zuraffa_agent` platform port:
`filesDir` home + Android Keystore (AES/GCM) secure store.

The Flutter tool calls `ZuraffaAgentAndroid.registerWith()` (declared as the
package's `dartPluginClass`); it binds the Android port into
`zuraffaAgentPlatformRegistry`.
