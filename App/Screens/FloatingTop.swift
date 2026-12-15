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

