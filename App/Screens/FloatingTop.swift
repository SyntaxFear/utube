import SwiftUI

extension View {
    /// The list fills the whole screen, also behind the clock. Its buttons float over it, without a
    /// background; they slide away while you scroll down and come back as soon as you scroll up.
    func floatingTop(isShown: Binding<Bool>, @ViewBuilder bar: () -> some View) -> some View {
        slidesTop(isShown).floatingTop(isShown: isShown.wrappedValue, bar: bar)
    }

    /// Only the buttons themselves, for screens with several lists that slide them.
    func floatingTop(isShown: Bool = true, @ViewBuilder bar: () -> some View = { Color.clear.frame(height: 0) }) -> some View {
        modifier(FloatingTop(isShown: isShown, bar: bar()))
    }

    /// Lets this list slide the buttons away and back.
    func slidesTop(_ isShown: Binding<Bool>, isActive: Bool = true) -> some View {
        modifier(SlidesTop(isShown: isShown, isActive: isActive))
    }
}

private struct SlidesTop: ViewModifier {
    @Binding var isShown: Bool
    let isActive: Bool
    @State private var travel = Travel()

    /// How far the list has moved since it last changed direction. Not a plain value, so counting
    /// does not redraw the screen on every step.
    private final class Travel { var distance: CGFloat = 0 }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
                guard isActive else { return }
                let step = new - old
                travel.distance = (step < 0) == (travel.distance < 0) ? travel.distance + step : step
                let show = new < 20 || (travel.distance < -12 ? true : travel.distance > 12 ? false : isShown)
                if show != isShown { withAnimation(.snappy(duration: 0.25)) { isShown = show } }
            }
            .onChange(of: isActive) { if isActive { withAnimation(.snappy(duration: 0.25)) { isShown = true } } }
    }
}

private struct FloatingTop<Bar: View>: ViewModifier {
    let isShown: Bool
    let bar: Bar
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // The system's own effect is a tall blurred band here. The clock needs none: iOS makes it light or dark to fit.
            .scrollEdgeEffectHidden(true, for: .top)
            // The buttons keep their place in the layout and only their picture moves, so the list never jumps.
            .safeAreaInset(edge: .top, spacing: 0) {
                bar.frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .offset(y: isShown ? 0 : -height).opacity(isShown ? 1 : 0)
                    .allowsHitTesting(isShown).accessibilityHidden(!isShown)
            }
            .toolbar(.hidden, for: .navigationBar)
    }
}
