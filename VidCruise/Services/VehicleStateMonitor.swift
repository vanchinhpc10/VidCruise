import CoreMotion
import Foundation
import Observation

/// The only three states the safety gate uses.
///
/// `unknown` is deliberate: if the app cannot confirm that the vehicle is
/// parked, video playback stays locked.
enum VehicleState: String, Equatable, Sendable {
    case unknown
    case driving
    case parked
}

/// Motion permission as reported by Core Motion.
enum MotionPermissionState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
    case unavailable
}

/// A Sendable copy of a Core Motion activity update.
private struct MotionActivitySnapshot: Sendable {
    enum Confidence: Sendable {
        case low
        case medium
        case high
    }

    let stationary: Bool
    let walking: Bool
    let running: Bool
    let cycling: Bool
    let automotive: Bool
    let confidence: Confidence
}

/// Confirms that the vehicle is parked before the iPhone player can show video.
///
/// Inputs:
/// - Core Motion activity: stationary, non-automotive activity for a grace period.
/// - CarPlay's limited-UI signal: when the keyboard is limited, the vehicle is
///   treated as moving even if Core Motion briefly reports stationary.
///
/// The monitor fails closed. Low-confidence activity, missing permission, an
/// unavailable sensor, a stopped car in traffic, or CarPlay's limited UI all
/// keep the state away from `.parked`.
@MainActor
@Observable
final class VehicleStateMonitor {
    private(set) var state: VehicleState
    private(set) var permission: MotionPermissionState
    private(set) var isCarPlayConnected = false
    private(set) var isCarPlayKeyboardLimited = false
    private(set) var statusMessage = ""

    @ObservationIgnored private let manager = CMMotionActivityManager()
    @ObservationIgnored private let parkedConfirmationDelay: TimeInterval
    @ObservationIgnored private let debugOverride: VehicleState?
    @ObservationIgnored private var isMonitoring = false
    @ObservationIgnored private var latestActivity: MotionActivitySnapshot?
    @ObservationIgnored private var stationarySince: Date?
    @ObservationIgnored private var confirmTask: Task<Void, Never>?

    init(parkedConfirmationDelay: TimeInterval = 8) {
        self.parkedConfirmationDelay = parkedConfirmationDelay

        #if DEBUG
        let override = Self.launchArgumentOverride()
        #else
        let override: VehicleState? = nil
        #endif

        self.debugOverride = override
        self.permission = Self.currentPermission()
        self.state = override ?? .unknown
        updateStatusMessage()
    }

