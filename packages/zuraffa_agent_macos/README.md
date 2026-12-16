# zuraffa_agent_macos

macOS implementation of the `zuraffa_agent` platform port:
Application Support home + Keychain secure store.

The Flutter tool calls `ZuraffaAgentMacos.registerWith()` (declared as the
package's `dartPluginClass`); it binds the macOS port into
`zuraffaAgentPlatformRegistry`. macOS hosts need the App Sandbox
Keychain-sharing (or keychain-access) entitlement.
