import SwiftUI

struct PlayerView: View {
    @Environment(Player.self) private var player
    @State private var fillsUpright = false

    var body: some View {
        GeometryReader { screen in
            let sideways = screen.size.width > screen.size.height
            let full = sideways || (fillsUpright && player.isUpright)
            VStack(spacing: 0) {
                ZStack {
                    Color.black
                    PlayerSurface(player: player, isBig: true)
                    if let video = player.video, !player.hasStarted {
                        Thumbnail(video: video).overlay(.black.opacity(0.25)).allowsHitTesting(false)
                    }
                    PlayerControls(isFull: full) { goFull(!full) }
                        .padding(.horizontal, sideways ? 44 : 0)
                        .padding(.vertical, full ? (sideways ? 12 : 54) : 0)
                }
                .frame(height: full ? nil : videoHeight(screen.size.width))
                .clipped()
                .animation(.snappy, value: player.isUpright)
                // Kept but folded away in full screen, so it is where you left it when you come back.
                if let video = player.video {
                    VideoDetails(video: video, isFolded: full).id(video.id)
                        .frame(height: full ? 0 : nil)
                        .opacity(full ? 0 : 1).allowsHitTesting(!full).accessibilityHidden(full)
                }
            }
            .background { full ? Color.black.ignoresSafeArea() : nil }
            .ignoresSafeArea(edges: full ? .all : [])
            .statusBarHidden(full)
            .persistentSystemOverlays(full ? .hidden : .automatic)
        }
        .savesVideos(isInFront: player.isOpen)
        .showsRules(isInFront: player.isOpen, undoAbove: 20)
        .background { VStack(spacing: 0) { Color.black.frame(height: 200); Color(.systemBackground) }.ignoresSafeArea() }
    }

    /// Upright videos get a taller place, but leave room for the text below.
    private func videoHeight(_ width: CGFloat) -> CGFloat { width * (player.isUpright ? 1.1 : 9 / 16) }

    private func goFull(_ full: Bool) {
        if full && !player.isUpright { return ScreenTurning.turn(sideways: true) }
        withAnimation(.snappy) { fillsUpright = full }
        // An upright video can follow a wide one while the screen is still sideways.
        if !full { ScreenTurning.turn(sideways: false) }
    }
}

/// Buttons on top of the video. They hide by themselves while it plays.
struct PlayerControls: View {
    @Environment(Player.self) private var player
    let isFull: Bool
    let toggleFull: () -> Void
    @State private var isShown = true
    @State private var dragged: Double?
    @State private var hideAt = Date.distantFuture
    @State private var jump: Int?
    @State private var jumpEnd: Task<Void, Never>?
    @GestureState private var isHeld = false

