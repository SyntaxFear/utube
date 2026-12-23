import AVKit
import MediaPlayer
import SwiftUI

/// The big player for your own music.
struct SongPlayerView: View {
    @Environment(SongPlayer.self) private var player
    @State private var opensEqualizer = false
    @State private var dragged: Double?

    var body: some View {
        @Bindable var player = player
        GeometryReader { screen in
            VStack(spacing: 0) {
                HStack {
                    Button { player.isOpen = false } label: { icon("chevron.down") }.accessibilityLabel("Make small")
                    Spacer()
                    Text(player.song?.album ?? "").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Menu {
                        Picker("Speed", selection: $player.speed) {
                            ForEach([0.5, 0.75, 1, 1.25, 1.5, 1.75, 2], id: \.self) { Text($0 == 1 ? "Normal" : "\($0.formatted())×").tag($0) }
                        }
                    } label: { player.speed == 1 ? AnyView(icon("speedometer")) : AnyView(Text("\(player.speed.formatted())×").font(.subheadline.weight(.semibold)).frame(minWidth: 44, minHeight: 44)) }
                        .accessibilityLabel("Speed")
                }
                .padding(.horizontal, 10)
                Spacer(minLength: 12)
                if let song = player.song {
                    SongPicture(song: song, width: min(screen.size.width - 64, screen.size.height * 0.44))
                        .scaleEffect(player.isPaused ? 0.9 : 1).animation(.spring(duration: 0.35), value: player.isPaused)
                    Spacer(minLength: 12)
                    VStack(spacing: 4) {
                        Text(song.title).font(.title3.bold()).lineLimit(2).multilineTextAlignment(.center)
                        Text(song.artist.isEmpty ? "Unknown artist" : song.artist).font(.body).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .padding(.horizontal, 32)
                    position(song).padding(.horizontal, 28).padding(.top, 14)
                }
                HStack(spacing: 40) {
                    Button { player.previous() } label: { icon("backward.fill", .title) }.accessibilityLabel("Previous")
                    Button { player.togglePlay() } label: {
                        Image(systemName: player.isPaused ? "play.fill" : "pause.fill").font(.system(size: 42)).contentTransition(.symbolEffect(.replace))
                            .frame(width: 72, height: 72).contentShape(.circle)
                    }
                    .accessibilityLabel(player.isPaused ? "Play" : "Pause")
                    Button { player.next() } label: { icon("forward.fill", .title) }
                        .disabled(!player.hasNext).opacity(player.hasNext ? 1 : 0.35).accessibilityLabel("Next")
                }
                .padding(.vertical, 8)
                VolumeSlider().frame(height: 32).padding(.horizontal, 28)
                HStack {
                    Button { player.toggleShuffle() } label: { icon("shuffle").foregroundStyle(player.shuffles ? Color.red : .primary) }
                        .accessibilityLabel("Shuffle").accessibilityAddTraits(player.shuffles ? .isSelected : [])
                    Spacer()
                    Button { player.repeats = player.repeats == .off ? .all : player.repeats == .all ? .one : .off } label: {
                        icon(player.repeats == .one ? "repeat.1" : "repeat").foregroundStyle(player.repeats == .off ? Color.primary : .red)
                    }
                    .accessibilityLabel("Repeat").accessibilityValue(player.repeats == .off ? "Off" : player.repeats == .all ? "All songs" : "This song")
                    Spacer()
                    SleepMenu(what: "song") { icon($0 == nil ? "moon" : "moon.fill").foregroundStyle($0 == nil ? Color.primary : .red) }
                    Spacer()
                    Button { opensEqualizer = true } label: { icon("slider.vertical.3").foregroundStyle(player.equalizer.isOn ? Color.red : .primary) }
                        .accessibilityLabel("Equalizer").accessibilityValue(player.equalizer.isOn ? "On" : "Off")
                    Spacer()
                    SpeakerPicker().frame(width: 44, height: 44).accessibilityLabel("Choose speaker")
                }
                .padding(.horizontal, 24).padding(.vertical, 10)
            }
            .buttonStyle(ControlStyle())
        }
        .sensoryFeedback(.selection, trigger: player.shuffles)
        .sensoryFeedback(.selection, trigger: player.repeats)
        .sensoryFeedback(trigger: dragged == nil) { _, ended in .impact(flexibility: .soft, intensity: ended ? 0.8 : 0.5) }
        .background(Color(.systemBackground))
        .gesture(DragGesture(minimumDistance: 25).onEnded { if $0.translation.height > 60, $0.translation.height > abs($0.translation.width) { player.isOpen = false } })
        .sheet(isPresented: $opensEqualizer) { EqualizerView() }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // More would push the buttons off the screen.
    }

    private func position(_ song: Song) -> some View {
        VStack(spacing: 0) {
            Slider(value: Binding { dragged ?? min(player.time, song.length) } set: { dragged = $0 }, in: 0...max(song.length, 1)) { isDragging in
                if !isDragging, let dragged { player.seek(to: dragged); self.dragged = nil }
            }
            .tint(.red).accessibilityLabel("Position").accessibilityValue(clock(player.time))
            HStack {
                Text(clock(dragged ?? player.time))
                Spacer()
                Text("-" + clock(song.length - (dragged ?? player.time)))
            }
            .font(.caption).monospacedDigit().foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    private func icon(_ name: String, _ font: Font = .title3) -> some View {
        Image(systemName: name).font(font).frame(width: 44, height: 44).contentShape(.rect)
    }
}

/// The iPhone's own volume, the same as the buttons on its side.
private struct VolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView()
        view.tintColor = .secondaryLabel
        return view
    }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}

private struct SpeakerPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .label
        view.activeTintColor = .systemRed
        return view
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

/// The small player above the tabs, while your own music plays.
struct SongMiniPlayer: View {
    @Environment(SongPlayer.self) private var player
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 10) {
                if let song = player.song { SongPicture(song: song, width: 36) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(player.song?.title ?? "").font(.footnote.weight(.semibold)).lineLimit(1)
                    if let artist = player.song?.artist, !artist.isEmpty { Text(artist).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Now playing: \(player.song?.title ?? "")").accessibilityHint("Opens the player")
            .accessibilityAddTraits(.isButton).accessibilityAction { player.isOpen = true }
            Button { player.togglePlay() } label: {
                Image(systemName: player.isPaused ? "play.fill" : "pause.fill").font(.title3).contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel(player.isPaused ? "Play" : "Pause")
            if placement != .inline {
                Button { player.next() } label: { Image(systemName: "forward.fill").font(.body).frame(width: 44, height: 44).contentShape(.rect) }
                    .disabled(!player.hasNext).opacity(player.hasNext ? 1 : 0.35).accessibilityLabel("Next")
                Button { player.close() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44).contentShape(.rect) }
                    .accessibilityLabel("Stop and close")
            }
        }
        .buttonStyle(ControlStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.leading, 12).padding(.trailing, 4)
        .contentShape(.rect)
        .onTapGesture { player.isOpen = true }
        .simultaneousGesture(DragGesture(minimumDistance: 15).onEnded { move in
            guard abs(move.translation.height) > abs(move.translation.width) else { return }
            if move.translation.height < -20 { player.isOpen = true } else if move.translation.height > 20 { player.close() }
        })
    }
}
