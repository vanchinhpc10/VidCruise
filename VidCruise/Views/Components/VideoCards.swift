import SwiftUI

/// A large 16:9 card for the featured trending video on Home.
struct HeroVideoCard: View {
    let video: YouTubeVideo

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: video.thumbnailURL)
                .frame(maxWidth: .infinity)
                .frame(height: 232)
                .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.35), .black.opacity(0.94)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("TRENDING NOW")
                        .font(.caption2.weight(.heavy))
                        .tracking(1.1)
                }
                .foregroundStyle(Theme.accent)

                Text(video.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 7) {
                    Text(video.channelTitle)
                        .lineLimit(1)
                    if let duration = video.durationText {
                        Text("•")
                        Text(duration)
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.76))
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 232)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(video.title), \(video.channelTitle)\(video.durationText.map { ", \($0)" } ?? "")")
    }
}

/// A fixed-width poster card for horizontal shelves.
struct VideoPosterCard: View {
    let video: YouTubeVideo
    var width: CGFloat = 264

    private var imageHeight: CGFloat {
        width * 9.0 / 16.0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .bottomTrailing) {
                RemoteImage(url: video.thumbnailURL)
                    .frame(width: width, height: imageHeight)
                    .clipped()

                if let duration = video.durationText {
                    Text(duration)
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.80), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(8)
                }
            }
            .frame(width: width, height: imageHeight)
            .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            }

            Text(video.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(video.channelTitle)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(video.title), \(video.channelTitle)\(video.durationText.map { ", \($0)" } ?? "")")
    }
}

/// A horizontal row for vertical lists such as search, favorites, and playlists.
struct VideoRow: View {
    let video: YouTubeVideo

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            ZStack(alignment: .bottomTrailing) {
                RemoteImage(url: video.thumbnailURL)
                    .frame(width: 142, height: 80)
                    .clipped()

                if let duration = video.durationText {
                    Text(duration)
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .padding(5)
                }
            }
            .frame(width: 142, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Text(video.channelTitle)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)

                if let publishedAt = video.publishedAt {
                    Text(publishedAt.formatted(.relative(presentation: .named)))
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(video.title), \(video.channelTitle)\(video.durationText.map { ", \($0)" } ?? "")")
    }
}

/// A channel avatar used in the Home favorites shelf.
struct ChannelAvatarCard: View {
    let channel: YouTubeChannel

    var body: some View {
        VStack(spacing: 10) {
            RemoteImage(url: channel.thumbnailURL)
                .frame(width: 74, height: 74)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(Theme.accent.opacity(0.85), lineWidth: 2)
                }
                .padding(3)
                .background(Color.white.opacity(0.04), in: Circle())

            Text(channel.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 98)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Channel: \(channel.title)")
    }
}

/// A channel row used in search results and channel lists.
struct ChannelRow: View {
    let channel: YouTubeChannel

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            RemoteImage(url: channel.thumbnailURL)
                .frame(width: 62, height: 62)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(channel.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                Text("Channel")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                if !channel.descriptionText.isEmpty {
                    Text(channel.descriptionText)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Channel: \(channel.title)")
    }
}
