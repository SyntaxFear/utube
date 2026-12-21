import XCTest
@testable import QuietTube2

@MainActor final class ExtrasTests: XCTestCase {
    private func wait(_ seconds: Double = 5, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end { try? await Task.sleep(for: .milliseconds(30)) }
    }

    func testTheSleepTimerStopsOnceAndCanBeSwitchedOff() async {
        let timer = SleepTimer()
        var (stops, changes) = (0, 0)
        timer.stop = { stops += 1 }
        timer.changed = { changes += 1 }
        timer.set(.minutes(1), unit: 0.2)
        XCTAssertNotNil(timer.ends)
        await wait { stops == 1 }
        XCTAssertEqual(stops, 1)
        XCTAssertNil(timer.choice)
        XCTAssertEqual(changes, 2, "set, and off again")
        timer.set(.minutes(1), unit: 0.2)
        timer.set(nil)
        try? await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(stops, 1, "switched off in time")
        timer.set(.minutes(30))
        XCTAssertEqual(timer.text(at: Date().addingTimeInterval(60 * 6 + 5)), "24 min")
        timer.set(.end)
        XCTAssertEqual(timer.text(at: .now), "At the end")
        timer.finished()
        XCTAssertNil(timer.choice)
    }

