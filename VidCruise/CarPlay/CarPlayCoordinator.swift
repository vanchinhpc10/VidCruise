import CarPlay
import UIKit

/// Builds and updates the CarPlay template hierarchy.
///
/// This is a browse-only experience:
/// - Home (trending, favorite channels, recently accessed)
/// - Search (YouTube video search)
/// - Favorites
/// - Saved Playlists
/// - Recently Accessed
///
/// Video playback is intentionally absent. Selecting a video presents an
/// informational alert and records the access on iPhone. No private API,
/// stream extraction, or CarPlay video playback is used.
@MainActor
final class CarPlayCoordinator: NSObject {
    private enum RootDestination {
        case home
        case search
        case favorites
        case playlists
        case recent
    }

    private let interfaceController: CPInterfaceController
    private let library: LibraryStore
    private let service: any YouTubeService

    private var isKeyboardLimited = false
    private var searchTask: Task<Void, Never>?
    private var homeTask: Task<Void, Never>?
    private var channelTask: Task<Void, Never>?

    init(
        interfaceController: CPInterfaceController,
        library: LibraryStore,
        service: any YouTubeService
    ) {
        self.interfaceController = interfaceController
        self.library = library
        self.service = service
        super.init()
    }

    func setKeyboardLimited(_ limited: Bool) {
        isKeyboardLimited = limited
    }

    func shutdown() {
        searchTask?.cancel()
        homeTask?.cancel()
        channelTask?.cancel()
        searchTask = nil
        homeTask = nil
        channelTask = nil
    }

    // MARK: - Root

    func makeRootTemplate() -> CPListTemplate {
        let items: [CPListItem] = [
            rootItem(
                title: "Home",
                detailText: "Trending, channels, and recent",
                symbolName: "house.fill",
                destination: .home
            ),
            rootItem(
                title: "Search",
                detailText: "Find videos on YouTube",
                symbolName: "magnifyingglass",
                destination: .search
            ),
            rootItem(
                title: "Favorites",
                detailText: "Saved videos",
                symbolName: "heart.fill",
                destination: .favorites
            ),
            rootItem(
                title: "Saved Playlists",
                detailText: "Your local playlists",
                symbolName: "list.bullet",
                destination: .playlists
            ),
            rootItem(
                title: "Recently Accessed",
                detailText: "Continue browsing",
                symbolName: "clock.arrow.circlepath",
                destination: .recent
            )
        ]

        return CPListTemplate(
            title: "VidCruise",
            sections: [CPListSection(items: items, header: nil, sectionIndexTitle: nil)]
        )
    }

    private func rootItem(
        title: String,
        detailText: String,
        symbolName: String,
        destination: RootDestination
    ) -> CPListItem {
        let item = CPListItem(
            text: title,
            detailText: detailText,
            image: symbolImage(named: symbolName)
        )
        item.handler = { [weak self] _, completion in
            MainActor.assumeIsolated {
                self?.open(destination)
            }
            completion()
        }
        return item
    }

    private func open(_ destination: RootDestination) {
        switch destination {
        case .home:
            openHome()
        case .search:
            openSearch()
        case .favorites:
            openFavorites()
        case .playlists:
            openPlaylists()
        case .recent:
            openRecent()
        }
    }

    // MARK: - Home

    private func openHome() {
        let template = CPListTemplate(title: "Home", sections: [])
        template.showsSpinnerWhileEmpty = true
        push(template)

        homeTask?.cancel()
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        homeTask = Task { @MainActor [weak self, weak template] in
            guard let self, let template else { return }
            let sections = await self.loadHomeSections(itemLimit: itemLimit)
            guard !Task.isCancelled else { return }

            template.showsSpinnerWhileEmpty = false
            template.emptyViewTitleVariants = ["Nothing Here Yet"]
            template.emptyViewSubtitleVariants = ["Add favorites, playlists, or an API key on iPhone."]
            template.updateSections(sections)
        }
    }

