import AVFoundation
import Network
import Observation
import SwiftUI
import UIKit

extension Notification.Name { static let internetIsBack = Notification.Name("internetIsBack") }

/// What is playing now, what comes next, and the buttons for it.
@MainActor @Observable
final class Player {
    struct Problem: Equatable {
        var title: String
        var detail: String
        /// Goes away by itself, so the app keeps trying.
        var isOffline = false
        /// YouTube said no to this video (private, removed, age limit). Trying again won't help.
        var isRefused = false
    }

    private(set) var video: Video?
    private(set) var info: WatchInfo?
    /// Asking for it failed a few times. The app keeps asking, but says so.
    private(set) var infoFailed = false
    private(set) var time = 0.0 { didSet { if abs(time - oldValue) > 3 { jumps += 1 } } }
    /// Counts up when the place changes by more than playing, for the widget's bar.
    private(set) var jumps = 0
    private(set) var length = 0.0
    private(set) var buffered = 0.0
    private(set) var isPaused = false { didSet { keepScreenOn() } }
    private(set) var isWaiting = false { didSet { if isWaiting && !oldValue { watchStall() } } }
    /// False until this video's own picture is there. Its thumbnail is shown until then.
    private(set) var hasStarted = false
    private(set) var isFinished = false
    /// Sound is really coming, not only asked for.
    var isHeard: Bool { video != nil && hasStarted && !isPaused && !isWaiting && problem == nil }
    private(set) var isUpright = false
    private(set) var isLive = false
    /// A live video that was paused and now runs behind.
    private(set) var isBehind = false
    private(set) var problem: Problem? { didSet { keepScreenOn() } }
    private(set) var queue: [Video] = []
    /// What plays next, in order: your list first, then YouTube's suggestions.
    private(set) var upcoming: [Video] = []
    private(set) var hasEarlier = false
    struct Choice: Equatable { var speed = 1.0, caption = "", quality = "auto" }
    /// Yours for all channels. It stays for the next videos too, as in YouTube's own app. Channels with settings of
    /// their own don't change it.
    @ObservationIgnored private var usual = Choice()
    /// As it was before this video, in case a change turns out to be only for this channel.
    @ObservationIgnored private var usualBefore = Choice()
    /// As it was when this channel's settings were kept, in case that is taken back.
    @ObservationIgnored private var usualAtKeep: Choice?
    /// The page has captions or a quality from the app, and must lose them when the next video is for others.
    @ObservationIgnored private var pageIsSet = false
    /// The video that already got its settings. Loaded again, it gets back what it had.
    @ObservationIgnored private var settled: String?
    /// The app set this video's captions, so it knows them better than the page's answers from before that.
    @ObservationIgnored private var knowsCaption = false

