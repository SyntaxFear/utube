import UIKit
import WebKit

/// One full-screen web view that shows YouTube and nothing else.
final class YouTubeViewController: UIViewController {
    private static let home = URL(string: "https://m.youtube.com/")!

    private let webView: WKWebView
    private let launchCover = LaunchCover()
    private var stillPicture: UIView?
    private var topEdge: NSLayoutConstraint?
    private var headerColor = UIColor.systemBackground
    private var headerIsDark = false
    private var isWatching = false
    private var isFullScreen = false

    // Like the YouTube app: only videos turn sideways.
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { isWatching ? .allButUpsideDown : .portrait }
    override var prefersStatusBarHidden: Bool { isFullScreen }
    override var prefersHomeIndicatorAutoHidden: Bool { isFullScreen }
    override var preferredStatusBarStyle: UIStatusBarStyle {
        launchCover.superview != nil ? .default : headerIsDark ? .lightContent : .darkContent
    }

    init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // Without this suffix YouTube treats the app as an unsupported browser.
        let version = UIDevice.current.systemVersion
        config.applicationNameForUserAgent = "Version/\(version) Mobile/15E148 Safari/604.1"
        for name in ["adblock", "background", "page"] where !TestSupport.isOff(name) {
            config.userContentController.addUserScript(Self.script(named: name))
        }
        SmoothPages.enable(on: config.preferences)
        TestSupport.configure(config)
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(nibName: nil, bundle: nil)
        config.userContentController.add(PageMessages(self), name: "page")
        Task { await start() }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.underPageBackgroundColor = .systemBackground
        webView.translatesAutoresizingMaskIntoConstraints = false
        putPageOnScreen()
        launchCover.cover(view)

        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.retry() }, for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        let events: [(Notification.Name, Selector)] = [
            (UIScene.willDeactivateNotification, #selector(startedLeaving)),
            (UIScene.didEnterBackgroundNotification, #selector(movedToBackground)),
            (UIScene.didActivateNotification, #selector(cameBack)),
        ]
        for (name, action) in events {
            NotificationCenter.default.addObserver(self, selector: action, name: name, object: nil)
        }
    }

    /// In the background the page leaves the screen, so it stops drawing video and saves battery
    /// while the sound goes on. A still picture takes its place in the app switcher.
    func takePageOffScreen() {
        guard webView.superview != nil else { return }
        if let picture = webView.snapshotView(afterScreenUpdates: false) {
            picture.frame = webView.frame
            view.addSubview(picture)
            stillPicture = picture
        }
        webView.removeFromSuperview()
    }

    func putPageOnScreen() {
        guard isViewLoaded, webView.superview == nil else { return }
        view.insertSubview(webView, at: 0)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        topEdge = nil
        attachTopEdge()
        stillPicture?.removeFromSuperview()
        stillPicture = nil
    }

    /// Normally the page starts below the clock. In full screen it uses every pixel.
    private func attachTopEdge() {
        topEdge?.isActive = false
        topEdge = webView.topAnchor.constraint(equalTo: isFullScreen ? view.topAnchor : view.safeAreaLayoutGuide.topAnchor)
        topEdge?.isActive = true
    }

    private func start() async {
        do {
            let rules = try String(contentsOf: Self.resource("ad-rules", "json"), encoding: .utf8)
            if let list = try await AdRules.load(rules), !TestSupport.isOff("rules") {
                webView.configuration.userContentController.add(list)
            }
        } catch {
            NSLog("QuietTube: ad rules failed to load: \(error)")
        }
        webView.load(URLRequest(url: TestSupport.startURL ?? Self.home))
        TestSupport.startReporting(webView)
    }

    private func retry() {
        contentUnavailableConfiguration = nil
        if webView.url == nil {
            webView.load(URLRequest(url: Self.home))
        } else {
            webView.reload()
        }
    }

    private func showError(_ message: String) {
        launchCover.lift()
        var config = UIContentUnavailableConfiguration.empty()
        config.image = UIImage(systemName: "wifi.slash")
        config.text = "Can't open YouTube"
        config.secondaryText = message
        config.button = .borderedProminent()
        config.button.title = "Try again"
        config.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.retry() }
        config.background.backgroundColor = .systemBackground
        contentUnavailableConfiguration = config
    }

    // MARK: Messages from page.js

    fileprivate func received(_ message: [String: Any]) {
        if message["ready"] != nil {
            launchCover.lift()
            setNeedsStatusBarAppearanceUpdate()
        }
        if let rgb = message["headerColor"] as? [Double], rgb.count >= 3 {
            // Paints the strip behind the clock in the same colour as YouTube's header.
            let (r, g, b) = (rgb[0] / 255, rgb[1] / 255, rgb[2] / 255)
            headerColor = UIColor(red: r, green: g, blue: b, alpha: 1)
            headerIsDark = 0.299 * r + 0.587 * g + 0.114 * b < 0.5
            if !isFullScreen { view.backgroundColor = headerColor }
            setNeedsStatusBarAppearanceUpdate()
        }
        if let watching = message["watching"] as? Bool, let full = message["full"] as? Bool {
            isWatching = watching
            isFullScreen = full
            view.backgroundColor = full ? .black : headerColor
            webView.scrollView.isScrollEnabled = !full
            if webView.superview != nil { attachTopEdge() }
            setNeedsUpdateOfSupportedInterfaceOrientations()
            setNeedsStatusBarAppearanceUpdate()
            setNeedsUpdateOfHomeIndicatorAutoHidden()
        }
        if let turn = message["turn"] as? String {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            view.window?.windowScene?.requestGeometryUpdate(
                .iOS(interfaceOrientations: turn == "sideways" ? .landscapeRight : .portrait)) { error in
                    NSLog("QuietTube: could not turn: \(error.localizedDescription)")
                }
        }
    }

    // MARK: Leaving and coming back

    @objc private func startedLeaving() {
        webView.evaluateJavaScript("window.__quietTubeBackground?.setLeaving(true)")
    }

    @objc private func cameBack() {
        webView.evaluateJavaScript("window.__quietTubeBackground?.setLeaving(false)")
    }

    @objc private func movedToBackground() {
        webView.evaluateJavaScript("window.__quietTubeBackground?.left()")
    }

    private static func resource(_ name: String, _ ext: String) -> URL {
        Bundle.main.url(forResource: name, withExtension: ext)!
    }

    private static func script(named name: String) -> WKUserScript {
        let source = try! String(contentsOf: resource(name, "js"), encoding: .utf8)
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false)
    }
}

