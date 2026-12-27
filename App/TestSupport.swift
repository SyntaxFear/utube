import SwiftUI
import WebKit

/// Helpers for test builds, switched on by launch settings. The installed (Release) app has none of this.
@MainActor
enum TestSupport {
    #if DEBUG
    /// An app that a widget starts has no launch settings; for those, `defaults write` them.
    private static let env = ProcessInfo.processInfo.environment.merging(
        UserDefaults.standard.dictionaryRepresentation().filter { $0.key.hasPrefix("QT_") }.compactMapValues { $0 as? String }) { first, _ in first }
    /// "lineup" in QT_DO queues the videos in QT_NEXT.
    /// "offline" and "online" in QT_DO: every list fails as if there were no internet.
    /// QT_ACCOUNT=1 looks signed in, for pictures. Nothing reaches a real account.
    static var pretendsAccount: Bool { env["QT_ACCOUNT"] == "1" }
    /// QT_SONG=1 plays the first song of your own music when Offline opens (QT_SHOW=offline).
    static var startsASong: Bool { env["QT_SONG"] == "1" }
    nonisolated(unsafe) static var listsAreOffline = ProcessInfo.processInfo.environment["QT_OFFLINE"] == "1"
    /// Tests say themselves whether the phone is on Wi‑Fi, so no real Wi‑Fi is needed or watched.
    nonisolated(unsafe) static var autoWifiExchanged = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// The simulator plays through the Mac's speakers, so it is always muted there. QT_SOUND=1 lifts
    /// that for one silent video only, to test playing in the background. It also can't
    /// decode YouTube's newer video formats, so the basic one is asked for.
    static func configure(_ config: WKWebViewConfiguration) {
        #if targetEnvironment(simulator)
        let source = """
        (() => {
          const modern = /vp0?9|av01/i;
          for (const Source of [window.MediaSource, window.ManagedMediaSource]) {
            if (!Source) continue;
            const supported = Source.isTypeSupported.bind(Source);
            Source.isTypeSupported = (type) => !modern.test(type) && supported(type);
          }
          const info = navigator.mediaCapabilities?.decodingInfo;
          if (info) navigator.mediaCapabilities.decodingInfo = function (c) {
            return modern.test(c?.video?.contentType ?? '')
              ? Promise.resolve({ supported: false, smooth: false, powerEfficient: false }) : info.call(this, c);
          };
          // With QT_SOUND=1 this one video, which is silent itself, may play "with sound". Nothing else ever does.
          const maySound = () => \(env["QT_SOUND"] == "1" ? "true" : "false")
            && document.querySelector('#movie_player')?.getVideoData?.().video_id === 'g4mHPeMGTJM';
          const muted = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'muted');
          const silence = (m) => muted.set.call(m, !maySound());
          Object.defineProperty(HTMLMediaElement.prototype, 'muted',
            { configurable: true, get() { return muted.get.call(this); }, set() { silence(this); } });
          const play = HTMLMediaElement.prototype.play;
          HTMLMediaElement.prototype.play = function () { silence(this); return play.call(this); };
          for (const type of ['loadstart', 'loadedmetadata', 'play', 'playing', 'timeupdate', 'volumechange'])
            document.addEventListener(type, (e) => { if (e.target instanceof HTMLMediaElement && muted.get.call(e.target) === maySound()) silence(e.target); }, true);
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        #endif
    }

    /// QT_CALL="6-20" pretends a phone call from second 6 to 20 after opening, and QT_CAR=1 that the sound goes to a car.
    static var pretendsCall: Bool {
        guard let times = env["QT_CALL"]?.split(separator: "-").compactMap({ Double($0) }), times.count == 2 else { return false }
        return times[0]...times[1] ~= Date().timeIntervalSince(opened)
    }
    static var pretendsCar: Bool { env["QT_CAR"] == "1" }

    /// QT_LIBRARY is what the app remembers, written as in library.json. It replaces what is there.
    static func writeLibrary() {
        if let folder = env["QT_DEMO"] { DemoLists.start(folder) }
        guard let text = env["QT_LIBRARY"] else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: .applicationSupportDirectory.appending(path: "library.json"))
        for key in ["skips", "skipsSponsors", "autoplay"] { UserDefaults.standard.removeObject(forKey: key) }
        // QT_SKIPS="intro,music_offtopic": which parts are jumped over.
        if let kinds = env["QT_SKIPS"] { UserDefaults.standard.set(kinds.split(separator: ",").map(String.init), forKey: "skips") }
    }

    /// QT_PLAY="id,id,…" plays these one after another and prints how long each took to start.
    /// QT_STEP is the number of seconds between them. QT_REPORT=1 prints the player's state.
    /// QT_EVAL runs code in the player page after QT_AT seconds (8 if not set).
    static func start(player: Player, library: Library, router: Router) {
        if let ids = env["QT_PLAY"]?.split(separator: ",").map(String.init), !ids.isEmpty {
            Task {
                try? await Task.sleep(for: .seconds(Double(env["QT_WAIT"] ?? "3") ?? 3))
                for id in ids {
                    let start = Date()
                    let queue = (env["QT_QUEUE"] ?? "").split(separator: ",").map { Video(id: String($0), title: "Test \($0)", length: "1:00") }
                    player.play(Video(id: id, title: "Test \(id)"), queue: queue, open: env["QT_SMALL"] != "1")
                    while !player.hasStarted && player.problem == nil && Date().timeIntervalSince(start) < 35 {
                        try? await Task.sleep(for: .milliseconds(20))
                    }
                    say("START \(id) \(Int(Date().timeIntervalSince(start) * 1000)) ms \(player.problem.map { "PROBLEM \($0)" } ?? "")")
                    try? await Task.sleep(for: .seconds(Double(env["QT_STEP"] ?? "3") ?? 3))
                }
                say("PLAY DONE")
            }
        }
        if let code = env["QT_EVAL"], !code.isEmpty {
            Task {
                try? await Task.sleep(for: .seconds(Double(env["QT_AT"] ?? "8") ?? 8))
                say("EVAL \((try? await player.page.webView.evaluateJavaScript(code)) ?? "nil")")
            }
        }
        // QT_DO="8 pause,12 play,…" presses buttons that many seconds after the app opened.
        for step in env["QT_DO"]?.split(separator: ",") ?? [] {
            let parts = step.split(separator: " ")
            Task {
                try? await Task.sleep(for: .seconds(Double(parts[0]) ?? 0))
                say("DO \(parts[1])")
                switch parts[1] {
                case "pause": player.pause()
                case "play": player.resume()
                case "next": player.next()
                case "previous": player.previous()
                case "small": player.isOpen = false
                case "close": player.close()
                case "lineup": player.lineUp((env["QT_NEXT"] ?? "").split(separator: ",").map { Video(id: String($0), title: "Test \($0)", length: "1:00") })
                case "full": ScreenTurning.turn(sideways: true)
                case "offline": listsAreOffline = true
                case "online": listsAreOffline = false
                case "car": Task { await InTheCar.shared.connected() }
                case "end": player.seek(to: player.length - 4)
                default: break
                }
            }
        }
        // QT_SHOW="following", "you", "search", "channel" or "playlist" opens that screen.
        switch env["QT_SHOW"] {
        case "following": router.tab = .following
        case "you": router.tab = .you
        case "offline": router.tab = .offline
        case "search": router.tab = .search
        case "channel": router.open(.channel(Channel(id: "UCuAXFkgsw1L7xaCfnd5JJOw", name: "Rick Astley")))
        case "playlist": router.open(.playlist(Playlist(id: "PLlaN88a7y2_plecYoJxvRFTLHVbIVAOoc", title: "Rick Astley: Official Music Videos", channel: "Rick Astley", count: "43 videos")))
        default: break
        }
        // QT_PROBE=1 says every second whether the list moves when a finger drags at five heights of the screen.
        if env["QT_PROBE"] == "1" { Task { while true { try? await Task.sleep(for: .seconds(1)); say("PROBE " + probe()) } } }
        guard env["QT_REPORT"] == "1" else { return }
        Task {
            while true {
                let place = player.page.webView.superview.map { "\(type(of: $0)) \(Int($0.bounds.width))" } ?? "nowhere"
                let extra = try? await player.page.webView.evaluateJavaScript("(() => { const p = document.querySelector('#movie_player'); return 'ad ' + !!p?.classList.contains('ad-showing') + ' cut ' + window.__quietTubeAds?.removed + '/' + window.__quietTubeAds?.skipped + ' muted ' + p?.querySelector('video')?.muted + ' at ' + location.pathname })()")
                say("QT \(player.video?.id ?? "-") t=\(String(format: "%.1f", player.time))/\(Int(player.length)) paused=\(player.isPaused) wait=\(player.isWaiting) started=\(player.hasStarted) open=\(player.isOpen) ended=\(player.isFinished) queue=\(player.queue.count) next=\(player.upcoming.count) related=\(player.info?.related.videos.count ?? -1) problem=\(player.problem?.title ?? "") | picture \(place) app \(UIApplication.shared.applicationState.rawValue) | \(extra ?? "no page")")
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
    private static func probe() -> String {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let window = scene.keyWindow ?? scene.windows.first else { return "no window" }
        return [0.2, 0.35, 0.5, 0.65, 0.8].map { height in
            var view = window.hitTest(CGPoint(x: window.bounds.midX, y: window.bounds.height * height), with: nil)
            while let here = view {
                if let list = here as? UIScrollView, list.isScrollEnabled, list.alwaysBounceVertical || list.contentSize.height > list.bounds.height { return "moves" }
                view = here.superview
            }
            return "STUCK"
        }.joined(separator: " ")
    }
    /// QT_TRACE=1 prints every message from the player page, with the time since the app opened.
    private static let opened = Date()
    static func heard(_ message: [String: Any]) {
        guard env["QT_TRACE"] == "1" else { return }
        var short = message
        short["visitor"] = nil
        say("TRACE \(Int(Date().timeIntervalSince(opened) * 1000)) \(short)")
    }
    static func markOpened() { _ = opened }
    /// QT_NOTES=1 also keeps it with the phone notes, for an app that nobody listens to.
    private static func say(_ text: String) { print(Int(Date().timeIntervalSince1970) % 10000, text); fflush(stdout); if env["QT_NOTES"] == "1" { Timings.note(text) } }
    #else
    nonisolated static var listsAreOffline: Bool { false }
    static func configure(_ config: WKWebViewConfiguration) {}
    static func start(player: Player, library: Library, router: Router) {}
    static func heard(_ message: [String: Any]) {}
    static func markOpened() {}
    static func writeLibrary() {}
    #endif
}
