import Foundation
import Observation
import SwiftData

/// Owns local favorites, playlists, history, and favorite channels.
///
/// Every mutation goes through this type so SwiftData saves and in-memory
/// snapshots stay consistent. Playlists are local to VidCruise; they are not
/// changes to the user's YouTube account.
@MainActor
@Observable
final class LibraryStore {
    @ObservationIgnored private let context: ModelContext

    private(set) var favoriteVideos: [FavoriteVideo] = []
    private(set) var playlists: [SavedPlaylist] = []
    private(set) var recentlyWatched: [WatchHistoryItem] = []
    private(set) var recentlyAccessed: [WatchHistoryItem] = []
    private(set) var favoriteChannels: [FavoriteChannel] = []

    /// Increments after each successful local change. Views can observe it to refresh derived UI.
    private(set) var revision = 0

    /// Increments when inputs for local recommendations change.
    private(set) var recommendationRevision = 0

    var errorMessage: String?

    init(context: ModelContext, isTemporary: Bool = false) {
        self.context = context
        refresh()
        if isTemporary {
            errorMessage = "Local storage is unavailable. Favorites and playlists will be lost when the app closes."
        }
    }

    // MARK: - Queries

    func isFavorite(_ video: YouTubeVideo) -> Bool {
        favoriteVideos.contains { $0.videoID == video.id }
    }

    func isFavoriteChannel(_ channel: YouTubeChannel) -> Bool {
        favoriteChannels.contains { $0.channelID == channel.id }
    }

    func sortedItems(in playlist: SavedPlaylist) -> [PlaylistItem] {
        playlist.items.sorted { lhs, rhs in
            if lhs.sortOrder == rhs.sortOrder {
                return lhs.addedAt < rhs.addedAt
            }
            return lhs.sortOrder < rhs.sortOrder
        }
    }

    func contains(_ video: YouTubeVideo, in playlist: SavedPlaylist) -> Bool {
        playlist.items.contains { $0.videoID == video.id }
    }

    // MARK: - Favorites

    func toggleFavorite(_ video: YouTubeVideo) {
        if let existing = favoriteVideos.first(where: { $0.videoID == video.id }) {
            context.delete(existing)
        } else {
            context.insert(FavoriteVideo(video: video))
        }
        commit()
        recommendationRevision += 1
    }

    func toggleFavoriteChannel(_ channel: YouTubeChannel) {
        if let existing = favoriteChannels.first(where: { $0.channelID == channel.id }) {
            context.delete(existing)
        } else {
            context.insert(FavoriteChannel(channel: channel))
        }
        commit()
        recommendationRevision += 1
    }

    // MARK: - History

    /// Records that a video was opened, such as from a CarPlay list.
    func recordAccess(_ video: YouTubeVideo) {
        let now = Date()
        if let existing = recentlyAccessed.first(where: { $0.videoID == video.id }) {
            existing.lastAccessedAt = now
            existing.updateMetadata(from: video)
        } else {
            let item = WatchHistoryItem(video: video, accessedAt: now)
            context.insert(item)
        }
        commit()
    }

    /// Records that playback actually started on the iPhone.
    func recordPlaybackStarted(_ video: YouTubeVideo) {
        let now = Date()
        if let existing = recentlyAccessed.first(where: { $0.videoID == video.id }) {
            existing.updateMetadata(from: video)
            existing.lastAccessedAt = now
            existing.lastPlayedAt = now
            existing.didPlay = true
        } else {
            let item = WatchHistoryItem(video: video, accessedAt: now)
            item.lastPlayedAt = now
            item.didPlay = true
            context.insert(item)
        }
        commit()
        recommendationRevision += 1
    }

    func removeHistoryItem(_ item: WatchHistoryItem) {
        context.delete(item)
        commit()
    }

    func clearHistory() {
        for item in recentlyAccessed {
            context.delete(item)
        }
        commit()
    }

    // MARK: - Playlists

