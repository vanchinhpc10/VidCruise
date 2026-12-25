import SwiftUI

/// Visual tokens for the black, white, and YouTube-red interface.
enum Theme {
    static let background = Color.black
    static let surface = Color(red: 0.070, green: 0.070, blue: 0.082)
    static let surfaceRaised = Color(red: 0.110, green: 0.110, blue: 0.125)
    static let accent = Color(red: 1.0, green: 0.12, blue: 0.12)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.64)
    static let textTertiary = Color.white.opacity(0.42)
    static let separator = Color.white.opacity(0.08)

    static let pagePadding: CGFloat = 20
    static let cardRadius: CGFloat = 22
    static let posterRadius: CGFloat = 18
}

/// A subtle press animation for custom tappable cards and buttons.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

/// A title with an optional subtitle, used above home and search shelves.
struct SectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
