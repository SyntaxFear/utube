import SwiftUI

/// Choose when the sound stops by itself.
struct SleepMenu<Icon: View>: View {
    @Environment(SleepTimer.self) private var timer
    /// "video" or "song"
    let what: String
    /// Gets the time that is left, or nothing while it is off.
    @ViewBuilder let icon: (String?) -> Icon

    var body: some View {
        Menu {
            Picker("Sleep timer", selection: Binding { timer.choice } set: { timer.set($0) }) {
                Text("Off").tag(SleepTimer.Choice?.none)
                ForEach([15, 30, 45, 60], id: \.self) { Text("\($0) minutes").tag(SleepTimer.Choice?.some(.minutes($0))) }
                Text("End of this \(what)").tag(SleepTimer.Choice?.some(.end))
            }
        } label: {
            TimelineView(.periodic(from: .now, by: 20)) { icon(timer.text(at: $0.date)) }
        }
        .accessibilityLabel("Sleep timer").accessibilityValue(timer.text(at: .now) ?? "Off")
    }
}
