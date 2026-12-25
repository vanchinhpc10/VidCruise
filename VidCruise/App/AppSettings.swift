import Foundation
import Observation

/// UI-facing state for credentials and local preferences.
@MainActor
@Observable
final class AppSettings {
    @ObservationIgnored private let keychain: KeychainStore

    private(set) var hasAPIKey: Bool
    private(set) var statusMessage: String?
    private(set) var isError: Bool = false

    init(keychain: KeychainStore) {
        self.keychain = keychain
        self.hasAPIKey = Self.hasStoredKey(in: keychain)
    }

    /// Saves a trimmed key in Keychain. Returns `false` when the key is empty or Keychain fails.
    @discardableResult
    func saveAPIKey(_ rawValue: String) -> Bool {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            isError = true
            statusMessage = "Enter a YouTube Data API v3 key."
            return false
        }

        do {
            try keychain.save(value)
            hasAPIKey = true
            isError = false
            statusMessage = "API key saved in Keychain on this device."
            return true
        } catch {
            isError = true
            statusMessage = "Could not save the API key. \(error.localizedDescription)"
            return false
        }
    }

    func removeAPIKey() {
        do {
            try keychain.delete()
            hasAPIKey = false
            isError = false
            statusMessage = "API key removed."
        } catch {
            isError = true
            statusMessage = "Could not remove the API key. \(error.localizedDescription)"
        }
    }

    func refreshAPIKeyStatus() {
        hasAPIKey = Self.hasStoredKey(in: keychain)
    }

    private static func hasStoredKey(in keychain: KeychainStore) -> Bool {
        do {
            guard let value = try keychain.read() else { return false }
            return !value.isEmpty
        } catch {
            return false
        }
    }
}
