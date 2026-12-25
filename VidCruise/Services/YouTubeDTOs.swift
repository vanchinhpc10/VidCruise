import Foundation

// MARK: - Search responses

struct SearchListResponse: Decodable, Sendable {
    let nextPageToken: String?
    let items: [SearchResultItem]
}

struct SearchResultItem: Decodable, Sendable {
    let id: SearchResultID
    let snippet: SearchSnippet
}

struct SearchResultID: Decodable, Sendable {
    let kind: String?
    let videoId: String?
    let channelId: String?
}

struct SearchSnippet: Decodable, Sendable {
    let title: String
    let description: String
    let channelTitle: String?
    let channelId: String
    let publishedAt: String?
    let thumbnails: ThumbnailMap
}

// MARK: - Video responses

struct VideoListResponse: Decodable, Sendable {
    let nextPageToken: String?
    let items: [VideoResource]
}

struct VideoResource: Decodable, Sendable {
    let id: String
    let snippet: VideoSnippet
    let contentDetails: VideoContentDetails?
}

struct VideoSnippet: Decodable, Sendable {
    let title: String
    let description: String
    let channelId: String
    let channelTitle: String
    let publishedAt: String?
    let thumbnails: ThumbnailMap
}

struct VideoContentDetails: Decodable, Sendable {
    let duration: String?
}

// MARK: - Shared values

struct ThumbnailMap: Decodable, Sendable {
    let `default`: Thumbnail?
    let medium: Thumbnail?
    let high: Thumbnail?
    let standard: Thumbnail?
    let maxres: Thumbnail?

    var bestURL: URL? {
        let rawValue = maxres?.url ?? standard?.url ?? high?.url ?? medium?.url ?? `default`?.url
        guard let rawValue else { return nil }
        return URL(string: rawValue)
    }

    private enum CodingKeys: String, CodingKey {
        case `default`
        case medium
        case high
        case standard
        case maxres
    }
}

struct Thumbnail: Decodable, Sendable {
    let url: String
    let width: Int?
    let height: Int?
}

// MARK: - API errors

struct APIErrorEnvelope: Decodable, Sendable {
    let error: APIErrorBody
}

struct APIErrorBody: Decodable, Sendable {
    let code: Int?
    let message: String?
    let errors: [APIErrorDetail]?
}

struct APIErrorDetail: Decodable, Sendable {
    let reason: String?
    let message: String?
}