    var body: some View {
        ZStack {
            HStack(spacing: 0) { tapArea(-10); tapArea(10) }
                .gesture(swipe, isEnabled: isFull).simultaneousGesture(swipeUp, isEnabled: !isFull)
                .simultaneousGesture(hold).simultaneousGesture(pinch)
            if isHeld {
                Label("2× speed", systemImage: "forward.fill").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 6).background(.black.opacity(0.6), in: .capsule)
                    .frame(maxHeight: .infinity, alignment: .top).padding(.top, 14).allowsHitTesting(false)
            }
            if let jump {
                Label("\(abs(jump)) seconds", systemImage: jump < 0 ? "backward.fill" : "forward.fill")
                    .font(.headline).foregroundStyle(.white).shadow(radius: 4)
                    .frame(maxWidth: .infinity, alignment: jump < 0 ? .leading : .trailing).padding(.horizontal, 40)
                    .allowsHitTesting(false)
            }
            if let part = player.skippedPart {
                UndoPill(text: part.kind.skipped) { player.playSkippedPart() }
                    // In place of the time, so that it covers no button.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(.leading, 14).padding(.trailing, 56).padding(.bottom, isFull ? 50 : 38)
                    .zIndex(1)
            }
            if let problem = player.problem { trouble(problem) } else if !visible && player.isWaiting {
                ProgressView().controlSize(.large).tint(.white)
            }
            // Hidden buttons stay in place, so an open settings menu is not closed with them.
            ZStack {
                if player.problem == nil {
                    LinearGradient(colors: [.black.opacity(0.45), .black.opacity(0.15), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                        .allowsHitTesting(false).padding(-60)
                    middle
                }
                VStack { top; Spacer(); if player.problem == nil { bottom } }
            }
            .opacity(showsButtons ? 1 : 0).allowsHitTesting(showsButtons).accessibilityHidden(!showsButtons)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .animation(.easeOut(duration: 0.18), value: visible)
        .animation(.easeOut(duration: 0.18), value: player.skippedPart)
        .task(id: hideAt) {
            try? await Task.sleep(for: .seconds(max(0, hideAt.timeIntervalSinceNow)))
            if !Task.isCancelled && dragged == nil && !player.isPaused && !UIAccessibility.isVoiceOverRunning { isShown = false }
        }
        .onChange(of: isHeld) { player.hurry(isHeld) }
        .sensoryFeedback(trigger: isHeld) { _, held in held ? .impact(weight: .medium, intensity: 0.8) : .impact(flexibility: .soft, intensity: 0.5) }
        .sensoryFeedback(trigger: jump) { _, new in new == nil ? nil : .impact(flexibility: .soft, intensity: 0.8) }
        .sensoryFeedback(trigger: dragged == nil) { _, ended in .impact(flexibility: .soft, intensity: ended ? 0.8 : 0.5) }
        .sensoryFeedback(trigger: atEdge) { _, edge in edge ? .impact(flexibility: .rigid, intensity: 0.6) : nil }
        .onChange(of: showsButtons, initial: true) { player.raiseCaptions(showsButtons) }
        .onChange(of: player.hasStarted) { player.raiseCaptions(showsButtons) }
        .onDisappear { player.raiseCaptions(false) }
        .onChange(of: isFull) { if !isFull { player.fills = false } }
        .onChange(of: player.isPaused) { if player.isPaused { isShown = true } else { keepAwhile() } }
        .onChange(of: player.hasStarted, initial: true) { if player.hasStarted { keepAwhile() } else { isShown = true } }
    }

    private var visible: Bool { isShown || dragged != nil || player.isFinished }
    private var showsButtons: Bool { visible || player.problem != nil }
    private func keepAwhile() { isShown = true; hideAt = .now + 3 }

    /// One tap shows or hides the buttons, two taps jump ten seconds.
    private func tapArea(_ seconds: Int) -> some View {
        Color.clear.contentShape(.rect)
            .onTapGesture(count: 2) { jump(by: seconds) }
            .onTapGesture {
                // Right after a jump, every further tap on the same side adds ten more.
                if let jump, (jump < 0) == (seconds < 0) { self.jump(by: seconds) } else if isShown { isShown = false } else { keepAwhile() }
            }
    }

    private func jump(by seconds: Int) {
        player.seek(to: player.time + Double(seconds))
        let sameWay = jump.map { ($0 < 0) == (seconds < 0) } ?? false
        jump = (sameWay ? jump! : 0) + seconds
        jumpEnd?.cancel()
        jumpEnd = Task {
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { jump = nil }
        }
    }

    /// Two fingers fill the whole screen with the picture, or show all of it again.
    private var pinch: some Gesture {
        MagnifyGesture().onEnded { if isFull && abs($0.magnification - 1) > 0.1 { player.fills = $0.magnification > 1 } }
    }

    /// Holding a finger on the video plays it at double speed until you let go.
    private var hold: some Gesture {
        LongPressGesture(minimumDuration: 0.4).sequenced(before: DragGesture(minimumDistance: 0))
            .updating($isHeld) { value, isHeld, _ in if case .second(true, _) = value { isHeld = true } }
    }

    /// Down leaves full screen.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20).onEnded { move in
            let (x, y) = (move.translation.width, move.translation.height)
            if y > 50, y > abs(x) * 1.5 { toggleFull() }
        }
    }
    /// Up fills the screen. Down belongs to iOS, which lets the whole player follow the finger.
    private var swipeUp: some Gesture {
        DragGesture(minimumDistance: 20).onEnded { move in
            let (x, y) = (move.translation.width, move.translation.height)
            if y < -50, -y > abs(x) * 1.5 { toggleFull() }
        }
    }

