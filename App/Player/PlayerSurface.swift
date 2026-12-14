import SwiftUI
import WebKit

/// The place where the video picture is shown. There is one picture and two places for it,
/// the big player and the small one, so it moves to whichever is in use.
struct PlayerSurface: UIViewRepresentable {
    let player: Player
    let isBig: Bool

    func makeUIView(context: Context) -> SurfaceView { SurfaceView(webView: player.page.webView) }

    func updateUIView(_ view: SurfaceView, context: Context) { view.isInUse = player.isOpen == isBig }
}

final class SurfaceView: UIView {
    private let webView: WKWebView
    private var stillPicture: UIView?
    var isInUse = false { didSet { takePicture() } }

    init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)
        clipsToBounds = true
        isUserInteractionEnabled = false
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(leave), name: UIScene.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(comeBack), name: UIScene.willEnterForegroundNotification, object: nil)
        // During launch iOS can still count the app as "in the background", so look again once it isn't.
        center.addObserver(self, selector: #selector(takePicture), name: UIScene.didActivateNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        takePicture()
    }

    @objc private func takePicture() {
        guard isInUse, window != nil, webView.superview !== self,
              UIApplication.shared.applicationState != .background else { return }
        // The other place keeps a still picture, so it doesn't turn black while it slides away.
        (webView.superview as? SurfaceView)?.leaveStill()
        addSubview(webView)
        stillPicture?.removeFromSuperview()
        stillPicture = nil
        setNeedsLayout()
    }

