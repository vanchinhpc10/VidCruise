import Foundation
import SwiftData

/// A locally saved favorite video.
@Model
final class FavoriteVideo {
    @Attribute(.unique) var videoID: String
    var title: String
    var channelTitle: String
    var channelID: String
    var descriptionText: String
    var publishedAt: Date?
    var thumbnailURLString: String?
    var durationSeconds: Int?
    var savedAt: Date

    init(video: YouTubeVideo, savedAt: Date = Date()) {
        self.videoID = video.id
        self.title = video.title
        self.channelTitle = video.channelTitle
        self.channelID = video.channelID
        self.descriptionText = video.descriptionText
        self.publishedAt = video.publishedAt
        self.thumbnailURLString = video.thumbnailURL?.absoluteString
        self.durationSeconds = video.durationSeconds
        self.savedAt = savedAt
    }

    var domainModel: YouTubeVideo {
        YouTubeVideo(
            id: videoID,
            title: title,
            channelTitle: channelTitle,
            channelID: channelID,
            descriptionText: descriptionText,
            publishedAt: publishedAt,
            thumbnailURL: thumbnailURLString.flatMap(URL.init(string:)),
            durationSeconds: durationSeconds
        )
    }
}

/// A user-created playlist. Playlists are local to this app and are not YouTube playlists.
@Model
final class SavedPlaylist {
    @Attribute(.unique) var playlistID: UUID
    var name: String
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \PlaylistItem.playlist)
    var items: [PlaylistItem] = []

    init(name: String, createdAt: Date = Date()) {
        self.playlistID = UUID()
        self.name = name
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}

/// One video inside a locally saved playlist.
@Model
final class PlaylistItem {
    @Attribute(.unique) var itemID: UUID
    var videoID: String
    var title: String
    var channelTitle: String
    var channelID: String
    var descriptionText: String
    var publishedAt: Date?
    var thumbnailURLString: String?
    var durationSeconds: Int?
    var addedAt: Date
    var sortOrder: Int
    var playlist: SavedPlaylist?

    init(video: YouTubeVideo, sortOrder: Int, addedAt: Date = Date()) {
        self.itemID = UUID()
        self.videoID = video.id
        self.title = video.title
        self.channelTitle = video.channelTitle
        self.channelID = video.channelID
        self.descriptionText = video.descriptionText
        self.publishedAt = video.publishedAt
        self.thumbnailURLString = video.thumbnailURL?.absoluteString
        self.durationSeconds = video.durationSeconds
        self.addedAt = addedAt
        self.sortOrder = sortOrder
        self.playlist = nil
    }

    var domainModel: YouTubeVideo {
        YouTubeVideo(
            id: videoID,
            title: title,
            channelTitle: channelTitle,
            channelID: channelID,
            descriptionText: descriptionText,
            publishedAt: publishedAt,
            thumbnailURL: thumbnailURLString.flatMap(URL.init(string:)),
            durationSeconds: durationSeconds
        )
    }
}

/// A video that was opened or played in the app.
///
/// `lastAccessedAt` supports CarPlay's "Recently Accessed" list. `didPlay` and
/// `lastPlayedAt` keep the iPhone's "Recently Watched" section truthful.
@Model
final class WatchHistoryItem {
    @Attribute(.unique) var videoID: String
    var title: String
    var channelTitle: String
    var channelID: String
    var descriptionText: String
    var publishedAt: Date?
    var thumbnailURLString: String?
    var durationSeconds: Int?
    var lastAccessedAt: Date
    var lastPlayedAt: Date?
    var didPlay: Bool

    init(video: YouTubeVideo, accessedAt: Date = Date()) {
        self.videoID = video.id
        self.title = video.title
        self.channelTitle = video.channelTitle
        self.channelID = video.channelID
        self.descriptionText = video.descriptionText
        self.publishedAt = video.publishedAt
        self.thumbnailURLString = video.thumbnailURL?.absoluteString
        self.durationSeconds = video.durationSeconds
        self.lastAccessedAt = accessedAt
        self.lastPlayedAt = nil
        self.didPlay = false
    }

    func updateMetadata(from video: YouTubeVideo) {
        title = video.title
        channelTitle = video.channelTitle
        channelID = video.channelID
        descriptionText = video.descriptionText
        publishedAt = video.publishedAt
        thumbnailURLString = video.thumbnailURL?.absoluteString
        durationSeconds = video.durationSeconds
    }

    var domainModel: YouTubeVideo {
        YouTubeVideo(
            id: videoID,
            title: title,
            channelTitle: channelTitle,
            channelID: channelID,
            descriptionText: descriptionText,
            publishedAt: publishedAt,
            thumbnailURL: thumbnailURLString.flatMap(URL.init(string:)),
            durationSeconds: durationSeconds
        )
    }
}

/// A channel that the user follows inside this app.
@Model
final class FavoriteChannel {
    @Attribute(.unique) var channelID: String
    var title: String
    var descriptionText: String
    var thumbnailURLString: String?
    var publishedAt: Date?
    var savedAt: Date

    init(channel: YouTubeChannel, savedAt: Date = Date()) {
        self.channelID = channel.id
        self.title = channel.title
        self.descriptionText = channel.descriptionText
        self.thumbnailURLString = channel.thumbnailURL?.absoluteString
        self.publishedAt = channel.publishedAt
        self.savedAt = savedAt
    }

    var domainModel: YouTubeChannel {
        YouTubeChannel(
            id: channelID,
            title: title,
            descriptionText: descriptionText,
            thumbnailURL: thumbnailURLString.flatMap(URL.init(string:)),
            publishedAt: publishedAt
        )
    }
}

/// Creates the SwiftData container. A disk failure falls back to an in-memory store.
enum PersistenceController {
    static let schema = Schema([
        FavoriteVideo.self,
        SavedPlaylist.self,
        PlaylistItem.self,
        WatchHistoryItem.self,
        FavoriteChannel.self
    ])

    static func makeContainer() -> (container: ModelContainer, isTemporary: Bool) {
        let diskConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: schema, configurations: [diskConfiguration])
            return (container, false)
        } catch {
            let memoryConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                let container = try ModelContainer(for: schema, configurations: [memoryConfiguration])
                return (container, true)
            } catch {
                fatalError("Could not create the SwiftData container: \(error)")
            }
        }
    }
}
