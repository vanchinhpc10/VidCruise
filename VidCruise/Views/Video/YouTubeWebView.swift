import SwiftUI
import WebKit

/// Hosts the official YouTube IFrame player in a WKWebView.
///
/// The player HTML is bundled with the app and loaded with a base URL equal to
/// `https://<bundle-id>` so YouTube receives the required Referer header.
struct YouTubeWebView: UIViewRepresentable {
    let videoID: String
    let bridge: YouTubePlayerBridge

    func makeCoordinator() -> Coordinator {
        Coordinator(videoID: videoID, bridge: bridge)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: Coordinator.messageHandlerName)
        configuration.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false
        webView.accessibilityLabel = "YouTube video player"

        bridge.attach(webView)
        context.coordinator.loadPlayer(in: webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // The video ID is fixed for the lifetime of this representable.
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.messageHandlerName)
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        nonisolated static let messageHandlerName = "youtubePlayer"

        private let videoID: String
        private let origin: String
        private weak var bridge: YouTubePlayerBridge?

        init(videoID: String, bridge: YouTubePlayerBridge) {
            self.videoID = videoID.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
            let bundleID = (Bundle.main.bundleIdentifier ?? "com.example.vidcruise").lowercased()
            self.origin = "https://\(bundleID)"
            self.bridge = bridge
            super.init()
        }

        func loadPlayer(in webView: WKWebView) {
            guard let baseURL = URL(string: origin), !videoID.isEmpty else {
                bridge?.handle(.loadFailed)
                return
            }

            let template = Self.playerTemplate()
            guard let template else {
                webView.loadHTMLString("<html><body style=\"background:#000\"></body></html>", baseURL: baseURL)
                bridge?.handle(.loadFailed)
                return
            }

            let html = template
                .replacingOccurrences(of: "__VIDEO_ID__", with: videoID)
                .replacingOccurrences(of: "__ORIGIN__", with: origin)

            webView.loadHTMLString(html, baseURL: baseURL)
        }

        private static func playerTemplate() -> String? {
            if let url = Bundle.main.url(forResource: "YouTubePlayer", withExtension: "html"),
               let html = try? String(contentsOf: url, encoding: .utf8) {
                return html
            }
            if let url = Bundle.main.url(forResource: "YouTubePlayer", withExtension: "html", subdirectory: "Resources"),
               let html = try? String(contentsOf: url, encoding: .utf8) {
                return html
            }
            return nil
        }

        // MARK: - WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == Self.messageHandlerName,
                  let body = message.body as? [String: Any],
                  let event = body["event"] as? String else {
                return
            }

            let value = body["value"] as? Int
            switch event {
            case "ready":
                bridge?.handle(.ready)
            case "state":
                guard let value else { return }
                bridge?.handle(.state(value))
            case "error":
                bridge?.handle(.error(value ?? -1))
            default:
                break
            }
        }

        // MARK: - WKNavigationDelegate

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }

            let scheme = url.scheme?.lowercased() ?? ""

            if navigationAction.targetFrame?.isMainFrame == true {
                // The top-level document is our bundled HTML. Do not let a tap on a
                // YouTube logo or title navigate the web view away from the player.
                let host = url.host?.lowercased()
                let isLocalDocument = scheme == "about" || host == URL(string: origin)?.host?.lowercased()
                decisionHandler(isLocalDocument ? .allow : .cancel)
                return
            }

            // The YouTube iframe needs HTTPS resources. Block custom app schemes here.
            let allowedSchemes: Set<String> = ["https", "http", "about", "blob", "data"]
            decisionHandler(allowedSchemes.contains(scheme) ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            reportLoadFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            reportLoadFailure(error)
        }

        private func reportLoadFailure(_ error: Error) {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                return
            }
            bridge?.handle(.loadFailed)
        }
    }
}
