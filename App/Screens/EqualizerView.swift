import SwiftUI

struct EqualizerView: View {
    @Environment(SongPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var equalizer = player.equalizer
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Toggle("Equalizer", isOn: $equalizer.isOn).font(.headline).tint(.red)
                    HStack {
                        Text("Sound")
                        Spacer()
                        Menu {
                            Picker("Sound", selection: Binding { equalizer.preset ?? "" } set: { equalizer.use($0) }) {
                                ForEach(Equalizer.presets, id: \.name) { Text($0.name).tag($0.name) }
                            }
                        } label: {
                            HStack(spacing: 4) { Text(equalizer.preset ?? "Your own"); Image(systemName: "chevron.up.chevron.down").imageScale(.small) }
                                .frame(minHeight: 44).contentShape(.rect)
                        }
                        .tint(.red)
                    }
                    HStack(spacing: 0) {
                        ForEach(Equalizer.bands.indices, id: \.self) { band in
                            BandSlider(name: Self.name(Equalizer.bands[band]), gain: equalizer.gains[band]) { equalizer.set(band, to: $0) }
                        }
                    }
                    .frame(height: 230)
                    .opacity(equalizer.isOn ? 1 : 0.45)
                    HStack { Text("Low sounds"); Spacer(); Text("High sounds") }.font(.caption).foregroundStyle(.secondary).padding(.top, -10)
                    Button("Reset to flat") { withAnimation(.snappy) { equalizer.use("Flat") } }
                        .buttonStyle(.bordered).disabled(equalizer.preset == "Flat")
                    Text("This works for the music in Offline. iOS doesn't let apps change the sound of YouTube videos; with AirPods you can use Settings › AirPods › Audio & Routing › Equalizer for those.")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 20).padding(.top, 8)
            }
            .navigationTitle("Equalizer").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(.red)
        .presentationDetents([.fraction(0.72), .large]).presentationBackground(Color(.systemBackground))
    }

