import Foundation
import Security

enum KeychainStore {
    private static let service = "com.adambawaneh.MyPocketBar.auth"

    static let clientTokenAccount = "clerk_client_token"
    static let sessionIdAccount = "clerk_session_id"
    static let emailAccount = "user_email"

    private static let legacyAccessTokenAccount = "access_token"
    private static let legacyRefreshTokenAccount = "refresh_token"
    private static let legacyExpiresAtAccount = "expires_at"

    static func save(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandled(status)
        }
    }

    static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func clearSession() {
        delete(account: clientTokenAccount)
        delete(account: sessionIdAccount)
        delete(account: emailAccount)
        deleteLegacySessionItems()
    }

    static func deleteLegacySessionItems() {
        delete(account: legacyAccessTokenAccount)
        delete(account: legacyRefreshTokenAccount)
        delete(account: legacyExpiresAtAccount)
    }

    enum KeychainError: LocalizedError {
        case unhandled(OSStatus)

        var errorDescription: String? {
            switch self {
            case .unhandled(let status):
                return "Could not save the sign-in session to Keychain (\(status))."
            }
        }
    }
}