    private var top: some View {
        HStack {
            Button { if isFull { toggleFull() } else { player.isOpen = false } } label: { icon("chevron.down") }
                .accessibilityLabel(isFull ? "Leave full screen" : "Make small")
            if isFull { Text(player.video?.title ?? "").font(.subheadline.weight(.semibold)).lineLimit(1) }
            Spacer()
            PlayerMenu { icon("gearshape") }
        }
        .buttonStyle(ControlStyle(isFelt: false))
        .padding(.horizontal, 6)
    }

    private var middle: some View {
        HStack(spacing: 44) {
            Button { player.previous(); keepAwhile() } label: { icon("backward.end.fill", .title2) }
                .disabled(player.isLive && !player.hasEarlier).opacity(player.isLive && !player.hasEarlier ? 0.4 : 1).accessibilityLabel("Previous")
            Button { player.togglePlay(); keepAwhile() } label: {
                ZStack {
                    if player.isWaiting && !player.isPaused { ProgressView().controlSize(.large).tint(.white) } else {
                        Image(systemName: player.isFinished ? "arrow.counterclockwise" : player.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 34)).contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 68, height: 68).contentShape(.circle)
            }
            .accessibilityLabel(player.isPaused ? "Play" : "Pause")
            Button { player.next(); keepAwhile() } label: { icon("forward.end.fill", .title2) }
                .disabled(!player.hasNext).opacity(player.hasNext ? 1 : 0.4).accessibilityLabel("Next")
        }
        .buttonStyle(ControlStyle())
    }

    private var bottom: some View {
        VStack(spacing: 0) {
            HStack {
                if player.isLive {
                    // Goes back to now after a pause.
                    Button { player.goLive(); keepAwhile() } label: {
                        HStack(spacing: 5) {
                            Circle().fill(player.isBehind ? Color.gray : .red).frame(width: 8, height: 8)
                            Text(player.isBehind ? "Go to live" : "LIVE")
                        }
                        .font(.caption.bold()).frame(minHeight: 44).contentShape(.rect)
                    }
                    .accessibilityLabel(player.isBehind ? "Go to live" : "Live")
                } else {
                    Text("\(clock(dragged ?? player.time)) / \(clock(player.length))").font(.caption.weight(.medium)).monospacedDigit()
                        .opacity(player.length > 0 && player.skippedPart == nil ? 1 : 0)
                }
                Spacer()
                Button(action: toggleFull) { icon(isFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") }
                    .accessibilityLabel(isFull ? "Leave full screen" : "Full screen")
            }
            .padding(.leading, 14).padding(.trailing, 6)
            bar
        }
    }

    /// The finger reached the beginning or the end of the bar.
    private var atEdge: Bool { dragged.map { $0 <= 0 || $0 >= player.length } ?? false }
    private var handle: CGFloat { dragged == nil ? 13 : 20 }
    private func line(_ width: CGFloat, _ color: Color) -> some View {
        Capsule().fill(color).frame(width: max(0, width), height: 4)
    }

    private var bar: some View {
        GeometryReader { box in
            let total = max(player.length, 0.1)
            let place = min(1, (dragged ?? player.time) / total)
            ZStack(alignment: .leading) {
                line(box.size.width, .white.opacity(0.3))
                line(box.size.width * min(1, player.buffered / total), .white.opacity(0.4))
                line(box.size.width * place, .red)
                Circle().fill(.red).frame(width: handle, height: handle).offset(x: box.size.width * place - handle / 2).animation(.spring(duration: 0.25, bounce: 0.4), value: handle)
            }
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { dragged = max(0, min(1, $0.location.x / box.size.width)) * total }
                .onEnded { _ in if let dragged { player.seek(to: dragged) }; dragged = nil; keepAwhile() })
        }
        .frame(height: 36).padding(.horizontal, 14).padding(.bottom, isFull ? 14 : 2)
        .opacity(player.length > 0 && !player.isLive ? 1 : 0).allowsHitTesting(!player.isLive)
        .accessibilityElement().accessibilityLabel("Position").accessibilityValue(clock(player.time))
        .accessibilityAdjustableAction { player.seek(to: player.time + ($0 == .increment ? 10 : -10)) }
    }

    private func trouble(_ problem: Player.Problem) -> some View {
        VStack(spacing: 8) {
            Text(problem.title).font(.headline)
            if !problem.detail.isEmpty { Text(problem.detail).font(.footnote).foregroundStyle(.white.opacity(0.8)).lineLimit(3) }
            HStack {
                Button("Try again") { player.tryAgain() }
                if player.hasNext { Button("Next video") { player.next() } }
            }
            .buttonStyle(.bordered).tint(.white)
        }
        .multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.75))
    }

    private func icon(_ name: String, _ font: Font = .body.weight(.semibold)) -> some View {
        Image(systemName: name).font(font).frame(width: 44, height: 44).contentShape(.rect)
    }
}

