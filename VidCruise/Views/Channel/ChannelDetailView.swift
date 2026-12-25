import SwiftUI

/// Shows a channel header and its latest public videos.
struct ChannelDetailView: View {
    let channel: YouTubeChannel

    @Environment(LibraryStore.self) private var library
    @Environment(AppSettings.self) private var settings

    @State private var viewModel: ChannelViewModel
    @State private var isShowingSettings = false

    init(channel: YouTubeChannel, service: any YouTubeService) {
        self.channel = channel
        _viewModel = State(initialValue: ChannelViewModel(service: service, channel: channel))
    }

    private var isFavoriteChannel: Bool {
        library.isFavoriteChannel(channel)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    header
                    channelContent
                }
                .padding(.bottom, 34)
            }
            .refreshable {
                await viewModel.refresh(hasAPIKey: settings.hasAPIKey)
            }
        }
        .navigationTitle(channel.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .task(id: settings.hasAPIKey) {
            await viewModel.loadIfNeeded(hasAPIKey: settings.hasAPIKey)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 13) {
            RemoteImage(url: channel.thumbnailURL)
                .frame(width: 104, height: 104)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(Theme.accent.opacity(0.80), lineWidth: 2)
                }
                .padding(4)
                .background(Color.white.opacity(0.04), in: Circle())

            Text(channel.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("YOUTUBE CHANNEL")
                .font(.caption2.weight(.heavy))
                .tracking(1.0)
                .foregroundStyle(Theme.accent)

            if !channel.descriptionText.isEmpty {
                Text(channel.descriptionText)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    library.toggleFavoriteChannel(channel)
                }
            } label: {
                Label(
                    isFavoriteChannel ? "Following" : "Follow channel",
                    systemImage: isFavoriteChannel ? "checkmark" : "plus"
                )
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .foregroundStyle(.white)
                .background(isFavoriteChannel ? Theme.surfaceRaised : Theme.accent, in: Capsule())
                .overlay {
                    if isFavoriteChannel {
                        Capsule()
                            .stroke(Theme.separator, lineWidth: 1)
                    }
                }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(isFavoriteChannel ? "Unfollow \(channel.title)" : "Follow \(channel.title)")
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.pagePadding)
        .padding(.top, 12)
    }

    // MARK: - Content

    @ViewBuilder
    private var channelContent: some View {
        if !settings.hasAPIKey {
            APIKeyRequiredView {
                isShowingSettings = true
            }
            .padding(.horizontal, Theme.pagePadding)
        } else if viewModel.isLoading && viewModel.videos.isEmpty {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(Theme.accent)
                Text("Loading channel videos…")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 22)
        } else if let message = viewModel.errorMessage, viewModel.videos.isEmpty {
            ErrorStateView(title: "Could not load channel", message: message) {
                Task {
                    await viewModel.refresh(hasAPIKey: settings.hasAPIKey)
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else if viewModel.hasLoaded && viewModel.videos.isEmpty {
            EmptyStateView(
                systemImage: "play.rectangle",
                title: "No videos found",
                message: "YouTube did not return any public videos for this channel right now."
            )
            .padding(.horizontal, Theme.pagePadding)
        } else {
            videosList
        }
    }

    private var videosList: some View {
        LazyVStack(alignment: .leading, spacing: 4) {
            SectionHeader(
                title: "Latest videos",
                subtitle: viewModel.videos.count == 1 ? "1 video loaded" : "\(viewModel.videos.count) videos loaded"
            )
            .padding(.horizontal, Theme.pagePadding)
            .padding(.bottom, 4)

            if let message = viewModel.errorMessage {
                ErrorBanner(message: message) {
                    Task {
                        await viewModel.refresh(hasAPIKey: settings.hasAPIKey)
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 8)
            }

            ForEach(viewModel.videos) { video in
                NavigationLink(value: video) {
                    VideoRow(video: video)
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)

                Divider()
                    .overlay(Theme.separator)
                    .padding(.horizontal, Theme.pagePadding)
            }

            paginationFooter
        }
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
            .padding(.horizontal, Theme.pagePadding)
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
        }
    }
}
