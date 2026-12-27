import SwiftUI
import UniformTypeIdentifiers

/// Your own music, kept on this phone.
struct OfflineView: View {
    @Environment(SongStore.self) private var store
    @Environment(SongPlayer.self) private var player
    @Environment(YouTubeOffline.self) private var youtube
    @State private var picksFiles = false
    @State private var opensEqualizer = false
    @State private var opensAuto = false
    @State private var leaving: Song?

    var body: some View {
        @Bindable var store = store
        List {
            title.listRowSeparator(.hidden).listRowInsets(.init(top: 2, leading: 16, bottom: 6, trailing: 16))
            if store.adding > 0 {
                Label { Text("Adding your music…") } icon: { ProgressView() }
                    .font(.subheadline).foregroundStyle(.secondary).listRowSeparator(.hidden)
            }
            if !store.songs.isEmpty {
                HStack {
                    Button { if let first = store.songs.first { player.play(first, in: store.songs) } } label: { wide("Play", "play.fill") }
                        .buttonStyle(.borderedProminent)
                    Button { player.shuffle(store.songs) } label: { wide("Shuffle", "shuffle") }
                        .buttonStyle(.bordered)
                }
                .listRowSeparator(.hidden).listRowInsets(.init(top: 4, leading: 16, bottom: 8, trailing: 16))
                ForEach(store.songs) { song in
                    SongRow(song: song) { player.play(song, in: store.songs) }
                        .listRowSeparator(.hidden).listRowInsets(.init(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .swipeActions { Button("Delete", systemImage: "trash") { leaving = song }.tint(.red) }
                        .contextMenu {
                            Group {
                                ShareLink(item: store.file(of: song))
                                Button("Delete from iPhone", systemImage: "trash", role: .destructive) { leaving = song }
                            }
                            .tint(.primary)
                        }
                }
                Text("\(store.songs.count == 1 ? "1 song" : "\(store.songs.count) songs") · \(Int64(store.size).formatted(.byteCount(style: .file)))\nYou can also put music into the UTube folder in the Files app.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).listRowSeparator(.hidden)
            }
            if !youtube.videos.isEmpty || !youtube.saving.isEmpty { savedSection }
            if store.songs.isEmpty && store.hasLooked && store.adding == 0 && youtube.videos.isEmpty && youtube.saving.isEmpty {
                ScreenNote(title: "Your music, without internet", icon: "music.note",
                           text: "Add MP3, M4A, FLAC or WAV files from this iPhone, iCloud Drive or a folder. They stay on the phone and play anywhere.") {
                    Button("Add music") { picksFiles = true }.buttonStyle(.borderedProminent)
                }
                .noteRow()
            }
        }
        .listStyle(.plain).environment(\.defaultMinListRowHeight, 0).measuresNotes()
        .refreshable { await store.look() }
        .floatingTop()
        .task {
            await store.look()
            #if DEBUG
            if TestSupport.startsASong, player.song == nil, let first = store.songs.first { player.play(first, in: store.songs) }
            #endif
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.willEnterForegroundNotification)) { _ in Task { await store.look() } }
        .fileImporter(isPresented: $picksFiles, allowedContentTypes: [.audio, .folder], allowsMultipleSelection: true) { result in
            if case .success(let files) = result { Task { await store.add(files) } }
        }
        .sheet(isPresented: $opensEqualizer) { EqualizerView() }
        .sheet(isPresented: $opensAuto) { AutoDownloadView() }
        .confirmationDialog("Delete \u{201C}\(leaving?.title ?? "")\u{201D} from this iPhone?", isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } },
                            titleVisibility: .visible, presenting: leaving) { song in
            Button("Delete", role: .destructive) { player.removed(song); withAnimation(.snappy) { store.delete(song) } }
        } message: { _ in Text("The file is removed from the app. A copy elsewhere stays.") }
        .alert("Offline music", isPresented: Binding { store.problem != nil || player.problem != nil || youtube.problem != nil } set: { if !$0 { store.problem = nil; player.problem = nil; youtube.problem = nil } }) {
            Button("OK") {}
        } message: { Text(store.problem ?? player.problem ?? youtube.problem ?? "") }
    }

