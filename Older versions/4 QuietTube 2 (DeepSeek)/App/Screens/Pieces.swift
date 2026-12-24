import ImageIO
import SwiftUI

/// A picture from the internet, prepared off the main thread so scrolling stays smooth.
struct RemoteImage: View {
    let url: URL?
    var fallback: URL?
    var width: CGFloat = 440
    @State private var image: UIImage?
    @State private var tries = 0

    var body: some View {
        // The empty colour decides the size; the picture only fills it.
        Color(.secondarySystemFill)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipped()
            .onReceive(NotificationCenter.default.publisher(for: .internetIsBack)) { _ in if image == nil { tries += 1 } }
            .task(id: "\(tries) \(url?.absoluteString ?? "")") {
                if let url, let ready = Pictures.ready(url, width) { image = ready; return }
                image = nil
                var found: UIImage?
                if let url { found = await Pictures.load(url, width) }
                if found == nil, let fallback, !Task.isCancelled { found = await Pictures.load(fallback, width) }
                if !Task.isCancelled { withAnimation(.easeOut(duration: 0.15)) { image = found } }
            }
    }
}

enum Pictures {
    private static let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 120_000_000
        return cache
    }()
    private static func key(_ url: URL, _ width: CGFloat) -> NSString { "\(Int(width)) \(url.absoluteString)" as NSString }

    static func ready(_ url: URL, _ width: CGFloat) -> UIImage? { memory.object(forKey: key(url, width)) }

    static func load(_ url: URL, _ width: CGFloat) async -> UIImage? {
        guard let (data, answer) = try? await URLSession.shared.data(from: url),
              (answer as? HTTPURLResponse)?.statusCode ?? 200 == 200 else { return nil }
        let settings: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true,
                                         kCGImageSourceThumbnailMaxPixelSize: width * 3]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else { return nil }
        let image = UIImage(cgImage: picture)
        memory.setObject(image, forKey: key(url, width), cost: picture.bytesPerRow * picture.height)
        return image
    }
}

struct Avatar: View {
    let url: URL?
    var size: CGFloat = 40
    var body: some View { RemoteImage(url: url, width: size).frame(width: size, height: size).clipShape(.circle) }
}

/// Video picture with its length, or LIVE, and a red line for how much was watched.
struct Thumbnail: View {
    @Environment(Library.self) private var library
    let video: Video
    var width: CGFloat = 440

