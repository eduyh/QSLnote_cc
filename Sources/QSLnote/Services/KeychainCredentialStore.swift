import Foundation
import Security

public enum KeychainCredentialAccount: String, Sendable {
    case qrz = "io.github.eduyh.QSLnote.qrz"
    case hamQTH = "io.github.eduyh.QSLnote.hamqth"
}

public enum KeychainCredentialError: LocalizedError, Sendable {
    case encodingFailed
    case osStatus(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "パスワードの変換に失敗しました。"
        case .osStatus(let status):
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return "Keychainエラー (\(status)): \(message)"
            }
            return "Keychainエラー (status: \(status))"
        }
    }
}

public enum KeychainCredentialStore {
    public nonisolated static func savePassword(
        _ password: String,
        account: String,
        service: KeychainCredentialAccount
    ) throws {
        let trimmedAccount = account.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAccount.isEmpty,
              let data = password.data(using: .utf8) else {
            throw KeychainCredentialError.encodingFailed
        }

        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service.rawValue,
            kSecAttrAccount: trimmedAccount
        ]

        let attributes: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }
        if updateStatus == errSecItemNotFound {
            var newItem = query
            newItem[kSecValueData] = data
            newItem[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
            let addStatus = SecItemAdd(newItem as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainCredentialError.osStatus(addStatus)
            }
            return
        }
        throw KeychainCredentialError.osStatus(updateStatus)
    }

    public nonisolated static func loadPassword(
        account: String,
        service: KeychainCredentialAccount
    ) -> String? {
        let trimmedAccount = account.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAccount.isEmpty else { return nil }

        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service.rawValue,
            kSecAttrAccount: trimmedAccount,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let password = String(data: data, encoding: .utf8) else {
            return nil
        }
        return password
    }

    public nonisolated static func deletePassword(
        account: String,
        service: KeychainCredentialAccount
    ) {
        let trimmedAccount = account.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAccount.isEmpty else { return }

        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service.rawValue,
            kSecAttrAccount: trimmedAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    public nonisolated static func hasPassword(
        account: String,
        service: KeychainCredentialAccount
    ) -> Bool {
        loadPassword(account: account, service: service) != nil
    }
}
