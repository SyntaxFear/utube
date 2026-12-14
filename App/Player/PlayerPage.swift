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