    @discardableResult
    func createPlaylist(named rawName: String) -> SavedPlaylist? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Enter a playlist name."
            return nil
        }
        guard name.count <= 60 else {
            errorMessage = "Playlist names can have up to 60 characters."
            return nil
        }
        guard !playlists.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            errorMessage = "A playlist with this name already exists."
            return nil
        }

        let playlist = SavedPlaylist(name: name)
        context.insert(playlist)
        guard commit() else { return nil }
        return playlists.first { $0.playlistID == playlist.playlistID } ?? playlist
    }

    @discardableResult
    func renamePlaylist(_ playlist: SavedPlaylist, to rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Enter a playlist name."
            return false
        }
        guard name.count <= 60 else {
            errorMessage = "Playlist names can have up to 60 characters."
            return false
        }
        let duplicate = playlists.contains {
            $0.playlistID != playlist.playlistID && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
        guard !duplicate else {
            errorMessage = "A playlist with this name already exists."
            return false
        }

        playlist.name = name
        playlist.updatedAt = Date()
        return commit()
    }

    func deletePlaylist(_ playlist: SavedPlaylist) {
        context.delete(playlist)
        commit()
    }

    func add(_ video: YouTubeVideo, to playlist: SavedPlaylist) {
        guard !contains(video, in: playlist) else { return }

        let nextOrder = (playlist.items.map(\.sortOrder).max() ?? -1) + 1
        let item = PlaylistItem(video: video, sortOrder: nextOrder)
        playlist.items.append(item)
        context.insert(item)
        playlist.updatedAt = Date()
        commit()
    }

    func remove(_ video: YouTubeVideo, from playlist: SavedPlaylist) {
        guard let item = playlist.items.first(where: { $0.videoID == video.id }) else { return }
        playlist.items.removeAll { $0.itemID == item.itemID }
        context.delete(item)
        renumber(playlist)
        playlist.updatedAt = Date()
        commit()
    }

    func deleteItems(from playlist: SavedPlaylist, at offsets: IndexSet) {
        let ordered = sortedItems(in: playlist)
        let itemsToDelete = offsets.compactMap { index in
            ordered.indices.contains(index) ? ordered[index] : nil
        }
        guard !itemsToDelete.isEmpty else { return }

        let ids = Set(itemsToDelete.map(\.itemID))
        playlist.items.removeAll { ids.contains($0.itemID) }
        for item in itemsToDelete {
            context.delete(item)
        }
        renumber(playlist)
        playlist.updatedAt = Date()
        commit()
    }

    func moveItems(in playlist: SavedPlaylist, from source: IndexSet, to destination: Int) {
        var reordered = sortedItems(in: playlist)
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, item) in reordered.enumerated() {
            item.sortOrder = index
        }
        playlist.updatedAt = Date()
        commit()
    }

    // MARK: - Persistence

    func refresh() {
        do {
            favoriteVideos = try context.fetch(
                FetchDescriptor<FavoriteVideo>(
                    sortBy: [SortDescriptor(\FavoriteVideo.savedAt, order: .reverse)]
                )
            )
            playlists = try context.fetch(
                FetchDescriptor<SavedPlaylist>(
                    sortBy: [SortDescriptor(\SavedPlaylist.updatedAt, order: .reverse)]
                )
            )
            let history = try context.fetch(
                FetchDescriptor<WatchHistoryItem>(
                    sortBy: [SortDescriptor(\WatchHistoryItem.lastAccessedAt, order: .reverse)]
                )
            )
            recentlyAccessed = history
            recentlyWatched = history
                .filter { $0.didPlay && $0.lastPlayedAt != nil }
                .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            favoriteChannels = try context.fetch(
                FetchDescriptor<FavoriteChannel>(
                    sortBy: [SortDescriptor(\FavoriteChannel.savedAt, order: .reverse)]
                )
            )
        } catch {
            errorMessage = "Could not load local library data. \(error.localizedDescription)"
        }
    }

    @discardableResult
    private func commit() -> Bool {
        do {
            try context.save()
            refresh()
            revision += 1
            return true
        } catch {
            context.rollback()
            errorMessage = "Could not save changes. \(error.localizedDescription)"
            refresh()
            return false
        }
    }

    private func renumber(_ playlist: SavedPlaylist) {
        for (index, item) in sortedItems(in: playlist).enumerated() {
            item.sortOrder = index
        }
    }
}
