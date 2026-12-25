import SwiftUI

/// Full-screen iPhone player. It exists only while the vehicle is parked.
///
/// The view observes the vehicle state and the scene phase. If either stops
/// allowing video, it stops YouTube playback and dismisses itself immediately.
/// No SwiftUI element is drawn over the player; controls sit below the player.
struct PlayerView: View {
    let video: YouTubeVideo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(VehicleStateMonitor.self) private var vehicle
    @Environment(LibraryStore.self) private var library

    @State private var bridge = YouTubePlayerBridge()
    @State private var reloadToken = 0
    @State private var didRecordPlayback = false

    private var isPlaybackAllowed: Bool {
        vehicle.state == .parked && scenePhase == .active
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if isPlaybackAllowed {
                allowedContent
            } else {
                lockedContent
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: vehicle.state) { _, newState in
            if newState != .parked {
                stopAndDismiss()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                bridge.stop()
            }
        }
        .onChange(of: bridge.state) { _, newState in
            if newState == .playing, isPlaybackAllowed, !didRecordPlayback {
                didRecordPlayback = true
                library.recordPlaybackStarted(video)
            }
        }
    }

    // MARK: - Allowed: parked and active

    private var allowedContent: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    playerArea

                    HStack(spacing: 10) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)
                        Text(bridge.state.statusText)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 20)
                    .accessibilityElement(children: .combine)

                    controls
                        .padding(.horizontal, 20)

                    infoCard
                        .padding(.horizontal, 20)
                }
                .padding(.bottom, 36)
            }
        }
    }

    private var header: some View {
        HStack {
            Button {
                stopAndDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .accessibilityLabel("Close player")

            Spacer()

            Text("Now Playing")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var playerArea: some View {
        // The WKWebView keeps its native 16:9 rectangle. Do not clip it or draw over it:
        // YouTube's embedded player rules prohibit overlays on any part of the player.
        YouTubeWebView(videoID: video.id, bridge: bridge)
            .id(reloadToken)
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(Color.black)
            .accessibilityLabel("YouTube player for \(video.title)")
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let failureMessage = bridge.state.failureMessage {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Playback problem", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                    Text(failureMessage)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        Button {
                            reloadPlayer()
                        } label: {
                            Label("Reload player", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        if let watchURL = video.watchURL {
                            Link(destination: watchURL) {
                                Label("Open on YouTube", systemImage: "arrow.up.right.square")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Theme.accent.opacity(0.18), in: Capsule())
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                HStack(spacing: 12) {
                    Button {
                        bridge.togglePlayback()
                    } label: {
                        Label(bridge.controlTitle, systemImage: bridge.controlIcon)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .foregroundStyle(.white)
                            .background(
                                bridge.canAttemptPlayback ? Theme.accent : Theme.accent.opacity(0.35),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!bridge.canAttemptPlayback)
                    .accessibilityHint("Controls playback in the official YouTube player.")

                    if let watchURL = video.watchURL {
                        Link(destination: watchURL) {
                            Image(systemName: "arrow.up.right.square")
                                .font(.headline)
                                .frame(width: 50, height: 50)
                                .foregroundStyle(.white)
                                .background(Color.white.opacity(0.10), in: Circle())
                        }
                        .accessibilityLabel("Open video on YouTube")
                    }
                }

                Text("Playback uses YouTube's official embedded player. Its own controls, captions, and full-screen button stay visible.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(video.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text(video.channelTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)

                if let duration = video.durationText {
                    Text("•")
                        .foregroundStyle(Theme.textTertiary)
                    Text(duration)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            if !video.descriptionText.isEmpty {
                Text(video.descriptionText)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    private var statusColor: Color {
        switch bridge.state {
        case .playing:
            Theme.accent
        case .failed:
            .orange
        case .buffering, .loading:
            .yellow
        case .ready, .paused, .ended:
            Color.white.opacity(0.45)
        }
    }

    // MARK: - Locked

    private var lockedContent: some View {
        VStack(spacing: 22) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 104, height: 104)
                Image(systemName: vehicle.state == .parked ? "pause.fill" : "lock.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 10) {
                Text(vehicle.state == .parked ? "Player paused" : "Video locked")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)

                Text(vehicle.state == .parked
                     ? "Return to the app to continue. Video pauses when the app is not active."
                     : "Video stops when the vehicle may be moving. Playback returns after the app confirms that the vehicle is parked.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 28)
            }

            Button {
                stopAndDismiss()
            } label: {
                Text("Back to video details")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .foregroundStyle(.white)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func stopAndDismiss() {
        bridge.stop()
        dismiss()
    }

    private func reloadPlayer() {
        bridge.stop()
        bridge.prepareForReload()
        didRecordPlayback = false
        reloadToken += 1
    }
}
