import SwiftUI

/// The small player above the tabs, shown while a video is loaded and the big one is closed.
/// Tap it or swipe up to open the big one, swipe down to stop.
struct MiniPlayer: View {
    @Environment(Player.self) private var player
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    if let video = player.video { RemoteImage(url: video.thumbnail, width: 80) }
                    PlayerSurface(player: player, isBig: false).opacity(player.hasStarted && !player.isOpen ? 1 : 0)
                }
                .frame(width: 64, height: 36).clipShape(.rect(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 0) {
                    Text(player.video?.title ?? "").font(.footnote.weight(.semibold)).lineLimit(1)
                    Text(player.problem?.title ?? player.video?.channel ?? "").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Now playing: \(player.video?.title ?? "")").accessibilityHint("Opens the player")
            .accessibilityAddTraits(.isButton).accessibilityAction { player.isOpen = true }
            Button { player.togglePlay() } label: {
                Image(systemName: player.problem != nil ? "arrow.clockwise" : player.isPaused ? "play.fill" : "pause.fill").font(.title3).contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel(player.problem != nil ? "Try again" : player.isPaused ? "Play" : "Pause")
            if placement != .inline {
                Button { player.close() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44).contentShape(.rect) }
                    .accessibilityLabel("Stop and close")
            }
        }
        .buttonStyle(ControlStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge) // The system gives this bar a fixed height.
        .padding(.leading, 12).padding(.trailing, 4)
        .overlay(alignment: .bottomLeading) { ProgressLine().padding(.horizontal, 20) }
        .contentShape(.rect)
        .onTapGesture { player.isOpen = true }
        .simultaneousGesture(DragGesture(minimumDistance: 15).onEnded { move in
            guard abs(move.translation.height) > abs(move.translation.width) else { return }
            if move.translation.height < -20 { player.isOpen = true } else if move.translation.height > 20 { player.close() }
        })
    }
}

/// Its own view, so only this line is redrawn as time goes on.
private struct ProgressLine: View {
    @Environment(Player.self) private var player
    var body: some View {
        GeometryReader { box in
            Capsule().fill(.red).frame(width: player.length > 0 ? box.size.width * min(1, player.time / player.length) : 0)
        }
        .frame(height: 2).accessibilityHidden(true)
    }
}