    /// Starts Core Motion updates. Safe to call more than once.
    func start() {
        if let debugOverride {
            state = debugOverride
            updateStatusMessage()
            return
        }

        permission = Self.currentPermission()
        switch permission {
        case .unavailable, .denied, .restricted:
            cancelConfirmation()
            state = .unknown
            updateStatusMessage()
            return
        case .authorized, .notDetermined:
            break
        }

        guard !isMonitoring else { return }
        isMonitoring = true

        manager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity else { return }
            let confidence: MotionActivitySnapshot.Confidence
            switch activity.confidence {
            case .low:
                confidence = .low
            case .medium:
                confidence = .medium
            case .high:
                confidence = .high
            @unknown default:
                confidence = .low
            }

            let snapshot = MotionActivitySnapshot(
                stationary: activity.stationary,
                walking: activity.walking,
                running: activity.running,
                cycling: activity.cycling,
                automotive: activity.automotive,
                confidence: confidence
            )

            Task { @MainActor [weak self] in
                self?.didReceive(snapshot)
            }
        }
    }

    /// Rechecks permission after the person returns from Settings.
    func refreshAfterReturningFromSettings() {
        if let debugOverride {
            state = debugOverride
            updateStatusMessage()
            return
        }

        let newPermission = Self.currentPermission()
        permission = newPermission

        switch newPermission {
        case .unavailable, .denied, .restricted:
            if isMonitoring {
                manager.stopActivityUpdates()
                isMonitoring = false
            }
            latestActivity = nil
            cancelConfirmation()
            state = .unknown
            updateStatusMessage()
        case .authorized, .notDetermined:
            if !isMonitoring {
                start()
            }
        }
    }

    /// CarPlay reports its own interface limits. A limited keyboard is a conservative driving signal.
    func updateCarPlay(connected: Bool, keyboardLimited: Bool) {
        isCarPlayConnected = connected
        isCarPlayKeyboardLimited = connected && keyboardLimited
        evaluate(at: Date())
    }

    // MARK: - Core Motion

    private func didReceive(_ snapshot: MotionActivitySnapshot) {
        permission = .authorized
        latestActivity = snapshot

        let isClearlyStationary = snapshot.stationary
            && !snapshot.automotive
            && snapshot.confidence != .low
            && !snapshot.walking
            && !snapshot.running
            && !snapshot.cycling

        if isClearlyStationary {
            if stationarySince == nil {
                stationarySince = Date()
            }
            scheduleConfirmation()
        } else {
            stationarySince = nil
            cancelConfirmation()
        }

        evaluate(at: Date())
    }

    private func scheduleConfirmation() {
        guard confirmTask == nil, let stationarySince else { return }
        let remaining = max(0.1, parkedConfirmationDelay - Date().timeIntervalSince(stationarySince))

        confirmTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.confirmTask = nil
            self?.evaluate(at: Date())
        }
    }

    private func cancelConfirmation() {
        confirmTask?.cancel()
        confirmTask = nil
    }

    private func evaluate(at now: Date) {
        if let debugOverride {
            state = debugOverride
            updateStatusMessage()
            return
        }

        // A limited keyboard in CarPlay means the vehicle is probably moving.
        // This check has priority over a brief stationary reading.
        if isCarPlayConnected && isCarPlayKeyboardLimited {
            stationarySince = nil
            cancelConfirmation()
            state = .driving
            updateStatusMessage()
            return
        }

        guard let activity = latestActivity else {
            state = .unknown
            updateStatusMessage()
            return
        }

        if activity.automotive || activity.walking || activity.running || activity.cycling {
            stationarySince = nil
            state = .driving
            updateStatusMessage()
            return
        }

        guard activity.stationary, activity.confidence != .low else {
            state = .unknown
            updateStatusMessage()
            return
        }

        if state == .parked {
            updateStatusMessage()
            return
        }

        if let stationarySince, now.timeIntervalSince(stationarySince) >= parkedConfirmationDelay {
            state = .parked
        } else {
            state = .unknown
        }
        updateStatusMessage()
    }

    private func updateStatusMessage() {
        if let debugOverride {
            switch debugOverride {
            case .parked:
                statusMessage = "Debug override: vehicle parked. Video playback is unlocked."
            case .driving:
                statusMessage = "Debug override: driving. Video playback is locked."
            case .unknown:
                statusMessage = "Debug override: vehicle state unknown. Video playback is locked."
            }
            return
        }

        switch state {
        case .parked:
            statusMessage = "Vehicle parked. Video playback is available."
        case .driving:
            statusMessage = "Video is paused while the vehicle may be moving. Only browsing stays available."
        case .unknown:
            switch permission {
            case .denied:
                statusMessage = "Motion access is off. Allow Motion & Fitness in Settings so the app can confirm that you are parked."
            case .restricted:
                statusMessage = "Motion access is restricted on this device, so video cannot be unlocked safely."
            case .unavailable:
                statusMessage = "This device cannot confirm that the vehicle is parked. Video playback stays locked."
            case .notDetermined:
                statusMessage = "Confirming that you are parked. Allow Motion & Fitness access when asked."
            case .authorized:
                statusMessage = "Confirming that you are parked. Keep the vehicle stationary for a few seconds."
            }
        }
    }

    private static func currentPermission() -> MotionPermissionState {
        guard CMMotionActivityManager.isActivityAvailable() else {
            return .unavailable
        }
        switch CMMotionActivityManager.authorizationStatus() {
        case .authorized:
            return .authorized
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .unavailable
        }
    }

    #if DEBUG
    /// Simulator-only testing hook: `-debugVehicleState parked|driving|unknown`.
    /// This argument is compiled out of Release builds.
    private static func launchArgumentOverride() -> VehicleState? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flagIndex = arguments.firstIndex(of: "-debugVehicleState"),
              arguments.indices.contains(flagIndex + 1) else {
            return nil
        }
        return VehicleState(rawValue: arguments[flagIndex + 1].lowercased())
    }
    #endif
}
