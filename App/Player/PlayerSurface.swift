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

