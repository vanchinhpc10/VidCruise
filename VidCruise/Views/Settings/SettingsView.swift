import SwiftUI

/// Settings for the YouTube API key, API setup guidance, and legal links.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var keyInput = ""
    @State private var isKeyVisible = false
    @FocusState private var isKeyFocused: Bool

    private var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.example.VidCruise"
    }

    private var appVersion: String {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(shortVersion) (\(build))"
    }

    private var canSave: Bool {
        !keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        connectionStatusCard
                        keyCard
                        setupCard
                        legalCard
                        aboutCard
                    }
                    .padding(Theme.pagePadding)
                    .padding(.bottom, 30)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Status

    private var statusColor: Color {
        settings.hasAPIKey ? .green : .orange
    }

    private var connectionStatusCard: some View {
        HStack(spacing: 13) {
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: settings.hasAPIKey ? "checkmark.shield.fill" : "key.slash.fill")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(statusColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(settings.hasAPIKey ? "YouTube API connected" : "No API key saved")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)

                Text(settings.hasAPIKey
                     ? "Requests use the key stored in this iPhone's Keychain."
                     : "Add a key to load videos, search, and channels.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
    }

    // MARK: - Key entry

    private var keyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YouTube Data API v3 key")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 9) {
                Group {
                    if isKeyVisible {
                        TextField("Paste API key", text: $keyInput)
                    } else {
                        SecureField("Paste API key", text: $keyInput)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isKeyFocused)
                .submitLabel(.done)
                .onSubmit {
                    saveKey()
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.separator, lineWidth: 1)
                }

                Button {
                    isKeyVisible.toggle()
                } label: {
                    Image(systemName: isKeyVisible ? "eye.slash.fill" : "eye.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 42, height: 42)
                        .background(Theme.surfaceRaised, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isKeyVisible ? "Hide API key" : "Show API key")
            }

            HStack(spacing: 10) {
                Button {
                    saveKey()
                } label: {
                    Label(settings.hasAPIKey ? "Replace key" : "Save in Keychain", systemImage: "key.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(canSave ? Theme.accent : Theme.accent.opacity(0.35), in: Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!canSave)

                if settings.hasAPIKey {
                    Button(role: .destructive) {
                        settings.removeAPIKey()
                        keyInput = ""
                        isKeyVisible = false
                        isKeyFocused = false
                    } label: {
                        Label("Remove", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 15)
                            .padding(.vertical, 12)
                            .foregroundStyle(.red)
                            .background(Color.red.opacity(0.10), in: Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }

            if let message = settings.statusMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(settings.isError ? .orange : .green)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("The key is stored in Keychain and is not synced, logged, or written to project files.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
    }

    private func saveKey() {
        guard canSave else { return }
        if settings.saveAPIKey(keyInput) {
            keyInput = ""
            isKeyVisible = false
            isKeyFocused = false
        }
    }

    // MARK: - Setup

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Get a YouTube Data API v3 key")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            stepRow(number: "1", text: "In Google Cloud Console, create or select a project. Enable YouTube Data API v3.")
            stepRow(number: "2", text: "Open Credentials and create an API key.")
            stepRow(number: "3", text: "Restrict the key to iOS apps, then add this bundle ID: \(bundleIdentifier).")
            stepRow(number: "4", text: "Paste the key above and save it. New keys and restrictions can take a few minutes to work.")

            if let url = URL(string: "https://console.cloud.google.com/apis/credentials") {
                Link(destination: url) {
                    Label("Open Google Cloud credentials", systemImage: "arrow.up.right.square")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.accent.opacity(0.12), in: Capsule())
                }
            }

            Text("YouTube Data API quotas apply. A search request costs 100 units; the default daily quota is 10,000 units.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    private func stepRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Theme.accent, in: Circle())
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Legal

    private var legalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YouTube API Services")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            Text("VidCruise uses YouTube API Services. By using this app, you agree to the YouTube Terms of Service.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            legalLink("YouTube Terms of Service", "https://www.youtube.com/t/terms")
            legalLink("Google Privacy Policy", "https://policies.google.com/privacy")
            legalLink("YouTube API Services Developer Policies", "https://developers.google.com/youtube/terms/developer-policies")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    @ViewBuilder
    private func legalLink(_ title: String, _ urlString: String) -> some View {
        if let url = URL(string: urlString) {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("About VidCruise")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            Text("Version \(appVersion)")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)

            Text("VidCruise is an independent client and is not affiliated with YouTube or Google.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Video playback uses the official YouTube embedded player. The app does not download, extract, or proxy streams. Video is available on iPhone only when the app confirms that the vehicle is parked.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("CarPlay browsing requires Apple to approve the CarPlay Video App entitlement. Without approval, the app does not appear in CarPlay. The CarPlay screen never plays video.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}
