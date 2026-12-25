import Foundation
import Security
import WhereIsPPCore

/// The macOS login keychain. Use it only through `SecretVault`, which keeps these calls off the main thread.
struct KeychainStore: SecretBackend {
    func exists(_ id: SecretID) throws -> Bool {
        // Asks for the name only, not the secret, so macOS never needs the user's permission.
        var query = Self.query(id)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = Self.call(mayAsk: false) { SecItemCopyMatching(query as CFDictionary, &result) }
        if status == errSecItemNotFound { return false }
        try Self.check(status)
        return true
    }

    func read(_ id: SecretID, mayAsk: Bool) throws -> Data? {
        var query = Self.query(id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = Self.call(mayAsk: mayAsk) { SecItemCopyMatching(query as CFDictionary, &result) }
        if status == errSecItemNotFound { return nil }
        try Self.check(status)
        return result as? Data
    }

    func write(_ data: Data, for id: SecretID, mayAsk: Bool) throws {
        let query = Self.query(id)
        let changes = [kSecValueData as String: data]
        var status = Self.call(mayAsk: mayAsk) { SecItemUpdate(query as CFDictionary, changes as CFDictionary) }
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
            status = Self.call(mayAsk: mayAsk) { SecItemAdd(item as CFDictionary, nil) }
        }
        try Self.check(status)
    }

    func delete(_ id: SecretID, mayAsk: Bool) throws {
        let status = Self.call(mayAsk: mayAsk) { SecItemDelete(Self.query(id) as CFDictionary) }
        if status != errSecItemNotFound { try Self.check(status) }
    }

    private static func query(_ id: SecretID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: id.service,
            kSecAttrAccount as String: id.account
        ]
    }

    /// The switch counts for the whole app, which is safe because `SecretVault` makes one call at a time.
    /// It is an old function, but the newer option does not cover items in the login keychain.
    private static func call(mayAsk: Bool, _ body: () -> OSStatus) -> OSStatus {
        SecKeychainSetUserInteractionAllowed(mayAsk)
        defer { SecKeychainSetUserInteractionAllowed(true) }
        return body()
    }

    private static func check(_ status: OSStatus) throws {
        switch status {
        case errSecSuccess:
            return
        case errSecAuthFailed, errSecUserCanceled, errSecInteractionNotAllowed, errSecInteractionRequired, errSecInvalidOwnerEdit:
            throw SecretError.notAllowed
        default:
            throw SecretError.failed(SecCopyErrorMessageString(status, nil) as String? ?? "code \(status)")
        }
    }
}

extension SecretVault {
    /// One vault for the whole app, so two parts never use the keychain at the same time.
    static let app = SecretVault(backend: KeychainStore())
}