    private func loadHomeSections(itemLimit: Int) async -> [CPListSection] {
        let sectionLimit = max(1, CPListTemplate.maximumSectionCount)
        var remaining = itemLimit
        var sections: [CPListSection] = []

        let trendingLimit = min(8, remaining)
        do {
            let videos = try await service.trendingVideos(
                regionCode: YouTubeAPIClient.defaultRegionCode,
                maxResults: trendingLimit
            )
            let items = videos.prefix(trendingLimit).map { makeVideoItem($0) }
            if !items.isEmpty {
                sections.append(
                    CPListSection(
                        items: Array(items),
                        header: "Trending Now",
                        sectionIndexTitle: nil
                    )
                )
                remaining -= items.count
            }
        } catch is CancellationError {
            return []
        } catch {
            if remaining > 0 {
                let message = error.userFacingMessage
                let statusItem = CPListItem(
                    text: "Trending Unavailable",
                    detailText: message.isEmpty
                        ? "Add a YouTube API key on iPhone to load trending videos."
                        : message
                )
                statusItem.isEnabled = false
                sections.append(
                    CPListSection(
                        items: [statusItem],
                        header: "Trending Now",
                        sectionIndexTitle: nil
                    )
                )
                remaining -= 1
            }
        }

        if remaining > 0, sections.count < sectionLimit {
            let channels = library.favoriteChannels.prefix(min(4, remaining)).map { makeChannelItem($0.domainModel) }
            if !channels.isEmpty {
                sections.append(
                    CPListSection(
                        items: Array(channels),
                        header: "Favorite Channels",
                        sectionIndexTitle: nil
                    )
                )
                remaining -= channels.count
            }
        }

        if remaining > 0, sections.count < sectionLimit {
            let recents = library.recentlyAccessed.prefix(min(3, remaining)).map { makeVideoItem($0.domainModel) }
            if !recents.isEmpty {
                sections.append(
                    CPListSection(
                        items: Array(recents),
                        header: "Recently Accessed",
                        sectionIndexTitle: nil
                    )
                )
            }
        }

        return Array(sections.prefix(sectionLimit))
    }

    // MARK: - Search

    private func openSearch() {
        guard !isKeyboardLimited else {
            presentAlert(
                titleVariants: [
                    "Search Unavailable",
                    "Search is unavailable while the vehicle is moving. Try again when parked."
                ]
            )
            return
        }

        let template = CPSearchTemplate()
        template.delegate = self
        push(template)
    }

    // MARK: - Favorites

    private func openFavorites() {
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        let videos = library.favoriteVideos.prefix(itemLimit).map(\.domainModel)
        let items = videos.map { makeVideoItem($0) }

        let template = CPListTemplate(
            title: "Favorites",
            sections: items.isEmpty ? [] : [CPListSection(items: items, header: nil, sectionIndexTitle: nil)]
        )
        template.emptyViewTitleVariants = ["No Favorites"]
        template.emptyViewSubtitleVariants = ["Save videos on iPhone to see them here."]
        push(template)
    }

    // MARK: - Playlists

    private func openPlaylists() {
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        let items: [CPListItem] = library.playlists.prefix(itemLimit).map { playlist in
            let count = library.sortedItems(in: playlist).count
            let item = CPListItem(
                text: playlist.name,
                detailText: count == 1 ? "1 video" : "\(count) videos",
                image: symbolImage(named: "list.bullet")
            )
            let playlistID = playlist.playlistID
            item.handler = { [weak self] _, completion in
                MainActor.assumeIsolated {
                    guard let self,
                          let current = self.library.playlists.first(where: { $0.playlistID == playlistID }) else {
                        return
                    }
                    self.openPlaylist(current)
                }
                completion()
            }
            return item
        }

        let template = CPListTemplate(
            title: "Saved Playlists",
            sections: items.isEmpty ? [] : [CPListSection(items: items, header: nil, sectionIndexTitle: nil)]
        )
        template.emptyViewTitleVariants = ["No Saved Playlists"]
        template.emptyViewSubtitleVariants = ["Create a playlist on iPhone to see it here."]
        push(template)
    }

