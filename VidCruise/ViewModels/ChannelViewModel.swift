import Foundation
import Observation

/// Loads the latest videos for one channel with pagination.
@MainActor
@Observable
final class ChannelViewModel {
    @ObservationIgnored private let service: any YouTubeService
    let channel: YouTubeChannel

    private(set) var videos: [YouTubeVideo] = []
    private(set) var nextPageToken: String?
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    private(set) var paginationErrorMessage: String?

    init(service: any YouTubeService, channel: YouTubeChannel) {
        self.service = service
        self.channel = channel
    }

    var canLoadMore: Bool {
        nextPageToken != nil && !isLoading && !isLoadingMore
    }

    func loadIfNeeded(hasAPIKey: Bool) async {
        guard hasAPIKey, !hasLoaded, !isLoading else { return }
        await loadFirstPage(hasAPIKey: hasAPIKey)
    }

    func refresh(hasAPIKey: Bool) async {
        guard hasAPIKey, !isLoading else { return }
        await loadFirstPage(hasAPIKey: hasAPIKey)
    }

    private func loadFirstPage(hasAPIKey: Bool) async {
        guard hasAPIKey else {
            errorMessage = nil
            hasLoaded = false
            return
        }

        isLoading = true
        errorMessage = nil
        paginationErrorMessage = nil
        nextPageToken = nil

        defer {
            if !Task.isCancelled {
                isLoading = false
            }
        }

        do {
            let page = try await service.channelVideos(channelID: channel.id, pageToken: nil, maxResults: 25)
            try Task.checkCancellation()
            videos = page.videos
            nextPageToken = page.nextPageToken
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            let message = error.userFacingMessage
            errorMessage = message.isEmpty ? "Could not load this channel." : message
            hasLoaded = true
        }
    }

    func loadNextPage(hasAPIKey: Bool) async {
        guard hasAPIKey,
              !isLoading,
              !isLoadingMore,
              let pageToken = nextPageToken else {
            return
        }

        isLoadingMore = true
        paginationErrorMessage = nil
        defer { isLoadingMore = false }

        do {
            let page = try await service.channelVideos(channelID: channel.id, pageToken: pageToken, maxResults: 25)
            let existingIDs = Set(videos.map(\.id))
            videos.append(contentsOf: page.videos.filter { !existingIDs.contains($0.id) })
            nextPageToken = page.nextPageToken
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            let message = error.userFacingMessage
            paginationErrorMessage = message.isEmpty ? "Could not load more videos." : message
        }
    }
}
