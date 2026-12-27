import XCTest

/// The numbers are those of docs/plans/2026-12-27-your-rules.md.
@MainActor final class BlockingScreens: Screens {
    func testBlockAndUndo() {
        open(["QT_SHOW": "following"])
        let news = videos(of: "BBC News")
        see(news.firstMatch).press(forDuration: 1.2)
        see(button("Block channel"))
        wait(0.6); shot("B1a-menu")
        button("Block channel").tap()
        see(button("Blocked BBC News. Undo"))
        gone(news.firstMatch)
        wait(0.4); shot("B1b-blocked-with-undo")
        button("Blocked BBC News. Undo").tap()
        see(news.firstMatch, 5)
        wait(0.5); shot("B2-undone")
    }
    func testUndoGoesAwayByItself() {
        open(["QT_SHOW": "following"])
        see(videos(of: "BBC News").firstMatch).press(forDuration: 1.2)
        see(button("Block channel")).tap()
        see(button("Blocked BBC News. Undo"))
        gone(button("Blocked BBC News. Undo"), 9)
        openRules()
        app.swipeUp()
        see(button("Unblock"))
        wait(0.5); shot("B3-still-followed-in-your-rules")
        button("Unblock").tap()
        gone(button("Unblock"))
        done.tap()
        see(button("Following")).tap()
        see(videos(of: "BBC News").firstMatch)
        wait(0.5); shot("B3-back-after-unblocking")
    }
    func testTheChannelsOwnPage() {
        open(["QT_SHOW": "channel"], rules: ["blockedChannels": [Self.rick]])
        see(button("Unblock"))
        see(anyVideo)
        wait(1); shot("B5a-page-of-a-blocked-channel")
        button("More").tap()
        see(button("Unblock channel")); wait(0.5); shot("B5b-its-menu")
        button("Unblock channel").tap()
        see(button("Following"))
        button("More").tap()
        see(button("Block channel")); wait(0.5); shot("B5c-menu-after-unblocking")
    }
    func testPlaylistsStayComplete() {
        open(["QT_SHOW": "playlist"], rules: ["blockedChannels": [Self.rick], "blockedWords": ["official"]])
        see(videos(of: "Rick Astley").firstMatch)
        wait(1); shot("B6-playlist-stays-complete")
    }
    func testWords() {
        open()
        openRules()
        shot("B7a-your-rules-empty")
        let field = app.textFields["Word or phrase"]
        type("   \n", into: field)
        type("art, prank*, ART\n", into: field)
        see(app.staticTexts["prank*"])
        XCTAssertEqual(app.staticTexts.matching(identifier: "art").count, 1)
        wait(0.4); shot("B8-B10-B11-words")
        app.staticTexts["art"].swipeLeft()
        see(button("Remove")); wait(0.3); shot("B7b-remove-a-word")
        button("Remove").tap()
        gone(app.staticTexts["art"])
    }
    func testEverythingHidden() {
        open(["QT_SHOW": "search"], rules: ["blockedWords": ["*a*", "*e*", "*i*", "*o*", "*u*"]], searches: ["rick astley"])
        see(button("rick astley")).tap()
        see(app.staticTexts["Hidden by your rules"], 40)
        wait(0.5); shot("B12a-search-for-a-blocked-word")
        app.buttons["Your rules"].firstMatch.tap()
        see(app.navigationBars["Your rules"]); wait(0.6); shot("B12b-opens-your-rules")
    }
    func testWhilePlaying() {
        open(["QT_PLAY": "dQw4w9WgXcQ", "QT_WAIT": "2"])
        see(app.staticTexts["More videos"], 30)
        let channel = button("Rick Astley").exists ? button("Rick Astley") : app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Rick Astley'")).firstMatch
        see(channel).press(forDuration: 1.2)
        see(button("Block channel")); wait(0.5); shot("B4a-menu-under-the-player")
        button("Block channel").tap()
        see(button("Blocked Rick Astley. Undo"))
        wait(0.6); shot("B4b-blocked-while-it-plays-on")
        gone(videos(of: "Rick Astley").firstMatch)
    }
}

