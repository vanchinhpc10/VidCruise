import Foundation

/// Errors surfaced by the YouTube service with user-facing guidance.
enum YouTubeAPIError: LocalizedError, Equatable, Sendable {
    case missingAPIKey
    case invalidAPIKey
    case quotaExceeded
    case rateLimited
    case notFound
    case accessDenied(String)
    case server(String)
    case network(String)
    case decoding
    case keychain(String)
    case invalidRequest
    case cancelled

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "No YouTube API key is saved."
        case .invalidAPIKey:
            "YouTube rejected the API key."
        case .quotaExceeded:
            "The YouTube API quota is used up."
        case .rateLimited:
            "YouTube is receiving too many requests."
        case .notFound:
            "YouTube could not find this content."
        case .accessDenied(let message):
            message.isEmpty ? "YouTube denied this request." : message
        case .server(let message):
            message.isEmpty ? "YouTube could not complete the request." : message
        case .network(let message):
            message
        case .decoding:
            "YouTube returned data this app could not read."
        case .keychain(let message):
            "The API key could not be read from Keychain. \(message)"
        case .invalidRequest:
            "The request could not be built."
        case .cancelled:
            "The request was cancelled."
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .missingAPIKey:
            "Open Settings and add a YouTube Data API v3 key."
        case .invalidAPIKey:
            "Check the key in Settings. Enable YouTube Data API v3 and restrict the key to this app's bundle ID."
        case .quotaExceeded:
            "Try again after the quota resets, or use another Google Cloud project."
        case .rateLimited:
            "Wait a moment and try again."
        case .network:
            "Check the Internet connection and try again."
        case .keychain:
            "Open Settings, remove the saved key, and add it again."
        default:
            nil
        }
    }

    /// A short message suitable for banners and alerts.
    var displayMessage: String {
        if let suggestion = recoverySuggestion, !suggestion.isEmpty {
            return "\(errorDescription ?? "Something went wrong.") \(suggestion)"
        }
        return errorDescription ?? "Something went wrong."
    }

    /// Normalizes errors thrown by URLSession and this app.
    static func normalized(_ error: Error) -> YouTubeAPIError {
        if let apiError = error as? YouTubeAPIError {
            return apiError
        }
        if error is CancellationError {
            return .cancelled
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return .cancelled
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
                return .network("No Internet connection. Check your network and try again.")
            case .timedOut:
                return .network("The request timed out. Try again.")
            default:
                return .network("Network error. Check your connection and try again.")
            }
        }
        return .server("Something went wrong. Try again.")
    }
}

extension Error {
    /// Converts any error into a user-facing message.
    var userFacingMessage: String {
        if let apiError = self as? YouTubeAPIError {
            return apiError.displayMessage
        }
        if self is CancellationError {
            return ""
        }
        return localizedDescription
    }
}
