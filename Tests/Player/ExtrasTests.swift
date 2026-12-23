import XCTest
@testable import UTube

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

    func testReadsOnlyThisVideosSponsors() throws {
        let answer = try JSON(data: Data(#"[{"videoID":"other","segments":[{"segment":[1,50],"votes":9,"videoDuration":100}]},{"videoID":"mine","segments":[{"segment":[90.5,120],"votes":3,"videoDuration":300.2},{"segment":[10,40],"votes":0,"videoDuration":0},{"segment":[200,220],"votes":-5},{"segment":[5,6],"votes":1}]}]"#.utf8))
        XCTAssertEqual(Sponsors.read(answer, video: "mine"), [Sponsors.Part(from: 10, until: 40, length: 0), Sponsors.Part(from: 90.5, until: 120, length: 300.2)])
        XCTAssertEqual(Sponsors.read(answer, video: "none"), [])
    }

    func testTheNoteForTheWidgetComesBackTheSame() {
        let old = Latest.load()
        defer { old?.save() }
        let note = Latest(kind: .song, title: "Test", subtitle: "Someone", picture: Data([1, 2, 3]))
        XCTAssertTrue(note.save())
        XCTAssertEqual(Latest.load(), note)
        LatestNote.set(.init(isPlaying: true))
        XCTAssertEqual(Latest.load()?.isPlaying, true)
        LatestNote.set(.init(isPlaying: false))
        XCTAssertEqual(Latest.load()?.isPlaying, false)
    }

    func testAsksInTheCarOnlyWhenItShould() {
        let (old, wasOn, car) = (Latest.load(), InTheCar.isOn, InTheCar())
        defer { old?.save(); InTheCar.isOn = wasOn }
        Latest(kind: .song, title: "Test").save()
        var (asked, plays) = (0, true)
        car.show = { _ in asked += 1 }
        car.isPlaying = { plays }
        InTheCar.isOn = true
        car.ask()
        XCTAssertEqual(asked, 0, "music that plays just goes on")
        plays = false
        InTheCar.isOn = false
        car.ask()
        XCTAssertEqual(asked, 0, "switched off")
        InTheCar.isOn = true
        car.ask()
        car.ask()
        XCTAssertEqual(asked, 1, "the app and the automation together ask once")
        car.ask(now: .now.addingTimeInterval(120))
        XCTAssertEqual(asked, 2)
    }

    func testAnOlderNoteCanStillBeRead() throws {
        let note = try JSONDecoder().decode(Latest.self, from: Data(#"{"kind":"video","title":"Old","subtitle":""}"#.utf8))
        XCTAssertNil(note.isPlaying)
    }
}
