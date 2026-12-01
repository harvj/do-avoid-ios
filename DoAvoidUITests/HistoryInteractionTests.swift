import XCTest

final class HistoryInteractionTests: XCTestCase {
    @MainActor
    func testDailyCountEvidenceFlat() throws {
        try verifyDailyCountEvidence(appearance: "Flat")
    }

    @MainActor
    func testDailyCountEvidenceGlass() throws {
        try verifyDailyCountEvidence(appearance: "Glass")
    }

    @MainActor
    private func verifyDailyCountEvidence(appearance: String) throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let calendar = Calendar.current
        func date(_ age: Int) -> Date { calendar.date(byAdding: .day, value: -age, to: .now)! }
        func stamp(_ age: Int) -> Int {
            let parts = calendar.dateComponents([.year, .month, .day], from: date(age))
            return parts.year! * 10_000 + parts.month! * 100 + parts.day!
        }
        func record(_ age: Int, _ completed: Int, _ required: Int) -> [String: Any] {
            ["id": UUID().uuidString, "day": stamp(age), "isMarked": completed >= required,
             "dailyCompletions": completed, "dailyRequirement": required]
        }
        func item(_ title: String, age: Int, required: Int, entries: [[String: Any]],
                  changes: [[String: Int]]? = nil) -> [String: Any] {
            ["id": UUID().uuidString, "title": title, "kind": "doItem", "createdDay": stamp(age),
             "createdAt": date(age).timeIntervalSinceReferenceDate, "isRetired": false, "entries": entries,
             "pastLifecycles": [], "lifecycle": ["start": stamp(age), "target": 30,
                "schedule": ["cadence": "daily", "weekdays": []],
                "dailyRequirementChanges": changes ?? [["day": stamp(age), "required": required]]]]
        }
        let items = [
            item("Drink Water", age: 4, required: 4, entries: [record(4, 4, 4), record(3, 1, 4), record(1, 2, 3)],
                 changes: [["day": stamp(4), "required": 4], ["day": stamp(1), "required": 3],
                           ["day": stamp(0), "required": 4]]),
            item("Take Meds", age: 0, required: 2, entries: []),
            item("Read", age: 0, required: 1, entries: []),
        ]
        let app = XCUIApplication()
        app.launchArguments = ["-field.appearance", appearance]
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 7, "items": items]), as: UTF8.self)
        app.launch()
        let water = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@",
                                                     "Drink Water", "Details for")).firstMatch
        let meds = app.buttons.matching(NSPredicate(format: "label ENDSWITH[c] %@ AND NOT label BEGINSWITH[c] %@",
                                                    "Take Meds", "Details for")).firstMatch
        XCTAssertTrue(water.waitForExistence(timeout: 8))
        let height = water.frame.height
        app.buttons["Details for Drink Water"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        app.buttons["field.filter.DOs"].tap()
        XCTAssertTrue((water.value as? String)?.contains("0 of 4") == true)
        attach("field-water-0", app)
        water.tap()
        XCTAssertTrue((water.value as? String)?.contains("1 of 4") == true)
        attach("field-water-1", app)
        water.tap()
        XCTAssertTrue((water.value as? String)?.contains("2 of 4") == true)
        attach("field-water-2", app)
        meds.tap()
        XCTAssertTrue((meds.value as? String)?.contains("1 of 2") == true)
        attach("field-meds-1", app)

        XCUIDevice.shared.orientation = .landscapeLeft
        let zoomOut = app.buttons["Zoom out"]
        XCTAssertTrue(zoomOut.waitForExistence(timeout: 8))
        zoomOut.tap()
        let yesterday = editable("Drink Water", daysAgo: 1, app: app)
        XCTAssertTrue((yesterday.value as? String)?.contains("2 of 3 completed") == true)
        XCTAssertTrue((editable("Drink Water", daysAgo: 4, app: app).value as? String)?.contains("Successful") == true)
        XCTAssertTrue((editable("Drink Water", daysAgo: 2, app: app).value as? String)?.contains("Unsuccessful") == true)
        XCTAssertTrue((editable("Take Meds", daysAgo: 0, app: app).value as? String)?.contains("1 of 2 completed") == true)
        XCTAssertTrue((editable("Read", daysAgo: 0, app: app).value as? String)?.contains("Unrecorded") == true)
        attach("history-min", app)
        yesterday.tap()
        XCTAssertTrue(app.buttons["1 of 3"].waitForExistence(timeout: 4))
        app.buttons["1 of 3"].tap()
        XCTAssertTrue((yesterday.value as? String)?.contains("1 of 3 completed") == true)
        attach("history-correction-preview", app)
        app.buttons["history.cancel"].tap()
        XCTAssertTrue((yesterday.value as? String)?.contains("2 of 3 completed") == true)
        yesterday.tap()
        app.buttons["1 of 3"].tap()
        app.buttons["history.save"].tap()
        XCTAssertTrue((yesterday.value as? String)?.contains("1 of 3 completed") == true)
        XCTAssertFalse(app.buttons["history.pending"].exists)

        let zoomIn = app.buttons["Zoom in"]
        for _ in 0..<7 { zoomIn.tap() }
        XCTAssertEqual(zoomOut.value as? String, "250 percent")
        app.scrollViews["history.calendar"].swipeDown()
        attach("history-max", app)

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(water.waitForExistence(timeout: 5))
        water.tap()
        water.tap()
        XCTAssertTrue((water.value as? String)?.contains("4 of 4") == true)
        XCTAssertEqual(water.frame.height, height, accuracy: 1)
        // Capture the settled Field rather than the animated transition between counts.
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        attach("field-water-4", app)
        water.tap()
        XCTAssertTrue((water.value as? String)?.contains("0 of 4") == true)
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        attach("field-water-reset", app)
        for _ in 1...4 { water.tap() }
        XCTAssertTrue((water.value as? String)?.contains("4 of 4") == true)
        meds.tap()
        XCTAssertTrue((meds.value as? String)?.contains("2 of 2") == true)
        meds.tap()
        XCTAssertTrue((meds.value as? String)?.contains("0 of 2") == true)
    }

    @MainActor
    func testPersistedScheduledAVOIDHistory() throws {
        let app = try launch(appearance: "Glass", ownerExamples: true)
        defer { XCUIDevice.shared.orientation = .portrait }
        app.segmentedControls["history.type"].buttons["AVOIDs"].tap()
        let mAndMs = editable("M&Ms", daysAgo: 1, app: app)
        XCTAssertTrue((mAndMs.value as? String)?.contains("Unsuccessful, Level 0") == true)
        let muffins = editable("Muffins", daysAgo: 1, app: app)
        XCTAssertTrue((muffins.value as? String)?.contains("Successful, Level 0") == true)
        XCTAssertTrue((editable("Muffins", daysAgo: 0, app: app).value as? String)?.contains("Provisional avoidance, Level 1") == true)
        attach("Owner AVOID history", app)
        app.segmentedControls["history.type"].buttons["DOs"].tap()
        XCTAssertTrue((editable("Code", daysAgo: 1, app: app).value as? String)?.contains("Successful, Level 0") == true)
        XCTAssertTrue((editable("Code", daysAgo: 0, app: app).value as? String)?.contains("Unrecorded, Level 1") == true)
        attach("Code history", app)
    }

    @MainActor
    func testHistoricalLevelLabelsAcrossZoom() throws {
        let app = try launch(appearance: "Glass")
        defer { XCUIDevice.shared.orientation = .portrait }
        let previous = editable("Daily reading", daysAgo: 1, app: app)
        let completed = cell("Lunch walk", daysAgo: 9, app: app)
        let inactive = cell("Lunch walk", daysAgo: 5, app: app)
        XCTAssertTrue((previous.value as? String)?.contains("Level 1") == true)
        XCTAssertTrue((completed.value as? String)?.contains("Level 7") == true)
        XCTAssertEqual(inactive.value as? String, "Inactive")

        let zoomIn = app.buttons["Zoom in"]
        let zoomOut = app.buttons["Zoom out"]
        attach("Level labels 100", app)
        zoomOut.tap()
        XCTAssertEqual(zoomIn.value as? String, "75 percent")
        attach("Level labels 75", app)
        for _ in 0..<4 { zoomIn.tap() }
        XCTAssertEqual(zoomIn.value as? String, "175 percent")
        attach("Level labels 175", app)
        for _ in 0..<3 { zoomIn.tap() }
        XCTAssertEqual(zoomIn.value as? String, "250 percent")
        attach("Level labels 250", app)

        app.segmentedControls["history.type"].buttons["AVOIDs"].tap()
        let avoid = editable("Late caffeine", daysAgo: 0, app: app)
        let calendar = app.scrollViews["history.calendar"]
        for _ in 0..<5 {
            if avoid.exists && avoid.isHittable { break }
            calendar.swipeLeft()
        }
        XCTAssertTrue(avoid.exists)
        let avoidValue = avoid.value as? String ?? ""
        XCTAssertTrue(avoidValue.contains("Provisional avoidance"))
        XCTAssertTrue(avoidValue.contains("Level "))
        attach("AVOID level labels 250", app)
    }

    @MainActor
    func testReconcileAcrossTypesAndRotationThenSaveAndCancel() throws {
        let app = try launch(appearance: "Flat")
        defer { XCUIDevice.shared.orientation = .portrait }
        let today = app.descendants(matching: .any)["history.today"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        attach("Flat DO history", app)
        let doCell = editable("Daily reading", daysAgo: 1, app: app)
        XCTAssertTrue(doCell.isHittable)
        XCTAssertTrue((doCell.value as? String)?.contains("Level 1") == true)
        doCell.tap()
        XCTAssertTrue(app.buttons["Mark completed"].waitForExistence(timeout: 5))
        attach("Unrecorded DO editor", app)
        app.buttons["Mark completed"].tap()
        let pending = app.buttons["history.pending"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertTrue((doCell.value as? String)?.contains("Level 1") == true)
        XCTAssertTrue((editable("Daily reading", daysAgo: 0, app: app).value as? String)?.contains("Level 2") == true)
        attach("Unsaved replay", app)

        let picker = app.segmentedControls["history.type"]
        picker.buttons["AVOIDs"].tap()
        XCTAssertTrue(today.exists)
        XCTAssertTrue(pending.exists)
        attach("Flat AVOID shared calendar", app)
        let yesterdayAvoid = editable("Late caffeine", daysAgo: 1, app: app)
        XCTAssertTrue(yesterdayAvoid.isHittable)
        XCTAssertTrue((yesterdayAvoid.value as? String)?.contains("Successful") == true)
        yesterdayAvoid.tap()
        XCTAssertTrue(app.buttons["Record violation"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Clear violation"].exists)
        XCTAssertFalse(app.buttons["Set to provisional"].exists)
        attach("Yesterday confirmed AVOID editor", app)
        app.buttons["Record violation"].tap()
        let yesterdayStaged = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "Pending change"), object: yesterdayAvoid
        )
        XCTAssertEqual(XCTWaiter.wait(for: [yesterdayStaged], timeout: 5), .completed)
        let avoidCell = editable("Late caffeine", daysAgo: 2, app: app)
        XCTAssertTrue(avoidCell.isHittable)
        avoidCell.tap()
        XCTAssertTrue(app.buttons["Confirm avoidance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Record violation"].exists)
        XCTAssertFalse(app.buttons["Clear violation"].exists)
        attach("Past unconfirmed AVOID editor", app)
        app.buttons["Record violation"].tap()

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["field.filter.All"].waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.buttons["AVOIDs"].isSelected)
        XCTAssertTrue((avoidCell.value as? String)?.contains("Pending change") == true)
        app.buttons["history.cancel"].tap()
        XCTAssertFalse(pending.exists)
        attach("Canceled corrections", app)
        XCTAssertTrue((avoidCell.value as? String)?.contains("Unconfirmed") == true)

        picker.buttons["DOs"].tap()
        XCTAssertTrue((doCell.value as? String)?.contains("Level 1") == true)
        doCell.tap()
        app.buttons["Mark completed"].tap()
        app.buttons["history.save"].tap()
        XCTAssertFalse(pending.exists)
        XCTAssertTrue(doCell.exists)
        let result = doCell
        XCTAssertTrue((result.value as? String)?.contains("Successful, Level 1") == true)
        attach("Saved recalculation", app)
    }

    @MainActor
    func testGlassHistoryHoldAndMultiYearScrolling() throws {
        let app = try launch(appearance: "Glass", many: true)
        defer { XCUIDevice.shared.orientation = .portrait }
        let calendar = app.scrollViews["history.calendar"]
        let today = app.descendants(matching: .any)["history.today"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        attach("Glass DO recent history", app)
        let target = editable("Daily reading", daysAgo: 1, app: app)
        XCTAssertTrue(target.isHittable)
        target.press(forDuration: 3)
        XCTAssertTrue(app.buttons["Mark completed"].waitForExistence(timeout: 5))
        app.buttons["Mark completed"].tap()
        XCTAssertTrue(app.buttons["history.pending"].waitForExistence(timeout: 5))
        attach("Glass pending change", app)
        app.buttons["history.cancel"].tap()

        // Each half of the visual gap belongs to its nearest tile.
        let left = editable("Practice 1", daysAgo: 2, app: app)
        let right = editable("Practice 1", daysAgo: 1, app: app)
        XCTAssertTrue(left.isHittable)
        XCTAssertTrue(right.isHittable)
        let gap = right.frame.minX - left.frame.maxX
        XCTAssertEqual(gap, 3, accuracy: 1)
        for (tile, edge, direction) in [(left, 1.0, 1.0), (right, 0.0, -1.0)] {
            let date = String(tile.label.split(separator: ",", maxSplits: 1)[1].dropFirst())
            tile.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.5))
                .withOffset(CGVector(dx: direction * gap / 4, dy: 0)).press(forDuration: 1.5)
            let dialog = app.descendants(matching: .any)["item.context.panel"].firstMatch
            XCTAssertTrue(dialog.waitForExistence(timeout: 5))
            XCTAssertTrue(dialog.staticTexts.matching(NSPredicate(
                format: "label CONTAINS %@", date
            )).firstMatch.exists)
            dialog.buttons["Mark completed"].tap()
            let staged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "Pending change"),
                                                   object: tile)
            XCTAssertEqual(XCTWaiter.wait(for: [staged], timeout: 5), .completed)
            app.buttons["history.cancel"].tap()
        }
        attach("Adjacent tiles released", app)

        let recorded = editable("Daily reading", daysAgo: 3, app: app)
        XCTAssertTrue(recorded.isHittable)
        XCTAssertTrue((recorded.value as? String)?.contains("Successful") == true)
        let closed = cell("Lunch walk", daysAgo: 10, app: app)
        closed.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Mark unsuccessful"].exists)
        attach("Closed cycle inspection", app)
        app.buttons["Done"].tap()
        calendar.swipeRight()
        calendar.swipeRight()
        XCTAssertFalse(target.isHittable)
        XCTAssertFalse(app.buttons["history.pending"].exists)
        XCTAssertFalse(app.buttons["Mark completed"].exists)
        attach("Glass older dates", app)

        let picker = app.segmentedControls["history.type"]
        picker.buttons["AVOIDs"].tap()
        XCTAssertFalse(today.isHittable)
        attach("Glass AVOID older dates", app)
        picker.buttons["DOs"].tap()
        let top = app.staticTexts["Daily reading"]
        let initialY = top.frame.minY
        calendar.swipeUp()
        XCTAssertTrue(!top.exists || top.frame.minY < initialY)
        attach("Glass vertical scroll", app)
        XCTAssertFalse(app.buttons["history.pending"].exists)
        XCTAssertFalse(app.buttons["Mark completed"].exists)
    }

    @MainActor
    func testTodayAndRecordedDaysWithPinchZoom() throws {
        let app = try launch(appearance: "Glass", many: true)
        defer { XCUIDevice.shared.orientation = .portrait }
        let calendar = app.scrollViews["history.calendar"]
        let today = editable("Daily reading", daysAgo: 0, app: app)
        XCTAssertTrue(today.isHittable)
        let width = today.frame.width
        attach("Default zoom", app)
        let zoomIn = app.buttons["Zoom in"]
        let zoomOut = app.buttons["Zoom out"]
        for _ in 0..<3 { zoomIn.tap() }
        XCTAssertEqual(zoomIn.value as? String, "175 percent")
        attach("175 percent zoom", app)
        for _ in 0..<3 { zoomOut.tap() }
        XCTAssertEqual(zoomIn.value as? String, "100 percent")
        today.tap()
        XCTAssertTrue(app.buttons["Mark completed"].waitForExistence(timeout: 5))
        attach("Today DO editor", app)
        app.buttons["Mark completed"].tap()

        let pinchAnchor = editable("Evening sketch", daysAgo: 8, app: app)
        let anchorX = pinchAnchor.frame.midX
        calendar.pinch(withScale: 2, velocity: 1)
        XCTAssertTrue(pinchAnchor.isHittable)
        XCTAssertGreaterThan(pinchAnchor.frame.width, width * 1.15)
        XCTAssertEqual(pinchAnchor.frame.midX, anchorX, accuracy: 85)
        for _ in 0..<2 where zoomIn.isEnabled { calendar.pinch(withScale: 2, velocity: 1) }
        XCTAssertFalse(zoomIn.isEnabled)
        XCTAssertEqual(zoomIn.value as? String, "250 percent")
        XCTAssertFalse(app.buttons["Mark completed"].exists)
        attach("Maximum zoom with draft", app)
        calendar.swipeDown()
        let topRow = app.staticTexts["Daily reading"]
        XCTAssertTrue(topRow.isHittable)
        let rowY = topRow.frame.midY
        calendar.swipeUp()
        XCTAssertTrue(!topRow.isHittable || topRow.frame.midY < rowY)
        XCTAssertFalse(app.buttons["Mark completed"].exists)

        let picker = app.segmentedControls["history.type"]
        picker.buttons["AVOIDs"].tap()
        let avoid = editable("Late caffeine", daysAgo: 0, app: app)
        // The date rail is shared and a right-edge tap remains available after navigating back to Today.
        for _ in 0..<4 where !avoid.isHittable { calendar.swipeLeft() }
        avoid.tap()
        XCTAssertTrue(app.buttons["Record violation"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Confirm avoidance"].exists)
        attach("Today AVOID editor", app)
        app.buttons["Record violation"].tap()
        let pending = app.buttons["history.pending"]
        XCTAssertEqual(pending.label, "2 pending")
        attach("Two pending corrections", app)
        pending.tap()
        XCTAssertTrue(app.navigationBars["Pending corrections"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "No known level")).firstMatch.exists)
        attach("Review pending corrections", app)
        app.buttons["Done"].tap()

        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertFalse(zoomIn.isEnabled)
        for _ in 0..<5 where zoomOut.isEnabled { calendar.pinch(withScale: 0.35, velocity: -1) }
        XCTAssertFalse(zoomOut.isEnabled)
        XCTAssertEqual(zoomOut.value as? String, "75 percent")
        XCTAssertFalse(app.buttons["Record violation"].exists)
        attach("Minimum zoom with draft", app)
        picker.buttons["DOs"].tap()
        calendar.swipeRight()
        calendar.swipeLeft()
        let recorded = editable("Daily reading", daysAgo: 2, app: app)
        XCTAssertTrue(recorded.isHittable)
        recorded.tap()
        XCTAssertTrue(app.buttons["Mark unsuccessful"].waitForExistence(timeout: 5))
        attach("Recorded DO editor", app)
        app.buttons["Mark unsuccessful"].tap()
        XCTAssertEqual(pending.label, "3 pending")
        attach("Preview after correction", app)
        app.buttons["history.save"].tap()
        XCTAssertFalse(pending.exists)
        attach("Saved corrections", app)
        picker.buttons["AVOIDs"].tap()
        // Finish scrolling to Today so XCTest taps the center of a fully visible tile.
        calendar.swipeLeft()
        XCTAssertTrue(avoid.isHittable)
        avoid.tap()
        XCTAssertTrue(app.buttons["Clear violation"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Confirm avoidance"].exists)
        attach("Today recorded violation editor", app)
        app.buttons["Cancel"].tap()
        XCTAssertFalse(pending.exists)
        avoid.tap()
        app.buttons["Clear violation"].tap()
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        app.buttons["history.save"].tap()
        let cleared = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "Provisional avoidance"), object: avoid
        )
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 5), .completed)
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["field.filter.All"].waitForExistence(timeout: 5))
        attach("Portrait after save", app)
    }

    @MainActor
    func testFullCycleColorsAndHistoryKey() throws {
        let app = try launch(appearance: "Flat", palette: true)
        defer { XCUIDevice.shared.orientation = .portrait }
        let picker = app.segmentedControls["history.type"]
        let calendar = app.scrollViews["history.calendar"]
        app.buttons["History key"].tap()
        XCTAssertTrue(app.staticTexts["History key"].waitForExistence(timeout: 5))
        attach("History key", app)
        app.buttons["history.key.done"].tap()
        XCTAssertFalse(app.staticTexts["History key"].exists)
        for page in 0..<7 {
            if page > 0 {
                let start = calendar.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.55))
                let end = calendar.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.55))
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            picker.buttons["DOs"].tap()
            XCTAssertTrue(app.staticTexts["Do review"].isHittable)
            attach("Palette DO \(page)", app)
            picker.buttons["AVOIDs"].tap()
            XCTAssertTrue(app.staticTexts["Avoid review"].isHittable)
            attach("Palette AVOID \(page)", app)
        }
    }

    @MainActor
    func testPortraitContextualSurfacesAndArchiveConfirmation() throws {
        let app = try launch(appearance: "Flat")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .portrait
        let doFilter = app.buttons["field.filter.DOs"]
        XCTAssertTrue(doFilter.waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Add New")).firstMatch.tap()
        XCTAssertTrue(app.textFields["Do what?"].waitForExistence(timeout: 5))
        attach("New DO theme", app)
        app.buttons["AVOID"].tap()
        XCTAssertTrue(app.textFields["Avoid what?"].exists)
        attach("New AVOID theme", app)
        app.buttons["Close"].tap()

        doFilter.tap()
        app.buttons["Details for Daily reading"].tap()
        XCTAssertTrue(app.buttons["View and edit daily history"].waitForExistence(timeout: 5))
        attach("DO details theme", app)
        app.buttons["Done"].tap()

        app.buttons["field.filter.AVOIDs"].tap()
        app.buttons["Details for Late caffeine"].tap()
        XCTAssertTrue(app.buttons["View and edit daily history"].waitForExistence(timeout: 5))
        attach("AVOID details theme", app)
        let archive = app.buttons["Archive this attempt"]
        if !archive.isHittable { app.swipeUp() }
        XCTAssertTrue(archive.isHittable)
        archive.tap()
        let panel = app.descendants(matching: .any)["item.context.panel"].firstMatch
        XCTAssertTrue(panel.buttons["Archive"].waitForExistence(timeout: 5))
        attach("Archive confirmation theme", app)
        panel.buttons["Cancel"].tap()
        XCTAssertFalse(panel.exists)
        XCTAssertTrue(archive.exists)
    }

    @MainActor
    private func editable(_ title: String, daysAgo: Int, app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(identifier: "history.editable").matching(label(title, daysAgo: daysAgo)).firstMatch
    }

    @MainActor
    private func cell(_ title: String, daysAgo: Int, app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "history.cell").matching(label(title, daysAgo: daysAgo)).firstMatch
    }

    private func label(_ title: String, daysAgo: Int) -> NSPredicate {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return NSPredicate(format: "label == %@", "\(title), \(formatter.string(from: date))")
    }

    @MainActor
    private func attach(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func launch(appearance: String, many: Bool = false, palette: Bool = false, ownerExamples: Bool = false) throws -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func date(_ ago: Int) -> Date { calendar.date(byAdding: .day, value: -ago, to: today)! }
        func stamp(_ ago: Int) -> Int {
            let parts = calendar.dateComponents([.year, .month, .day], from: date(ago))
            return parts.year! * 10_000 + parts.month! * 100 + parts.day!
        }
        func entry(_ ago: Int, marked: Bool, confirmed: Bool? = nil) -> [String: Any] {
            var result: [String: Any] = ["id": UUID().uuidString, "day": stamp(ago), "isMarked": marked]
            result["avoidConfirmed"] = confirmed
            return result
        }
        func item(_ title: String, _ kind: String, age: Int, entries: [[String: Any]],
                  currentAge: Int? = nil, closed: Int? = nil, past: [[String: Any]] = []) -> [String: Any] {
            var lifecycle = ["start": stamp(currentAge ?? age), "target": 30]
            if let closed { lifecycle["closedOn"] = stamp(closed) }
            return ["id": UUID().uuidString, "title": title, "kind": kind,
                    "createdAt": date(age).timeIntervalSinceReferenceDate, "createdDay": stamp(age),
                    "isRetired": closed != nil, "entries": entries, "lifecycle": lifecycle, "pastLifecycles": past]
        }
        let prior: [String: Any] = [
            "lifecycle": ["start": stamp(39), "closedOn": stamp(8), "target": 30,
                          "trophy": ["earnedOn": stamp(10), "acknowledgedOn": stamp(8)]],
            "entries": (10...39).map { entry($0, marked: true) }
        ]
        var items = [
            item("Daily reading", "doItem", age: 5, entries: (2...5).map { entry($0, marked: true) }),
            item("Lunch walk", "doItem", age: 39, entries: (1...3).map { entry($0, marked: true) },
                 currentAge: 3, past: [prior]),
            item("Evening sketch", "doItem", age: 23,
                 entries: (1...23).map { entry($0, marked: !(7...10).contains($0)) }),
            item("Late caffeine", "avoidItem", age: 42,
                 entries: (3...22).map { entry($0, marked: $0 == 6 || $0 == 7, confirmed: $0 == 6 || $0 == 7 ? nil : true) }),
            item("Old habit", "avoidItem", age: many ? 1_600 : 22, entries: [], closed: 17),
        ]
        if ownerExamples {
            items = ["M&Ms", "Muffins", "Code"].map { title in
                let kind = title == "Code" ? "doItem" : "avoidItem"
                var sample = item(title, kind, age: 1, entries: title == "Muffins" ? [] : [entry(1, marked: true)])
                sample["lifecycle"] = ["start": stamp(1), "target": 30,
                                       "schedule": ["cadence": "daily", "weekdays": []]]
                return sample
            }
        }
        if palette {
            items = ["doItem", "avoidItem"].map { kind in
                let avoid = kind == "avoidItem"
                let entries = (0..<19).map { offset in
                    let success = !(12...13).contains(offset)
                    return entry(20 - offset, marked: avoid ? !success : success, confirmed: avoid && success ? true : nil)
                }
                let attempt: [String: Any] = [
                    "lifecycle": ["start": stamp(54), "closedOn": stamp(23), "target": 30,
                                  "trophy": ["earnedOn": stamp(25), "acknowledgedOn": stamp(23)]],
                    "entries": (25...54).map { entry($0, marked: !avoid, confirmed: avoid ? true : nil) }
                ]
                return item(avoid ? "Avoid review" : "Do review", kind, age: 54, entries: entries,
                            currentAge: 20, past: [attempt])
            }
        }
        if many {
            items += (1...22).map { item("Practice \($0)", "doItem", age: 1_200 - $0, entries: []) }
        }
        let app = XCUIApplication()
        app.launchArguments += ["-field.appearance", appearance]
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 3, "items": items]
        ), as: UTF8.self)
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.segmentedControls["history.type"].waitForExistence(timeout: 10))
        return app
    }
}
