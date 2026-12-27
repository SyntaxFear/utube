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
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
        .tint(.red)
        .presentationDetents([.fraction(0.72), .large]).presentationBackground(Color(.systemBackground))
    }

    private static func name(_ frequency: Float) -> String { frequency >= 1000 ? "\(Int(frequency / 1000))k" : "\(Int(frequency))" }
}

/// One band: drag up for more, down for less. Two taps set it back to zero.
private struct BandSlider: View {
    let name: String
    let gain: Float
    let set: (Float) -> Void
    @State private var start: Float?

    var body: some View {
        VStack(spacing: 6) {
            Text(gain == 0 ? "0" : String(format: gain.truncatingRemainder(dividingBy: 1) == 0 ? "%+.0f" : "%+.1f", gain)).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                .lineLimit(1).fixedSize()
            GeometryReader { box in
                let (middle, reach) = (box.size.height / 2, box.size.height / 2 - 12)
                let offset = CGFloat(gain / Equalizer.limit) * reach
                ZStack {
                    Capsule().fill(Color(.secondarySystemFill)).frame(width: 5)
                    Rectangle().fill(.secondary.opacity(0.5)).frame(width: 13, height: 1)
                    Capsule().fill(.red).frame(width: 5, height: abs(offset)).offset(y: -offset / 2)
                    Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 3, y: 1).frame(width: 24, height: 24).offset(y: -offset)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).position(x: box.size.width / 2, y: middle)
                .contentShape(.rect)
                .onTapGesture(count: 2) { withAnimation(.snappy) { set(0) } }
                .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { move in
                    let from = start ?? gain
                    start = from
                    let new = from - Float(move.translation.height / reach) * Equalizer.limit
                    set(abs(new) < 0.6 ? 0 : new) // Easy to find the middle again.
                }.onEnded { _ in start = nil })
            }
            Text(name).font(.caption2).foregroundStyle(.secondary).lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.large) // Ten of them have to fit next to each other.
        .sensoryFeedback(.selection, trigger: gain == 0)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(name) hertz").accessibilityValue("\(gain.formatted()) decibels")
        .accessibilityAdjustableAction { set(gain + ($0 == .increment ? 1 : -1)) }
    }
}