@MainActor final class AIScreens: Screens {
    func testBeforeAndAfter() {
        open(["QT_SHOW": "search"], searches: ["ai cat story"])
        see(button("ai cat story")).tap()
        see(anyVideo); wait(1.5); shot("A1a-off")
        let before = videoNames()
        openRules()
        app.switches["Hide AI videos"].firstMatch.switches.firstMatch.tap()
        wait(0.5); shot("A1b-switched-on")
        done.tap()
        see(button("Search")).tap()
        wait(6); shot("A1c-the-same-search")
        let after = videoNames()
        XCTAssertNotEqual(before, after)
        openRules()
        app.switches["Hide AI videos"].firstMatch.switches.firstMatch.tap()
        done.tap()
        see(button("Search")).tap()
        wait(1); shot("A6-off-again")
    }
    func testHomeAndFollowing() {
        open(["QT_SHOW": "following"], rules: ["hidesAI": true])
        see(anyVideo); wait(1); shot("A2-A3-following-with-it-on")
        button("Home").tap()
        see(anyVideo); wait(1); shot("A1d-home-with-it-on")
    }
}

@MainActor final class GroupScreens: Screens {
    func testNobodyFollowed() {
        open(["QT_SHOW": "following"], following: [])
        see(app.staticTexts["No channels yet"]); wait(0.5); shot("G1-no-channels")
        XCTAssertFalse(button("New group").exists)
    }
    func testMakeOpenEditDelete() {
        open(["QT_SHOW": "following"])
        see(anyVideo); wait(1); shot("G2-no-group-yet")
        button("New group").tap()
        let field = see(app.textFields.firstMatch)
        XCTAssertFalse(done.isEnabled)
        type("all", into: field)
        wait(0.4); shot("G4a-name-taken")
        XCTAssertFalse(done.isEnabled)
        field.typeText(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + "Learning\n")
        button("TED-Ed").tap(); button("BBC News").tap()
        wait(0.4); shot("G3-new-group")
        done.tap()
        see(button("Learning"))
        see(videos(of: "BBC News").firstMatch)
        XCTAssertFalse(videos(of: "Marques Brownlee").firstMatch.exists); XCTAssertFalse(button("Marques Brownlee").exists)
        wait(1); shot("G5-only-its-channels")
        see(button("Edit group")).tap()
        see(button("Delete group")); wait(0.5); shot("G7a-edit-group")
        button("Delete group").tap()
        wait(0.6); shot("G7b-asks-first")
        app.buttons.matching(identifier: "Delete group").allElementsBoundByIndex.last!.tap()
        gone(button("Learning"))
        XCTAssertTrue(see(button("All")).isSelected)
        see(anyVideo); wait(0.6); shot("G7c-all-again")
    }
    func testEmptyGroup() {
        var empty = Self.music; empty["channels"] = [String]()
        open(["QT_SHOW": "following"], rules: ["groups": [empty]])
        see(button("Music")).tap()
        see(button("Add channels")); wait(0.5); shot("G6-empty-group")
        button("Add channels").tap()
        see(app.navigationBars["Edit group"])
    }
    func testFromAChannelsMenu() {
        open(["QT_SHOW": "following"], rules: ["groups": [Self.music]])
        see(button("TED-Ed")).press(forDuration: 1.2)
        see(button("Groups")).tap()
        see(button("New group")); wait(0.6); shot("G12-groups-in-the-menu")
        app.buttons.matching(identifier: "Music").allElementsBoundByIndex.first { $0.frame.minY > 200 }!.tap() // Not the chip behind it.
        wait(0.4); shot("G12b-ticked")
        closeMenu(with: "Groups")
        see(button("Music")).tap()
        see(videos(of: "TED-Ed").firstMatch); wait(0.8); shot("G11-added-from-the-menu")
    }
    func testSignedIn() {
        open(["QT_SHOW": "following", "QT_ACCOUNT": "1"], following: [Self.ted], rules: ["groups": [Self.music]])
        see(button("Music")).tap()
        see(videos(of: "Rick Astley").firstMatch); wait(0.8); shot("G9-with-an-account")
    }
}

