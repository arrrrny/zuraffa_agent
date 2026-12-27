import Flutter
import Foundation

/// iOS implementation of the dev.zuraffa/agent_platform channel
/// (spec 115): Application Support home + Keychain secure store.
public class ZuraffaAgentPlugin: NSObject, FlutterPlugin {
  private static let channelName = "dev.zuraffa/agent_platform"
  private static let service = "dev.zuraffa.zuraffa_agent"

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: ZuraffaAgentPlugin.channelName, binaryMessenger: registrar.messenger())
    let instance = ZuraffaAgentPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  /// Serial queue for Keychain IPC: the SecItem calls can block on a Keychain
  /// unlock or an ACL prompt, which must never stall the Flutter UI thread.
  private let keychainQueue = DispatchQueue(label: "dev.zuraffa.zuraffa_agent.keychain")

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getAgentHome": agentHome(result)
    case "secureRead", "secureWrite", "secureDelete":
      // The Keychain work runs off the main thread; every reply settles on it.
      let settle = settleOnMain(result)
      keychainQueue.async { [weak self] in
        guard let self = self else {
          settle(FlutterError(code: "unavailable", message: "plugin released", details: nil))
          return
        }
        switch call.method {
        case "secureRead": self.secureRead(call, result: settle)
        case "secureWrite": self.secureWrite(call, result: settle)
        default: self.secureDelete(call, result: settle)
        }
      }
    default: result(FlutterMethodNotImplemented)
    }
  }

  /// Wraps a FlutterResult so it always settles on the main thread: the
  /// Keychain calls run on `keychainQueue`, but the channel reply must not.
  private func settleOnMain(_ result: @escaping FlutterResult) -> FlutterResult {
    return { value in
      DispatchQueue.main.async { result(value) }
    }
  }

  private func agentHome(_ result: @escaping FlutterResult) {
    guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
      result(FlutterError(code: "unavailable", message: "no application support directory", details: nil))
      return
    }
    let home = base.appendingPathComponent("zuraffa_agent", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    } catch {
      result(FlutterError(code: "unavailable", message: "home creation failed: \(error)", details: nil))
      return
    }
    result(home.path)
  }

  private func secureWrite(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let key = key(of: call),
          let value = (call.arguments as? [String: Any])?["value"] as? String else {
      result(FlutterError(code: "badArgs", message: "missing key or value", details: nil))
      return
    }
    let data = Data(value.utf8)
    let query = baseQuery(key: key)
    // Atomic overwrite: update in place, and only add when the item is
    // absent. Delete-then-add destroys the stored secret when the add fails.
    // Accessibility rides the update too, so an item created by an older
    // release is tightened to ThisDeviceOnly instead of staying migratable.
    let attributesToUpdate: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    var status = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)
    if status == errSecItemNotFound {
      var attributes = query
      attributes[kSecValueData as String] = data
      // ThisDeviceOnly: the secret never rides a backup to another device.
      attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      status = SecItemAdd(attributes as CFDictionary, nil)
    }
    if status == errSecSuccess { result(nil) } else { result(flutterError(status)) }
  }

  private func secureRead(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let key = key(of: call) else {
      result(FlutterError(code: "badArgs", message: "missing key", details: nil))
      return
    }
    var query = baseQuery(key: key)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound {
      result(nil)
      return
    }
    guard status == errSecSuccess, let data = item as? Data else {
      result(flutterError(status))
      return
    }
    guard let value = String(data: data, encoding: .utf8) else {
      // Never report errSecSuccess (0) for undecodable bytes: it reads as a
      // keychain failure without a cause. Corrupt data is its own error.
      result(FlutterError(code: "secureStoreCorrupt", message: "stored value is not valid UTF-8", details: nil))
      return
    }
    result(value)
  }

  private func secureDelete(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let key = key(of: call) else {
      result(FlutterError(code: "badArgs", message: "missing key", details: nil))
      return
    }
    let status = SecItemDelete(baseQuery(key: key) as CFDictionary)
    if status == errSecSuccess || status == errSecItemNotFound { result(nil) } else { result(flutterError(status)) }
  }

  /// Mirrors the platform interface's validateSecureStoreKey: non-empty,
  /// trimmed (no leading/trailing whitespace, newlines included) and NUL-free.
  private func key(of call: FlutterMethodCall) -> String? {
    guard let args = call.arguments as? [String: Any], let key = args["key"] as? String else { return nil }
    let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, key == trimmed, !key.contains("\u{0000}") else { return nil }
    return key
  }

  private func flutterError(_ status: OSStatus) -> FlutterError {
    FlutterError(code: "secureStoreFailure", message: "keychain status \(status)", details: nil)
  }

  private func baseQuery(key: String) -> [String: Any] {
    var query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: ZuraffaAgentPlugin.service,
      kSecAttrAccount as String: key,
    ]
    // Data-protection keychain (iOS); harmless on macOS 10.15+.
    query[kSecUseDataProtectionKeychain as String] = true
    return query
  }
}
