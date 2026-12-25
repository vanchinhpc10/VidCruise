import SwiftUI

/// The root iPhone experience: Home, Search, and Library tabs.
struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var library
    @Environment(VehicleStateMonitor.self) private var vehicle
    @Environment(\.scenePhase) private var scenePhase

    let service: any YouTubeService

    var body: some View {
        TabView {
            HomeView(service: service, library: library)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }

            SearchView(service: service)
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }

            LibraryView(service: service)
                .tabItem {
                    Label("Library", systemImage: "books.vertical.fill")
                }
        }
        .tint(Theme.accent)
        .toolbarBackground(Theme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(Theme.background.ignoresSafeArea())
        .task {
            vehicle.start()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                vehicle.refreshAfterReturningFromSettings()
                settings.refreshAPIKeyStatus()
            }
        }
        .alert("Local storage problem", isPresented: storageErrorBinding) {
            Button("OK", role: .cancel) {
                library.errorMessage = nil
            }
        } message: {
            Text(library.errorMessage ?? "")
        }
    }

    private var storageErrorBinding: Binding<Bool> {
        Binding(
            get: { library.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    library.errorMessage = nil
                }
            }
        )
    }
}