func clock(_ seconds: Double) -> String {
    let s = Int(max(0, seconds.isFinite ? seconds : 0))
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}

let qualityNames = ["highres": "4320p", "hd2160": "2160p", "hd1440": "1440p", "hd1080": "1080p", "hd720": "720p",
                            "large": "480p", "medium": "360p", "small": "240p", "tiny": "144p", "auto": "Automatic"]

/// Speed, captions and quality, for all videos or for one channel, and what happens by itself.
struct PlayerMenu<Icon: View>: View {
    @Environment(Player.self) private var player
    @ViewBuilder let icon: Icon

    var body: some View {
        @Bindable var player = player
        Menu {
            Picker(selection: Binding { player.options.speed } set: { player.setSpeed($0) }) {
                ForEach([0.5, 0.75, 1, 1.25, 1.5, 1.75, 2], id: \.self) { Text($0 == 1 ? "Normal" : "\($0.formatted())×").tag($0) }
            } label: { Label("Speed", systemImage: "speedometer") }
            if !player.options.captions.isEmpty {
                Picker(selection: Binding { player.options.caption } set: { player.setCaption($0) }) {
                    Text("Off").tag("")
                    ForEach(player.options.captions, id: \.code) { Text($0.name).tag($0.code) }
                } label: { Label("Captions", systemImage: "captions.bubble") }
            }
            if player.options.qualities.count > 1 {
                Picker(selection: Binding { player.options.quality } set: { player.setQuality($0) }) {
                    ForEach(player.options.qualities, id: \.self) { Text(qualityNames[$0] ?? $0).tag($0) }
                } label: { Label("Quality", systemImage: "slider.horizontal.3") }
            }
            if player.channel != nil {
                Toggle(isOn: Binding { player.keepsSettings } set: { player.keepSettings($0) }) {
                    Label("Keep for channel", systemImage: "pin")
                    Text("Speed, captions, quality")
                }
            }
            Divider()
            Toggle("Play next automatically", systemImage: "forward.end", isOn: $player.autoplay)
            Menu("Skip parts", systemImage: "forward.frame") { SkipToggles() }.menuActionDismissBehavior(.disabled)
        } label: { icon }
        .pickerStyle(.menu)
        .accessibilityLabel("Settings")
        .task(id: player.hasStarted) { if player.hasStarted { await player.loadOptions() } }
    }
}

