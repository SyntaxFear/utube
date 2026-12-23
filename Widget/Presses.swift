import AppIntents
import SwiftUI

/// A button that gives way under the finger. Widgets can't vibrate, so it has to be seen.
/// No spring: with one, the Home Screen was often late to show what the press had changed. No `Toggle` either: it stayed faded, showing the old state, until the next touch.
struct PressStyle: ButtonStyle {
    var shade = Color.primary
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { Circle().fill(shade.opacity(configuration.isPressed ? 0.16 : 0)) }
            .scaleEffect(configuration.isPressed ? 0.84 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Wide things: pills and rows.
struct SoftPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1).opacity(configuration.isPressed ? 0.55 : 1)
    }
}
