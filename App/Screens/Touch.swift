import SwiftUI

/// The buttons of the players: they give way under the finger, softly spring back, and are felt at once.
struct ControlStyle: ButtonStyle {
    var isFelt = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { Circle().fill(.primary.opacity(configuration.isPressed ? 0.12 : 0)).scaleEffect(configuration.isPressed ? 1 : 0.6) }
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(configuration.isPressed ? .spring(duration: 0.16) : .spring(duration: 0.38, bounce: 0.45), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, isPressed in
                isFelt && isPressed ? .impact(flexibility: .soft, intensity: 0.75) : nil
            }
    }
}

/// Pills, rows and pictures in lists. Seen, not felt: scrolling starts on them too.
struct TouchStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1).scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.12) : .spring(duration: 0.35, bounce: 0.35), value: configuration.isPressed)
    }
}