    private func openPlaylist(_ playlist: SavedPlaylist) {
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        let items = library.sortedItems(in: playlist)
            .prefix(itemLimit)
            .map { makeVideoItem($0.domainModel) }

        let template = CPListTemplate(
            title: playlist.name,
            sections: items.isEmpty ? [] : [CPListSection(items: Array(items), header: nil, sectionIndexTitle: nil)]
        )
        template.emptyViewTitleVariants = ["Playlist Empty"]
        template.emptyViewSubtitleVariants = ["Add videos on iPhone to see them here."]
        push(template)
    }

    // MARK: - Recently Accessed

    private func openRecent() {
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        let videos = library.recentlyAccessed.prefix(itemLimit).map(\.domainModel)
        let items = videos.map { makeVideoItem($0) }

        let template = CPListTemplate(
            title: "Recently Accessed",
            sections: items.isEmpty ? [] : [CPListSection(items: items, header: nil, sectionIndexTitle: nil)]
        )
        template.emptyViewTitleVariants = ["Nothing Recent"]
        template.emptyViewSubtitleVariants = ["Open a video on iPhone or in CarPlay to see it here."]
        push(template)
    }

    // MARK: - Channel videos

    private func openChannelVideos(_ channel: YouTubeChannel) {
        let template = CPListTemplate(title: channel.title, sections: [])
        template.showsSpinnerWhileEmpty = true
        push(template)

        channelTask?.cancel()
        let itemLimit = max(1, CPListTemplate.maximumItemCount)
        channelTask = Task { @MainActor [weak self, weak template] in
            guard let self, let template else { return }
            do {
                let page = try await self.service.channelVideos(
                    channelID: channel.id,
                    pageToken: nil,
                    maxResults: min(8, itemLimit)
                )
                guard !Task.isCancelled else { return }
                let items = page.videos.prefix(itemLimit).map { self.makeVideoItem($0) }
                template.showsSpinnerWhileEmpty = false
                template.emptyViewTitleVariants = ["No Videos Found"]
                template.emptyViewSubtitleVariants = ["This channel has no public videos right now."]
                template.updateSections(
                    items.isEmpty ? [] : [CPListSection(items: Array(items), header: nil, sectionIndexTitle: nil)]
                )
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                template.showsSpinnerWhileEmpty = false
                template.emptyViewTitleVariants = ["Channel Unavailable"]
                template.emptyViewSubtitleVariants = [error.userFacingMessage]
                template.updateSections([])
            }
        }
    }

    // MARK: - Item factories

    private func makeVideoItem(_ video: YouTubeVideo) -> CPListItem {
        let item = CPListItem(
            text: video.title,
            detailText: video.channelTitle,
            image: symbolImage(named: "play.rectangle.fill")
        )
        item.handler = { [weak self] _, completion in
            MainActor.assumeIsolated {
                self?.openVideo(video)
            }
            completion()
        }
        loadThumbnail(video.thumbnailURL, into: item)
        return item
    }

    private func makeSearchVideoItem(_ video: YouTubeVideo) -> CPListItem {
        let item = CPListItem(
            text: video.title,
            detailText: video.channelTitle,
            image: symbolImage(named: "play.rectangle.fill")
        )
        item.userInfo = CarPlayVideoPayload(video: video)
        loadThumbnail(video.thumbnailURL, into: item)
        return item
    }

    private func makeChannelItem(_ channel: YouTubeChannel) -> CPListItem {
        let item = CPListItem(
            text: channel.title,
            detailText: "Channel",
            image: symbolImage(named: "person.crop.circle.fill")
        )
        item.handler = { [weak self] _, completion in
            MainActor.assumeIsolated {
                self?.openChannelVideos(channel)
            }
            completion()
        }
        loadThumbnail(channel.thumbnailURL, into: item)
        return item
    }

