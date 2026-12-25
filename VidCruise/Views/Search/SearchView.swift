import SwiftUI

/// A value that changes whenever a new search should run.
private struct SearchRequestKey: Hashable {
    let query: String
    let scope: SearchScope
    let filters: SearchFilters
    let hasAPIKey: Bool
}

/// The Search tab: video search, channel search, filters, and pagination.
struct SearchView: View {
    @Environment(AppSettings.self) private var settings

    @State private var viewModel: SearchViewModel
    @State private var isShowingFilters = false
    @State private var isShowingSettings = false

    private let service: any YouTubeService

    init(service: any YouTubeService) {
        self.service = service
        _viewModel = State(initialValue: SearchViewModel(service: service))
    }

    private var requestKey: SearchRequestKey {
        SearchRequestKey(
            query: viewModel.trimmedQuery,
            scope: viewModel.scope,
            filters: viewModel.scope == .videos ? viewModel.filters : .default,
            hasAPIKey: settings.hasAPIKey
        )
    }

    var body: some View {
        @Bindable var model = viewModel

        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    if settings.hasAPIKey {
                        scopePicker
                            .padding(.horizontal, Theme.pagePadding)
                            .padding(.top, 4)
                            .padding(.bottom, 6)

                        if viewModel.scope == .videos && !viewModel.filters.isDefault {
                            activeFilterBar
                        }
                    }

                    content
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .searchable(
                text: $model.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Videos, channels, topics"
            )
            .autocorrectionDisabled()
            .toolbar {
                if settings.hasAPIKey && viewModel.scope == .videos {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            isShowingFilters = true
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .overlay(alignment: .topTrailing) {
                                    if viewModel.filters.activeCount > 0 {
                                        Circle()
                                            .fill(Theme.accent)
                                            .frame(width: 8, height: 8)
                                            .offset(x: 4, y: -4)
                                    }
                                }
                        }
                        .accessibilityLabel("Search filters")
                    }
                }
            }
            .navigationDestination(for: YouTubeVideo.self) { video in
                VideoDetailView(video: video)
            }
            .navigationDestination(for: YouTubeChannel.self) { channel in
                ChannelDetailView(channel: channel, service: service)
            }
            .sheet(isPresented: $isShowingFilters) {
                SearchFilterSheet(filters: $model.filters)
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
        .tint(.white)
        .task(id: requestKey) {
            await viewModel.search(hasAPIKey: settings.hasAPIKey)
        }
    }

    // MARK: - Scope and active filters

    private var scopePicker: some View {
        HStack(spacing: 8) {
            ForEach(SearchScope.allCases) { scope in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.scope = scope
                    }
                } label: {
                    Text(scope.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(viewModel.scope == scope ? .white : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            viewModel.scope == scope ? Theme.accent : Theme.surface,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(viewModel.scope == scope ? .isSelected : [])
            }
        }
    }

    private var activeFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if viewModel.filters.order != .relevance {
                    filterChip(viewModel.filters.order.title)
                }
                if viewModel.filters.duration != .any {
                    filterChip(viewModel.filters.duration.title)
                }
                if viewModel.filters.uploadDate != .any {
                    filterChip(viewModel.filters.uploadDate.title)
                }

                Button("Clear") {
                    viewModel.resetFilters()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.pagePadding)
        }
        .padding(.bottom, 10)
    }

    private func filterChip(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Theme.surfaceRaised, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(Theme.separator, lineWidth: 1)
            }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if !settings.hasAPIKey {
            ScrollView {
                APIKeyRequiredView {
                    isShowingSettings = true
                }
                .padding(Theme.pagePadding)
                .padding(.top, 10)
            }
        } else if viewModel.trimmedQuery.isEmpty {
            ScrollView {
                searchPrompt
                    .padding(Theme.pagePadding)
                    .padding(.top, 10)
            }
            .scrollDismissesKeyboard(.immediately)
        } else if viewModel.isLoading && !viewModel.hasResults {
            loadingState
        } else if let message = viewModel.errorMessage, !viewModel.hasResults {
            ScrollView {
                ErrorStateView(title: "Search failed", message: message) {
                    Task {
                        await viewModel.search(hasAPIKey: settings.hasAPIKey, debounce: false)
                    }
                }
                .padding(Theme.pagePadding)
                .padding(.top, 10)
            }
        } else if viewModel.hasSearched && !viewModel.hasResults {
            ScrollView {
                EmptyStateView(
                    systemImage: viewModel.scope == .videos ? "play.rectangle" : "person.2",
                    title: "No \(viewModel.scope == .videos ? "videos" : "channels") found",
                    message: "Try a different phrase or clear a filter. YouTube search only returns public content."
                )
                .padding(Theme.pagePadding)
                .padding(.top, 10)
            }
        } else {
            resultsList
        }
    }

    private var loadingState: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.accent)
            Text("Searching YouTube…")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 60)
    }

    private var searchPrompt: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.14))
                    .frame(width: 82, height: 82)
                Image(systemName: "play.rectangle.on.rectangle.fill")
                    .font(.system(size: 31, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("Find something to watch")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Search public YouTube videos and channels. Use filters to narrow videos by sort order, length, and upload date.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().overlay(Theme.separator)

            VStack(alignment: .leading, spacing: 12) {
                promptRow(icon: "film", text: "Videos show a thumbnail, title, channel, and duration.")
                promptRow(icon: "person.2", text: "Switch to Channels to find a creator to follow.")
                promptRow(icon: "lock.fill", text: "Video playback unlocks on iPhone only when parked.")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
    }

    private func promptRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 20)
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Results

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message) {
                        Task {
                            await viewModel.search(hasAPIKey: settings.hasAPIKey, debounce: false)
                        }
                    }
                    .padding(.bottom, 10)
                }

                if viewModel.scope == .videos {
                    ForEach(viewModel.videos) { video in
                        NavigationLink(value: video) {
                            VideoRow(video: video)
                                .padding(.vertical, 11)
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .overlay(Theme.separator)
                    }
                } else {
                    ForEach(viewModel.channels) { channel in
                        NavigationLink(value: channel) {
                            ChannelRow(channel: channel)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .overlay(Theme.separator)
                    }
                }

                paginationFooter
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if viewModel.isLoadingMore {
            LoadingMoreView()
        } else if let message = viewModel.paginationErrorMessage {
            ErrorBanner(message: message, retryTitle: "Retry") {
                Task {
                    await viewModel.loadNextPage(hasAPIKey: settings.hasAPIKey)
                }
            }
            .padding(.vertical, 14)
        } else if viewModel.canLoadMore {
            Button {
                Task {
                    await viewModel.loadNextPage(hasAPIKey: settings.hasAPIKey)
                }
            } label: {
                Text("Load more")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Theme.surfaceRaised, in: Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        } else if viewModel.hasResults {
            Text("End of results")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
        }
    }
}
