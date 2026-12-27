import SwiftUI

/// Keeps the videos you watched — a minute and a fifth of it, or to the end — on the phone for offline listening.
struct AutoDownloadView: View {
    @Environment(YouTubeOffline.self) private var youtube
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var youtube = youtube
        let isOn = youtube.autoLimit > 0
        NavigationStack {
            List {
                Section {
                    Toggle("Auto-download watched videos", isOn: Binding { isOn } set: { on in youtube.autoLimit = on ? YouTubeOffline.defaultLimit : 0 })
                    if isOn {
                        Picker("Keep", selection: $youtube.autoLimit) {
                            ForEach(YouTubeOffline.limits, id: \.self) { Text("\($0) videos").tag($0) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    }
                } header: { Text("Videos I watched") } footer: {
                    Text(isOn ? "Videos you watch from now on are kept on this phone for offline listening. A video counts once you listened to a minute and a fifth of it, or to its end. Videos watched before you turned this on are not downloaded. When there are more, the oldest ones kept by Auto-download leave the phone. Videos you downloaded yourself stay, and don't count." : "Off. Switch it on to keep videos you watch from then on in this phone, for listening without internet. Earlier history is not downloaded.")
                }
                if isOn {
                    Section {
                        Toggle("Only on Wi‑Fi", isOn: $youtube.wifiOnly)
                    } footer: {
                        Text("With mobile data only, Auto-download waits until you are on Wi‑Fi. If a video can't be saved, it is passed over and tried again later. A video you remove stays away until you watch it again.")
                    }
                    Section {
                        LabeledContent("Kept by Auto-download", value: "\(youtube.videos.filter { $0.isAuto == true }.count) of \(youtube.autoLimit)")
                    }
                }
            }
            .navigationTitle("Auto-download").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
        .tint(.red)
    }

}
