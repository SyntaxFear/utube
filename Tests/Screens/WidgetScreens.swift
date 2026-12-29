import XCTest

/// Presses the real widget on the Home Screen, after iOS closed the app.
@MainActor final class WidgetScreens: Screens {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var widget: XCUIElement { home.buttons["Ahead 15 seconds"].firstMatch }

    /// It once answered so late that iOS no longer opened the app, and nothing at all happened.
    func testPlayAfterTheAppWasClosed() {
        open(["QT_PLAY": "g4mHPeMGTJM", "QT_WAIT": "1"])
        wait(10)
        XCUIDevice.shared.press(.home)
        wait(2)
        findWidget()
        if !widget.exists { addWidget() }
        if home.buttons["Pause"].firstMatch.exists { home.buttons["Pause"].firstMatch.tap() }
        see(home.buttons["Play"].firstMatch)
        app.terminate()
        wait(2)
        shot("widget 1 closed")
        home.buttons["Play"].firstMatch.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "Play opens the app")
        see(button("Pause"))
        shot("widget 2 opened by Play")
    }

    private func findWidget() {
        for _ in 0..<4 where !widget.waitForExistence(timeout: 1.5) { home.swipeLeft(); wait(0.7) }
    }
    /// The large one of "Music controls".
    private func addWidget() {
        XCUIDevice.shared.press(.home) // Looking for it ended in the App Library, which can't be edited.
        wait(2)
        home.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.72)).press(forDuration: 2)
        see(home.buttons["Edit"].firstMatch).tap()
        see(home.buttons["Add Widget"].firstMatch).tap()
        let search = see(home.searchFields.firstMatch)
        search.tap()
        wait(1)
        search.typeText("UTube")
        see(home.cells["UTube"].firstMatch).tap()
        wait(3)
        for _ in 0..<2 { home.swipeLeft(); wait(1.5) }
        see(home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch).tap()
        wait(2)
        home.buttons["Done"].firstMatch.tap()
        see(widget)
    }
}
