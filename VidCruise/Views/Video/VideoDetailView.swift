import SwiftUI
import UIKit

/// Video details with favorite, playlist, and parked-only playback controls.
struct VideoDetailView: View {
    let video: YouTubeVideo

    @Environment(LibraryStore.self) private var library
    @Environment(VehicleStateMonitor.self) private var vehicle

    @State private var isShowingPlayer = false
    @State private var isShowingAddToPlaylist = false
    @State private var isDescriptionExpanded = false

    private var isFavorite: Bool {
        library.isFavorite(video)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    thumbnail
                    titleBlock
                    actionRow
                    playbackCard
                    descriptionCard
                    legalFooter
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
        }
        .navigationTitle("Video")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fullScreenCover(isPresented: $isShowingPlayer) {
            PlayerView(video: video)
        }
        .sheet(isPresented: $isShowingAddToPlaylist) {
            AddToPlaylistSheet(video: video)
        }
        .onAppear {
            // This feeds CarPlay's "Recently Accessed" list. It does not mark the video as watched.
            library.recordAccess(video)
        }
    }

    // MARK: - Thumbnail

    private var thumbnail: some View {
        ZStack {
            RemoteImage(url: video.thumbnailURL)
                .frame(maxWidth: .infinity)
                .frame(height: 214)
                .clipped()

            LinearGradient(
                colors: [Color.black.opacity(0.04), Color.black.opacity(0.60)],
                startPoint: .top,
                endPoint: .bottom
            )

            if vehicle.state == .parked {
                Button {
                    isShowingPlayer = true
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(0.62))
                            .frame(width: 68, height: 68)
                        Circle()
                            .stroke(Color.white.opacity(0.75), lineWidth: 1.5)
                            .frame(width: 68, height: 68)
                        Image(systemName: "play.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)
                            .offset(x: 2)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Play \(video.title)")
            }
        }
        .frame(height: 214)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            if vehicle.state != .parked {
                Label("Parked playback only", systemImage: "lock.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.74), in: Capsule())
                    .padding(12)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let duration = video.durationText {
                Text(duration)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.80), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .padding(12)
            }
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(video.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            NavigationLink(value: video.channel) {
                HStack(spacing: 7) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.body)
                        .foregroundStyle(Theme.accent)
                    Text(video.channelTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open channel \(video.channelTitle)")

            HStack(spacing: 8) {
                if let publishedAt = video.publishedAt {
                    Text(publishedAt.formatted(.relative(presentation: .named)))
                    Text("•")
                }
                if let duration = video.durationText {
                    Text(duration)
                }
            }
            .font(.caption)
            .foregroundStyle(Theme.textTertiary)
        }
    }

    // MARK: - Actions

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    library.toggleFavorite(video)
                }
            } label: {
                Label(isFavorite ? "Favorited" : "Favorite", systemImage: isFavorite ? "heart.fill" : "heart")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .foregroundStyle(.white)
                    .background(isFavorite ? Theme.accent : Theme.surface, in: Capsule())
                    .overlay {
                        if !isFavorite {
                            Capsule()
                                .stroke(Theme.separator, lineWidth: 1)
                        }
                    }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")

            Button {
                isShowingAddToPlaylist = true
            } label: {
                Label("Add to playlist", systemImage: "text.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .foregroundStyle(.white)
                    .background(Theme.surface, in: Capsule())
                    .overlay {
                        Capsule()
                            .stroke(Theme.separator, lineWidth: 1)
                    }
            }
            .buttonStyle(PressableButtonStyle())
        }
    }

    // MARK: - Playback gate

    private var playbackCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(stateColor.opacity(0.16))
                        .frame(width: 46, height: 46)
                    Image(systemName: stateIcon)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(stateColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(playbackTitle)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(vehicle.statusMessage)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if vehicle.state == .parked {
                Button {
                    isShowingPlayer = true
                } label: {
                    Label("Play video", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.white)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityHint("Opens the full-screen player. Playback stops if the vehicle starts moving.")
            } else {
                if vehicle.permission == .denied,
                   let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    Link(destination: settingsURL) {
                        Label("Open iOS Settings", systemImage: "gearshape")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Theme.accent.opacity(0.12), in: Capsule())
                    }
                }

                Text("Browse, save favorites, and manage playlists while video stays locked. Video is available on this iPhone after the app confirms that the vehicle is parked. Apple CarPlay remains browse-only.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(stateColor.opacity(0.24), lineWidth: 1)
        }
    }

    private var playbackTitle: String {
        switch vehicle.state {
        case .parked: "Ready to watch"
        case .driving: "Video locked while driving"
        case .unknown: "Checking that you are parked"
        }
    }

    private var stateColor: Color {
        switch vehicle.state {
        case .parked: .green
        case .driving: Theme.accent
        case .unknown: .yellow
        }
    }

    private var stateIcon: String {
        switch vehicle.state {
        case .parked: "play.circle.fill"
        case .driving: "lock.fill"
        case .unknown: "hourglass"
        }
    }

    // MARK: - Description and links

    private var descriptionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About this video")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            if video.descriptionText.isEmpty {
                Text("No description was provided for this video.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Text(video.descriptionText)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(isDescriptionExpanded ? nil : 4)
                    .fixedSize(horizontal: false, vertical: true)

                if video.descriptionText.count > 180 {
                    Button(isDescriptionExpanded ? "Show less" : "Show more") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isDescriptionExpanded.toggle()
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                }
            }

            if let watchURL = video.watchURL {
                Divider()
                    .overlay(Theme.separator)

                Link(destination: watchURL) {
                    HStack {
                        Label("Open on YouTube", systemImage: "arrow.up.right.square")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    private var legalFooter: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Playback uses YouTube's official embedded player. VidCruise does not download, extract, or proxy YouTube video streams.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 14) {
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
        .padding(.horizontal, 4)
    }
}
