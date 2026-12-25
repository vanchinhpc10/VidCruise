import Foundation
import Security

/// Reads a YouTube API key for network requests.
protocol APIKeyProviding: Sendable {
    func readAPIKey() throws -> String
}

/// A small Keychain wrapper for the user's YouTube Data API v3 key.
///
/// The key is stored as a generic password with
/// `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. It is never written to
/// `UserDefaults`, source files, or logs.
struct KeychainStore: Sendable {
    let service: String
    let account: String

    static let youtubeAPIKey = KeychainStore(
        service: "com.example.VidCruise.credentials",
        account: "youtube-data-api-v3"
    )

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    func read() throws -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            guard let data = item as? Data,
                  let value = String(data: data, encoding: .utf8),
                  !value.isEmpty else {
                return nil
            }
            return value
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError(status: status)
        }
    }

    func save(_ value: String) throws {
        let data = Data(value.utf8)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var newItem = baseQuery
            for (key, value) in attributes {
                newItem[key] = value
            }
            let addStatus = SecItemAdd(newItem as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError(status: addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainError(status: updateStatus)
        }
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }
}

extension KeychainStore: APIKeyProviding {
    func readAPIKey() throws -> String {
        guard let value = try read(), !value.isEmpty else {
            throw YouTubeAPIError.missingAPIKey
        }
        return value
    }
}

/// A Keychain failure with a readable status message.
struct KeychainError: LocalizedError, Sendable {
    let status: OSStatus

    var errorDescription: String? {
        let systemMessage = SecCopyErrorMessageString(status, nil) as String?
        return systemMessage ?? "Keychain error \(status)."
    }
}
