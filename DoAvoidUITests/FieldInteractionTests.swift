import XCTest

final class FieldInteractionTests: XCTestCase {
    @MainActor
    func testInlineRetirementWarnings() throws {
        try verifyInlineWarnings(appearance: "Flat")
    }

    @MainActor
    func testInlineRetirementWarningsWithDynamicTypeAndGlass() throws {
        try verifyInlineWarnings(appearance: "Glass", largerText: true)
    }

    @MainActor
    private func verifyInlineWarnings(appearance: String, largerText: Bool = false) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        func stamp(_ date: Date) -> Int {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            return parts.year! * 10_000 + parts.month! * 100 + parts.day!
        }
        let items: [[String: Any]] = ["Read", "M&Ms", "Sketch"].map { title in
            let start = title == "Sketch" ? today : yesterday
            let day = stamp(start)
            return ["id": UUID().uuidString, "title": title, "kind": title == "M&Ms" ? "avoidItem" : "doItem",
                    "createdDay": day, "createdAt": start.timeIntervalSinceReferenceDate, "isRetired": false,
                    "lifecycle": ["start": day, "target": 30], "pastLifecycles": [],
                    "entries": title == "M&Ms" ? [["id": UUID().uuidString, "day": day, "isMarked": true]] : []]
        }
        let app = XCUIApplication()
        app.launchArguments = ["-field.appearance", appearance, "-field.showsTypeLabels", "YES", "-field.showsClocks", "YES"]
        if largerText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
        }
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 4, "items": items]), as: UTF8.self)
        app.launch()
        let readDetails = app.buttons["Details for Read"]
        XCTAssertTrue(readDetails.waitForExistence(timeout: 8))
        for (title, shouldWarn) in [("Read", true), ("M&Ms", true), ("Sketch", false)] {
            let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@",
                                                       title, "Details for")).firstMatch
            let status = bar.value as? String ?? ""
            XCTAssertTrue(status.contains("Level 0"))
            XCTAssertEqual(status.contains("will retire this practice automatically and close the current cycle"), shouldWarn)
            XCTAssertEqual(readDetails.frame.midX, app.buttons["Details for \(title)"].frame.midX, accuracy: 1)
        }
        capture("Inline warnings \(appearance)")
    }

    @MainActor
    func testAVOIDFieldAfterOpening() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = try ownerFixture()
        app.launch()
        XCTAssertTrue(app.buttons["Details for Muffins"].waitForExistence(timeout: 8))
        let muffins = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@", "Muffins", "Details for")).firstMatch
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "Level 1"), object: muffins)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 5), .completed)
        XCTAssertTrue(app.buttons["Details for M&Ms"].exists)
        let mAndMs = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@", "M&Ms", "Details for")).firstMatch
        XCTAssertTrue((mAndMs.value as? String)?.contains("Another miss tomorrow will retire") == true)
        let code = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@", "Code", "Details for")).firstMatch
        XCTAssertTrue((code.value as? String)?.contains("Level 1") == true)
        capture("Owner Field")
        app.buttons["Details for M&Ms"].tap()
        XCTAssertTrue(app.staticTexts["Another miss tomorrow will retire this practice"].exists)
        capture("M&Ms Details")
    }

    @MainActor
    private func ownerFixture() throws -> XCUIApplication {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: yesterday)
        let civilDate = parts.year! * 10_000 + parts.month! * 100 + parts.day!
        let items: [[String: Any]] = ["M&Ms", "Muffins", "Code"].map { title in
            ["id": UUID().uuidString, "title": title, "kind": title == "Code" ? "doItem" : "avoidItem", "createdDay": civilDate,
             "createdAt": yesterday.timeIntervalSinceReferenceDate, "isRetired": false,
             "lifecycle": ["start": civilDate, "target": 30], "pastLifecycles": [],
             "entries": title == "Muffins" ? [] : [["id": UUID().uuidString, "day": civilDate, "isMarked": true]]]
        }
        let app = XCUIApplication()
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 4, "items": items]), as: UTF8.self)
        return app
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    #if DOAVOID_LAB
    @MainActor
    func testScheduledLabShowsRecoveryRetirementAndRestart() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = #"{"version":2,"items":[]}"#
        app.launchArguments += ["--progression-lab", "--lab-schedule"]
        app.launch()

        let result = app.staticTexts["lab.schedule.result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertTrue(result.label.contains("Established"))
        let recovered = XCTAttachment(screenshot: app.screenshot())
        recovered.name = "Recovery from zero"
        recovered.lifetime = .keepAlways
        add(recovered)

        let pattern = app.buttons["lab.schedule.pattern"]
        XCTAssertTrue(pattern.exists)
        pattern.tap()
        app.buttons["Sustained failures"].tap()
        XCTAssertTrue(result.label.contains("L0 · Retired"))
        let retired = XCTAttachment(screenshot: app.screenshot())
        retired.name = "Retirement"
        retired.lifetime = .keepAlways
        add(retired)

        pattern.tap()
        app.buttons["Restart after retirement"].tap()
        XCTAssertTrue(result.label.contains("L7 · Established"))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "25 elapsed opportunities")).firstMatch.exists)
        let restart = XCTAttachment(screenshot: app.screenshot())
        restart.name = "Restart"
        restart.lifetime = .keepAlways
        add(restart)

        pattern.tap()
        app.buttons["All failures"].tap()
        XCTAssertTrue(result.label.contains("L0 · Retired"))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "2 elapsed opportunities")).firstMatch.exists)
        XCTAssertEqual(app.images.matching(NSPredicate(format: "label == %@", "Missing tomorrow’s scheduled opportunity will retire this practice")).count, 1)
        let warning = XCTAttachment(screenshot: app.screenshot())
        warning.name = "Tomorrow warning"
        warning.lifetime = .keepAlways
        add(warning)
    }
    #endif

    @MainActor
    func testFieldHidesAchievementsButDetailsPreservesAllTiers() throws {
        let app = try launch(trophyCollection: true)
        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Read now"))
            .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        let details = app.buttons["Details for Read now"]
        for term in ["trophy", "yellow", "silver", "gold", "previous completions"] {
            XCTAssertFalse((bar.value as? String)?.localizedCaseInsensitiveContains(term) == true)
        }
        app.buttons["Field display settings"].tap()
        XCTAssertFalse(app.switches["Previous trophies"].exists)
        app.buttons["Done"].tap()
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("completed today") == true)
        details.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(
            format: "label CONTAINS %@", "Completed cycles"
        )).firstMatch.waitForExistence(timeout: 5))
        for (tier, count) in [("Gold", 1), ("Silver", 1), ("Yellow", 2)] {
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(
                format: "label CONTAINS %@ AND label CONTAINS %@", tier, String(count)
            )).firstMatch.exists)
        }
    }

    @MainActor
    func testEstablishedMoveOnAndPracticeAgain() throws {
        let app = try launch(goldOnly: true)
        let details = app.buttons["Details for Gold Do"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        app.buttons["Established — Move on"].tap()
        XCTAssertTrue(app.staticTexts["Nothing here yet."].waitForExistence(timeout: 5))
        app.buttons["Archive"].tap()
        app.buttons.containing(.staticText, identifier: "Gold Do").firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Archived on")).firstMatch.exists)
        app.buttons["Practice again"].tap()
        app.buttons["Start at Level 0"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Gold Do"))
            .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        XCTAssertTrue((bar.value as? String)?.contains("Level 0, next cycle starts tomorrow") == true)
    }

    @MainActor
    func testAwardDayFieldActionResetsAndReappliesCompletion() throws {
        let app = try launch(goldOnly: true, awardToday: true)
        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@",
                                                   "Gold Do", "Details for")).firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue((bar.value as? String)?.contains("awaiting your choice") == true)
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("Level 6") == true)
        XCTAssertTrue((bar.value as? String)?.contains("not yet completed") == true)
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("awaiting your choice") == true)
        app.buttons["Details for Gold Do"].tap()
        XCTAssertTrue(app.buttons["Established — Move on"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testKeepPracticingReturnsSameBarToLevelZero() throws {
        let app = try launch(goldOnly: true)
        let details = app.buttons["Details for Gold Do"]
        details.tap()
        app.buttons["Keep practicing"].tap()
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "Details for Gold Do").count, 1)
        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Gold Do"))
            .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        let status = bar.value as? String ?? ""
        XCTAssertTrue(status.contains("Level 0, next cycle starts tomorrow"))
        XCTAssertFalse(status.contains("Another miss tomorrow will retire"))
    }

    @MainActor
    func testGlassHeldPressStillActivatesOnceOnRelease() throws {
        let app = try launch(single: true)
        app.buttons["Field display settings"].tap()
        app.descendants(matching: .any)["field.appearance"].firstMatch.tap()
        app.buttons["Glass"].tap()
        app.buttons["Done"].tap()
        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Read now"))
            .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        XCTAssertTrue((bar.value as? String)?.contains("not yet completed") == true)
        // A long hold lets an external simulator capture sample the optical state.
        bar.press(forDuration: 3.5)
        XCTAssertTrue((bar.value as? String)?.contains("completed today") == true)
    }

    @MainActor
    func testGlassPersistsAndCancelledPressKeepsDailyState() throws {
        let app = try launch()
        let field = app.scrollViews["field.rows"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        func bar(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", title))
                .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        }
        let row = bar("Read now")
        let details = app.buttons["Details for Read now"]
        func selectAppearance(_ title: String) {
            app.buttons["Field display settings"].tap()
            app.descendants(matching: .any)["field.appearance"].firstMatch.tap()
            app.buttons[title].tap()
            app.buttons["Done"].tap()
        }
        selectAppearance("Flat")
        let initialFrame = row.frame
        let detailsFrame = details.frame
        selectAppearance("Glass")
        XCTAssertEqual(row.frame, initialFrame)
        XCTAssertEqual(details.frame, detailsFrame)

        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
        start.press(forDuration: 1.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -130)))
        XCTAssertTrue((row.value as? String)?.contains("not yet completed") == true)
        app.buttons["field.filter.DOs"].tap()
        row.tap()
        XCTAssertTrue((row.value as? String)?.contains("completed today") == true)
        row.tap()
        XCTAssertTrue((row.value as? String)?.contains("not yet completed") == true)
        details.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["field.filter.DOs"].isSelected)
        let grip = app.descendants(matching: .any)["field.filter.grip"]
        drag(from: grip, up: true)
        XCTAssertTrue(app.buttons["field.filter.All"].isSelected)
        field.swipeDown()
        XCTAssertTrue(app.buttons["field.filter.All"].isSelected)

        app.launch()
        app.buttons["Field display settings"].tap()
        let preference = app.descendants(matching: .any)["field.appearance"].firstMatch
        preference.tap()
        XCTAssertTrue(app.buttons["Glass"].isSelected)
        app.buttons["Flat"].tap()
        app.buttons["Done"].tap()
    }

    @MainActor
    func testDailyStatusAndGoldAccessibilityThroughNativeInteractions() throws {
        let app = try launch()
        let dos = app.buttons["field.filter.DOs"]
        XCTAssertTrue(dos.waitForExistence(timeout: 5))
        dos.tap()
        func bar(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", title))
                .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        }
        let doing = bar("Read now")
        let originalFrame = doing.frame
        XCTAssertTrue((doing.value as? String)?.contains("not yet completed") == true)
        doing.tap()
        XCTAssertTrue((doing.value as? String)?.contains("completed today") == true)
        XCTAssertEqual(doing.frame, originalFrame)
        doing.tap()
        XCTAssertTrue((doing.value as? String)?.contains("not yet completed") == true)

        let gold = bar("Gold Do")
        XCTAssertTrue((gold.value as? String)?.contains("awaiting your choice") == true)
        gold.tap()
        XCTAssertTrue(app.buttons["Established — Move on"].waitForExistence(timeout: 4))
        app.buttons["Done"].tap()

        app.buttons["field.filter.AVOIDs"].tap()
        let avoiding = bar("Avoid example 11")
        XCTAssertTrue((avoiding.value as? String)?.contains("provisionally successful today") == true)
        avoiding.tap()
        XCTAssertTrue((avoiding.value as? String)?.contains("violated today") == true)
        avoiding.tap()
        XCTAssertTrue((avoiding.value as? String)?.contains("provisionally successful today") == true)
    }

    @MainActor
    func testBoundedSwipesChangeFiltersAndFieldScrollDoesNot() throws {
        let app = try launch()
        let all = app.buttons["field.filter.All"]
        let dos = app.buttons["field.filter.DOs"]
        let avoids = app.buttons["field.filter.AVOIDs"]
        let grip = app.descendants(matching: .any)["field.filter.grip"]
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        XCTAssertTrue(all.isSelected)

        drag(from: grip, up: false)
        XCTAssertTrue(dos.isSelected)
        drag(from: grip, up: true)
        XCTAssertTrue(all.isSelected)
        drag(from: grip, up: true)
        XCTAssertTrue(avoids.isSelected)
        drag(from: grip, up: false)
        XCTAssertTrue(all.isSelected)

        let rows = app.scrollViews["field.rows"]
        let top = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Gold Do")).firstMatch
        let initialY = top.frame.minY
        rows.swipeUp()
        rows.swipeUp()
        XCTAssertTrue(all.isSelected)
        XCTAssertTrue(!top.isHittable || top.frame.minY < initialY)
        rows.swipeDown()
        XCTAssertTrue(all.isSelected)
    }

    @MainActor
    func testSwipeStartingOnSingleItemWorksInBothAppearances() throws {
        for appearance in ["Flat", "Glass"] {
            let app = try launch(single: true)
            app.buttons["Field display settings"].tap()
            app.descendants(matching: .any)["field.appearance"].firstMatch.tap()
            app.buttons[appearance].tap()
            app.buttons["Done"].tap()
            let row = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Read now"))
                .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
            func swipe(_ up: Bool) {
                let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.44))
                start.press(forDuration: 0.04, thenDragTo: start.withOffset(CGVector(dx: 1, dy: up ? -94 : 94)))
            }
            swipe(false)
            XCTAssertTrue(app.buttons["field.filter.DOs"].isSelected)
            XCTAssertTrue((row.value as? String)?.contains("not yet completed") == true)
            swipe(true)
            XCTAssertTrue(app.buttons["field.filter.All"].isSelected)
            swipe(true)
            XCTAssertTrue(app.buttons["field.filter.AVOIDs"].isSelected)
            drag(from: app.descendants(matching: .any)["field.filter.grip"], up: false)
            XCTAssertTrue(app.buttons["field.filter.All"].isSelected)
            XCTAssertTrue((row.value as? String)?.contains("not yet completed") == true)
        }
    }

    @MainActor
    func testShortMixedFieldSwipesLeaveDailyStateUnchanged() throws {
        let app = try launch(shortMixed: true)
        app.buttons["Field display settings"].tap()
        app.descendants(matching: .any)["field.appearance"].firstMatch.tap()
        app.buttons["Glass"].tap()
        app.buttons["Done"].tap()
        func bar(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", title))
                .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        }
        let doing = bar("Read now")
        let avoiding = bar("Avoid example 11")
        let originalDo = doing.value as? String
        let originalAvoid = avoiding.value as? String
        func swipe(from element: XCUIElement, up: Bool) {
            let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.5))
            start.press(forDuration: 0.04, thenDragTo: start.withOffset(CGVector(dx: 0, dy: up ? -104 : 104)))
        }
        swipe(from: doing, up: true)
        XCTAssertTrue(app.buttons["field.filter.AVOIDs"].isSelected)
        XCTAssertEqual(avoiding.value as? String, originalAvoid)
        swipe(from: avoiding, up: false)
        XCTAssertTrue(app.buttons["field.filter.All"].isSelected)
        XCTAssertEqual(avoiding.value as? String, originalAvoid)
        XCTAssertEqual(doing.value as? String, originalDo)
        doing.tap()
        XCTAssertTrue((doing.value as? String)?.contains("completed today") == true)
        app.buttons["Details for Read now"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["field.filter.All"].isSelected)
    }

    @MainActor
    func testFilterButtonsAreAccessibleAndMarkingAndDetailsKeepFilter() throws {
        let app = try launch()
        let all = app.buttons["field.filter.All"]
        let dos = app.buttons["field.filter.DOs"]
        let avoids = app.buttons["field.filter.AVOIDs"]
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        XCTAssertEqual(all.label, "All")
        XCTAssertEqual(dos.label, "DOs")
        XCTAssertEqual(avoids.label, "AVOIDs")

        dos.tap()
        XCTAssertTrue(dos.isSelected)
        let row = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@", "Read now"))
            .matching(NSPredicate(format: "NOT label BEGINSWITH[c] %@", "Details for")).firstMatch
        XCTAssertTrue(row.exists)
        XCTAssertTrue((row.value as? String)?.localizedCaseInsensitiveContains("unmarked") == true)
        row.tap()
        XCTAssertTrue((row.value as? String)?.localizedCaseInsensitiveContains("completed") == true)
        XCTAssertTrue(dos.isSelected)
        app.buttons["Details for Read now"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(dos.isSelected)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.segmentedControls["history.type"].waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(dos.waitForExistence(timeout: 5))
        XCTAssertTrue(dos.isSelected)

        avoids.tap()
        XCTAssertTrue(avoids.isSelected)
        XCTAssertFalse(row.exists)
        all.tap()
        XCTAssertTrue(all.isSelected)
    }

    @MainActor
    func testFieldHelpIgnoresLegacyPreference() throws {
        let empty = try launch(empty: true)
        assertEmptyField(empty)
        empty.buttons["field.filter.DOs"].tap()
        assertEmptyField(empty, heading: "DO", message: "Nothing to do yet.")
        empty.buttons["field.filter.AVOIDs"].tap()
        assertEmptyField(empty, heading: "AVOID", message: "Nothing to avoid yet.")

        for (preference, appearance) in [("YES", "Flat"), ("NO", "Glass")] {
            let app = try launch(shortMixed: true, arguments: [
                "-field.showsHelpWithFewItems", preference, "-field.appearance", appearance
            ])
            let fieldHelp = app.descendants(matching: .any)["field.help"].firstMatch
            XCTAssertFalse(fieldHelp.exists)
            for (filter, heading) in [("DOs", "Read now"), ("AVOIDs", "Avoid example 11")] {
                app.buttons["field.filter.\(filter)"].tap()
                XCTAssertTrue(app.staticTexts["One thing at a time."].waitForExistence(timeout: 5))
                XCTAssertTrue(app.staticTexts["Add another behavior whenever you're ready."].exists)
                XCTAssertTrue(fieldHelp.isHittable)
                XCTAssertFalse(app.staticTexts["Field tip"].exists)
                if filter == "DOs" { capture("one-item-help-\(appearance.lowercased())") }
                app.buttons["Details for \(heading)"].tap()
                let detailsHelp = app.descendants(matching: .any)["details.help"].firstMatch
                XCTAssertTrue(detailsHelp.exists)
                if !detailsHelp.isHittable { app.swipeUp() }
                XCTAssertTrue(detailsHelp.isHittable)
                if filter == "DOs" { capture("details-help-\(appearance.lowercased())") }
                app.buttons["Done"].tap()
            }
            app.buttons["Field display settings"].tap()
            XCTAssertFalse(app.switches["Show help in Field with one item"].exists)
            if preference == "NO" { capture("field-settings") }
            app.buttons["Done"].tap()
            app.buttons["field.filter.All"].tap()
            XCTAssertFalse(fieldHelp.exists)
        }
    }

    @MainActor
    func testHelpOpensSystemBrowserFromFieldAndDetails() throws {
        let app = try launch(single: true, arguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"
        ])
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let fieldHelp = app.descendants(matching: .any)["field.help"].firstMatch
        XCTAssertTrue(fieldHelp.waitForExistence(timeout: 5))
        if !fieldHelp.isHittable { app.swipeUp() }
        capture("field-help-accessibility-text")
        fieldHelp.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 10))
        app.launch()
        app.buttons["Details for Read now"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        let detailsHelp = app.descendants(matching: .any)["details.help"].firstMatch
        for _ in 0..<4 where !detailsHelp.isHittable { app.swipeUp() }
        XCTAssertTrue(detailsHelp.isHittable)
        detailsHelp.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 10))
        app.activate()
    }

    @MainActor
    private func assertEmptyField(_ app: XCUIApplication, heading: String = "Do / Avoid",
                                  message: String = "Nothing here yet.") {
        XCTAssertTrue(app.staticTexts[message].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[heading].exists)
        XCTAssertFalse(app.descendants(matching: .any)["field.help"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["One thing at a time."].exists)
    }

    @MainActor
    func testNewItemDefaultsToActiveFieldFilter() throws {
        let app = try launch(shortMixed: true)
        let addNew = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Add New")).firstMatch
        let close = app.buttons["Close"]
        let count = app.descendants(matching: .any)["daily.requirement"].firstMatch
        let schedule = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Schedule")).firstMatch

        for (filter, kind, prompt) in [("All", "DO", "Do what?"), ("DOs", "DO", "Do what?"),
                                       ("AVOIDs", "AVOID", "Avoid what?")] {
            let filterButton = app.buttons["field.filter.\(filter)"]
            filterButton.tap()
            XCTAssertTrue(filterButton.isSelected)
            if filter == "AVOIDs" { capture("field-avoids") }
            addNew.tap()
            XCTAssertTrue(app.textFields[prompt].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons[kind].isSelected)
            XCTAssertFalse(app.buttons["Add \(kind)"].isEnabled)
            XCTAssertTrue(schedule.label.contains("Daily"))
            XCTAssertEqual(count.exists, kind == "DO")
            capture("new-item-from-\(filter.lowercased())")
            close.tap()
            XCTAssertTrue(filterButton.isSelected)
        }

        let avoids = app.buttons["field.filter.AVOIDs"]
        addNew.tap()
        app.buttons["DO"].tap()
        XCTAssertTrue(app.textFields["Do what?"].exists)
        close.tap()
        XCTAssertTrue(avoids.isSelected)

        addNew.tap()
        XCTAssertTrue(app.buttons["AVOID"].isSelected)
        app.buttons["DO"].tap()
        let title = app.textFields["Do what?"]
        title.tap()
        title.typeText("Stretch")
        let addDO = app.buttons["Add DO"]
        if !addDO.isHittable { app.swipeUp() }
        addDO.tap()
        XCTAssertTrue(avoids.waitForExistence(timeout: 5))
        XCTAssertTrue(avoids.isSelected)
        XCTAssertFalse(app.buttons["Details for Stretch"].exists)

        addNew.tap()
        XCTAssertTrue(app.buttons["AVOID"].isSelected)
        XCTAssertFalse(app.buttons["Add AVOID"].isEnabled)
        close.tap()
        app.buttons["field.filter.DOs"].tap()
        XCTAssertTrue(app.buttons["Details for Stretch"].exists)
    }

    @MainActor
    func testDailyRequirementInNewItemAndDetails() throws {
        continueAfterFailure = false
        let app = try launch(empty: true)
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Add New")).firstMatch.tap()
        let count = app.descendants(matching: .any)["daily.requirement"].firstMatch
        let schedule = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Schedule")).firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        app.buttons["AVOID"].tap()
        XCTAssertFalse(count.exists)
        app.buttons["DO"].tap()
        schedule.tap()
        app.buttons["Weekly"].tap()
        XCTAssertFalse(count.exists)
        schedule.tap()
        app.buttons["Daily"].tap()
        count.tap()
        app.buttons["3"].tap()
        capture("new-item-three")
        let title = app.textFields["Do what?"]
        title.tap()
        title.typeText("Stretch")
        let add = app.buttons["Add DO"]
        if !add.isHittable { app.swipeUp() }
        add.tap()

        let bar = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@",
                                                   "Stretch", "Details for")).firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        bar.tap()
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("2 of 3") == true)
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("3 of 3") == true)
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("0 of 3") == true)
        bar.tap()
        bar.tap()
        XCTAssertTrue((bar.value as? String)?.contains("2 of 3") == true)
        app.buttons["Details for Stretch"].tap()
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        count.tap()
        app.buttons["2"].tap()
        capture("details-two")
        app.buttons["Done"].tap()
        XCTAssertTrue((bar.value as? String)?.contains("2 of 2") == true)
        app.buttons["Details for Stretch"].tap()
        count.tap()
        app.buttons["4"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue((bar.value as? String)?.contains("2 of 4") == true)
    }

    @MainActor
    func testThemedCreationWithSchedule() throws {
        let app = try launch(empty: true)
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Add New")).firstMatch.tap()
        XCTAssertFalse(app.buttons["30 days"].exists)
        XCTAssertFalse(app.buttons["Add DO"].isEnabled)
        app.buttons["AVOID"].tap()
        XCTAssertFalse(app.buttons["90 days"].exists)
        XCTAssertTrue(app.buttons["AVOID"].isSelected)
        XCTAssertFalse(app.buttons["Add AVOID"].isEnabled)
        let schedule = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Schedule")).firstMatch
        XCTAssertTrue(schedule.exists)
        schedule.tap()
        app.buttons["Weekly"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "First opportunity:")).firstMatch.exists)
        capture("New AVOID weekly schedule")
        let title = app.textFields["Avoid what?"]
        title.tap()
        title.typeText("Late coffee")
        app.buttons["Add AVOID"].tap()
        XCTAssertTrue(app.buttons["Details for Late coffee"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["field.help"].firstMatch.exists)
        app.buttons["field.filter.DOs"].tap()
        assertEmptyField(app, heading: "DO", message: "Nothing to do yet.")
        XCTAssertFalse(app.buttons["Details for Late coffee"].exists)
        app.buttons["field.filter.AVOIDs"].tap()
        app.buttons["Details for Late coffee"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "12 opportunities")).firstMatch.exists)
    }

    @MainActor
    private func drag(from element: XCUIElement, up: Bool) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.03, thenDragTo: start.withOffset(CGVector(dx: 0, dy: up ? -38 : 38)))
    }

    @MainActor
    private func launch(empty: Bool = false, single: Bool = false, shortMixed: Bool = false, trophyCollection: Bool = false, goldOnly: Bool = false, awardToday: Bool = false, arguments: [String] = []) throws -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = arguments
        let calendar = Calendar.current
        let today = Date()
        func stamp(_ date: Date) -> Int {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            return parts.year! * 10000 + parts.month! * 100 + parts.day!
        }
        func item(_ name: String, kind: String, age: Int, marks: Int = 0, gold: Bool = false) -> [String: Any] {
            let start = calendar.date(byAdding: .day, value: -age, to: today)!
            var lifecycle: [String: Any] = ["start": stamp(start), "target": 30]
            if gold { lifecycle["trophy"] = ["earnedOn": stamp(today)] }
            let entries: [[String: Any]] = (0..<marks).map { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: start)!
                return ["id": UUID().uuidString, "day": stamp(date), "isMarked": true]
            }
            return ["id": UUID().uuidString, "title": name, "kind": kind, "createdAt": start.timeIntervalSinceReferenceDate,
                    "createdDay": stamp(start), "entries": entries, "isRetired": false,
                    "lifecycle": lifecycle, "pastLifecycles": []]
        }
        let mixed = [
            item("Gold Do", kind: "doItem", age: awardToday ? 29 : 30, marks: 30, gold: true),
            item("Read now", kind: "doItem", age: 14, marks: 14)
        ] + (1...11).map { item("Avoid example \($0)", kind: "avoidItem", age: $0) }
        let items: [[String: Any]]
        if trophyCollection {
            var collecting = mixed[1]
            let activeStart = calendar.date(byAdding: .day, value: -14, to: today)!
            let firstStart = calendar.date(byAdding: .day, value: -17 * 30, to: activeStart)!
            collecting["createdAt"] = firstStart.timeIntervalSinceReferenceDate
            collecting["createdDay"] = stamp(firstStart)
            collecting["pastLifecycles"] = (0..<17).map { index -> [String: Any] in
                let start = calendar.date(byAdding: .day, value: index * 30, to: firstStart)!
                let end = calendar.date(byAdding: .day, value: 29, to: start)!
                return ["lifecycle": ["start": stamp(start), "target": 30, "closedOn": stamp(end),
                                     "trophy": ["earnedOn": stamp(end), "acknowledgedOn": stamp(end)]],
                        "entries": []]
            }
            items = [collecting]
        }
        else if empty { items = [] }
        else if single { items = [mixed[1]] }
        else if goldOnly { items = [mixed[0]] }
        else if shortMixed { items = [mixed[1], mixed[mixed.count - 1]] }
        else { items = mixed }
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 2, "items": items]
        ), as: UTF8.self)
        app.launch()
        return app
    }
}
