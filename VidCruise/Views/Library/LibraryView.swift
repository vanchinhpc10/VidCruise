import SwiftUI

private enum LibrarySection: String, CaseIterable, Identifiable {
    case favorites
    case playlists
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorites: "Favorites"
        case .playlists: "Playlists"
        case .history: "History"
        }
    }
}

/// The Library tab: favorite videos and channels, local playlists, and watch history.
struct LibraryView: View {
    @Environment(LibraryStore.self) private var library

    @State private var section: LibrarySection = .favorites
    @State private var isShowingCreatePlaylist = false
    @State private var newPlaylistName = ""
    @State private var playlistToRename: SavedPlaylist?
    @State private var renameText = ""
    @State private var playlistToDelete: SavedPlaylist?
    @State private var isShowingClearHistory = false

    private let service: any YouTubeService

    init(service: any YouTubeService) {
        self.service = service
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    sectionPicker
                        .padding(.horizontal, Theme.pagePadding)
                        .padding(.top, 4)
                        .padding(.bottom, 8)

                    sectionContent
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    trailingToolbar
                }
            }
            .navigationDestination(for: YouTubeVideo.self) { video in
                VideoDetailView(video: video)
            }
            .navigationDestination(for: YouTubeChannel.self) { channel in
                ChannelDetailView(channel: channel, service: service)
            }
            .alert("New playlist", isPresented: $isShowingCreatePlaylist) {
                TextField("Playlist name", text: $newPlaylistName)
                Button("Cancel", role: .cancel) {
                    newPlaylistName = ""
                }
                Button("Create") {
                    let name = newPlaylistName
                    newPlaylistName = ""
                    _ = library.createPlaylist(named: name)
                }
            } message: {
                Text("Give this local playlist a name. It stays on this iPhone.")
            }
            .alert("Rename playlist", isPresented: renameBinding) {
                TextField("Playlist name", text: $renameText)
                Button("Cancel", role: .cancel) {
                    playlistToRename = nil
                }
                Button("Save") {
                    if let playlist = playlistToRename {
                        _ = library.renamePlaylist(playlist, to: renameText)
                    }
                    playlistToRename = nil
                }
            } message: {
                Text("Choose a new name for this playlist.")
            }
            .confirmationDialog(
                "Delete playlist?",
                isPresented: deleteBinding,
                titleVisibility: .visible
            ) {
                Button("Delete playlist", role: .destructive) {
                    if let playlist = playlistToDelete {
                        library.deletePlaylist(playlist)
                    }
                    playlistToDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    playlistToDelete = nil
                }
            } message: {
                Text("The videos stay in your favorites and history. This cannot be undone.")
            }
            .confirmationDialog(
                "Clear watch history?",
                isPresented: $isShowingClearHistory,
                titleVisibility: .visible
            ) {
                Button("Clear watch history", role: .destructive) {
                    library.clearHistory()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This removes watched entries from this app. Favorites and playlists are not changed.")
            }
        }
        .tint(.white)
    }

    // MARK: - Bindings

    private var renameBinding: Binding<Bool> {
        Binding(
            get: { playlistToRename != nil },
            set: { isPresented in
                if !isPresented {
                    playlistToRename = nil
                }
            }
        )
    }

    private var deleteBinding: Binding<Bool> {
        Binding(
            get: { playlistToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    playlistToDelete = nil
                }
            }
        )
    }

    // MARK: - Picker and toolbar

    private var sectionPicker: some View {
        HStack(spacing: 8) {
            ForEach(LibrarySection.allCases) { item in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        section = item
                    }
                } label: {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(section == item ? .white : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            section == item ? Theme.accent : Theme.surface,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(section == item ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var trailingToolbar: some View {
        if section == .playlists {
            Button {
                newPlaylistName = ""
                isShowingCreatePlaylist = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("New playlist")
        } else if section == .history && !library.recentlyWatched.isEmpty {
            Menu {
                Button(role: .destructive) {
                    isShowingClearHistory = true
                } label: {
                    Label("Clear watch history", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("History options")
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var sectionContent: some View {
        switch section {
        case .favorites:
            favoritesContent
        case .playlists:
            playlistsContent
        case .history:
            historyContent
        }
    }

    // MARK: - Favorites

    private var favoriteChannelModels: [YouTubeChannel] {
        library.favoriteChannels.map(\.domainModel)
    }

    private var favoritesContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if library.favoriteVideos.isEmpty && favoriteChannelModels.isEmpty {
                    EmptyStateView(
                        systemImage: "heart",
                        title: "No favorites yet",
                        message: "Tap the heart on a video to save it here. Follow a channel to reach it fast."
                    )
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                } else {
                    if !favoriteChannelModels.isEmpty {
                        favoriteChannelsShelf
                    }

                    if !library.favoriteVideos.isEmpty {
                        favoriteVideosList
                    } else if !favoriteChannelModels.isEmpty {
                        Text("Favorite videos appear here when you tap the heart on a video.")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, Theme.pagePadding)
                            .padding(.top, 8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.bottom, 30)
        }
    }

    private var favoriteChannelsShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Favorite channels", subtitle: "Channels you follow")
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)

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

    private var favoriteVideosList: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionHeader(
                title: "Favorite videos",
                subtitle: library.favoriteVideos.count == 1 ? "1 saved video" : "\(library.favoriteVideos.count) saved videos"
            )
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, 4)

            ForEach(library.favoriteVideos) { favorite in
                favoriteVideoRow(favorite)
                Divider()
                    .overlay(Theme.separator)
                    .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    private func favoriteVideoRow(_ favorite: FavoriteVideo) -> some View {
        let video = favorite.domainModel
        return HStack(alignment: .top, spacing: 6) {
            NavigationLink(value: video) {
                VideoRow(video: video)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    library.toggleFavorite(video)
                }
            } label: {
                Image(systemName: "heart.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(video.title) from favorites")
        }
        .padding(.horizontal, Theme.pagePadding)
    }

    // MARK: - Playlists

    private var playlistsContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if library.playlists.isEmpty {
                    EmptyStateView(
                        systemImage: "list.bullet.rectangle.portrait",
                        title: "No playlists yet",
                        message: "Create a playlist to group videos for later. Playlists are stored only on this iPhone.",
                        actionTitle: "New playlist"
                    ) {
                        newPlaylistName = ""
                        isShowingCreatePlaylist = true
                    }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                } else {
                    SectionHeader(
                        title: "Saved playlists",
                        subtitle: "Local playlists on this iPhone"
                    )
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                    ForEach(library.playlists) { playlist in
                        playlistRow(playlist)
                    }
                }
            }
            .padding(.bottom, 30)
        }
    }

    private func playlistRow(_ playlist: SavedPlaylist) -> some View {
        let items = library.sortedItems(in: playlist)
        return HStack(spacing: 10) {
            NavigationLink {
                PlaylistDetailView(playlist: playlist, service: service)
            } label: {
                HStack(spacing: 14) {
                    playlistArtwork(for: items)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(playlist.name)
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text(items.count == 1 ? "1 video" : "\(items.count) videos")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)

                        Text("Updated \(playlist.updatedAt.formatted(.relative(presentation: .named)))")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    renameText = playlist.name
                    playlistToRename = playlist
                } label: {
                    Label("Rename", systemImage: "pencil")
                }

                Button(role: .destructive) {
                    playlistToDelete = playlist
                } label: {
                    Label("Delete playlist", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 40, height: 44)
                    .background(Theme.surfaceRaised, in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("Options for \(playlist.name)")
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
        .padding(.horizontal, Theme.pagePadding)
    }

    private func playlistArtwork(for items: [PlaylistItem]) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accent.opacity(0.92), Color(red: 0.30, green: 0.02, blue: 0.03)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if let first = items.first,
               let urlString = first.thumbnailURLString,
               let url = URL(string: urlString) {
                RemoteImage(url: url)
                    .frame(width: 98, height: 66)
                    .clipped()
                    .overlay {
                        Color.black.opacity(0.42)
                    }
            }

            Image(systemName: "play.square.stack.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.94))
        }
        .frame(width: 98, height: 66)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        }
    }

    // MARK: - History

    private var historyContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 4) {
                if library.recentlyWatched.isEmpty {
                    EmptyStateView(
                        systemImage: "clock.arrow.circlepath",
                        title: "No watch history",
                        message: "Videos appear here after playback starts on the iPhone while the vehicle is parked. Opening details does not count as watched."
                    )
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                } else {
                    SectionHeader(
                        title: "Recently watched",
                        subtitle: library.recentlyWatched.count == 1 ? "1 video" : "\(library.recentlyWatched.count) videos"
                    )
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                    ForEach(library.recentlyWatched) { item in
                        historyRow(item)
                        Divider()
                            .overlay(Theme.separator)
                            .padding(.horizontal, Theme.pagePadding)
                    }
                }
            }
            .padding(.bottom, 30)
        }
    }

    private func historyRow(_ item: WatchHistoryItem) -> some View {
        let video = item.domainModel
        return HStack(alignment: .top, spacing: 6) {
            NavigationLink(value: video) {
                VideoRow(video: video)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    library.removeHistoryItem(item)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(video.title) from watch history")
        }
        .padding(.horizontal, Theme.pagePadding)
    }
}
