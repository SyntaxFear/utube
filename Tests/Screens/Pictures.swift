import XCTest

/// The real app with invented videos, for the website, the README and the store. Not part of the walk: it needs DEMO,
/// the folder of Design/store/shots/demo.cjs, and an iPhone 17 Pro Max. See Design/store/shots/screens.sh.
@MainActor final class Pictures: Screens {
    private let demo = ProcessInfo.processInfo.environment["DEMO"]
    private static func channel(_ id: String, _ name: String) -> [String: String] { ["id": id, "name": name, "avatar": "https://demo.utube/\(id).jpg"] }
    private let channels = [channel("UCtrio", "Quiet Trio"), channel("UCocean", "Ocean School"), channel("UCbrief", "Daily Brief"), channel("UCclub", "Evening Club"),
                            channel("UCkitchen", "Kitchen Stories"), channel("UCharbor", "Soft Harbor"), channel("UCsky", "Tiny Planet")]
    private var groups: [[String: Any]] {
        [["id": "11111111-1111-1111-1111-111111111111", "name": "Music", "channels": ["UCtrio", "UCclub", "UCharbor"]],
         ["id": "22222222-2222-2222-2222-222222222222", "name": "Learning", "channels": ["UCocean", "UCsky"]],
         ["id": "33333333-3333-3333-3333-333333333333", "name": "News", "channels": ["UCbrief"]]]
    }
    /// A calm sea over the video, which is ten hours of silence and black.
    private let sea = """
    (() => { const c = document.createElement('canvas'); c.width = 1320; c.height = 743; c.style.cssText = 'position:fixed;inset:0;width:100vw;height:100vh;z-index:2147483647;visibility:visible!important';
      c.style.setProperty('visibility', 'visible', 'important'); const x = c.getContext('2d'), g = x.createLinearGradient(0, 0, 0, 743);
      g.addColorStop(0, '#6fd8ea'); g.addColorStop(.45, '#1c93cf'); g.addColorStop(1, '#05264d'); x.fillStyle = g; x.fillRect(0, 0, 1320, 743);
      const l = x.createRadialGradient(660, -80, 40, 660, -80, 620); l.addColorStop(0, 'rgba(255,255,255,.75)'); l.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = l; x.fillRect(0, 0, 1320, 743);
      for (let i = 0; i < 5; i++) { x.fillStyle = `rgba(3,${40 - i * 5},${84 - i * 10},${.2 + i * .1})`; x.beginPath(); x.moveTo(0, 743); for (let p = 0; p <= 1320; p += 10) x.lineTo(p, 430 + i * 62 + Math.sin(p / (150 - i * 12) + i * 1.7) * 26); x.lineTo(1320, 743); x.fill(); }
      document.documentElement.append(c); return 'ok' })()
    """

    override func setUp() async throws {
        try XCTSkipIf(demo == nil, "only for new pictures")
        try await super.setUp()
    }
    private func show(_ settings: [String: String], rules: [String: Any] = [:]) {
        open(settings.merging(["QT_DEMO": demo!]) { a, _ in a }, following: channels, rules: rules)
    }

    func testLists() {
        show([:])
        let prank = app.buttons.matching(NSPredicate(format: "label CONTAINS 'PRANKS'")).firstMatch
        see(app.buttons.matching(NSPredicate(format: "label CONTAINS 'ocean'")).firstMatch); wait(2); shot("home")
        app.swipeUp(velocity: 500); wait(1.2)
        see(prank).press(forDuration: 1.2); see(button("Block channel")); wait(0.8); shot("block")
        button("Block channel").tap(); see(button("Blocked Prank Planet. Undo")); wait(0.5); shot("blocked")
    }
    func testGroups() {
        show(["QT_SHOW": "following"], rules: ["groups": groups])
        see(button("Learning")).tap(); wait(2.5); shot("groups")
        button("Edit group").tap(); see(app.navigationBars["Edit group"]); wait(0.8); shot("group-editor")
    }
    func testRules() {
        show([:], rules: ["hidesAI": true, "blockedWords": ["prank*", "reaction"], "blockedChannels": [Self.channel("UCprank", "Prank Planet")], "groups": groups])
        openRules(); wait(0.8); shot("rules")
        app.swipeUp(); wait(0.8); shot("rules-below")
    }
    func testAuto() {
        show(["QT_SHOW": "offline"])
        see(button("Auto-download")).tap(); see(app.navigationBars["Auto-download"]); wait(0.8); shot("auto")
    }
    func testCar() {
        show([:])
        see(button("You")).tap(); see(button("More")).tap(); see(button("In the car")).tap()
        see(app.navigationBars["In the car"]); app.buttons.matching(NSPredicate(format: "label == 'Play by itself'")).firstMatch.tap(); wait(0.5)
        // (iOS may ask about notifications once.)
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if ask.waitForExistence(timeout: 2) { ask.tap() }
        wait(0.8); shot("car")
    }
    func testPlayer() {
        let ocean = Self.channel("UCocean", "Ocean School")
        show(["QT_PLAY": "g4mHPeMGTJM", "QT_WAIT": "2", "QT_AT": "7", "QT_EVAL": sea], rules: ["kept": [["channel": ocean, "speed": 1.5, "caption": "", "quality": "auto"]]])
        see(app.staticTexts["More videos"], 30); wait(7)
        let video = app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.18))
        for _ in 0..<5 where !button("Skip parts").exists { if button("Settings").isHittable { button("Settings").tap() } else { video.tap() }; wait(0.9) }
        see(button("Skip parts")); wait(0.5); shot("keep")
        closeMenu(with: "Captions"); closeMenu(with: "Speed")
        if !button("Pause").isHittable { video.tap() }
        wait(0.5); shot("watch")
    }
    func testSleep() {
        show(["QT_PLAY": "g4mHPeMGTJM", "QT_WAIT": "2", "QT_AT": "7", "QT_EVAL": sea])
        see(app.staticTexts["More videos"], 30); wait(6)
        see(button("Sleep timer")).tap(); wait(1.2); shot("sleep")
    }
    func testSkipped() {
        let pill = sea.replacingOccurrences(of: "return 'ok'", with: "setInterval(() => window.webkit.messageHandlers.player.postMessage({ sponsor: 42, until: 95, at: 42 }), 1500); return 'ok'")
        show(["QT_PLAY": "g4mHPeMGTJM", "QT_WAIT": "2", "QT_AT": "7", "QT_EVAL": pill])
        see(button("Sponsor skipped. Undo"), 30); wait(1)
        for _ in 0..<4 where !button("Pause").isHittable { app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.18)).tap(); wait(0.5) }
        shot("skipped")
    }
}
