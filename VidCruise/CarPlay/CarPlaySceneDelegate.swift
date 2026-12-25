import CarPlay
import UIKit

/// Entry point for the CarPlay scene.
///
/// The CarPlay scene uses only supported templates. It never starts video
/// playback and never creates a CPNowPlayingTemplate. Selecting a video shows
/// an alert that directs the person to the iPhone.
@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var coordinator: CarPlayCoordinator?
    private var sessionConfiguration: CPSessionConfiguration?
    private var sessionDelegate: CarPlaySessionDelegate?

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        let dependencies = AppDependencies.shared
        let vehicle = dependencies.vehicle

        let coordinator = CarPlayCoordinator(
            interfaceController: interfaceController,
            library: dependencies.library,
            service: dependencies.service
        )
        self.interfaceController = interfaceController
        self.coordinator = coordinator

        let sessionDelegate = CarPlaySessionDelegate { [weak coordinator, weak vehicle] limitedInterfaces in
            let keyboardLimited = limitedInterfaces.contains(.keyboard)
            vehicle?.updateCarPlay(connected: true, keyboardLimited: keyboardLimited)
            coordinator?.setKeyboardLimited(keyboardLimited)
        }
        self.sessionDelegate = sessionDelegate

        let session = CPSessionConfiguration(delegate: sessionDelegate)
        self.sessionConfiguration = session

        let keyboardLimited = session.limitedUserInterfaces.contains(.keyboard)
        vehicle.updateCarPlay(connected: true, keyboardLimited: keyboardLimited)
        coordinator.setKeyboardLimited(keyboardLimited)

        // Install the root template before this method returns.
        interfaceController.setRootTemplate(
            coordinator.makeRootTemplate(),
            animated: false,
            completion: nil
        )
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        coordinator?.shutdown()
        coordinator = nil
        interfaceController = nil
        sessionConfiguration = nil
        sessionDelegate = nil
        AppDependencies.shared.vehicle.updateCarPlay(connected: false, keyboardLimited: false)
    }
}

/// Receives changes to the vehicle's CarPlay interface limits.
@MainActor
final class CarPlaySessionDelegate: NSObject, CPSessionConfigurationDelegate {
    private let onChange: @MainActor (CPLimitableUserInterface) -> Void

    init(onChange: @escaping @MainActor (CPLimitableUserInterface) -> Void) {
        self.onChange = onChange
        super.init()
    }

    func sessionConfiguration(
        _ sessionConfiguration: CPSessionConfiguration,
        limitedUserInterfacesChanged limitedUserInterfaces: CPLimitableUserInterface
    ) {
        onChange(limitedUserInterfaces)
    }
}
