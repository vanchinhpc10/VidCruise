import SwiftUI

/// The Home tab: featured trending video, shelves, local history, and favorite channels.
struct HomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var library
    @Environment(VehicleStateMonitor.self) private var vehicle

    @State private var viewModel: HomeViewModel
    @State private var isShowingSettings = false

    private let service: any YouTubeService

    init(service: any YouTubeService, library: LibraryStore) {
        self.service = service
        _viewModel = State(initialValue: HomeViewModel(service: service, library: library))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                content
            }
            .navigationTitle("Discover")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .background(Theme.surface, in: Circle())
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: YouTubeVideo.self) { video in
                VideoDetailView(video: video)
            }
            .navigationDestination(for: YouTubeChannel.self) { channel in
                ChannelDetailView(channel: channel, service: service)
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
        .tint(.white)
        .task(id: settings.hasAPIKey) {
            await viewModel.loadIfNeeded(hasAPIKey: settings.hasAPIKey)
        }
        .onChange(of: library.recommendationRevision) { _, _ in
            Task {
                await viewModel.refreshRecommendations(hasAPIKey: settings.hasAPIKey)
            }
        }
    }

    // MARK: - Content switch

    @ViewBuilder
    private var content: some View {
        if !settings.hasAPIKey {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    APIKeyRequiredView {
                        isShowingSettings = true
                    }
                }
                .padding(Theme.pagePadding)
                .padding(.top, 12)
            }
        } else if viewModel.isLoading && !viewModel.hasTrendingContent {
            HomeSkeletonView()
        } else if viewModel.trending.isEmpty, let message = viewModel.errorMessage {
            ScrollView {
                ErrorStateView(
                    title: "Could not load videos",
                    message: message
                ) {
                    Task { await viewModel.load(hasAPIKey: true) }
                }
                .padding(Theme.pagePadding)
                .padding(.top, 12)
            }
        } else if viewModel.trending.isEmpty {
            ScrollView {
                EmptyStateView(
                    systemImage: "play.rectangle.on.rectangle",
                    title: "No trending videos",
                    message: "YouTube did not return trending videos for your region right now. Pull down to try again."
                )
                .padding(Theme.pagePadding)
                .padding(.top, 12)
            }
        } else {
            homeScroll
        }
    }

    private var homeScroll: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message) {
                        Task { await viewModel.load(hasAPIKey: true) }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                }

                if let featured = viewModel.featuredVideo {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Featured")
                                .font(.caption.weight(.bold))
                                .tracking(1.0)
                                .foregroundStyle(Theme.textSecondary)
                                .textCase(.uppercase)
                            Spacer()
                            VehicleStatusPill(state: vehicle.state)
                        }
                        .padding(.horizontal, Theme.pagePadding)

                        NavigationLink(value: featured) {
                            HeroVideoCard(video: featured)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .padding(.horizontal, Theme.pagePadding)
                    }
                }

                if !viewModel.trendingShelf.isEmpty {
                    shelf(
                        title: "Trending now",
                        subtitle: "Popular in your region",
                        videos: viewModel.trendingShelf
                    )
                }

                recommendedSection

                if !recentlyWatchedVideos.isEmpty {
                    shelf(
                        title: "Recently watched",
                        subtitle: "Pick up where you left off",
                        videos: recentlyWatchedVideos
                    )
                }

                favoriteChannelsSection

                attributionFooter
            }
            .padding(.top, 4)
            .padding(.bottom, 34)
        }
        .refreshable {
            await viewModel.load(hasAPIKey: settings.hasAPIKey)
        }
    }

    @ViewBuilder
    private var recommendedSection: some View {
        if viewModel.isRecommendedLoading && viewModel.recommended.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(
                    title: "Recommended for you",
                    subtitle: "Building a shelf from the channels you watch"
                )
                .padding(.horizontal, Theme.pagePadding)

                HStack(spacing: 14) {
                    SkeletonBlock(width: 264, height: 149, cornerRadius: 18)
                    SkeletonBlock(width: 264, height: 149, cornerRadius: 18)
                }
                .padding(.horizontal, Theme.pagePadding)
                .clipped()
            }
        } else if !viewModel.recommended.isEmpty {
            shelf(
                title: "Recommended for you",
                subtitle: viewModel.recommendationSubtitle,
                videos: viewModel.recommended
            )
        }
    }

    private var recentlyWatchedVideos: [YouTubeVideo] {
        Array(library.recentlyWatched.prefix(10)).map(\.domainModel)
    }

    private var favoriteChannelModels: [YouTubeChannel] {
        library.favoriteChannels.map(\.domainModel)
    }

    private var favoriteChannelsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Favorite channels",
                subtitle: favoriteChannelModels.isEmpty
                    ? "Follow channels to find them fast and shape your recommendations."
                    : "Channels you follow"
            )
            .padding(.horizontal, Theme.pagePadding)

            if favoriteChannelModels.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "star.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                    Text("Open a channel and tap Follow channel. It will appear here.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, Theme.pagePadding)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 8) {
                        ForEach(favoriteChannelModels) { channel in
                            NavigationLink(value: channel) {
                                ChannelAvatarCard(channel: channel)
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding - 4)
                }
            }
        }
    }

    private var attributionFooter: some View {
        VStack(spacing: 8) {
            Text("Video data and playback are provided by YouTube.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                if let termsURL = URL(string: "https://www.youtube.com/t/terms") {
                    Link("YouTube Terms", destination: termsURL)
                }
                if let privacyURL = URL(string: "https://policies.google.com/privacy") {
                    Link("Google Privacy", destination: privacyURL)
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 4)
    }

    // MARK: - Reusable shelf

    private func shelf(title: String, subtitle: String?, videos: [YouTubeVideo]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, subtitle: subtitle)
                .padding(.horizontal, Theme.pagePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(videos) { video in
                        NavigationLink(value: video) {
                            VideoPosterCard(video: video)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }
}
