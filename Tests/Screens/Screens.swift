import XCTest

/// Opens the app with a pretend library, uses it like a person, and keeps a picture of every case in the folder SHOTS.
/// The lists come from YouTube itself, without an account. The simulator is always muted.
@MainActor class Screens: XCTestCase {
    let app = XCUIApplication()
    static let rick = ["id": "UCuAXFkgsw1L7xaCfnd5JJOw", "name": "Rick Astley", "avatar": "https://yt3.googleusercontent.com/Od7ZmAf1AgokI-aygRM5iE01svBlRo-FKTWycN8WQVX5IM4fZ-TUTbB8q7vEXI9tEP9l2NdOeuE=s176-c-k-c0x00ffffff-no-rj"]
    static let bbc = ["id": "UC16niRr50-MSBwiO3YDb3RA", "name": "BBC News", "avatar": "https://yt3.googleusercontent.com/v4JamQ9B-PUiJHjmZQs9UwTaoLQW8vijJMMpV5QvA2wHQ6iwWM8Q1s6O4jgTl0dtDigVWAi7SA=s176-c-k-c0x00ffffff-no-rj"]
    static let ted = ["id": "UCsooa4yRKGN_zEE8iknghZA", "name": "TED-Ed", "avatar": "https://yt3.googleusercontent.com/PKUi-Lc3VFjUfsIhjK3n-FJDNBf-XQLdg4G4bv4fPFF96D3MVnkbub9ePpLoWdmdFgl5I1Zd=s176-c-k-c0x00ffffff-no-rj"]
    static let brownlee = ["id": "UCBJycsmduvYEL83R_U4JriQ", "name": "Marques Brownlee", "avatar": "https://yt3.googleusercontent.com/qu4TmIaYUlS41-dJ9gZ7DUR3nilvmB5_11i6OKSdvNnBNiyOusZP1bMN6ICnuxtjFBb6ioKgRQ=s176-c-k-c0x00ffffff-no-rj"]
    static let music = ["id": "11111111-1111-1111-1111-111111111111", "name": "Music", "channels": [rick["id"]!]] as [String: Any]

    /// The testing tools wait up to a minute for every animation to end, and a spinner or a playing video never ends.
    /// Every step here waits for what it needs instead.
    private static let doesNotWaitForAnimations: Void = {
        let process: AnyClass? = NSClassFromString("XCUIApplicationProcess")
        for (name, block) in [("waitForQuiescenceIncludingAnimationsIdle:", { _, _ in } as @convention(block) (AnyObject, Bool) -> Void as Any),
                              ("waitForQuiescenceIncludingAnimationsIdle:isPreEvent:", { _, _, _ in } as @convention(block) (AnyObject, Bool, Bool) -> Void as Any)] {
            if let method = class_getInstanceMethod(process, NSSelectorFromString(name)) { method_setImplementation(method, imp_implementationWithBlock(block)) }
        }
    }()

    override func setUp() async throws {
        _ = Self.doesNotWaitForAnimations
        continueAfterFailure = false
    }

    override func tearDown() async throws { if (testRun?.totalFailureCount ?? 0) > 0 { shot("failed " + name.filter { $0.isLetter }) } }

    /// `rules` is written as the app saves it.
    func open(_ settings: [String: String] = [:], following: [[String: String]] = [bbc, ted, rick, brownlee], rules: [String: Any] = [:], searches: [String] = [], text: String? = nil) {
        let library: [String: Any] = ["following": following, "watched": [], "searches": searches, "rules": rules]
        app.launchEnvironment = settings.merging(["QT_LIBRARY": String(decoding: try! JSONSerialization.data(withJSONObject: library), as: UTF8.self)]) { a, _ in a }
        app.launchArguments = text.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        app.launch()
    }
    func shot(_ name: String) {
        let picture = XCUIScreen.main.screenshot()
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return add(XCTAttachment(screenshot: picture)) }
        try? picture.pngRepresentation.write(to: URL(fileURLWithPath: folder).appending(path: name + ".png"))
    }
    func wait(_ seconds: Double) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }

    func button(_ name: String) -> XCUIElement { app.buttons[name].firstMatch }
    /// Videos say their title, channel and age in one go.
    func videos(of channel: String) -> XCUIElementQuery { app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS ', '", ", \(channel), ")) }
    var anyVideo: XCUIElement { app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*, [0-9:]+, .* ago")).firstMatch }

    /// Everything that looks like a video, by its words.
    func videoNames() -> Set<String> {
        func names(_ part: XCUIElementSnapshot) -> [String] { (part.label.wholeMatch(of: /.*, [0-9:]+, .* ago/) == nil ? [] : [part.label]) + part.children.flatMap(names) }
        return Set((try? app.snapshot()).map(names) ?? [])
    }

    @discardableResult func see(_ element: XCUIElement, _ seconds: Double = 20, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: seconds), "\(element) is not there", line: line)
        return element
    }
    func gone(_ element: XCUIElement, _ seconds: Double = 5, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: seconds), "\(element) is still there", line: line)
    }
    func type(_ text: String, into field: XCUIElement) {
        field.tap()
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        field.typeText(text)
    }
    /// Taps next to a menu until it and the menu before it are closed.
    func closeMenu(with item: String) {
        for _ in 0..<4 where button(item).exists { app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.93)).tap(); wait(0.8) }
    }
    /// The one of the sheet: the keyboard has a Done as well.
    var done: XCUIElement { app.navigationBars.buttons["Done"].firstMatch }
    func openRules() {
        see(button("You")).tap()
        see(button("More")).tap()
        see(button("Your rules")).tap()
        see(app.navigationBars["Your rules"])
    }
}
