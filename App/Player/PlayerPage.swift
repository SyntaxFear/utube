import CryptoKit
import UIKit
import WebKit

/// The hidden web page that holds YouTube's video player. The app only ever shows its picture.
@MainActor
class PlayerPage: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    let webView: WKWebView
    var received: ([String: Any]) -> Void = { _ in }
    var isReady = false
    /// The page could not be opened, for example without internet. It is opened again when needed.
    var hasFailed = false
    private var waiting: [String] = []
    /// The page asked for last. Until it has arrived, an older one may still be talking.
    private var newest: WKNavigation?
    private var hasArrived = false
    private var awakeUntil = Date.distantPast
    private var knock: Task<Void, Never>?
    /// A page outside any window counts as hidden, and YouTube loads no video there. The app has no window of its own
    /// when iOS starts it only for a button.
    private lazy var hiddenPlace: UIWindow = {
        let window = UIWindow(frame: webView.frame)
        window.isUserInteractionEnabled = false
        window.windowLevel = .init(-1000)
        window.isHidden = false
        return window
    }()

    /// Without this suffix YouTube treats the app as an unsupported browser.
    static var browserName: String { "Version/\(UIDevice.current.systemVersion) Mobile/15E148 Safari/604.1" }

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.applicationNameForUserAgent = Self.browserName
        for name in ["adblock", "background", "player"] {
            let source = try! String(contentsOf: Self.file(name, "js"), encoding: .utf8)
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        TestSupport.configure(config)
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 440, height: 248), configuration: config)
        super.init()
        config.userContentController.add(self, name: "player")
        webView.navigationDelegate = self
        webView.isUserInteractionEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.isScrollEnabled = false
    }

    /// Loads the page and leaves its player waiting, silent.
    func warmUp(with id: String) {
        Task {
            if let rules = try? await adRules() { webView.configuration.userContentController.add(rules) }
            open(id)
        }
    }

    func open(_ id: String) {
        // The old page lives on until the new one arrives, or for good without internet. It must stay quiet.
        tellPage("window.quietPlayer?.stop()")
        isReady = false
        hasFailed = false
        hasArrived = false
        let site = TestSupport.listsAreOffline ? "m.youtube.invalid" : "m.youtube.com"
        newest = webView.load(URLRequest(url: URL(string: "https://\(site)/watch?v=\(id)")!))
    }

    /// Empties the page. It is opened again when a video is wanted.
    func letGo() {
        waiting = []
        isReady = false
        hasFailed = true
        hasArrived = false
        newest = nil
        webView.loadHTMLString("", baseURL: nil)
    }

    /// Captions and qualities of the current video.
    func options() async -> Any? { try? await webView.evaluateJavaScript("quietPlayer.options()") }
    func run(_ code: String) {
        guard isReady else { waiting.append(code); return }
        webView.evaluateJavaScript(code) { _, problem in
            if let problem { NSLog("UTube: player said \(problem)") }
        }
    }

    /// Forgets commands for a video that is no longer wanted.
    func dropWaiting() { waiting = [] }

    /// In an app that is not on screen, iOS lets this page sleep until a video is heard, so a video that still has to
    /// load never came that far. A question that takes long to answer keeps the page awake meanwhile.
    func stayAwake() {
        awakeUntil = Date().addingTimeInterval(45)
        if webView.window == nil { hiddenPlace.addSubview(webView) }
        holdAwake()
    }
    /// Runs this once the page is awake again. WebKit doesn't wake it at the first question when it still thinks that
    /// this app is about to sleep, so it is asked until it answers: 0.1 s instead of 3 s on an iPhone.
    func wakeUp(then run: @escaping () -> Void) {
        stayAwake()
        knock?.cancel()
        knock = Task {
            let start = Date()
            var answered = false
            for _ in 0..<60 where !answered && !Task.isCancelled {
                holdAwake()
                webView.evaluateJavaScript("1") { _, _ in answered = true }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !Task.isCancelled else { return }
            Timings.note("the page \(answered ? "answered" : "did not answer") after \(Timings.milliseconds(since: start)) ms")
            run()
        }
    }
    private func holdAwake() {
        let left = awakeUntil.timeIntervalSinceNow
        guard left > 0 else { return }
        webView.callAsyncJavaScript("await new Promise((done) => setTimeout(done, \(Int(left * 1000))))", in: nil, in: .page) { _ in }
    }

    /// Not held back until the player is ready, because these are about the page itself.
    func tellPage(_ code: String) { webView.evaluateJavaScript(code) }

    func userContentController(_ content: WKUserContentController, didReceive message: WKScriptMessage) {
        guard hasArrived, var body = message.body as? [String: Any] else { return }
        if body["ready"] != nil {
            if isReady { body["again"] = true } // The page loaded itself again.
            isReady = true
            waiting.forEach(run)
            waiting = []
        }
        received(body)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if navigation === newest { hasArrived = true }
        holdAwake() // A new page forgets the question.
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        hasFailed = true
        received(["offline": isNoInternet(error) ? "It starts by itself when you are back online." : plainWords(error)])
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isReady = false
        hasFailed = true
        received(["crashed": true])
    }

    private static func file(_ name: String, _ ext: String) -> URL {
        Bundle.main.url(forResource: name, withExtension: ext)!
    }

    /// Prepared ad rules are kept between launches, so only a changed file is prepared again.
    private func adRules() async throws -> WKContentRuleList? {
        let rules = try String(contentsOf: Self.file("ad-rules", "json"), encoding: .utf8)
        guard let store = WKContentRuleListStore.default() else { return nil }
        let name = "ads-" + SHA256.hash(data: Data(rules.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
        if let ready = try? await store.contentRuleList(forIdentifier: name) { return ready }
        for old in await store.availableIdentifiers() ?? [] { try? await store.removeContentRuleList(forIdentifier: old) }
        return try await store.compileContentRuleList(forIdentifier: name, encodedContentRuleList: rules)
    }
}
