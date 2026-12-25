import Foundation
import SwiftData

/// Shared object graph for the iPhone scene and the CarPlay scene.
///
/// CarPlay can launch the app without an iPhone window, so both scenes read
/// the same SwiftData store and settings from this container.
@MainActor
final class AppDependencies {
    static let shared = AppDependencies()

    let keychain: KeychainStore
    let service: any YouTubeService
    let container: ModelContainer
    let library: LibraryStore
    let settings: AppSettings
    let vehicle: VehicleStateMonitor

    private init() {
        let keychain = KeychainStore.youtubeAPIKey
        let persistence = PersistenceController.makeContainer()

        self.keychain = keychain
        self.service = YouTubeAPIClient(apiKeyProvider: keychain)
        self.container = persistence.container
        self.library = LibraryStore(context: persistence.container.mainContext, isTemporary: persistence.isTemporary)
        self.settings = AppSettings(keychain: keychain)
        self.vehicle = VehicleStateMonitor()
    }
}
