import SwiftUI

@main
@MainActor
struct VidCruiseApp: App {
    private let dependencies: AppDependencies

    @State private var settings: AppSettings
    @State private var library: LibraryStore
    @State private var vehicle: VehicleStateMonitor

    init() {
        let dependencies = AppDependencies.shared
        self.dependencies = dependencies
        _settings = State(initialValue: dependencies.settings)
        _library = State(initialValue: dependencies.library)
        _vehicle = State(initialValue: dependencies.vehicle)
    }

    var body: some Scene {
        WindowGroup {
            RootView(service: dependencies.service)
                .environment(settings)
                .environment(library)
                .environment(vehicle)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
