import SwiftUI

/// Adds or removes one video from local playlists and creates new playlists.
struct AddToPlaylistSheet: View {
    let video: YouTubeVideo

    @Environment(LibraryStore.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var newPlaylistName = ""
    @FocusState private var isNameFocused: Bool

    private var trimmedName: String {
        newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var playlists: [SavedPlaylist] {
        _ = library.revision
        return library.playlists
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        newPlaylistCard

                        if playlists.isEmpty {
                            EmptyStateView(
                                systemImage: "list.bullet.rectangle",
                                title: "No playlists yet",
                                message: "Create one above to save this video."
                            )
                        } else {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(
                                    title: "Your playlists",
                                    subtitle: "Tap a playlist to add or remove this video."
                                )

                                ForEach(playlists) { playlist in
                                    playlistRow(playlist)
                                }
                            }
                        }
                    }
                    .padding(Theme.pagePadding)
                    .padding(.bottom, 26)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Add to playlist")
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private var newPlaylistCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("New playlist")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 10) {
                TextField("Playlist name", text: $newPlaylistName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($isNameFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        createAndAdd()
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 12)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Theme.separator, lineWidth: 1)
                    }
                    .onChange(of: newPlaylistName) { _, newValue in
                        if newValue.count > 60 {
                            newPlaylistName = String(newValue.prefix(60))
                        }
                    }

                Button {
                    createAndAdd()
                } label: {
                    Text("Create")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 12)
                        .background(
                            trimmedName.isEmpty ? Theme.accent.opacity(0.35) : Theme.accent,
                            in: Capsule()
                        )
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(trimmedName.isEmpty)
            }

            Text("This playlist is local to VidCruise. It is not added to your YouTube account.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        }
    }

    private func playlistRow(_ playlist: SavedPlaylist) -> some View {
        let contains = library.contains(video, in: playlist)
        let count = playlist.items.count
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                if contains {
                    library.remove(video, from: playlist)
                } else {
                    library.add(video, to: playlist)
                }
            }
        } label: {
            HStack(spacing: 13) {
                Image(systemName: contains ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(contains ? Theme.accent : Theme.textSecondary)

                VStack(alignment: .leading, spacing: 3) {
                    Text(playlist.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(count == 1 ? "1 video" : "\(count) videos")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(contains ? Theme.accent.opacity(0.40) : Theme.separator, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(contains ? "Remove from" : "Add to") \(playlist.name)")
    }

    private func createAndAdd() {
        let name = trimmedName
        guard !name.isEmpty else { return }

        // Reuse an existing playlist with the same name instead of creating a duplicate.
        if let existing = library.playlists.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            library.add(video, to: existing)
        } else if let created = library.createPlaylist(named: name) {
            library.add(video, to: created)
        }

        newPlaylistName = ""
        isNameFocused = false
    }
}
