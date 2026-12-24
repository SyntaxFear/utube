import OSLog
import WebKit

/// Helpers for test builds, switched on by launch settings. The installed (Release) app has none of this.
@MainActor
enum TestSupport {
    #if DEBUG
    private static let env = ProcessInfo.processInfo.environment
    static var startURL: URL? { env["QT_URL"].flatMap(URL.init(string:)) }
    /// QT_OFF="adblock,rules" turns parts off to compare behaviour.
    static func isOff(_ part: String) -> Bool { env["QT_OFF"]?.split(separator: ",").contains(Substring(part)) ?? false }

    /// The simulator plays through the Mac's speakers, so it is always muted
    /// unless QT_SOUND=1 is set (only for videos that are silent themselves).
    static func configure(_ config: WKWebViewConfiguration) {
        #if targetEnvironment(simulator)
        // The simulator can't decode VP9/AV1 video, so ask YouTube for H.264 there.
        let codecs = """
        (() => {
          const basicOnly = \(env["QT_ALLCODECS"] == "1" ? "false" : "true");
          const modern = /vp0?9|av01/i;
          window.__qtTypes = [];
          for (const Source of [window.MediaSource, window.ManagedMediaSource]) {
            if (!Source) continue;
            const supported = Source.isTypeSupported.bind(Source);
            Source.isTypeSupported = (type) => !(basicOnly && modern.test(type)) && supported(type);
          }
          const Base = window.ManagedMediaSource || window.MediaSource;
          const add = Base.prototype.addSourceBuffer;
          Base.prototype.addSourceBuffer = function (type) { window.__qtTypes.push(type); return add.call(this, type); };
          const info = navigator.mediaCapabilities?.decodingInfo;
          if (info) navigator.mediaCapabilities.decodingInfo = function (c) {
            return basicOnly && modern.test(c?.video?.contentType ?? '')
              ? Promise.resolve({ supported: false, smooth: false, powerEfficient: false }) : info.call(this, c);
          };
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: codecs, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        guard env["QT_SOUND"] != "1" else { return }
        let mute = """
        (() => {
          const muted = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'muted');
          const silence = (m) => muted.set.call(m, true);
          Object.defineProperty(HTMLMediaElement.prototype, 'muted',
            { configurable: true, get() { return muted.get.call(this); }, set() { silence(this); } });
          const play = HTMLMediaElement.prototype.play;
          HTMLMediaElement.prototype.play = function () { silence(this); return play.call(this); };
          for (const type of ['loadstart', 'play', 'playing', 'volumechange'])
            document.addEventListener(type, (e) => { if (e.target instanceof HTMLMediaElement && !e.target.muted) silence(e.target); }, true);
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: mute, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        #endif
    }

    /// QT_TRIPS="a,b,c" leaves the app by itself, once per name, and prints how much
    /// sound was lost while away and after coming back. Something on the Mac reopens the app.
    private static func startTrips(_ webView: WKWebView) {
        guard let list = env["QT_TRIPS"], !list.isEmpty else { return }
        let lost = "(() => { const v = document.querySelector('#movie_player video'); const c = window.__c ??= { w: performance.now(), t: v.currentTime }; return Math.round((performance.now() - c.w) - (v.currentTime - c.t) * 1000) + (v.paused ? ' PAUSED' : '') + ' (images shown ' + v.getVideoPlaybackQuality().totalVideoFrames + ', picture ' + [...v.videoTracks].some(t => t.selected) + ')'; })()"
        // Notes the moments when the sound stands still.
        let watch = "(() => { const v = document.querySelector('#movie_player video'); const out = window.__still = []; const w0 = performance.now(); let t = v.currentTime, w = w0; const id = setInterval(() => { const n = performance.now(); if (n - w > 15 && v.currentTime === t) { const last = out[out.length - 1]; if (last && last.open) last.to = Date.now(); else out.push({ from: Date.now() - (n - w), to: Date.now(), open: true }); } else if (v.currentTime !== t) { if (out.length) out[out.length - 1].open = false; } t = v.currentTime; w = n; if (n - w0 > 3500) clearInterval(id); }, 20); })()"
        Task {
            try? await Task.sleep(for: .seconds(9))
            var previous = "start"
            for name in list.split(separator: ",").map(String.init) + ["end"] {
                while UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .milliseconds(20)) }
                let activeAt = Date()
                let back = try? await webView.evaluateJavaScript(lost)
                _ = try? await webView.evaluateJavaScript(watch)
                try? await Task.sleep(for: .seconds(4))
                let settled = try? await webView.evaluateJavaScript(lost)
                print("TRIP \(previous): on return \(back ?? "?"), 4s later \(settled ?? "?")"); fflush(stdout)
                if previous.hasSuffix("trace") { await trace(webView, since: activeAt) }
                if name == "end" { break }
                if name.hasPrefix("frames") {
                    _ = try? await webView.evaluateJavaScript("(() => { if (window.__frames) return; window.__frames = 1; const v = document.querySelector('#movie_player video'); const next = () => { window.__frames++; v.requestVideoFrameCallback(next); }; v.requestVideoFrameCallback(next); })()")
                    try? await Task.sleep(for: .seconds(3))
                }
                previous = name
                UIApplication.shared.perform(NSSelectorFromString("suspend"))
                try? await Task.sleep(for: .seconds(2))
            }
            print("TRIPS DONE"); fflush(stdout)
        }
    }

    private static func trace(_ webView: WKWebView, since start: Date) async {
        let stills = "JSON.stringify(window.__still.map(s => [s.from, s.to]))"
        if let json = try? await webView.evaluateJavaScript(stills) as? String,
           let list = try? JSONDecoder().decode([[Double]].self, from: Data(json.utf8)) {
            for s in list { print("STILL from \(Int(s[0] - start.timeIntervalSince1970 * 1000)) to \(Int(s[1] - start.timeIntervalSince1970 * 1000)) ms after return") }
        }
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier),
              let entries = try? store.getEntries(at: store.position(date: start.addingTimeInterval(-1.2))) else { return }
        for case let e as OSLogEntryLog in entries where e.date < start.addingTimeInterval(1.5) {
            guard !e.composedMessage.contains("runJavaScript"), e.subsystem.contains("WebKit") || e.subsystem.lowercased().contains("av") || e.subsystem.contains("audio") else { continue }
            print("LOG \(Int(e.date.timeIntervalSince(start) * 1000)) [\(e.category)] \(e.composedMessage.prefix(230))")
        }
        fflush(stdout)
    }

    static func startReporting(_ webView: WKWebView) {
        startTrips(webView)
        guard env["QT_REPORT"] == "1" else { return }
        let probe = """
        (() => { const v = document.querySelector('video'); const p = document.querySelector('#movie_player');
          return JSON.stringify({ path: location.pathname + location.search.slice(0, 30), title: document.title.slice(0, 40),
            hidden: window.__quietTubeBackground?.isHidden(), t: v ? +v.currentTime.toFixed(1) : null, dur: v ? Math.round(v.duration) : null,
            paused: v?.paused, muted: v?.muted, ad: !!p?.classList.contains('ad-showing'),
            removed: window.__quietTubeAds?.removed, skipped: window.__quietTubeAds?.skipped,
            adNodes: [...document.querySelectorAll('ad-slot-renderer, ytm-companion-slot')].filter(e => e.offsetHeight > 0).length,
            ready: v?.readyState, net: v?.networkState, err: v?.error?.message, state: p?.getPlayerState?.(),
            buf: v?.buffered.length ? +v.buffered.end(v.buffered.length - 1).toFixed(1) : 0,
            media: performance.getEntriesByType('resource').filter(e => e.name.includes('videoplayback')).map(e => e.responseStatus + ':' + e.transferSize).slice(-4),
            types: window.__qtTypes, log: window.__log, msg: document.querySelector('.ytp-error, ytm-player-error-message-renderer, .playability-status-message')?.innerText?.slice(0, 120),
            meta: navigator.mediaSession?.metadata?.title?.slice(0, 30) }); })()
        """
        // QT_HOP=1 behaves like a person: jump into the video, then open a suggested one.
        let hop = """
        (() => { const v = document.querySelector('video'); window.__n = (window.__n || 0) + 1;
          if (v && window.__n % 7 === 3 && v.duration > 60) { v.currentTime = v.duration * 0.55; return 'jump'; }
          if (window.__n % 7 !== 0) return '';
          window.__seen ??= new Set([new URLSearchParams(location.search).get('v')]);
          const links = [...document.querySelectorAll('a[href*="/watch?v="]')].filter(a => a.offsetHeight > 0 && !window.__seen.has(new URL(a.href).searchParams.get('v')));
          const a = links[0]; if (!a) return 'no link'; window.__seen.add(new URL(a.href).searchParams.get('v')); a.click(); return 'open ' + a.href; })()
        """
        if let code = env["QT_EVAL"], !code.isEmpty {
            Task {
                try? await Task.sleep(for: .seconds(9))
                let answer = try? await webView.evaluateJavaScript(code)
                print("EVAL \(answer ?? "nil")")
                fflush(stdout)
            }
        }
        Task {
            while true {
                if env["QT_HOP"] == "1", let step = try? await webView.evaluateJavaScript(hop) as? String, !step.isEmpty {
                    print("HOP \(step)")
                }
                let result = try? await webView.evaluateJavaScript(probe)
                print("QT \(Int(Date().timeIntervalSince1970) % 10000) \(result ?? "no answer")")
                fflush(stdout)
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
    #else
    static var startURL: URL? { nil }
    static func isOff(_ part: String) -> Bool { false }
    static func configure(_ config: WKWebViewConfiguration) {}
    static func startReporting(_ webView: WKWebView) {}
    #endif
}
