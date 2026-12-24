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

    private func leaveStill() {
        guard let picture = webView.snapshotView(afterScreenUpdates: false) else { return }
        picture.frame = bounds
        stillPicture?.removeFromSuperview()
        addSubview(picture)
        stillPicture = picture
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard webView.superview === self, bounds.width > 0 else { return }
        // The small player shows a scaled-down picture, so the page never has to rearrange itself.
        let scale = bounds.width < 300 ? bounds.width / 440 : 1
        webView.transform = .identity
        webView.bounds = CGRect(x: 0, y: 0, width: bounds.width / scale, height: bounds.height / scale)
        webView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        webView.transform = CGAffineTransform(scaleX: scale, y: scale)
    }

    /// In the background the page leaves the screen, so it stops drawing video and saves battery
    /// while the sound goes on. A still picture takes its place in the app switcher.
    @objc private func leave() {
        guard webView.superview === self else { return }
        leaveStill()
        webView.removeFromSuperview()
    }

    @objc private func comeBack() {
        if isInUse, window != nil {
            insertSubview(webView, at: 0)
            setNeedsLayout()
        }
        stillPicture?.removeFromSuperview()
        stillPicture = nil
    }
}
