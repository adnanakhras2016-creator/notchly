import Foundation
import Security

/// Secrets live here, on this device only. Never log what is read or written.
enum Keychain {
    private static var service: String { Bundle.main.bundleIdentifier ?? "app" }

    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    /// Asking the Keychain for a secret can show a password prompt, so each one
    /// is read once per launch and kept in memory.
    private nonisolated(unsafe) static var cache: [String: String] = [:]
    private static let lock = NSLock()

    /// Whether an item exists. Returns no data, so macOS never asks for a password.
    static func exists(_ account: String) -> Bool {
        var q = query(account)
        q[kSecReturnAttributes as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(q as CFDictionary, nil) == errSecSuccess
    }

    static func read(_ account: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[account] { return hit }
        var q = query(account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        let value = String(data: data, encoding: .utf8)
        cache[account] = value
        return value
    }

    @discardableResult
    static func write(_ value: String, account: String) -> Bool {
        let data = Data(value.utf8)
        lock.lock(); cache[account] = value; lock.unlock()
        let status = SecItemUpdate(query(account) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecSuccess { return true }
        var q = query(account)
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func delete(_ account: String) {
        lock.lock(); cache[account] = nil; lock.unlock()
        SecItemDelete(query(account) as CFDictionary)
    }
}
