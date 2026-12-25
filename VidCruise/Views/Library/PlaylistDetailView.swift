import SwiftUI

/// Shows one local playlist. Swipe to remove, use Edit to reorder.
struct PlaylistDetailView: View {
    let playlist: SavedPlaylist
    @Environment(LibraryStore.self) private var library

    private let service: any YouTubeService

    init(playlist: SavedPlaylist, service: any YouTubeService) {
        self.playlist = playlist
        self.service = service
    }

    private var items: [PlaylistItem] {
        // Reading `revision` makes the view update after every LibraryStore save.
        _ = library.revision
        return library.sortedItems(in: playlist)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if items.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "play.rectangle.on.rectangle",
                        title: "This playlist is empty",
                        message: "Open a video, tap Add to playlist, and choose “\(playlist.name)”."
                    )
                    .padding(Theme.pagePadding)
                    .padding(.top, 20)
                }
            } else {
                List {
                    Section {
                        ForEach(items, id: \.itemID) { item in
                            NavigationLink(value: item.domainModel) {
                                VideoRow(video: item.domainModel)
                            }
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 8, leading: Theme.pagePadding, bottom: 8, trailing: Theme.pagePadding))
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    library.remove(item.domainModel, from: playlist)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                        }
                        .onDelete { offsets in
                            library.deleteItems(from: playlist, at: offsets)
                        }
                        .onMove { source, destination in
                            library.moveItems(in: playlist, from: source, to: destination)
                        }
                    } header: {
                        Text("\(items.count) \(items.count == 1 ? "video" : "videos") • Drag to reorder, swipe to remove")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .textCase(nil)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 10)
            }
        }
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            if !items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
        }
    }
}
