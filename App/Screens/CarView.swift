import SwiftUI

/// Switches the question in the car on, and shows the one step only Shortcuts can do.
struct CarView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var isOn = InTheCar.isOn
    @State private var isRefused = false
    @State private var isCopied = false
    /// For Siri in the Shortcuts app, which makes automations from a description.
    static let request = "When my iPhone connects to CarPlay, run the UTube action “Ask to Continue in the Car”. Run it immediately, without asking me first."

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Ask to continue in the car", isOn: $isOn)
                } footer: {
                    Text(isRefused ? "Notifications are off for UTube. Turn them on in the Settings app, under Apps > UTube."
                         : "When CarPlay connects, UTube asks: Continue, Start again or Not now. Music that is already playing just goes on.")
                }
                if isOn {
                    Section {
                        Text(Self.request).textSelection(.enabled)
                        Button(isCopied ? "Copied" : "Copy text", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
                            UIPasteboard.general.string = Self.request
                            isCopied = true
                        }
                        .contentTransition(.symbolEffect(.replace)).sensoryFeedback(.success, trigger: isCopied) { _, new in new }
                        Button("Open Shortcuts", systemImage: "arrow.up.forward.app") { openURL(URL(string: "shortcuts://")!) }
                    } header: { Text("Do this once: ask Siri") } footer: {
                        Text("Copy this text, open Shortcuts, start a new automation and paste it where Siri asks what you want. iOS doesn't tell a closed app about the car, so this makes the question come every time.")
                    }
                    Section("Or make it by hand") {
                        step(1, "Open Shortcuts, tap Automation, then +.")
                        step(2, "Choose CarPlay, then Connects and Run Immediately.")
                        step(3, "Search for UTube and choose “Ask to Continue in the Car”.")
                    }
                }
            }
            .navigationTitle("In the car").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
            .onChange(of: isOn) {
                InTheCar.isOn = isOn
                guard isOn else { return }
                Task { if await !InTheCar.allow() { isRefused = true; isOn = false } else { isRefused = false } }
            }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "\(number).circle.fill").foregroundStyle(.red) }
    }
}