    /// The big player is open. When it is not, the small one above the tabs shows the picture.
    var isOpen = false { didSet { if isOpen != oldValue { ScreenTurning.allow(isOpen); keepScreenOn() } } }
    var autoplay = UserDefaults.standard.object(forKey: "autoplay") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoplay, forKey: "autoplay"); prepareNeighbours() }
    }

    @ObservationIgnored let page: PlayerPage
    @ObservationIgnored private let askYouTube: (String) async throws -> WatchInfo
    @ObservationIgnored private let library: Library
    /// Your rules, for what YouTube offers and what plays next by itself. What you chose yourself always plays.
    @ObservationIgnored private let sieve: Sieve?
    @ObservationIgnored private var earlier: [Video] = []
    /// Suggestions of the video before. They are used until the new ones arrive, so a weak connection
    /// or a video that can't be played never stops the sound on a locked phone.
    @ObservationIgnored private var fallback: [Video] = []
    /// The playlist the queue came from, so its later parts can still be added.
    @ObservationIgnored private var listID: UUID?
    @ObservationIgnored private var listed: Set<String> = []
    @ObservationIgnored private var chosenIDs: Set<String> = []
    @ObservationIgnored private var lastIDs: Set<String> = []
    /// Came by themselves. Going back puts them in the queue, but nobody chose them, so your rules still count.
    @ObservationIgnored private var suggestedIDs: Set<String> = []
    /// While AI videos are hidden, new suggestions wait until they were looked at. The ones from before fill in.
    private var isLooking = false
    /// The AI videos among this video's suggestions.
    private var ai: Set<String> = []
    @ObservationIgnored private var infoTask: Task<Void, Never>?
    @ObservationIgnored private var stallTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var retries = 0
    @ObservationIgnored private var offlineSince = Date()
    @ObservationIgnored private let network = NWPathMonitor()
    @ObservationIgnored private var lastNoted = 0.0
    @ObservationIgnored private var awayCheck: (id: String, clock: [Double])?
    @ObservationIgnored private var askedAt = Date()
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var startCheck = 0
    @ObservationIgnored private var refusals = 0
    /// Loaded before you signed in or out.
    @ObservationIgnored private var pageIsOld = false
    /// The page was unloaded while paused, so Play has to load the video again.
    @ObservationIgnored private var mustReload = false
    /// A page that is loaded again forgets speed, quality and captions, so yours are set again.
    @ObservationIgnored private var mustRestore = false
    /// The list the page had before the newest one, in case it moved on just before that arrived.
    @ObservationIgnored private var sentBefore: [Video] = []
    @ObservationIgnored private var stayAwake = UIBackgroundTaskIdentifier.invalid
    /// The music buttons outside the app, while paused.
    @ObservationIgnored var card: PausedCard?
    @ObservationIgnored let soundBreak = SoundBreak()
    /// You pressed Play while on the phone, so you want to hear it now.
    @ObservationIgnored private var wantsInCall = false
    /// Play was pressed in the car during a call. True when it waits for the end.
    @ObservationIgnored var waitsForCall: () -> Bool = { false }
    /// Pause was pressed outside the app.
    @ObservationIgnored var pausedOutside: () -> Void = {}
    @ObservationIgnored private var pausedAt = Date.distantPast
    @ObservationIgnored private var resumedAt = Date.distantPast
    /// Exchanged in tests.
    @ObservationIgnored var isAway: () -> Bool = { UIApplication.shared.applicationState == .background }

    // Only used to have a player ready the very first time; it does not play. YouTube bases its first
    // recommendations on it, so it is a popular song and not something odd.
    private static let placeholder = "kJQP7kiw5Fk"

    init(library: Library, page: PlayerPage? = nil, sieve: Sieve? = nil, askYouTube: @escaping (String) async throws -> WatchInfo = YouTube.watch,
         askSponsors: @escaping (String) async -> [Sponsors.Part] = Sponsors.parts) {
        self.askSponsors = askSponsors
        self.library = library
        self.sieve = sieve
        self.page = page ?? PlayerPage()
        self.askYouTube = askYouTube
        let page = self.page
        page.received = { [weak self] in self?.received($0) }
        page.warmUp(with: library.watched.first?.id ?? Self.placeholder)
        let events: [(Notification.Name, String)] = [
            (UIScene.willDeactivateNotification, "setLeaving(true)"),
            (UIScene.didEnterBackgroundNotification, "left()"),
            (UIScene.didActivateNotification, "setLeaving(false)"),
        ]
        measureLeaving()
        soundBreak.goOn = { [weak self] in self?.goOn(afterBreak: $0) }
        NotificationCenter.default.addObserver(forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.offerCard(isAway: true) }
        }
        // Headphones taken off: always silent, never on through the speaker.
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] change in
            let reason = change.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            MainActor.assumeIsolated {
                // Paused already: another app may be the one that was heard, and keeps its buttons.
                if let self, self.video != nil, !self.isPaused || self.soundBreak.began != nil { self.pause() }
            }
        }
        network.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            Task { @MainActor in
                self?.internetIsBack()
                NotificationCenter.default.post(name: .internetIsBack, object: nil)
            }
        }
        network.start(queue: .main)
        for (name, call) in events {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.page.tellPage("window.__quietTubeBackground?.\(call)") }
            }
        }
    }

    /// Notes how much sound was lost each time the app is left and opened again.
    private func measureLeaving() {
        func clock() async -> [Double]? {
            try? await page.webView.evaluateJavaScript("window.quietPlayer?.clock()") as? [Double]
        }
        let center = NotificationCenter.default
        center.addObserver(forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let id = self.video?.id else { return }
                self.awayCheck = nil
                Task {
                    guard let left = await clock() else { return }
                    try? await Task.sleep(for: .seconds(3))
                    guard let away = await clock(), self.video?.id == id else { return }
                    self.awayCheck = (id, away)
                    Timings.note("left: \(Int(away[0] - left[0] - (away[1] - left[1]))) ms lost in the first 3 s away")
                }
            }
        }
        center.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let check = self.awayCheck, check.id == self.video?.id else { return }
                self.awayCheck = nil
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    guard let now = await clock(), self.video?.id == check.id else { return }
                    Timings.note("returned: \(Int(now[0] - check.clock[0] - (now[1] - check.clock[1]))) ms lost, after \(Int((now[0] - check.clock[0]) / 1000)) s")
                }
            }
        }
    }

    // MARK: Buttons

    /// `before` are the ones above it in a playlist, so Previous goes there.
    func play(_ new: Video, before: [Video] = [], queue: [Video] = [], from list: UUID? = nil, at place: Double? = nil, open: Bool = true) {
        if video == nil { takesOver() }
        wantsInCall = soundBreak.isCalling()
        if open { isOpen = true }
        // What you put in line yourself with "Play next" stays in line.
        let mine = self.queue.filter { $0.id != new.id }
        self.queue = mine.filter { chosenIDs.contains($0.id) }
            + queue.filter { !chosenIDs.contains($0.id) && !lastIDs.contains($0.id) }
            + mine.filter { lastIDs.contains($0.id) }
        suggestedIDs.subtract([new.id] + queue.map(\.id)) // Chosen now.
        listID = list
        listed = Set((before + [new] + queue).map(\.id))
        if new.id == video?.id && problem == nil {
            if let place { seek(to: place) }
            if isPaused { resume() }
            prepareNeighbours()
            return
        }
        if let video, video.id != new.id, problem?.isRefused != true { earlier.append(video) }
        earlier += before
        fallback = []
        isUpright = false
        show(new)
        load(from: place ?? library.resumePoint(for: new.id))
    }

    /// Adds later parts of a long playlist to the queue, if that playlist is still the one playing.
    func extendQueue(with videos: [Video], from list: UUID, shuffled: Bool) {
        guard listID == list, video != nil else { return }
        let new = videos.filter { listed.insert($0.id).inserted && !chosenIDs.contains($0.id) && !lastIDs.contains($0.id) }
        // Yours stay where you put them: "Play next" at the front, "Play last" at the back.
        func end() -> Int { queue.count - queue.reversed().prefix { lastIDs.contains($0.id) }.count }
        if shuffled {
            // Mixed in between the others, but never before what you put in line yourself.
            for video in new.shuffled() {
                let first = queue.prefix { chosenIDs.contains($0.id) }.count
                queue.insert(video, at: Int.random(in: first...max(first, end())))
            }
        } else { queue.insert(contentsOf: new, at: end()) }
        prepareNeighbours()
    }

    func playNext(_ new: Video) {
        if video == nil { return play(new) }
        suggestedIDs.remove(new.id)
        queue.removeAll { $0.id == new.id }
        queue.insert(new, at: 0)
        chosenIDs.insert(new.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        prepareNeighbours()
    }

    func playLast(_ new: Video) {
        if video == nil { return play(new) }
        suggestedIDs.remove(new.id)
        queue.removeAll { $0.id == new.id }
        chosenIDs.remove(new.id)
        queue.append(new)
        lastIDs.insert(new.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        prepareNeighbours()
    }

    /// Plays a video from the queue and leaves out the ones before it.
    func jump(to index: Int) {
        guard queue.indices.contains(index) else { return }
        let new = queue[index]
        wantsInCall = soundBreak.isCalling()
        queue.removeFirst(index)
        prepareNeighbours()
        advance(to: new, skipped: problem?.isRefused == true)
        load(from: library.resumePoint(for: new.id))
    }
    func moveInQueue(from: IndexSet, to: Int) { queue.move(fromOffsets: from, toOffset: to); prepareNeighbours() }
    func removeFromQueue(_ id: String) { queue.removeAll { $0.id == id }; chosenIDs.remove(id); lastIDs.remove(id); prepareNeighbours() }

    func togglePlay() { problem != nil ? tryAgain() : isPaused || isFinished ? resume() : pause() }
    func resume() {
        soundBreak.end()
        wantsInCall = soundBreak.isCalling()
        let start = isFinished ? 0 : time
        time = start
        isPaused = false
        resumedAt = Date()
        isFinished = false
        if mustReload { return reload(from: start, because: "Play after the page was unloaded") }
        card?.give()
        page.run("quietPlayer.resume()")
        watchResume()
        if !hasStarted { attempt = 0; askedAt = Date(); watchStart(from: start) }
    }
    /// Called when a video really starts.
    @ObservationIgnored var playsNow: (Video) -> Void = { _ in }
    func pause() {
        soundBreak.end()
        isPaused = true
        pausedAt = Date()
        page.run("quietPlayer.pause()")
        note()
        endAskedTime()
        offerCard(isAway: isAway())
    }
    var hasNext: Bool { !upcoming.isEmpty }

    func next() {
        wantsInCall = soundBreak.isCalling()
        moveOn()
    }
    private func moveOn() {
        if page.isReady { return page.run("quietPlayer.goNext()") }
        guard let new = upcoming.first else { return }
        advance(to: new, skipped: problem?.isRefused == true)
        load(from: library.resumePoint(for: new.id))
    }
    func previous() {
        wantsInCall = soundBreak.isCalling()
        if page.isReady { return page.run("quietPlayer.goBack()") }
        guard let old = earlier.last else { return }
        goBack(to: old)
        load(from: library.resumePoint(for: old.id))
    }

    // MARK: Buttons outside the app, while paused

    /// Away from the app, a paused video leaves the buttons to the app, because its page falls asleep. Not while
    /// another app has the sound: that would take it away from there.
    func offerCard() { offerCard(isAway: isAway()) }
    private func offerCard(isAway: Bool) {
        guard isAway, let card, let video, isPaused || problem != nil, soundBreak.began == nil else { return }
        let last = Latest.load()
        card.take(.init(title: video.title, artist: video.channel, length: isLive ? 0 : length, position: isFinished ? 0 : time, speed: options.speed,
                        picture: last?.title == video.title ? last?.picture : nil))
    }
    func pressed(_ press: PausedCard.Press) {
        Timings.note("\(press) pressed outside the app, heard by the app (\(whereabouts))")
        switch press {
        case .pause: break
        case .play: if !waitsForCall() { goOnFromOutside() }
        case .next: if hasNext && !waitsForCall() { wake { $0.next() } }
        case .previous: if !waitsForCall() { wake { $0.previous(); $0.resume() } }
        case .seek(let place): seek(to: place); offerCard(isAway: isAway())
        }
    }
    /// The app plays silence until its page is awake, so that iOS lets both go on; then it is the page's turn, and
    /// `update` gives it the buttons back.
    private func wake(then run: @escaping (Player) -> Void) {
        askForTime()
        // Asked now, because the page needs a moment to wake up, and a call can come in between.
        let inCall = soundBreak.isCalling()
        guard isAway() else { run(self); wantsInCall = inCall; return }
        card?.playSilence()
        card?.give()
        page.wakeUp { [weak self] in
            guard let self else { return }
            card?.share()
            if soundBreak.isCalling() && !inCall { return stopForCall() }
            run(self)
            wantsInCall = inCall
            page.run("quietPlayer.beginAfresh()") // After it, because loading a video forgets what was still waiting.
        }
    }
    /// iOS had closed the app: its page has to be opened first.
    func playFromOutside(_ video: Video) { wake { $0.play(video, open: false) } }
    private func goOnFromOutside() {
        guard video != nil, isPaused || problem != nil else { return }
        wake { $0.problem != nil ? $0.tryAgain() : $0.resume() }
    }
    /// Play on the widget. Also when it should play already but nothing is heard, or when it never started.
    func startOver() {
        let start = time
        wake { player in
            if player.problem != nil { return player.tryAgain() }
            if player.hasStarted || player.mustReload || player.isFinished { return player.resume() }
            player.isPaused = false
            player.resumedAt = Date()
            player.attempt = 0
            player.askedAt = Date()
            if player.page.isReady { player.load(from: start) } else { player.reload(from: start, because: "Play, but nothing was heard") }
        }
    }
    private func goOn(afterBreak began: Date) {
        guard let video, isPaused else { return }
        if problem != nil || mustReload { return goOnFromOutside() }
        let start = time
        wake { player in
            guard player.video?.id == video.id, player.isPaused else { return }
            player.isPaused = false
            player.card?.give()
            player.page.run("quietPlayer.resume()")
            Task {
                try? await Task.sleep(for: .seconds(5))
                guard player.video?.id == video.id, !player.isPaused, player.time == start else { return }
                Timings.note("the other app still has the sound (\(player.whereabouts))")
                player.isPaused = true
                player.endAskedTime()
                player.soundBreak.begin(now: began)
            }
        }
    }

    func raiseCaptions(_ on: Bool) { page.run("quietPlayer.raise(\(on))") }
    func goLive() { page.run("quietPlayer.goLive()") }
    func seek(to seconds: Double) {
        time = max(0, length > 0 ? min(seconds, length) : seconds)
        isFinished = false
        page.run("quietPlayer.seek(\(time))")
    }

    /// For Timings: is the app open, away, or is the phone locked?
    private var whereabouts: String {
        let app = UIApplication.shared
        return app.applicationState != .background ? "open" : app.isProtectedDataAvailable ? "away" : "locked"
    }

    /// The button. From here the app also keeps trying by itself again.
    func tryAgain() {
        retries = 0
        wantsInCall = soundBreak.isCalling()
        startAgain()
    }

    private func startAgain() {
        retryTask?.cancel()
        problem = nil
        attempt = 0
        isPaused = false
        if info == nil { loadInfo() }
        reload(from: time, because: "trying again")
    }

    /// Called when a video starts while nothing of YouTube's was playing.
    @ObservationIgnored var takesOver: () -> Void = {}

    /// Your own music plays now. The page is let go completely, or it would keep the lock screen's buttons.
    func standAside() {
        close()
        page.letGo()
    }
    /// Ready again for the next video.
    func comeBack() { if video == nil && page.hasFailed { page.open(library.watched.first?.id ?? Self.placeholder) } }

    /// Signed in or out: the page has to be loaded again to know. A video that plays goes on first.
    func accountChanged() {
        if video == nil { page.open(library.watched.first?.id ?? Self.placeholder) } else {
            pageIsOld = true
            loadInfo() // Your like and subscription are part of it.
        }
    }

    func close() {
        soundBreak.end()
        card?.forget()
        defer { if pageIsOld { pageIsOld = false; accountChanged() } }
        note()
        page.dropWaiting()
        page.run("quietPlayer.stop()")
        endAskedTime()
        infoTask?.cancel()
        stallTask?.cancel()
        retryTask?.cancel()
        isOpen = false
        video = nil
        isPaused = true
        info = nil
        queue = []
        earlier = []
        upcoming = []
        fallback = []
        listID = nil
        isUpright = false
        chosenIDs = []
        lastIDs = []
        suggestedIDs = []
        problem = nil
    }

    // MARK: Settings of the current video

    struct Options {
        var speed = 1.0
        var captions: [(code: String, name: String)] = []
        var caption = ""
        var qualities: [String] = []
        var quality = "auto"
    }
    private(set) var options = Options()

    func loadOptions() async {
        guard page.isReady, let answer = await page.options() else { return }
        let json = JSON(answer)
        options.captions = json["captions"]["list"].array.compactMap {
            guard let code = $0["code"].string else { return nil }
            return (code, $0["name"].string ?? code)
        }
        if !knowsCaption { options.caption = json["captions"]["current"].string ?? "" }
        options.qualities = json["qualities"].array.compactMap(\.string)
    }
    func setSpeed(_ rate: Double) {
        if keepsSettings { keep { $0.speed = rate } } else { usual.speed = rate }
        showSpeed(rate)
        prepareNeighbours() // They start with it.
    }
    private func showSpeed(_ rate: Double) { options.speed = rate; page.run("quietPlayer.speed(\(rate))") }
    func setCaption(_ code: String) {
        if keepsSettings { keep { $0.caption = code } } else { usual.caption = code }
        showCaption(code)
    }
    private func showCaption(_ code: String) {
        (options.caption, knowsCaption, pageIsSet) = (code, true, true)
        page.run("quietPlayer.captions(\(Self.quoted(code)))")
    }
    /// The picture fills the whole screen, and its edges are cut off.
    var fills = false { didSet { if fills != oldValue { page.run("quietPlayer.fill(\(fills))") } } }
    func hurry(_ on: Bool) { page.run("quietPlayer.speed(\(on ? 2 : options.speed))") }
    func setQuality(_ name: String) {
        if keepsSettings { keep { $0.quality = name } } else { usual.quality = name }
        showQuality(name)
    }
    private func showQuality(_ name: String) {
        (options.quality, pageIsSet) = (name, true)
        page.run("quietPlayer.quality(\(Self.quoted(name)))")
    }

    // MARK: Settings kept for a channel

    /// The channel of this video, as soon as it is known.
    var channel: Channel? { video?.channelLink ?? info?.channel }
    private var kept: KeptSettings? { library.rules.kept(for: channel?.id) }
    var keepsSettings: Bool { kept != nil }
    func keepSettings(_ on: Bool) {
        guard let channel, on != keepsSettings else { return }
        if on {
            // What you chose, also where this video only has something close to it.
            let caption = options.caption.isEmpty ? usual.caption : options.caption
            let quality = options.quality == Self.best(usual.quality, of: options.qualities) ? usual.quality : options.quality
            library.change { $0.keep(KeptSettings(channel: channel, speed: options.speed, caption: caption, quality: quality)) }
            // What you chose in this video is now this channel's, and the others go on as before.
            (usualAtKeep, usual) = (usual, usualBefore)
        } else {
            library.change { $0.forgetSettings(of: channel.id) }
            if let usualAtKeep { usual = usualAtKeep }
        }
        prepareNeighbours()
    }
    /// A change while they are kept belongs to this channel only.
    private func keep(_ change: (inout KeptSettings) -> Void) {
        guard var kept else { return }
        change(&kept)
        library.change { $0.keep(kept) }
    }
    private func choice(for channel: String?) -> Choice {
        library.rules.kept(for: channel).map { Choice(speed: $0.speed, caption: $0.caption, quality: $0.quality) } ?? usual
    }

    /// Gives a video that just started its channel's settings, or yours for all channels.
    private func settle() {
        guard hasStarted, let id = video?.id else { return }
        settled = id
        let mine = choice(for: channel?.id)
        showSpeed(mine.speed)
        // Nothing was ever chosen: then YouTube decides about the picture.
        guard keepsSettings || pageIsSet || Choice(speed: mine.speed) != mine else { return }
        Task {
            // What this video has to offer is only known now. What it lacks stays chosen for the others.
            await loadOptions()
            guard video?.id == id else { return }
            let mine = choice(for: channel?.id)
            let wasSet = pageIsSet
            showQuality(Self.best(mine.quality, of: options.qualities))
            let caption = options.captions.contains { $0.code == mine.caption } ? mine.caption : ""
            // The page may bring back the ones of the video before a moment later.
            if caption != options.caption || wasSet { showCaption(caption) }
            pageIsSet = Choice(speed: mine.speed) != mine
        }
    }
    /// The same quality, or the next lower one that this video has.
    static func best(_ wanted: String, of offered: [String]) -> String {
        let all = ["highres", "hd2160", "hd1440", "hd1080", "hd720", "large", "medium", "small", "tiny"]
        guard let place = all.firstIndex(of: wanted) else { return "auto" }
        return all[place...].first(where: offered.contains) ?? all.last(where: offered.contains) ?? "auto"
    }

    #if DEBUG
    /// Puts these in line, also the one that is playing. For testing the way from one video to the next.
    func lineUp(_ videos: [Video]) { queue = videos; prepareNeighbours() }
    #endif

    // MARK: Sleep timer and sponsors

    /// Called when the page stopped by itself, because the sleep timer said so.
    @ObservationIgnored var slept: () -> Void = {}
    @ObservationIgnored private var sleepCode = "quietPlayer.sleep(null, false)"
    func sleep(at end: Date?, atEnd: Bool) {
        sleepCode = "quietPlayer.sleep(\(end.map { String(Int($0.timeIntervalSince1970 * 1000)) } ?? "null"), \(atEnd))"
        // A page that isn't there yet hears it as soon as it is ready.
        if page.isReady { page.run(sleepCode) }
    }

    /// Which parts of videos are jumped over.
    var skips = Player.savedSkips() {
        didSet {
            guard skips != oldValue else { return }
            UserDefaults.standard.set(skips.map(\.rawValue).sorted(), forKey: "skips")
            if sponsors.id == video?.id { sendSponsors() } else { findSponsors() }
        }
    }
    /// Older versions only had sponsors, on or off.
    static func savedSkips(in store: UserDefaults = .standard) -> Set<Sponsors.Kind> {
        if let saved = store.stringArray(forKey: "skips") { return Set(saved.compactMap(Sponsors.Kind.init)) }
        return store.object(forKey: "skipsSponsors") as? Bool ?? true ? [.sponsor] : []
    }
    /// The part that was just jumped over, for a few seconds, so that you can go back to it.
    private(set) var skippedPart: Sponsors.Part?
    /// The sleep timer stopped at the end of this video.
    @ObservationIgnored private var hasSlept = false
    /// Where you were just before.
    @ObservationIgnored private var skippedAt = 0.0
    /// All kinds of this video, so that a change needs no new question.
    @ObservationIgnored private var sponsors: (id: String, parts: [Sponsors.Part]) = ("", [])
    @ObservationIgnored private var sponsorTask: Task<Void, Never>?
    @ObservationIgnored private let askSponsors: (String) async -> [Sponsors.Part]

    private func findSponsors() {
        sponsorTask?.cancel()
        sponsors = ("", [])
        guard let id = video?.id else { return }
        guard !skips.isEmpty else { return sendSponsors() }
        sponsorTask = Task {
            let parts = await askSponsors(id)
            guard !Task.isCancelled, video?.id == id, !parts.isEmpty else { return }
            sponsors = (id, parts)
            sendSponsors()
        }
    }
    private var wantedParts: [Sponsors.Part] { Sponsors.joined(sponsors.parts.filter { skips.contains($0.kind) }) }
    private func sendSponsors() {
        let parts = wantedParts.map { "{from:\($0.from),until:\($0.until),length:\($0.length)}" }.joined(separator: ",")
        page.run("quietPlayer.sponsors(\(Self.quoted(sponsors.id)), [\(parts)])")
    }
    private func skipped(from: Double, until: Double, at place: Double) {
        let part = wantedParts.first { $0.from == from } ?? Sponsors.Part(from: from, until: until, length: 0)
        Timings.note("skipped a part (\(part.kind)) of \(Int(until - from)) s")
        (skippedPart, skippedAt) = (part, place)
        time = min(until, length) // If that was the end, it counts as watched.
        Task {
            await UndoPill.stay(part.kind.skipped)
            if skippedPart == part { skippedPart = nil }
        }
    }
    func playSkippedPart() {
        guard skippedPart != nil else { return }
        skippedPart = nil
        let wasLast = isFinished
        seek(to: skippedAt)
        if hasSlept { page.run("quietPlayer.sleep(null, true)") } // Its end is still the end for today.
        if wasLast { resume() }
    }

    // MARK: Inside

    private static func quoted(_ text: String?) -> String {
        guard let text, let data = try? JSONEncoder().encode(text) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Switches everything on screen to this video.
    private func show(_ new: Video, goingBack: Bool = false) {
        note()
        video = new
        info = nil
        time = 0
        length = 0
        buffered = 0
        lastNoted = 0
        isPaused = false
        isWaiting = true
        hasStarted = false
        askedAt = Date()
        isFinished = false
        isLive = false
        isBehind = false
        problem = nil
        retryTask?.cancel()
        retries = 0
        attempt = 0
        mustReload = false
        mustRestore = false
        (usualBefore, usualAtKeep, settled, knowsCaption) = (usual, nil, nil, false)
        (isLooking, ai, hasSlept) = (false, [], false)
        options = Options(speed: choice(for: new.channelID).speed)
        if !goingBack, let place = queue.firstIndex(where: { $0.id == new.id }) { queue.removeFirst(place + 1) }
        chosenIDs.formIntersection(queue.map(\.id))
        lastIDs.formIntersection(queue.map(\.id))
        askForTime()
        card?.give()
        library.remember(new)
        prepareNeighbours()
        loadInfo()
        skippedPart = nil
        findSponsors()
    }

    private func advance(to new: Video, skipped: Bool) {
        if !queue.contains(where: { $0.id == new.id }) { suggestedIDs.insert(new.id) }
        if let place = upcoming.firstIndex(where: { $0.id == new.id }) { fallback = Array(upcoming.dropFirst(place + 1)) }
        if let video { if skipped { library.forgetUnplayed(video.id) } else { earlier.append(video) } }
        show(new)
    }
    private func goBack(to old: Video) {
        if let video { queue.insert(video, at: 0) }
        dropUnwanted()
        earlier.removeLast()
        show(old, goingBack: true)
    }

    private func load(from start: Double) {
        guard let id = video?.id else { return }
        page.dropWaiting()
        time = start
        mustReload = false
        // Away from the app the page stays: opening a new one there is what most often fails.
        if page.hasFailed || (pageIsOld && UIApplication.shared.applicationState == .active) {
            pageIsOld = false
            page.open(id)
        }
        page.run("quietPlayer.load(\(Self.quoted(id)), \(start))")
        prepareNeighbours()
        watchStart(from: start)
    }

    /// The page is gone while paused. Its thumbnail is shown until Play loads it again.
    private func waitToReload() {
        note()
        mustReload = true
        hasStarted = false
        isWaiting = false
    }

    /// Loads the page again, and the video in it.
    private func reload(from start: Double, because reason: String) {
        guard let id = video?.id else { return }
        Timings.note("loading again (\(whereabouts)): \(reason)")
        hasStarted = false
        isWaiting = true
        askedAt = Date()
        askForTime()
        mustRestore = true
        page.dropWaiting()
        pageIsOld = false
        page.open(id)
        load(from: start)
    }

    private func watchStart(from start: Double) {
        guard let id = video?.id else { return }
        attempt += 1
        startCheck += 1 // Never starts over, so an old check can't be mistaken for this one.
        let (mine, check) = (attempt, startCheck)
        // Away from the app, nobody can press "Try again", so it looks sooner, and asks the same page a few
        // times: each time also renews the silence that keeps iOS from ending the sound, and on a locked
        // phone a new page is the hardest thing to start. The waits grow, for slow internet.
        let isAway = isAway()
        if isAway { page.stayAwake() }
        Task {
            // Normally a video starts within a second or two.
            try? await Task.sleep(for: .seconds(isAway ? [8, 15, 25][min(mine, 3) - 1] : 14))
            guard video?.id == id, !hasStarted, !isPaused, problem == nil, check == startCheck else { return }
            if mine <= 3 && isAway && page.isReady {
                Timings.note("asking the same page again (\(whereabouts))")
                page.run("quietPlayer.load(\(Self.quoted(id)), \(start))")
                watchStart(from: start)
            } else if mine <= (isAway ? 4 : 1) { reload(from: start, because: "slow start") } else {
                // Without the video's info the internet is the likely cause; with it, YouTube's player is.
                // A page that never became ready says the same as missing info.
                info == nil || !page.isReady
                    ? stop(with: Problem(title: "This is taking too long", detail: "The internet connection seems slow. Trying again by itself.", isOffline: true))
                    : fail(Problem(title: "This is taking too long", detail: "YouTube's player isn't answering. Try again, or choose another video."))
            }
        }
    }

    /// A video that got stuck in the middle is loaded again from the same second.
    private func watchStall() {
        stallTask?.cancel()
        if hasStarted { askForTime() }
        stallTask = Task {
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, isWaiting, hasStarted, !isPaused, problem == nil else { return }
            attempt = 0
            reload(from: time, because: "stuck in the middle")
        }
    }

    /// Play was pressed. If the picture still stands still after a while, the page did not listen.
    private func watchResume() {
        let (id, start) = (video?.id, time)
        Task {
            try? await Task.sleep(for: .seconds(6))
            guard video?.id == id, hasStarted, !isPaused, !isWaiting, problem == nil, time == start else { return }
            attempt = 0
            reload(from: time, because: "Play was ignored")
        }
    }

    /// Asks for the title, channel and suggestions, and keeps asking while this video is on.
    func loadInfo() {
        infoTask?.cancel()
        infoFailed = false
        guard let video else { return }
        infoTask = Task { await askForInfo(about: video) }
    }

    private func askForInfo(about video: Video) async {
        var wait = 0.0
        while !Task.isCancelled && self.video?.id == video.id {
            let info: WatchInfo
            do { info = try await askYouTube(video.id) } catch {
                guard !Task.isCancelled, self.video?.id == video.id else { return }
                // Said only after a second try, because the video itself often still starts.
                if wait > 0 && (error as? URLError)?.code == .notConnectedToInternet && !hasStarted && problem == nil {
                    stop(with: Problem(title: "No internet connection", detail: "It starts by itself when you are back online.", isOffline: true))
                }
                wait = min(30, wait == 0 ? 1.5 : wait * 2)
                if wait > 5 { infoFailed = true }
                try? await Task.sleep(for: .seconds(wait))
                continue
            }
            guard !Task.isCancelled, self.video?.id == video.id else { return }
            isLooking = sieve?.hidesAI ?? false
            self.info = info
            infoFailed = false
            internetIsBack()
            defer { leaveRefused() }
            // Videos opened from a channel's own page come without its name.
            if video.channel.isEmpty, let channel = info.channel {
                self.video?.channel = channel.name
                self.video?.channelID = channel.id
                self.video?.avatar = channel.avatar
            }
            if video.channelID == nil { channelIsKnown() }
            // And ones opened from a link in a description come without anything.
            if video.title.isEmpty { self.video?.title = info.title }
            if let full = self.video, full != video { library.remember(full) }
            prepareNeighbours()
            lookAhead()
            return
        }
    }

    /// On a locked phone: the chosen video was refused before it was known what comes next.
    private func leaveRefused() {
        if problem?.isRefused == true && !isPaused && UIApplication.shared.applicationState != .active && refusals < 5 { moveOn() }
    }

    /// Only now it is known whose video this is. A change made before that was meant for this channel.
    private func channelIsKnown() {
        guard keepsSettings else { return }
        let (new, old) = (usual, usualBefore)
        keep {
            if new.speed != old.speed { $0.speed = new.speed }
            if new.caption != old.caption { $0.caption = new.caption }
            if new.quality != old.quality { $0.quality = new.quality }
        }
        usual = old
        settle()
    }

    // MARK: Your rules

    /// Finds the AI videos among the first suggestions, before their turn comes.
    private func lookAhead() {
        guard let sieve, sieve.hidesAI, let id = video?.id, let info else { isLooking = false; return }
        let wentBackFrom = queue.filter { suggestedIDs.contains($0.id) }
        Task {
            let found = await sieve.look(at: wentBackFrom + (info.mix + info.related.videos).prefix(Self.lookedAt))
            guard video?.id == id else { return }
            (ai, isLooking) = (ai.union(found), false)
            dropUnwanted()
            prepareNeighbours()
            leaveRefused()
        }
    }
    private static let lookedAt = 25
    /// Other videos may be seen now. What plays now plays on.
    func hidesChanged() {
        dropUnwanted()
        prepareNeighbours()
        lookAhead()
    }
    private func allowed(_ videos: [Video]) -> [Video] {
        guard let sieve else { return videos }
        let hidesAI = sieve.hidesAI
        return videos.filter { sieve.allows($0) && !(hidesAI && ai.contains($0.id)) }
    }
    private func dropUnwanted() {
        queue.removeAll { suggestedIDs.contains($0.id) && !chosenIDs.contains($0.id) && !lastIDs.contains($0.id) && allowed([$0]).isEmpty }
    }
    /// Songs that go on in the same style, as far as your rules allow.
    var similar: [Video] { isLooking ? [] : allowed(info?.mix ?? []) }

    /// Tells the page what comes before and after, so it can move on by itself on the lock screen.
    private func prepareNeighbours() {
        guard video != nil else { return }
        var heard = Set(earlier.suffix(20).map(\.id) + queue.map(\.id) + [video!.id])
        // Live and coming videos never end or can't start yet, so they are never chosen automatically.
        // While AI videos are hidden, only the ones that were looked at.
        let new = isLooking ? [] : info.map { ($0.mix + $0.related.videos).prefix(sieve?.hidesAI == true ? Self.lookedAt : 1000) } ?? []
        let offered = allowed(Array(new))
        let suggested = (offered.isEmpty ? allowed(fallback) : offered)
            .filter { !$0.isLive && !$0.length.isEmpty && heard.insert($0.id).inserted }
        hasEarlier = !earlier.isEmpty
        sentBefore = upcoming
        upcoming = Array((queue + suggested).prefix(12))
        // A video you went back from waits in the queue too, but only a real list plays on by itself.
        let hasOwnList = !queue.isEmpty && (listID != nil || !chosenIDs.isEmpty || !lastIDs.isEmpty)
        let next = upcoming.map(place).joined(separator: ",")
        page.run("quietPlayer.around(\(earlier.last.map(place) ?? "null"), [\(next)], \(autoplay || hasOwnList))")
    }

    /// A video, the second where it goes on and its speed, for the page: on a locked phone the app may be asleep by then.
    private func place(_ video: Video) -> String {
        "{id:\(Self.quoted(video.id)),start:\(library.resumePoint(for: video.id)),speed:\(choice(for: video.channelID).speed)}"
    }

    /// Until a video plays there is no sound, and iOS puts silent apps to sleep on a locked phone.
    /// This asks it to wait until then.
    private func askForTime() {
        endAskedTime()
        stayAwake = UIApplication.shared.beginBackgroundTask { [weak self] in self?.endAskedTime() }
    }
    private func endAskedTime() {
        guard stayAwake != .invalid else { return }
        UIApplication.shared.endBackgroundTask(stayAwake)
        stayAwake = .invalid
    }

    /// The screen stays on while you watch, and may go dark while you only listen.
    private func keepScreenOn() { UIApplication.shared.isIdleTimerDisabled = isOpen && !isPaused && video != nil && problem == nil }

    private func note() {
        guard let video, hasStarted, !video.isLive, !isLive else { return }
        library.note(video.id, seconds: isFinished ? length : time, length: length)
    }

    private func received(_ message: [String: Any]) {
        TestSupport.heard(message)
        // About a video that the app has left since then.
        if message["ended"] != nil, let id = message["id"] as? String, id != video?.id {
            if message["slept"] != nil { page.run(sleepCode) }
            return
        }
        if message["ready"] != nil {
            if let visitor = message["visitor"] as? String, !visitor.isEmpty { YouTube.visitor = visitor }
            if let version = message["version"] as? String, !version.isEmpty { YouTube.siteVersion = version }
            if fills { page.run("quietPlayer.fill(true)") }
            page.run(sleepCode)
            if !sponsors.parts.isEmpty { sendSponsors() }
            Timings.note("player ready \(Timings.sinceOpening) ms after opening")
            if message["again"] != nil { pageStartedOver() }
        } else if let state = message["state"] as? [String: Any] {
            update(state)
        } else if let id = message["moved"] as? String {
            // Closed, or another one chosen, just before this arrived.
            guard let video, (message["from"] as? String ?? video.id) == video.id else { return }
            if message["over"] != nil { time = length } // Dragged to its end on the lock screen: it counts as watched.
            moved(to: id, skipped: message["skipped"] as? Bool ?? false, back: message["back"] as? Bool ?? false)
        } else if let refusal = message["refused"] as? String {
            Timings.note("iOS did not let it play (\(whereabouts)): \(refusal)")
            // Another app still has the sound. Tried again when that is over.
            if refusal == "VIDEO NotAllowedError" && hasStarted && isAway() { isPaused = true; soundBreak.begin() }
        } else if let button = message["pressed"] as? String {
            pressed(button)
        } else if message["interrupted"] != nil, video != nil {
            Timings.note("another app took the sound (\(whereabouts))")
            isPaused = true
            note()
            endAskedTime()
            soundBreak.begin()
        } else if let from = message["sponsor"] as? Double, let until = message["until"] as? Double {
            skipped(from: from, until: until, at: message["at"] as? Double ?? from)
        } else if message["slept"] != nil && message["ended"] == nil {
            soundBreak.end()
            isPaused = true
            note()
            endAskedTime()
            offerCard(isAway: isAway())
            slept()
        } else if message["ended"] != nil {
            hasSlept = message["slept"] != nil
            if hasSlept { slept() }
            Timings.note("ended, nothing next (\(whereabouts))")
            isFinished = true
            isPaused = true
            note()
            offerCard(isAway: isAway())
        } else if message["failed"] as? String == video?.id, video != nil {
            let reason = message["reason"] as? String ?? ""
            fail(Problem(title: reason.isEmpty ? "This video can't be played" : reason, detail: message["detail"] as? String ?? "", isRefused: true))
        } else if message["crashed"] != nil {
            Timings.note("the page was unloaded")
            attempt = 0
            if video == nil { page.open(Self.placeholder) } else if isPaused || problem != nil { waitToReload() } else { reload(from: time, because: "the page crashed") }
        } else if let reason = message["offline"] as? String, video != nil {
            stop(with: Problem(title: "No connection to YouTube", detail: reason, isOffline: true))
        }
    }

    /// YouTube loaded its page again by itself. The new one knows nothing of the video.
    private func pageStartedOver() {
        guard video != nil, problem == nil else { return }
        Timings.note("the page started over (\(whereabouts))")
        if isPaused { return waitToReload() }
        hasStarted = false
        isWaiting = true
        mustRestore = true
        attempt = 0
        askForTime()
        load(from: time)
    }

    private func update(_ state: [String: Any]) {
        guard state["id"] as? String == video?.id else { return }
        let now = state["time"] as? Double ?? 0
        let paused = state["paused"] as? Bool ?? false
        // Sent just before the page heard of your pause.
        if !paused && isPaused && Date().timeIntervalSince(pausedAt) < 0.5 { return }
        let wide = state["wide"] as? Double ?? 0
        length = state["length"] as? Double ?? 0
        buffered = state["buffered"] as? Double ?? 0
        let waiting = state["waiting"] as? Bool ?? false
        let starts = !hasStarted && !paused && !waiting && now > 0
        // You paused before it was heard. The page remembers that also when it had just moved on to this video.
        if !hasStarted && !isPaused && state["held"] as? Bool == true && Date().timeIntervalSince(resumedAt) > 0.5 {
            isPaused = true
            endAskedTime()
        }
        isWaiting = waiting || (!hasStarted && !starts && !isPaused)
        isLive = state["live"] as? Bool ?? false
        isBehind = state["behind"] as? Bool ?? false
        if starts {
            started()
            // The call came while it was loading. Like music that was playing, it goes on after the call.
            if soundBreak.isCalling() && !wantsInCall { return stopForCall() }
            if !soundBreak.isCalling() { wantsInCall = false }
        }
        guard hasStarted else { return }
        if !isWaiting && !paused { endAskedTime(); soundBreak.end(); card?.give(); card?.share() }
        time = now
        if wide > 0 { isUpright = (state["high"] as? Double ?? 0) > wide }
        if paused && !isPaused { Timings.note("paused by iOS or YouTube (\(whereabouts))"); isPaused = true; note() } else if !paused { isPaused = false; isFinished = false }
        if abs(now - lastNoted) > 5 { lastNoted = now; note() }
    }

    private func started() {
        hasStarted = true
        problem = nil
        retries = 0
        refusals = 0
        endAskedTime()
        if mustRestore && settled == video?.id {
            showSpeed(options.speed)
            if options.quality != "auto" { showQuality(options.quality) }
            if !options.caption.isEmpty { showCaption(options.caption) }
        } else { settle() }
        mustRestore = false
        if let video { playsNow(video) }
        Timings.note("video started after \(Timings.milliseconds(since: askedAt)) ms, try \(attempt), \(whereabouts)")
    }

    /// Lock screen, headphones or Control Center. The page has already done it.
    private func pressed(_ button: String) {
        guard video != nil else { return }
        Timings.note("\(button) pressed outside the app (\(whereabouts))")
        soundBreak.end()
        if button == "pause" {
            pausedOutside()
            isPaused = true
            note()
            endAskedTime()
            offerCard(isAway: isAway())
        } else if waitsForCall() {
            isPaused = true
            pausedAt = Date()
            page.run("quietPlayer.pause()")
        } else if problem != nil || mustReload {
            togglePlay()
        } else {
            isPaused = false
            isFinished = false
            if hasStarted { watchResume() } else { attempt = 0; watchStart(from: time) }
        }
    }

    private func stopForCall() {
        Timings.note("a call came first (\(whereabouts))")
        isPaused = true
        pausedAt = Date()
        page.run("quietPlayer.pause()")
        endAskedTime()
        soundBreak.begin()
    }

    private func moved(to id: String, skipped: Bool, back: Bool) {
        Timings.note("moving to the \(back ? "previous" : "next") one (\(whereabouts))")
        if back, let old = earlier.last, old.id == id {
            goBack(to: old)
        } else if let new = (upcoming + sentBefore).first(where: { $0.id == id }) {
            if length > 0 && time > length - 3 { isFinished = true } // Remembered as watched to its end.
            advance(to: new, skipped: skipped)
        } else {
            // Page and app must never show different videos. The app follows, so the sound goes on;
            // the title comes with the video's info.
            advance(to: Video(id: id, title: ""), skipped: skipped)
        }
        time = library.resumePoint(for: id)
        watchStart(from: time)
    }

    private func stop(with new: Problem) {
        problem = new
        defer { offerCard(isAway: isAway()) } // Play then tries again.
        Timings.note("problem (\(whereabouts)): \(new.isOffline ? "internet" : new.isRefused ? "refused" : "player")")
        guard new.isOffline else { return endAskedTime() }
        // Keeps trying, less and less often, and at once when the phone finds a network again.
        retries += 1
        if retries == 1 { offlineSince = Date() }
        let wait = min(30, 3 * retries)
        retryTask?.cancel()
        retryTask = Task {
            try? await Task.sleep(for: .seconds(wait))
            if !Task.isCancelled { internetIsBack() }
        }
    }

    /// After a long break nobody expects sound to start by itself any more; then "Try again" is there.
    private func internetIsBack() {
        guard problem?.isOffline == true else { return }
        guard Date().timeIntervalSince(offlineSince) < 900 else {
            problem?.detail = "Press Try again when you are back online."
            return
        }
        // Another app is heard by now: it is not interrupted.
        if !isPaused && soundBreak.othersPlay() { isPaused = true }
        if isPaused {
            // Paused meanwhile: it is ready to go on, but stays quiet.
            problem = nil
            waitToReload()
        } else if card?.isOurs == true && isAway() {
            // The app has the buttons and the sound, and has to give them back first.
            wake { if $0.problem != nil && !$0.isPaused { $0.startAgain() } }
        } else { startAgain() }
    }

    private func fail(_ new: Problem) {
        stop(with: new)
        if new.isRefused, let video { library.forgetUnplayed(video.id) }
        // Nobody is looking at the message on a locked phone, so go on with the next video.
        // Without internet (no info either) every next one would fail as well.
        // Nor does it help to go on forever when YouTube refuses everything.
        if new.isRefused { refusals += 1 }
        if UIApplication.shared.applicationState != .active && !isPaused && hasNext && info != nil && refusals < 5 { moveOn() }
    }
}