@MainActor final class PlayingScreens: Screens {
    /// The buttons over the video hide by themselves, so it may need a second try.
    private func menu(_ part: String? = nil) {
        for _ in 0..<5 where !button("Skip parts").exists {
            if button("Settings").isHittable { button("Settings").tap() } else { app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.18)).tap() }
            wait(0.8)
        }
        see(button("Skip parts"))
        guard let part else { return }
        let inside = part == "Speed" ? "1.5×" : "Intros"
        for _ in 0..<4 where !app.descendants(matching: .any)[inside].exists { button(part).tap(); wait(1.2) }
    }
    func testKeepForAChannel() {
        open(["QT_PLAY": "dQw4w9WgXcQ", "QT_WAIT": "2"])
        see(app.staticTexts["More videos"], 30); wait(4)
        menu("Speed"); see(button("1.5×")).tap(); wait(0.8)
        menu(); see(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Keep for channel'")).firstMatch)
        wait(0.5); shot("K1a-the-players-settings")
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Keep for channel'")).firstMatch.tap()
        wait(0.6); menu(); wait(0.6); shot("K1b-kept")
        closeMenu(with: "Captions")
        if !button("Make small").isHittable { app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.18)).tap() }
        see(button("Make small")).tap(); wait(1)
        openRules(); app.swipeUp(); app.swipeUp()
        see(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1.5×'")).firstMatch) // (YouTube may have captions on: they are kept too.)
        wait(0.4); shot("K10-in-your-rules")
    }
    func testNextOfTheChannelAndOfAnother() {
        let kept: [String: Any] = ["channel": Self.rick, "speed": 1.5, "caption": "", "quality": "auto"]
        open(["QT_PLAY": "dQw4w9WgXcQ,HeQX2HjkcNo", "QT_WAIT": "2", "QT_STEP": "14"], rules: ["kept": [kept]])
        see(app.staticTexts["More videos"], 30); wait(4)
        menu("Speed"); see(button("1.5×")); wait(0.5); shot("K2-starts-at-the-kept-speed")
        XCTAssertTrue(button("1.5×").isSelected)
        closeMenu(with: "Speed")
        wait(12)
        menu("Speed"); see(button("1.5×")); wait(0.5); shot("K3-another-channel-is-normal")
        XCTAssertFalse(button("1.5×").isSelected)
    }
    func testSkip() {
        open(["QT_PLAY": "g4mHPeMGTJM", "QT_WAIT": "2"])
        see(app.staticTexts["More videos"], 30); wait(4)
        menu("Skip parts"); see(app.descendants(matching: .any)["Intros"]); wait(0.5); shot("S1-six-kinds")
        app.descendants(matching: .any)["Non-music parts of songs"].firstMatch.tap()
        wait(0.4); shot("S1b-stays-open-for-several")
    }
}

/// With a real song and real times from SponsorBlock.
@MainActor final class SkippingScreens: Screens {
    func testOpeningAndEnding() {
        open(["QT_PLAY": "kJQP7kiw5Fk", "QT_WAIT": "2", "QT_SKIPS": "music_offtopic,outro", "QT_DO": "20 end"])
        let pill = button("Non-music part skipped. Undo")
        see(pill, 25); wait(0.3); shot("S8-opening-skipped")
        gone(pill, 8)
        // The title under the video, not the song in the list of similar ones further down.
        let title = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Despacito ft.'")).firstMatch
        for _ in 0..<30 where title.exists && title.frame.minY < 400 { wait(1) }
        XCTAssertFalse(title.exists && title.frame.minY < 400)
        wait(4); shot("S5-the-next-one-plays")
    }
    func testUndo() {
        open(["QT_PLAY": "kJQP7kiw5Fk", "QT_WAIT": "2", "QT_SKIPS": "music_offtopic"])
        let pill = button("Non-music part skipped. Undo")
        see(pill, 25).tap()
        gone(pill); wait(2); app.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.18)).tap(); wait(0.4); shot("S4-back-at-the-opening")
    }
}

@MainActor final class LookScreens: Screens {
    private let rules: [String: Any] = ["blockedChannels": [rick, bbc], "blockedWords": ["politics", "prank*"], "hidesAI": true, "groups": [music],
                                        "kept": [["channel": ted, "speed": 1.25, "caption": "en", "quality": "hd720"]]]
    /// Tests/screens.sh makes the simulator dark for this one.
    func testDark() {
        open(["QT_SHOW": "following"], rules: rules)
        see(anyVideo); wait(1); shot("L1-dark-following")
        openRules(); shot("L2-dark-your-rules")
        app.swipeUp(); wait(0.6); shot("L3-dark-your-rules-below")
        done.tap(); see(button("Following")).tap()
        see(videos(of: "TED-Ed").firstMatch).press(forDuration: 1.2); see(button("Block channel")).tap()
        see(button("Blocked TED-Ed. Undo")); wait(0.4); shot("L7-dark-undo")
    }
    func testVeryLargeText() {
        open(["QT_SHOW": "following"], rules: rules, text: "UICTContentSizeCategoryAccessibilityXL")
        see(anyVideo); wait(1); shot("L4-large-following")
        openRules(); shot("L5-large-your-rules")
        app.swipeUp(); wait(0.6); shot("L6-large-your-rules-below")
    }
}
