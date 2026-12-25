import Foundation
import Observation
import WebKit

/// The state shown around the official YouTube embedded player.
enum PlayerState: Equatable, Sendable {
    case loading
    case ready
    case playing
    case paused
    case buffering
    case ended
    case failed(String)

    var statusText: String {
        switch self {
        case .loading: "Loading player…"
        case .ready: "Ready to play"
        case .playing: "Playing"
        case .paused: "Paused"
        case .buffering: "Buffering…"
        case .ended: "Video ended"
        case .failed(let message): message
        }
    }

    var failureMessage: String? {
        if case .failed(let message) = self {
            return message
        }
        return nil
    }
}

/// Events sent from the bundled player HTML to Swift.
enum PlayerScriptEvent: Sendable {
    case ready
    case state(Int)
    case error(Int)
    case loadFailed
}

/// Main-actor bridge between the SwiftUI player screen and its WKWebView.
///
/// All playback happens inside YouTube's official IFrame player. This type only
/// sends play, pause, stop, and replay commands and observes player state.
@MainActor
@Observable
final class YouTubePlayerBridge {
    @ObservationIgnored weak var webView: WKWebView?

    private(set) var state: PlayerState = .loading

    var isPlaying: Bool {
        state == .playing
    }

    var canAttemptPlayback: Bool {
        switch state {
        case .ready, .playing, .paused, .buffering, .ended:
            true
        case .loading, .failed:
            false
        }
    }

    var controlTitle: String {
        switch state {
        case .playing, .buffering:
            "Pause"
        case .ended:
            "Replay"
        default:
            "Play"
        }
    }

    var controlIcon: String {
        switch state {
        case .playing, .buffering:
            "pause.fill"
        case .ended:
            "arrow.counterclockwise"
        default:
            "play.fill"
        }
    }

    func attach(_ webView: WKWebView) {
        self.webView = webView
    }

    func prepareForReload() {
        state = .loading
        webView = nil
    }

    func handle(_ event: PlayerScriptEvent) {
        switch event {
        case .ready:
            if case .failed = state { return }
            state = .ready
        case .state(let value):
            switch value {
            case 0:
                state = .ended
            case 1:
                state = .playing
            case 2:
                state = .paused
            case 3:
                state = .buffering
            case 5:
                if case .failed = state { return }
                state = .ready
            default:
                break
            }
        case .error(let code):
            state = .failed(Self.message(forErrorCode: code))
        case .loadFailed:
            state = .failed("The player could not load. Check your connection and try again.")
        }
    }

    func togglePlayback() {
        switch state {
        case .playing, .buffering:
            pause()
        case .ended:
            replay()
        case .ready, .paused:
            play()
        case .loading, .failed:
            break
        }
    }

    func play() {
        evaluate("window.vidCruisePlayer && window.vidCruisePlayer.play();")
    }

    func pause() {
        evaluate("window.vidCruisePlayer && window.vidCruisePlayer.pause();")
    }

    func stop() {
        evaluate("window.vidCruisePlayer && window.vidCruisePlayer.stop();")
    }

    func replay() {
        evaluate("window.vidCruisePlayer && window.vidCruisePlayer.replay();")
    }

    private func evaluate(_ script: String) {
        guard let webView else { return }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private static func message(forErrorCode code: Int) -> String {
        switch code {
        case -1:
            "The YouTube player could not connect. Check your connection and try again."
        case 2:
            "YouTube rejected this video request."
        case 5:
            "This video cannot play in the embedded HTML5 player."
        case 100:
            "This video is unavailable. It may be private or removed."
        case 101, 150:
            "The owner does not allow this video to play outside YouTube. Open it on YouTube instead."
        case 153:
            "YouTube could not identify the app. Check your connection and try again."
        default:
            "YouTube could not play this video."
        }
    }
}