    /// YouTube videos saved for listening without internet, above your own music.
    @ViewBuilder private var savedSection: some View {
        Text("From YouTube").font(.headline).accessibilityAddTraits(.isHeader)
            .listRowSeparator(.hidden).listRowInsets(.init(top: 18, leading: 16, bottom: 2, trailing: 16))
        if !youtube.videos.isEmpty {
            HStack {
                Button { let list = youtube.songs; player.play(list[0], in: list, from: youtube) } label: { wide("Play", "play.fill") }
                    .buttonStyle(.borderedProminent)
                Button { player.shuffle(youtube.songs, from: youtube) } label: { wide("Shuffle", "shuffle") }
                    .buttonStyle(.bordered)
            }
            .listRowSeparator(.hidden).listRowInsets(.init(top: 4, leading: 16, bottom: 8, trailing: 16))
        }
        ForEach(Array(youtube.saving.keys), id: \.self) { id in
            if let video = youtube.saving[id] {
                SavingRow(video: video) { youtube.cancel(id) }
                    .listRowSeparator(.hidden).listRowInsets(.init(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
        }
        ForEach(youtube.videos) { saved in
            SavedRow(saved: saved) {
                guard let song = youtube.songs.first(where: { $0.id == saved.file }) else { return }
                if player.song?.id == song.id { player.isOpen = true } else { player.play(song, in: youtube.songs, from: youtube) }
            }
            .listRowSeparator(.hidden).listRowInsets(.init(top: 6, leading: 16, bottom: 6, trailing: 16))
            .swipeActions { Button("Delete", systemImage: "trash") { youtube.remove(saved.id) }.tint(.red) }
            .contextMenu {
                Button("Remove offline", systemImage: "trash", role: .destructive) { youtube.remove(saved.id) }.tint(.primary)
            }
        }
    }

    /// Part of the list, so it scrolls away with it.
    private var title: some View {
        HStack(spacing: 10) {
            Text("Offline").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            GlassEffectContainer(spacing: 0) {
                HStack(spacing: 10) {
                    if store.songs.count > 1 {
                        Menu {
                            Picker("Sort by", selection: Bindable(store).order) { ForEach(SongStore.Order.allCases, id: \.self) { Text($0.rawValue) } }
                        } label: { icon("arrow.up.arrow.down") }
                            .accessibilityLabel("Sort")
                    }
                    Button { opensAuto = true } label: { icon("arrow.down.to.line") }.accessibilityLabel("Auto-download")
                    Button { opensEqualizer = true } label: { icon("slider.vertical.3") }.accessibilityLabel("Equalizer")
                    Button { picksFiles = true } label: { icon("plus") }.accessibilityLabel("Add music")
                }
            }
            .buttonStyle(.glass).buttonBorderShape(.circle).tint(.primary)
        }
    }
    /// Not a Label: a list colours its picture red, which can't be seen on the red button.
    private func wide(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 8) { Image(systemName: icon); Text(title) }.frame(maxWidth: .infinity)
    }
    private func icon(_ name: String) -> some View { Image(systemName: name).font(.body.weight(.medium)).frame(width: 22, height: 26) }
}

struct SongPicture: View {
    @Environment(SongStore.self) private var store
    @Environment(YouTubeOffline.self) private var youtube
    let song: Song
    let width: CGFloat
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(.secondarySystemFill)
            if let image { Image(uiImage: image).resizable().scaledToFill() } else {
                Image(systemName: "music.note").font(.system(size: width * 0.36)).foregroundStyle(.secondary)
            }
        }
        .frame(width: width, height: width).clipShape(.rect(cornerRadius: max(6, width * 0.06)))
        .accessibilityHidden(true)
        .task(id: song.id) {
            let saved = youtube.picture(of: song)
            let (file, size) = (FileManager.default.fileExists(atPath: saved.path(percentEncoded: false)) ? saved : store.picture(of: song), width * 3)
            image = await Task.detached { await UIImage(contentsOfFile: file.path(percentEncoded: false))?.byPreparingThumbnail(ofSize: CGSize(width: size, height: size)) }.value
        }
    }
}

private struct SongRow: View {
    @Environment(SongPlayer.self) private var player
    let song: Song
    let start: () -> Void

    var body: some View {
        let isPlaying = player.song?.id == song.id
        Button { isPlaying ? player.isOpen = true : start() } label: {
            HStack(spacing: 12) {
                SongPicture(song: song, width: 50).overlay {
                    if isPlaying {
                        Image(systemName: "waveform").font(.title3.bold()).foregroundStyle(.white)
                            .symbolEffect(.variableColor.iterative, isActive: !player.isPaused)
                            .frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.45), in: .rect(cornerRadius: 6))
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title).font(.subheadline.weight(.semibold)).foregroundStyle(isPlaying ? Color.red : .primary).lineLimit(2)
                    if !song.artist.isEmpty { Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(clock(song.length)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TouchStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([isPlaying ? "Now playing: \(song.title)" : song.title, song.artist, clock(song.length)].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isPlaying ? player.isOpen = true : start() }
    }
}

/// A YouTube video saved for offline, in the Offline tab.
private struct SavedRow: View {
    @Environment(SongPlayer.self) private var player
    @Environment(YouTubeOffline.self) private var youtube
    let saved: YouTubeOffline.Saved
    let start: () -> Void

    var body: some View {
        let song = youtube.songs.first { $0.id == saved.file }
        let isPlaying = song != nil && player.song?.id == saved.file
        Button(action: start) {
            HStack(spacing: 12) {
                SongPicture(song: song ?? Song(id: saved.file, title: saved.title, artist: saved.channel, length: saved.seconds), width: 50)
                    .overlay {
                        if isPlaying {
                            Image(systemName: "waveform").font(.title3.bold()).foregroundStyle(.white)
                                .symbolEffect(.variableColor.iterative, isActive: !player.isPaused)
                                .frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.45), in: .rect(cornerRadius: 6))
                        }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(saved.title).font(.subheadline.weight(.semibold)).foregroundStyle(isPlaying ? Color.red : .primary).lineLimit(2)
                    Text([saved.channel, saved.isAuto == true ? "Auto-download" : ""].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(clock(saved.seconds)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TouchStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([isPlaying ? "Now playing: \(saved.title)" : saved.title, saved.channel, clock(saved.seconds)].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { start() }
    }
}

/// A YouTube video being saved right now.
private struct SavingRow: View {
    let video: Video
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Color(.secondarySystemFill)
                ProgressView().controlSize(.regular)
            }
            .frame(width: 50, height: 50).clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(video.title.isEmpty ? "Saving video…" : video.title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).lineLimit(2)
                Text("Saving for offline…").font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: cancel) { Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary).frame(width: 44, height: 44) }
                .accessibilityLabel("Cancel download")
        }
        .accessibilityElement(children: .combine)
    }
}
