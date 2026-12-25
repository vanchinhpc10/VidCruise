import Foundation
import Observation

/// Handles debounced YouTube search, filtering, channel search, and pagination.
@MainActor
@Observable
final class SearchViewModel {
    @ObservationIgnored private let service: any YouTubeService

    var query = ""
    var scope: SearchScope = .videos
    var filters: SearchFilters = .default

    private(set) var videos: [YouTubeVideo] = []
    private(set) var channels: [YouTubeChannel] = []
    private(set) var nextPageToken: String?
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var hasSearched = false
    private(set) var errorMessage: String?
    private(set) var paginationErrorMessage: String?

    init(service: any YouTubeService) {
        self.service = service
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasResults: Bool {
        switch scope {
        case .videos: !videos.isEmpty
        case .channels: !channels.isEmpty
        }
    }

    var canLoadMore: Bool {
        nextPageToken != nil && !isLoading && !isLoadingMore
    }

    /// Runs a fresh search for the current query. `debounce` is skipped for Retry.
    func search(hasAPIKey: Bool, debounce: Bool = true) async {
        let searchText = trimmedQuery
        let requestScope = scope
        let requestFilters = filters

        guard hasAPIKey else {
            clearResults()
            hasSearched = false
            errorMessage = nil
            isLoading = false
            paginationErrorMessage = nil
            return
        }

        guard !searchText.isEmpty else {
            clearResults()
            hasSearched = false
            errorMessage = nil
            isLoading = false
            paginationErrorMessage = nil
            return
        }

        if debounce {
            do {
                try await Task.sleep(for: .milliseconds(450))
            } catch {
                return
            }
        }

        guard !Task.isCancelled else { return }

        isLoading = true
        errorMessage = nil
        paginationErrorMessage = nil
        nextPageToken = nil
        videos = []
        channels = []
        hasSearched = false

        defer {
            if !Task.isCancelled {
                isLoading = false
            }
        }

        do {
            switch requestScope {
            case .videos:
                let page = try await service.searchVideos(
                    query: searchText,
                    filters: requestFilters,
                    pageToken: nil,
                    maxResults: 25
                )
                try Task.checkCancellation()
                videos = page.videos
                nextPageToken = page.nextPageToken
            case .channels:
                let page = try await service.searchChannels(
                    query: searchText,
                    pageToken: nil,
                    maxResults: 25
                )
                try Task.checkCancellation()
                channels = page.channels
                nextPageToken = page.nextPageToken
            }
            hasSearched = true
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            let message = error.userFacingMessage
            errorMessage = message.isEmpty ? "Search failed. Try again." : message
            hasSearched = true
        }
    }

    /// Appends the next page of results for the current query and scope.
    func loadNextPage(hasAPIKey: Bool) async {
        guard hasAPIKey,
              !isLoading,
              !isLoadingMore,
              let pageToken = nextPageToken else {
            return
        }

        let searchText = trimmedQuery
        let requestScope = scope
        let requestFilters = filters
        guard !searchText.isEmpty else { return }

        isLoadingMore = true
        paginationErrorMessage = nil
        defer { isLoadingMore = false }

        do {
            switch requestScope {
            case .videos:
                let page = try await service.searchVideos(
                    query: searchText,
                    filters: requestFilters,
                    pageToken: pageToken,
                    maxResults: 25
                )
                let existingIDs = Set(videos.map(\.id))
                videos.append(contentsOf: page.videos.filter { !existingIDs.contains($0.id) })
                nextPageToken = page.nextPageToken
            case .channels:
                let page = try await service.searchChannels(
                    query: searchText,
                    pageToken: pageToken,
                    maxResults: 25
                )
                let existingIDs = Set(channels.map(\.id))
                channels.append(contentsOf: page.channels.filter { !existingIDs.contains($0.id) })
                nextPageToken = page.nextPageToken
            }
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            let message = error.userFacingMessage
            paginationErrorMessage = message.isEmpty ? "Could not load more results." : message
        }
    }

    func resetFilters() {
        filters = .default
    }

    private func clearResults() {
        videos = []
        channels = []
        nextPageToken = nil
    }
}
