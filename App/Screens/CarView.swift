import SwiftUI

/// What happens when the car connects, and the one step only Shortcuts can do.
struct CarView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var choice = InTheCar.choice
    @State private var hasCarPlay = true
    @State private var isRefused = false
    @State private var isCopied = false
    /// For Siri in the Shortcuts app, which makes automations from a description.
    private var request: String {
        "When my iPhone connects to \(hasCarPlay ? "CarPlay" : "my car's Bluetooth"), run the UTube action “Continue in the Car”. Run it immediately, without asking me first."
    }
    private var explanation: String {
        if isRefused { return "Notifications are off for UTube. Turn them on in the Settings app, under Apps > UTube." }
        return switch choice {
        case .off: "Nothing starts by itself. Press Play in the car to go on."
        case .ask: "UTube asks: Continue, Start again or Not now. Music that is already playing just goes on. During a call it waits until you hang up."
        case .play: "Your last video or song goes on by itself. During a call it waits until you hang up. If it can't start, UTube asks."
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("When the car connects", selection: $choice) {
                        Text("Do nothing").tag(InTheCar.Choice.off)
                        Text("Ask me").tag(InTheCar.Choice.ask)
                        Text("Play by itself").tag(InTheCar.Choice.play)
                    }
                    .pickerStyle(.inline).labelsHidden()
                } header: { Text("When the car connects") } footer: { Text(explanation) }
                if choice != .off {
                    Section {
                        Picker("Your car", selection: $hasCarPlay) {
                            Text("CarPlay").tag(true)
                            Text("Only Bluetooth").tag(false)
                        }
                        .pickerStyle(.segmented)
                        Text(request).textSelection(.enabled)
                        Button(isCopied ? "Copied" : "Copy text", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
                            UIPasteboard.general.string = request
                            isCopied = true
                        }
                        .contentTransition(.symbolEffect(.replace)).sensoryFeedback(.success, trigger: isCopied) { _, new in new }
                        Button("Open Shortcuts", systemImage: "arrow.up.forward.app") { openURL(URL(string: "shortcuts://")!) }
                    } header: { Text("Do this once: ask Siri") } footer: {
                        Text("Copy this text, open Shortcuts, start a new automation and paste it where Siri asks what you want. iOS doesn't tell a closed app about the car, so this step does.")
                    }
                    Section("Or make it by hand") {
                        step(1, "Open Shortcuts, tap Automation, then +.")
                        step(2, hasCarPlay ? "Choose CarPlay, then Connects and Run Immediately." : "Choose Bluetooth, then your car, Is Connected and Run Immediately.")
                        step(3, "Search for UTube and choose “Continue in the Car”.")
                    }
                }
            }
            .navigationTitle("In the car").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
            .onChange(of: hasCarPlay) { isCopied = false }
            .onChange(of: choice) {
                InTheCar.choice = choice
                guard choice != .off else { return }
                isRefused = false
                Task {
                    guard await !InTheCar.allow() else { return }
                    isRefused = true
                    if choice == .ask { choice = .off }
                }
            }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "\(number).circle.fill").foregroundStyle(.red) }
    }
}
