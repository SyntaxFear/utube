import SwiftUI

struct PlayerView: View {
    @Environment(Player.self) private var player
    @State private var fillsUpright = false

    var body: some View {
        GeometryReader { screen in
            let sideways = screen.size.width > screen.size.height
            let full = sideways || (fillsUpright && player.isUpright)
            VStack(spacing: 0) {
                ZStack {
                    Color.black
                    PlayerSurface(player: player, isBig: true)
                    if let video = player.video, !player.hasStarted {
                        Thumbnail(video: video).overlay(.black.opacity(0.25)).allowsHitTesting(false)
                    }
                    PlayerControls(isFull: full) { goFull(!full) }
                        .padding(.horizontal, sideways ? 44 : 0)
                        .padding(.vertical, full ? (sideways ? 12 : 54) : 0)
                }
                .frame(height: full ? nil : videoHeight(screen.size.width))
                .clipped()
                .animation(.snappy, value: player.isUpright)
                // Kept but folded away in full screen, so it is where you left it when you come back.
                if let video = player.video {
                    VideoDetails(video: video, isFolded: full).id(video.id)
                        .frame(height: full ? 0 : nil)
                        .opacity(full ? 0 : 1).allowsHitTesting(!full).accessibilityHidden(full)
                }
            }
            .background { full ? Color.black.ignoresSafeArea() : nil }
            .ignoresSafeArea(edges: full ? .all : [])
            .statusBarHidden(full)
            .persistentSystemOverlays(full ? .hidden : .automatic)
        }
        .savesVideos(isInFront: player.isOpen)
        .background { VStack(spacing: 0) { Color.black.frame(height: 200); Color(.systemBackground) }.ignoresSafeArea() }
    }

    /// Upright videos get a taller place, but leave room for the text below.
    private func videoHeight(_ width: CGFloat) -> CGFloat { width * (player.isUpright ? 1.1 : 9 / 16) }

    private func goFull(_ full: Bool) {
        if full && !player.isUpright { return ScreenTurning.turn(sideways: true) }
        withAnimation(.snappy) { fillsUpright = full }
        // An upright video can follow a wide one while the screen is still sideways.
        if !full { ScreenTurning.turn(sideways: false) }
    }
}

/// Buttons on top of the video. They hide by themselves while it plays.
struct PlayerControls: View {
    @Environment(Player.self) private var player
    let isFull: Bool
    let toggleFull: () -> Void
    @State private var isShown = true
    @State private var dragged: Double?
    @State private var hideAt = Date.distantFuture
    @State private var jump: Int?
    @State private var jumpEnd: Task<Void, Never>?
    @GestureState private var isHeld = false