    private func symbolImage(named name: String) -> UIImage? {
        let configuration = UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        return UIImage(systemName: name, withConfiguration: configuration)
    }

    /// Loads a thumbnail after the row appears, then updates the CarPlay item.
    private func loadThumbnail(_ url: URL?, into item: CPListItem) {
        guard let url else { return }

        Task { @MainActor [weak item] in
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  let httpResponse = response as? HTTPURLResponse,
                  (200..<300).contains(httpResponse.statusCode),
                  let image = UIImage(data: data) else {
                return
            }

            let maximum = CPListItem.maximumImageSize
            let targetSize = CGSize(width: maximum.width * 2, height: maximum.height * 2)
            let prepared = image.preparingThumbnail(of: targetSize) ?? image
            item?.setImage(prepared)
        }
    }

    // MARK: - Video handoff

    /// Records the access and explains that video playback belongs on iPhone.
    /// No video is played or displayed on the CarPlay display.
    private func openVideo(_ video: YouTubeVideo) {
        library.recordAccess(video)

        let action = CPAlertAction(title: "OK", style: .default) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismissAlert()
            }
        }
        let alert = CPAlertTemplate(
            titleVariants: [
                "Watch on iPhone",
                "Video plays on iPhone only when parked."
            ],
            actions: [action]
        )
        interfaceController.presentTemplate(alert, animated: true, completion: nil)
    }

    private func presentAlert(titleVariants: [String]) {
        let action = CPAlertAction(title: "OK", style: .default) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismissAlert()
            }
        }
        let alert = CPAlertTemplate(titleVariants: titleVariants, actions: [action])
        interfaceController.presentTemplate(alert, animated: true, completion: nil)
    }

    private func dismissAlert() {
        if interfaceController.presentedTemplate != nil {
            interfaceController.dismissTemplate(animated: true, completion: nil)
        }
    }

    private func push(_ template: CPTemplate) {
        interfaceController.pushTemplate(template, animated: true, completion: nil)
    }
}

// MARK: - CPSearchTemplateDelegate

extension CarPlayCoordinator: CPSearchTemplateDelegate {
    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        updatedSearchText searchText: String,
        completionHandler: @escaping ([CPListItem]) -> Void
    ) {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        searchTask?.cancel()

        guard query.count >= 2 else {
            completionHandler([])
            return
        }

        let box = SearchCompletionBox(handler: completionHandler)
        searchTask = Task { @MainActor [weak self] in
            guard let self else {
                box.handler([])
                return
            }

            do {
                let itemLimit = max(1, CPListTemplate.maximumItemCount)
                let page = try await self.service.searchVideos(
                    query: query,
                    filters: .default,
                    pageToken: nil,
                    maxResults: min(12, itemLimit)
                )
                guard !Task.isCancelled else { return }

                let videos = page.videos.prefix(itemLimit)
                let items = videos.map { self.makeSearchVideoItem($0) }
                box.handler(Array(items))
            } catch is CancellationError {
                // A newer keystroke superseded this request. The newer request answers CarPlay.
            } catch {
                guard !Task.isCancelled else { return }
                let message = error.userFacingMessage
                let statusItem = CPListItem(
                    text: "Search Unavailable",
                    detailText: message.isEmpty ? "Try again in a moment." : message
                )
                statusItem.isEnabled = false
                box.handler([statusItem])
            }
        }
    }

    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        selectedResult item: CPListItem,
        completionHandler: @escaping () -> Void
    ) {
        if let payload = item.userInfo as? CarPlayVideoPayload {
            openVideo(payload.video)
        }
        completionHandler()
    }
}

/// Carries the search completion handler across the async task boundary.
/// It is always invoked on the main actor.
private struct SearchCompletionBox: @unchecked Sendable {
    let handler: ([CPListItem]) -> Void
}
