import Foundation

/// A YouTube video mapped into the app's domain model.
struct YouTubeVideo: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let channelTitle: String
    let channelID: String
    let descriptionText: String
    let publishedAt: Date?
    let thumbnailURL: URL?
    let durationSeconds: Int?

    var durationText: String? {
        DurationFormatter.string(fromSeconds: durationSeconds)
    }

    var watchURL: URL? {
        var components = URLComponents(string: "https://www.youtube.com/watch")
        components?.queryItems = [URLQueryItem(name: "v", value: id)]
        return components?.url
    }

    var channel: YouTubeChannel {
        YouTubeChannel(
            id: channelID,
            title: channelTitle,
            descriptionText: "",
            thumbnailURL: nil,
            publishedAt: nil
        )
    }
}

/// A YouTube channel mapped into the app's domain model.
struct YouTubeChannel: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let descriptionText: String
    let thumbnailURL: URL?
    let publishedAt: Date?
}

/// One page of video results.
struct VideoPage: Hashable, Sendable {
    let videos: [YouTubeVideo]
    let nextPageToken: String?
}

/// One page of channel results.
struct ChannelPage: Hashable, Sendable {
    let channels: [YouTubeChannel]
    let nextPageToken: String?
}

/// The two content types a person can search for.
enum SearchScope: String, CaseIterable, Identifiable, Sendable {
    case videos
    case channels

    var id: String { rawValue }

    var title: String {
        switch self {
        case .videos: "Videos"
        case .channels: "Channels"
        }
    }
}

/// Server-side sort orders supported by YouTube search.
enum SearchOrder: String, CaseIterable, Identifiable, Sendable {
    case relevance
    case date
    case viewCount
    case rating

    var id: String { rawValue }

    var title: String {
        switch self {
        case .relevance: "Relevance"
        case .date: "Newest"
        case .viewCount: "Most viewed"
        case .rating: "Top rated"
        }
    }
}

/// Server-side duration filters supported by YouTube search.
enum VideoDurationFilter: String, CaseIterable, Identifiable, Sendable {
    case any
    case short
    case medium
    case long

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: "Any length"
        case .short: "Under 4 minutes"
        case .medium: "4 to 20 minutes"
        case .long: "Over 20 minutes"
        }
    }

    var apiValue: String? {
        self == .any ? nil : rawValue
    }
}

/// Upload-date filters converted into the API's `publishedAfter` value.
enum UploadDateFilter: String, CaseIterable, Identifiable, Sendable {
    case any
    case week
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: "Any time"
        case .week: "This week"
        case .month: "This month"
        case .year: "This year"
        }
    }

    func publishedAfter(relativeTo now: Date = Date()) -> Date? {
        switch self {
        case .any: nil
        case .week: now.addingTimeInterval(-7 * 86_400)
        case .month: now.addingTimeInterval(-30 * 86_400)
        case .year: now.addingTimeInterval(-365 * 86_400)
        }
    }
}

/// Filters used for a video search request.
struct SearchFilters: Hashable, Sendable {
    var order: SearchOrder = .relevance
    var duration: VideoDurationFilter = .any
    var uploadDate: UploadDateFilter = .any

    static let `default` = SearchFilters()

    var isDefault: Bool {
        self == .default
    }

    var activeCount: Int {
        var count = 0
        if order != .relevance { count += 1 }
        if duration != .any { count += 1 }
        if uploadDate != .any { count += 1 }
        return count
    }
}

/// A lightweight record used by the CarPlay scene and list rows.
struct CarPlayVideoPayload: Sendable {
    let video: YouTubeVideo
}
