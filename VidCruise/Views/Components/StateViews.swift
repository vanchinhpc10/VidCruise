import SwiftUI

/// A rounded empty state with an optional call to action.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 76, height: 76)
                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }

            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .padding(.top, 4)
            }
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

/// A full-size error card with a retry action.
struct ErrorStateView: View {
    var title = "Something went wrong"
    let message: String
    var retryTitle = "Try again"
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.14))
                    .frame(width: 76, height: 76)
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.orange)
            }

            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onRetry) {
                Label(retryTitle, systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .padding(.top, 4)
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

/// An inline error banner that keeps existing content visible.
struct ErrorBanner: View {
    let message: String
    var retryTitle: String = "Retry"
    var onRetry: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.orange)
                .padding(.top, 2)

            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let onRetry {
                Button(retryTitle, action: onRetry)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color.orange.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.orange.opacity(0.22), lineWidth: 1)
        }
    }
}

/// Guides the person to add their own API key.
struct APIKeyRequiredView: View {
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.14))
                    .frame(width: 88, height: 88)
                Image(systemName: "key.horizontal.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            VStack(spacing: 8) {
                Text("Connect YouTube")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)

                Text("Add your own YouTube Data API v3 key to load trending videos, search, and channels. The key is stored in this iPhone's Keychain.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onOpenSettings) {
                Label("Open Settings", systemImage: "gearshape.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(PressableButtonStyle())

            Text("Favorites, playlists, and history work without a key.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
    }
}

/// A pulsing placeholder used for first-load and pagination states.
struct SkeletonBlock: View {
    var width: CGFloat?
    var height: CGFloat
    var cornerRadius: CGFloat = 12
    var pulse: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.white.opacity(pulse ? 0.13 : 0.07))
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

/// The Home skeleton shown while trending videos load for the first time.
struct HomeSkeletonView: View {
    @State private var pulse = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                SkeletonBlock(height: 232, cornerRadius: 26, pulse: pulse)
                    .padding(.horizontal, Theme.pagePadding)

                VStack(alignment: .leading, spacing: 14) {
                    SkeletonBlock(width: 160, height: 22, pulse: pulse)
                        .padding(.horizontal, Theme.pagePadding)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 9) {
                                    SkeletonBlock(width: 264, height: 149, cornerRadius: 18, pulse: pulse)
                                    SkeletonBlock(width: 220, height: 14, pulse: pulse)
                                    SkeletonBlock(width: 130, height: 11, pulse: pulse)
                                }
                            }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    SkeletonBlock(width: 190, height: 22, pulse: pulse)
                    SkeletonBlock(height: 74, cornerRadius: 18, pulse: pulse)
                }
                .padding(.horizontal, Theme.pagePadding)
            }
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .scrollDisabled(true)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .accessibilityLabel("Loading videos")
    }
}

/// A small footer spinner for paginated lists.
struct LoadingMoreView: View {
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(Theme.accent)
            Text("Loading more…")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }
}

/// A compact pill showing the vehicle-state gate.
struct VehicleStatusPill: View {
    let state: VehicleState

    private var title: String {
        switch state {
        case .parked: "Parked"
        case .driving: "Driving"
        case .unknown: "Checking motion"
        }
    }

    private var color: Color {
        switch state {
        case .parked: .green
        case .driving: Theme.accent
        case .unknown: .yellow
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.surface, in: Capsule())
        .overlay {
            Capsule()
                .stroke(Theme.separator, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Vehicle state: \(title)")
    }
}