/// Holds the controller weakly, because WebKit keeps message handlers alive forever.
private final class PageMessages: NSObject, WKScriptMessageHandler {
    private weak var controller: YouTubeViewController?
    init(_ controller: YouTubeViewController) { self.controller = controller }

    func userContentController(_ content: WKUserContentController, didReceive message: WKScriptMessage) {
        if let body = message.body as? [String: Any] { controller?.received(body) }
    }
}

extension YouTubeViewController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if action.targetFrame?.isMainFrame == false { return .allow }
        guard LinkRules.staysInApp(url) else {
            if action.navigationType == .linkActivated, let outside = LinkRules.outsideURL(url) {
                await UIApplication.shared.open(outside)
            }
            return .cancel
        }
        // Raw value +2 means "allow, but don't hand the link to the YouTube app".
        return WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow
    }

    // Links that ask for a new window open in the same one.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = action.request.url else { return nil }
        if LinkRules.staysInApp(url) {
            webView.load(action.request)
        } else if let outside = LinkRules.outsideURL(url) {
            UIApplication.shared.open(outside)
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        contentUnavailableConfiguration = nil
        webView.scrollView.refreshControl?.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        webView.scrollView.refreshControl?.endRefreshing()
        let code = (error as NSError).code
        // 102 and "cancelled" are normal when a link is redirected.
        if code != NSURLErrorCancelled && code != 102 { showError(error.localizedDescription) }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }
}

/// Decides what may open inside the app: YouTube and Google's consent/sign-in pages only.
enum LinkRules {
    static func staysInApp(_ url: URL) -> Bool {
        if url.scheme == "about" { return true }
        guard url.scheme == "https" || url.scheme == "http", let host = url.host()?.lowercased() else { return false }
        if url.path() == "/redirect" { return false }
        return host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "youtu.be"
            || host == "consent.google.com" || host == "accounts.google.com"
    }

    /// YouTube wraps outside links in youtube.com/redirect?q=…; this returns the real address.
    static func outsideURL(_ url: URL) -> URL? {
        var target = url
        if url.path() == "/redirect" {
            guard let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "q" })?.value, let real = URL(string: q) else { return nil }
            target = real
        }
        return target.scheme == "https" || target.scheme == "http" ? target : nil
    }
}
