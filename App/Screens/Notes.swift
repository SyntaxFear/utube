import SwiftUI

/// A message in the middle of a screen that has nothing else to show.
///
/// It goes inside the list, never over it as an overlay: there it caught the finger, and the middle of the screen
/// stood still. Inside, it moves along, and pulling down refreshes.
struct ScreenNote<Actions: View>: View {
    let title: String
    let icon: String
    var text = ""
    /// How much of the visible height it takes, so that it sits in the middle of what is left.
    var share: CGFloat = 0.72
    @ViewBuilder var actions: Actions

    var body: some View {
        InTheMiddle(share: share) {
            ContentUnavailableView { Label(title, systemImage: icon) } description: { if !text.isEmpty { Text(text) } } actions: { actions.controlSize(.large) }
        }
    }
}
extension ScreenNote where Actions == EmptyView {
    init(title: String, icon: String, text: String = "", share: CGFloat = 0.72) { self.init(title: title, icon: icon, text: text, share: share) { EmptyView() } }
}

/// The same place for a spinner. Taller content, such as very large text, simply takes more.
struct InTheMiddle<Content: View>: View {
    var share: CGFloat = 0.72
    @ViewBuilder let content: Content
    @Environment(\.listHeight) private var listHeight

    var body: some View {
        ZStack {
            if let listHeight { Color.clear.frame(height: max(220, listHeight * share)) } else {
                Color.clear.containerRelativeFrame(.vertical) { height, _ in max(220, height * share) }
            }
            content
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MeasuresNotes: ViewModifier {
    @State private var height: CGFloat = 0
    func body(content: Content) -> some View {
        content.environment(\.listHeight, height).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }
}
extension EnvironmentValues { @Entry fileprivate var listHeight: CGFloat? }

extension View {
    /// A `List` doesn't tell its rows how high it is, as a `ScrollView` does.
    func measuresNotes() -> some View { modifier(MeasuresNotes()) }
    /// For a note as a row of a list.
    func noteRow() -> some View { listRowSeparator(.hidden).listRowInsets(.init(top: 0, leading: 16, bottom: 0, trailing: 16)).listRowBackground(Color.clear) }
}

/// Shows that it is trying, in its own place, so nothing jumps.
struct RetryButton: View {
    let isBusy: Bool
    let action: () -> Void
    @State private var presses = 0

    var body: some View {
        Button { presses += 1; action() } label: {
            ZStack {
                Text("Try again").opacity(isBusy ? 0 : 1)
                if isBusy { ProgressView().tint(.white) }
            }
        }
        .buttonStyle(.borderedProminent).allowsHitTesting(!isBusy)
        .accessibilityLabel(isBusy ? "Trying again" : "Try again")
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: presses)
    }
}

/// Without internet your own music still plays.
struct OfflineMusicButton: View {
    @Environment(Router.self) private var router
    @Environment(Player.self) private var player
    @Environment(SongStore.self) private var store
    @Environment(YouTubeOffline.self) private var youtube

    var body: some View {
        if router.tab != .offline && !(store.songs.isEmpty && youtube.videos.isEmpty) {
            Button("Offline music") { player.isOpen = false; router.tab = .offline }.buttonStyle(.bordered)
        }
    }
}

/// Grey shapes where the videos will be, instead of a lone spinner: the screen keeps its form when they arrive.
struct LoadingShapes: View {
    enum Kind { case cards, rows }
    let kind: Kind
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        Group {
            if isCalm { shapes } else {
                shapes.phaseAnimator([1, 0.5]) { $0.opacity($1) } animation: { _ in .easeInOut(duration: 0.85) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement().accessibilityLabel("Loading")
    }

    private var shapes: some View {
        VStack(spacing: kind == .cards ? 24 : 14) {
            ForEach(0..<(kind == .cards ? 3 : 7), id: \.self) { _ in kind == .cards ? AnyView(card) : AnyView(row) }
        }
    }
    private var card: some View {
        VStack(spacing: 10) {
            block(14).aspectRatio(16 / 9, contentMode: .fit)
            HStack(alignment: .top, spacing: 12) {
                Circle().fill(Color(.secondarySystemFill)).frame(width: 38, height: 38)
                lines(widths: [0.92, 0.55])
            }
        }
        .padding(.horizontal)
    }
    private var row: some View {
        HStack(alignment: .top, spacing: 12) {
            block(10).frame(width: 160, height: 90)
            lines(widths: [0.95, 0.7, 0.45]).padding(.top, 2)
        }
    }
    private func block(_ corner: CGFloat) -> some View { RoundedRectangle(cornerRadius: corner).fill(Color(.secondarySystemFill)) }
    private func lines(widths: [CGFloat]) -> some View {
        GeometryReader { box in
            VStack(alignment: .leading, spacing: 9) { ForEach(widths, id: \.self) { block(4).frame(width: box.size.width * $0, height: 12) } }
        }
        .frame(height: CGFloat(widths.count) * 21)
    }
}

/// The small player follows the finger a little and springs back. A tap or a pull up opens the big player, the pull
/// already before the finger leaves; a pull down stops it.
struct Pullable: ViewModifier {
    let open: () -> Void
    let close: () -> Void
    @GestureState private var pull: CGFloat = 0
    @State private var hasOpened = false
    /// Because the view moves along, iOS can take the end of a pull for a tap as well.
    @State private var lastPull = Date.distantPast

    func body(content: Content) -> some View {
        content
            .offset(y: pull).opacity(pull > 0 ? 1 - pull / 26 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.35), value: pull)
            .contentShape(.rect)
            .onTapGesture { if Date().timeIntervalSince(lastPull) > 0.35 { open() } }
            // Measured against the screen: against the view, which moves, the numbers would tremble.
            .simultaneousGesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($pull) { move, pull, _ in
                    let (x, y) = (move.translation.width, move.translation.height)
                    pull = abs(y) < abs(x) ? 0 : y < 0 ? max(-8, y * 0.2) : min(18, y * 0.4)
                }
                .onChanged { move in
                    lastPull = Date()
                    let (x, y) = (move.translation.width, move.translation.height)
                    if abs(y) < 16 { hasOpened = false } // A new pull, also when iOS took the last one away.
                    if !hasOpened, y < -36, abs(y) > abs(x) { hasOpened = true; open() }
                }
                .onEnded { move in
                    lastPull = Date()
                    let (x, y) = (move.translation.width, move.translation.height)
                    defer { hasOpened = false }
                    guard !hasOpened, abs(y) > abs(x) else { return }
                    if y < -20 { open() } else if y > 20 { close() }
                })
    }
}
