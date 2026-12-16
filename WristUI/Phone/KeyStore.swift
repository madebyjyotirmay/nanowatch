import Foundation
import Security

/// Keeps the OpenUI key in the Keychain, on this iPhone only.
enum KeyStore {
    private static var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "openui", kSecAttrAccount: "api-key"]
    }

    static func read() -> String? {
        var query = item
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Saves the key, or removes it when `key` is empty. Returns whether it worked.
    static func save(_ key: String) -> Bool {
        let removed = SecItemDelete(item as CFDictionary)
        if key.isEmpty { return removed == errSecSuccess || removed == errSecItemNotFound }
        var new = item
        new[kSecValueData] = Data(key.utf8)
        // Readable while locked, because the Watch asks with the iPhone in a pocket.
        new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
    }
}