    var body: some View {
        RemoteImage(url: video.thumbnail, fallback: URL(string: "https://i.ytimg.com/vi/\(video.id)/hqdefault.jpg"), width: width)
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay(alignment: .bottomTrailing) {
                if video.isLive || !video.length.isEmpty {
                    Text(video.isLive ? "LIVE" : video.length)
                        .font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(video.isLive ? Color.red : .black.opacity(0.75), in: .rect(cornerRadius: 4))
                        .padding(6)
                }
            }
            .overlay(alignment: .bottomLeading) {
                let part = library.progress(of: video.id)
                if part > 0.01 {
                    GeometryReader { box in
                        Rectangle().fill(.red).frame(width: box.size.width * part, height: 3)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
            }
    }
}

/// Big style, for Home and Search.
struct VideoCard: View {
    @Environment(Player.self) private var player
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    let video: Video

    var body: some View {
        Button { player.play(video) } label: {
            VStack(spacing: 10) {
                Thumbnail(video: video).clipShape(.rect(cornerRadius: 14))
                HStack(alignment: .top, spacing: 12) {
                    if video.channelLink != nil { Avatar(url: video.avatar, size: 38) }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(video.title).font(.headline).lineLimit(size.isAccessibilitySize ? 5 : 2)
                        Text([video.channel, video.details].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(size.isAccessibilitySize ? 4 : 2)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(CardStyle())
        // The channel's own button lies over its picture, a bit bigger than it looks.
        .overlay(alignment: .top) {
            if let channel = video.channelLink {
                Color.clear.aspectRatio(16 / 9, contentMode: .fit).allowsHitTesting(false)
                    .overlay(alignment: .bottomLeading) {
                        Button { router.open(.channel(channel)) } label: { Color.clear.frame(width: 48, height: 52).contentShape(.rect) }
                            .buttonStyle(.plain).offset(x: -5, y: 54)
                    }
            }
        }
        .padding(.horizontal)
        .spoken(video) { player.play(video) } openChannel: { router.open(.channel($0)) }
        .contextMenu { VideoMenu(video: video) }
    }
}

/// A light answer to the touch, like in Apple's own apps.
private struct CardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1).scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Picture beside the text, or above it when the text is very large.
struct RowLayout<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder let content: Content
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout { content }
    }
}

/// The grey buttons under a video.
struct PillLabel: View {
    let title: String
    let icon: String
    var body: some View {
        HStack(spacing: 8) { Image(systemName: icon).imageScale(.medium); if !title.isEmpty { Text(title) } }
            .font(.subheadline.weight(.medium)).foregroundStyle(Color.primary)
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background(Color(.secondarySystemFill), in: .capsule)
            .frame(minHeight: 44).contentShape(.rect)
    }
}

/// Small style, for playlists, history and suggestions next to a video.
struct VideoRow: View {
    @Environment(Player.self) private var player
    let video: Video
    /// Lists that play on from here say how. Otherwise only this video starts.
    var start: (() -> Void)?
    var remove: (() -> Void)?
    var removeTitle = "Remove from Up next"
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let isBig = size.isAccessibilitySize
        let isPlaying = player.video?.id == video.id
        Button { if let start { start() } else { player.play(video) } } label: {
            RowLayout {
                Thumbnail(video: video, width: isBig ? 440 : 160).frame(maxWidth: isBig ? .infinity : 160)
                    .overlay {
                        if isPlaying {
                            Image(systemName: "waveform").font(.title2.bold()).foregroundStyle(.white)
                                .symbolEffect(.variableColor.iterative, isActive: !player.isPaused)
                                .frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.45))
                        }
                    }
                    .clipShape(.rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text(video.title).font(.subheadline.weight(.semibold)).lineLimit(isBig ? 5 : 3)
                    if !video.channel.isEmpty { Text(video.channel).font(.caption).foregroundStyle(.secondary).lineLimit(isBig ? 2 : 1) }
                    if !video.details.isEmpty { Text(video.details).font(.caption).foregroundStyle(.secondary).lineLimit(isBig ? 2 : 1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Now playing: \(video.spoken)" : video.spoken)
        .contextMenu {
            VideoMenu(video: video)
            if let remove { Button(removeTitle, systemImage: "minus.circle", role: .destructive, action: remove) }
        }
    }
}

extension Video {
    /// What VoiceOver says: the title first.
    var spoken: String {
        [title, channel, isLive ? "live" : length, details].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

private extension View {
    func spoken(_ video: Video, play: @escaping () -> Void, openChannel: @escaping (Channel) -> Void) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(video.spoken).accessibilityAddTraits(.isButton)
            .accessibilityAction { play() }
            .accessibilityActions { if let channel = video.channelLink { Button("Go to channel") { openChannel(channel) } } }
    }
}

struct VideoMenu: View {
    @Environment(Player.self) private var player
    @Environment(Library.self) private var library
    @Environment(Router.self) private var router
    @Environment(Account.self) private var account
    @Environment(YouTubeOffline.self) private var youtubeOffline
    let video: Video
    @State private var asksToRemove = false

    var body: some View {
        // iOS colours menu pictures like the app's red, which would look like "delete".
        Group { items }.tint(.primary)
            .confirmationDialog("Remove this video from offline?", isPresented: $asksToRemove, titleVisibility: .visible) {
                Button("Remove offline", role: .destructive) { youtubeOffline.remove(video.id) }
            } message: { Text("The saved sound is deleted from this iPhone. You can save it again any time.") }
    }

    @ViewBuilder private var items: some View {
        Button("Play next", systemImage: "text.line.first.and.arrowtriangle.forward") { player.playNext(video) }
        Button("Play last", systemImage: "text.line.last.and.arrowtriangle.forward") { player.playLast(video) }
        if youtubeOffline.isSaved(video.id) {
            Button("Remove offline", systemImage: "trash") { asksToRemove = true }
        } else if youtubeOffline.isSaving(video.id) {
            Button("Cancel download", systemImage: "xmark.circle") { youtubeOffline.cancel(video.id) }
        } else if !video.isLive {
            Button("Download for offline", systemImage: "arrow.down.circle") { youtubeOffline.save(video) }
        }
        if account.isSignedIn {
            Button("Save to playlist", systemImage: "text.badge.plus") { account.saving = video }
        }
        if let channel = video.channelLink {
            Button("Go to channel", systemImage: "person.crop.circle") { player.isOpen = false; router.open(.channel(channel)) }
            if account.isSignedIn {
                let isOn = account.isSubscribed(to: channel)
                // Whether you are subscribed is only sure once your channels are loaded; the channel's page always knows.
                if !isOn { Button("Subscribe", systemImage: "person.badge.plus") { account.subscribe(to: channel, true) } }
            } else {
                Button(library.follows(channel) ? "Stop following" : "Follow channel",
                       systemImage: library.follows(channel) ? "person.badge.minus" : "person.badge.plus") { library.toggleFollow(channel) }
            }
        }
        ShareLink(item: video.link)
    }
}

/// Subscribes on YouTube when you are signed in. Otherwise it follows on this phone only.
struct FollowButton: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    let channel: Channel
    /// What YouTube said about this channel, where it is known.
    var isSubscribed = false
    @State private var asksToStop = false

    var body: some View {
        let mine = account.isSignedIn
        let follows = mine ? account.isSubscribed(to: channel, known: isSubscribed) : library.follows(channel)
        Button {
            if !mine { library.toggleFollow(channel) } else if follows { asksToStop = true } else {
                account.subscribe(to: channel, true)
            }
        } label: {
            Text(mine ? (follows ? "Subscribed" : "Subscribe") : (follows ? "Following" : "Follow")).font(.subheadline.weight(.semibold))
                .foregroundStyle(follows ? Color.primary : Color(.systemBackground))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(follows ? Color(.secondarySystemFill) : .primary, in: .capsule)
                .frame(minHeight: 44).contentShape(.rect)
        }
            .buttonStyle(.plain).fixedSize()
            .sensoryFeedback(.selection, trigger: follows)
            .confirmationDialog("Unsubscribe from \(channel.name)?", isPresented: $asksToStop, titleVisibility: .visible) {
                Button("Unsubscribe", role: .destructive) {
                    account.subscribe(to: channel, false) {
                        // Also followed on this phone, from before you signed in: it would stay in Following.
                        if library.follows(channel) { library.toggleFollow(channel) }
                    }
                }
            }
    }
}

struct ChannelRow: View {
    @Environment(Router.self) private var router
    let channel: Channel
    var body: some View {
        HStack(spacing: 14) {
            Button { router.open(.channel(channel)) } label: {
                HStack(spacing: 14) {
                    Avatar(url: channel.avatar, size: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(channel.name).font(.headline).multilineTextAlignment(.leading)
                        if !channel.subscribers.isEmpty { Text(channel.subscribers).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            FollowButton(channel: channel)
        }
    }
}

struct PlaylistRow: View {
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    let playlist: Playlist
    var body: some View {
        Button { router.open(.playlist(playlist)) } label: {
            RowLayout {
                RemoteImage(url: playlist.picture, width: size.isAccessibilitySize ? 440 : 160)
                    .aspectRatio(16 / 9, contentMode: .fit).frame(maxWidth: size.isAccessibilitySize ? .infinity : 160)
                    .overlay(alignment: .bottomTrailing) {
                        Label(playlist.count, systemImage: "list.bullet").font(.caption2.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(.black.opacity(0.75), in: .rect(cornerRadius: 4)).padding(6)
                    }
                    .clipShape(.rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text(playlist.title).font(.subheadline.weight(.semibold)).lineLimit(size.isAccessibilitySize ? 5 : 3)
                    Text(playlist.channel.isEmpty ? "Playlist" : "\(playlist.channel) · Playlist").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
