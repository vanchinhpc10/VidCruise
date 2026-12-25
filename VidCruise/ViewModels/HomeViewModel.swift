import Foundation
import Observation

/// Loads trending videos and builds a small local-interest recommendation shelf.
///
/// Recommendations do not use a YouTube account or OAuth. They come from the
/// user's favorite channels and recently watched channels. Without those local
/// signals, the shelf falls back to trending videos.
@MainActor
@Observable
final class HomeViewModel {
    @ObservationIgnored private let service: any YouTubeService
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private var hasLoaded = false

    private(set) var trending: [YouTubeVideo] = []
    private(set) var recommended: [YouTubeVideo] = []
    private(set) var recommendationSubtitle = "Popular videos to get you started"
    private(set) var isLoading = false
    private(set) var isRecommendedLoading = false
    private(set) var errorMessage: String?

    init(service: any YouTubeService, library: LibraryStore) {
        self.service = service
        self.library = library
    }

    var featuredVideo: YouTubeVideo? {
        trending.first
    }

    var trendingShelf: [YouTubeVideo] {
        Array(trending.dropFirst())
    }

    var hasTrendingContent: Bool {
        !trending.isEmpty
    }

    /// Loads the home feed once for the current API key.
    func loadIfNeeded(hasAPIKey: Bool) async {
        guard hasAPIKey else {
            resetForMissingKey()
            return
        }
        guard !hasLoaded else { return }
        await load(hasAPIKey: true)
    }

    /// Pull-to-refresh and retry entry point.
    func load(hasAPIKey: Bool) async {
        guard hasAPIKey else {
            resetForMissingKey()
            return
        }
        guard !isLoading else { return }

        errorMessage = nil
        isLoading = trending.isEmpty
        defer { isLoading = false }

        do {
            let videos = try await service.trendingVideos(
                regionCode: YouTubeAPIClient.defaultRegionCode,
                maxResults: 20
            )
            trending = videos
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            let message = error.userFacingMessage
            if !message.isEmpty {
                errorMessage = message
            }
            if trending.isEmpty {
                hasLoaded = false
            }
            return
        }

        await loadRecommendations(hasAPIKey: hasAPIKey)
    }

    /// Rebuilds only the recommended shelf after local interests change.
    func refreshRecommendations(hasAPIKey: Bool) async {
        guard hasAPIKey, hasLoaded else { return }
        await loadRecommendations(hasAPIKey: hasAPIKey)
    }

    private func loadRecommendations(hasAPIKey: Bool) async {
        guard hasAPIKey, !isRecommendedLoading else { return }
        isRecommendedLoading = true
        defer { isRecommendedLoading = false }

        let seeds = recommendationSeeds()
        guard !seeds.isEmpty else {
            recommended = Array(trending.prefix(8))
            recommendationSubtitle = "Popular videos to get you started"
            return
        }

        var collected: [YouTubeVideo] = []
        var seenIDs = Set<String>()

        for seed in seeds {
            do {
                let page = try await service.channelVideos(channelID: seed.id, pageToken: nil, maxResults: 4)
                for video in page.videos where seenIDs.insert(video.id).inserted {
                    collected.append(video)
                }
            } catch is CancellationError {
                return
            } catch {
                continue
            }
        }

        if collected.isEmpty {
            // The network request for a seed failed. Keep the home screen useful.
            recommended = Array(trending.prefix(8))
            recommendationSubtitle = "Popular videos to get you started"
        } else {
            recommended = Array(collected.prefix(8))
            let names = seeds.map(\.title)
            recommendationSubtitle = names.count == 1
                ? "New from \(names[0])"
                : "New from \(names[0]) and \(names[1])"
        }
    }

    private func recommendationSeeds() -> [(id: String, title: String)] {
        var seeds: [(id: String, title: String)] = []
        var seenChannelIDs = Set<String>()

        for channel in library.favoriteChannels {
            guard seeds.count < 2 else { break }
            if seenChannelIDs.insert(channel.channelID).inserted {
                seeds.append((channel.channelID, channel.title))
            }
        }

        for item in library.recentlyWatched {
            guard seeds.count < 2 else { break }
            if seenChannelIDs.insert(item.channelID).inserted {
                seeds.append((item.channelID, item.channelTitle))
            }
        }

        return seeds
    }

    private func resetForMissingKey() {
        trending = []
        recommended = []
        errorMessage = nil
        hasLoaded = false
    }
}
