import SwiftUI
import WebKit

/// Helpers for test builds, switched on by launch settings. The installed (Release) app has none of this.
@MainActor
enum TestSupport {
    #if DEBUG
    private static let env = ProcessInfo.processInfo.environment
    /// "lineup" in QT_DO queues the videos in QT_NEXT.
    /// "offline" and "online" in QT_DO: every list fails as if there were no internet.
    /// QT_ACCOUNT=1 looks signed in, for pictures. Nothing reaches a real account.
    static var pretendsAccount: Bool { env["QT_ACCOUNT"] == "1" }
    /// QT_SONG=1 plays the first song of your own music when Offline opens (QT_SHOW=offline).
    static var startsASong: Bool { env["QT_SONG"] == "1" }
    nonisolated(unsafe) static var listsAreOffline = false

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

