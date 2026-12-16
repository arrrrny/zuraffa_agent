# zuraffa_agent_ios

iOS implementation of the `zuraffa_agent` platform port:
Application Support home + Keychain secure store.

The Flutter tool calls `ZuraffaAgentIos.registerWith()` (declared as the
package's `dartPluginClass`); it binds the iOS port into
`zuraffaAgentPlatformRegistry`. macOS hosts need the App Sandbox
Keychain-sharing (or keychain-access) entitlement.