/// Everything under the video.
struct VideoDetails: View {
    @Environment(Player.self) private var player
    @Environment(Router.self) private var router
    @Environment(Account.self) private var account
    @Environment(YouTubeOffline.self) private var youtubeOffline
    let video: Video
    /// Full screen: nothing of this may cover the video.
    var isFolded = false
    @Environment(\.dynamicTypeSize) private var size
    @State private var related = Feed()
    @State private var showsAbout = false
    @State private var showsComments = false
    @State private var showsAllMix = false
    @State private var showsAllQueue = false
    @State private var editsQueue = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(player.info?.title.isEmpty == false ? player.info!.title : video.title).font(.title3.bold())
                    .fixedSize(horizontal: false, vertical: true)
                Button { withAnimation(.snappy) { showsAbout.toggle() } } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(facts).lineLimit(showsAbout ? nil : 1).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.down").rotationEffect(.degrees(showsAbout ? 180 : 0))
                        }
                        .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityHint(showsAbout ? "Hides the description" : "Shows the description")
                if showsAbout, let about = player.info?.about, !about.isEmpty {
                    Text(linked(about, player.info?.aboutLinks ?? [])).font(.subheadline).textSelection(.enabled)
                        .environment(\.openURL, OpenURLAction(handler: open))
                }
                if let channel = player.info?.channel ?? video.channelLink {
                    let row = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
                    row {
                        Button { player.isOpen = false; router.open(.channel(channel)) } label: {
                            HStack(spacing: 12) {
                                Avatar(url: channel.avatar, size: 42)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(channel.name).font(.headline).lineLimit(1)
                                    if !channel.subscribers.isEmpty { Text(channel.subscribers).font(.caption).foregroundStyle(.secondary) }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                        }
                        .buttonStyle(.plain).contextMenu { ChannelActions(channel: channel, isSubscribed: player.info?.isSubscribed ?? false).tint(.primary) }
                        FollowButton(channel: channel, isSubscribed: player.info?.isSubscribed ?? false)
                    }
                }
                ScrollView(.horizontal) { HStack(spacing: 10) { pills }.padding(.horizontal) }
                    .scrollIndicators(.hidden).padding(.horizontal, -16).buttonStyle(TouchStyle())
            }
            .padding(.horizontal).padding(.top, 14)
            if !player.queue.isEmpty {
                section("Up next").overlay(alignment: .bottomTrailing) {
                    Button("Edit") { editsQueue = true }.font(.subheadline).frame(minHeight: 44).contentShape(.rect).padding(.horizontal).offset(y: 12)
                }
                LazyVStack(spacing: 14) {
                    ForEach(Array(player.queue.prefix(showsAllQueue ? 1000 : 10).enumerated()), id: \.element.id) { index, item in
                        VideoRow(video: item, start: { player.jump(to: index) }, remove: { player.removeFromQueue(item.id) })
                    }
                }
                .padding(.horizontal)
                if player.queue.count > 10 && !showsAllQueue {
                    Button("Show all \(player.queue.count)") { withAnimation(.snappy) { showsAllQueue = true } }
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
            }
            let next = player.queue.isEmpty && player.autoplay && player.info != nil ? player.upcoming.first : nil
            if let next {
                section("Up next")
                VideoRow(video: next, start: { player.next() }).padding(.horizontal)
            }
            let mix = player.similar.filter { $0.id != next?.id }
            if !mix.isEmpty {
                section("Similar music")
                LazyVStack(spacing: 14) { ForEach(mix.prefix(showsAllMix ? 50 : 4)) { VideoRow(video: $0) } }.padding(.horizontal)
                if !showsAllMix {
                    Button("Show all") { withAnimation(.snappy) { showsAllMix = true } }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
            }
            section("More videos")
            LazyVStack(spacing: 14) {
                ForEach(related.shown.compactMap(\.video).filter { $0.id != next?.id }) { item in VideoRow(video: item).onAppear { related.reached(.video(item)) } }
                if player.info == nil && player.infoFailed {
                    Button("Couldn't load this. Try again") { player.loadInfo() }.frame(minHeight: 80)
                } else if player.info == nil { LoadingShapes(kind: .rows) } else { FeedEnd(feed: related, emptyText: "No suggestions", shapes: .rows) {} }
            }
            .padding(.horizontal).padding(.bottom, 30)
        }
        .background(Color(.systemBackground))
        .onChange(of: isFolded) { if isFolded { showsComments = false; editsQueue = false; account.saving = nil; router.showsRules = false } }
        .onChange(of: player.info?.related.items.count, initial: true) {
            if let page = player.info?.related { related.use(page) { try await YouTube.moreRelated($0) } }
        }
        .sheet(isPresented: $editsQueue) { QueueEditor() }
        .sheet(isPresented: $showsComments) {
            if let key = player.info?.comments { CommentsView(key: key)
                    .presentationDetents([.fraction(0.64), .large])
                    .presentationBackground(Color(.systemBackground)).presentationBackgroundInteraction(.enabled)
            }
        }
    }

    @ViewBuilder private var pills: some View {
        // There from the start, so nothing moves under your finger when the rest arrives.
        OfflinePill(video: video)
        if account.isSignedIn { AccountPills(video: video, known: player.info?.rating) }
        if player.info == nil || player.info?.comments != nil {
            Button { showsComments = true } label: { PillLabel(title: "Comments", icon: "text.bubble") }.disabled(player.info == nil)
        }
        SleepMenu(what: "video") { PillLabel(title: $0 ?? "Sleep", icon: $0 == nil ? "moon" : "moon.fill") }
        ShareLink(item: video.link) { PillLabel(title: "Share", icon: "square.and.arrow.up") }
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.headline).accessibilityAddTraits(.isHeader).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal).padding(.top, 18)
    }
    private var facts: String {
        let info = player.info
        return [info?.views ?? video.views, info?.date ?? video.published, info?.likes ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// YouTube counts places in UTF-16 units, as Swift's older text types do.
    private func linked(_ text: String, _ links: [TextLink]) -> AttributedString {
        var result = AttributedString(text)
        let size = text.utf16.count
        for link in links where link.start >= 0 && link.length > 0 && link.start + link.length <= size {
            guard let start = AttributedString.Index(String.Index(utf16Offset: link.start, in: text), within: result),
                  let end = AttributedString.Index(String.Index(utf16Offset: link.start + link.length, in: text), within: result)
            else { continue }
            result[start..<end].link = link.url
        }
        return result
    }

    /// Times jump in this video, and videos and channels open in the app. Only the rest goes to Safari.
    private func open(_ url: URL) -> OpenURLAction.Result {
        guard url.scheme == "quiettube" else { return .systemAction }
        let id = url.lastPathComponent
        if url.host() == "channel" {
            player.isOpen = false
            router.open(.channel(Channel(id: id, name: "")))
        } else {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let seconds = Double(query?.first { $0.name == "at" }?.value ?? "") ?? 0
            if id == video.id { player.seek(to: seconds) } else { player.play(Video(id: id, title: ""), at: seconds > 0 ? seconds : nil) }
        }
        return .handled
    }
}

/// Drag to change the order, or take videos out.
private struct QueueEditor: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(player.queue) { video in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(video.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Text(video.channel).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .onMove { player.moveInQueue(from: $0, to: $1) }
                .onDelete { places in places.map { player.queue[$0].id }.forEach(player.removeFromQueue) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Up next").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
        .onChange(of: player.queue.isEmpty) { if player.queue.isEmpty { dismiss() } }
    }
}

struct CommentsView: View {
    let key: String
    @Environment(\.dismiss) private var dismiss
    @State private var list: [Comment] = []
    @State private var more: String?
    @State private var isLoading = true
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(list) { comment in
                        HStack(alignment: .top, spacing: 12) {
                            Avatar(url: comment.avatar, size: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(comment.author) · \(comment.date)").font(.caption).foregroundStyle(.secondary)
                                Text(comment.text).font(.subheadline).textSelection(.enabled)
                                HStack(spacing: 14) {
                                    if !comment.likes.isEmpty { Label(comment.likes, systemImage: "hand.thumbsup") }
                                    if comment.replyCount > 0 { Label("\(comment.replyCount)", systemImage: "bubble.left") }
                                }
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel([comment.author, comment.date, comment.text, comment.likes.isEmpty ? "" : "\(comment.likes) likes",
                                             comment.replyCount > 0 ? "\(comment.replyCount) replies" : ""].filter { !$0.isEmpty }.joined(separator: ", "))
                    }
                    if let problem, list.isEmpty {
                        ScreenNote(title: "Can't load the comments", icon: "exclamationmark.triangle", text: problem) {
                            RetryButton(isBusy: isLoading) { Task { await load(more ?? key) } }
                        }
                    }
                    else if isLoading && list.isEmpty { InTheMiddle { ProgressView().controlSize(.large) } }
                    else if isLoading { ProgressView().frame(maxWidth: .infinity).padding(40) }
                    else if let problem {
                        VStack(spacing: 4) {
                            Text(problem).font(.subheadline).foregroundStyle(.secondary)
                            Button("Try again") { Task { await load(more ?? key) } }.frame(minHeight: 44)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    else if let more { Color.clear.frame(height: 40).onAppear { Task { await load(more) } } }
                    else if list.isEmpty { ScreenNote(title: "No comments", icon: "text.bubble") }
                }
                .padding()
            }
            .navigationTitle("Comments").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .task { await load(key) }
    }

    private func load(_ key: String) async {
        isLoading = true
        if !list.isEmpty { problem = nil }
        do {
            let page = try await YouTube.comments(key)
            problem = nil
            let known = Set(list.map(\.id))
            list += page.list.filter { !known.contains($0.id) }
            more = page.more == key ? nil : page.more
        } catch {
            if problem != nil { try? await Task.sleep(for: .seconds(0.6)) } // Seen to have tried.
            problem = plainWords(error)
        }
        isLoading = false
    }
}
