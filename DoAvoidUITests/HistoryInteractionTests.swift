import XCTest

final class HistoryInteractionTests: XCTestCase {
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
        app.buttons["Mark completed"].tap()
        let pending = app.staticTexts["history.pending"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertTrue((doCell.value as? String)?.contains("Level 2") == true)
        attach("Unsaved replay", app)

        let picker = app.segmentedControls["history.type"]
        picker.buttons["AVOIDs"].tap()
        XCTAssertTrue(today.exists)
        XCTAssertTrue(pending.exists)
        attach("Flat AVOID shared calendar", app)
        let avoidCell = editable("Late caffeine", daysAgo: 2, app: app)
        XCTAssertTrue(avoidCell.isHittable)
        avoidCell.tap()
        app.buttons["Record violation"].tap()

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["field.filter.All"].waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.buttons["AVOIDs"].isSelected)
        XCTAssertTrue((avoidCell.value as? String)?.contains("Pending change") == true)
        app.buttons["history.cancel"].tap()
        XCTAssertFalse(pending.exists)
        XCTAssertTrue((avoidCell.value as? String)?.contains("Provisional") == true)

        picker.buttons["DOs"].tap()
        XCTAssertTrue((doCell.value as? String)?.contains("Level 1") == true)
        doCell.tap()
        app.buttons["Mark completed"].tap()
        app.buttons["history.save"].tap()
        XCTAssertFalse(pending.exists)
        XCTAssertFalse(doCell.exists)
        let result = cell("Daily reading", daysAgo: 1, app: app)
        XCTAssertTrue((result.value as? String)?.contains("Successful, Level 2") == true)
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
        XCTAssertTrue(app.staticTexts["history.pending"].waitForExistence(timeout: 5))
        attach("Glass pending change", app)
        app.buttons["history.cancel"].tap()

        // Each half of the visual gap belongs to its nearest tile.
        let left = editable("Practice 1", daysAgo: 2, app: app)
        let right = editable("Practice 1", daysAgo: 1, app: app)
        XCTAssertTrue(left.isHittable)
        XCTAssertTrue(right.isHittable)
        XCTAssertEqual(left.frame.maxX, right.frame.minX, accuracy: 1)
        for (tile, edge) in [(left, 0.98), (right, 0.02)] {
            let date = String(tile.label.split(separator: ",", maxSplits: 1)[1].dropFirst())
            tile.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.5)).press(forDuration: 1.5)
            let dialog = app.sheets.firstMatch
            XCTAssertTrue(dialog.waitForExistence(timeout: 5))
            XCTAssertTrue(dialog.staticTexts.matching(NSPredicate(
                format: "label CONTAINS %@", date
            )).firstMatch.exists)
            dialog.buttons["Mark completed"].tap()
            XCTAssertTrue((tile.value as? String)?.contains("Pending change") == true)
            app.buttons["history.cancel"].tap()
        }
        attach("Adjacent tiles released", app)

        let recorded = cell("Daily reading", daysAgo: 3, app: app)
        XCTAssertFalse(recorded.elementType == .button)
        XCTAssertTrue((recorded.value as? String)?.contains("Successful") == true)
        calendar.swipeRight()
        calendar.swipeRight()
        XCTAssertFalse(target.isHittable)
        XCTAssertFalse(app.staticTexts["history.pending"].exists)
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
        XCTAssertFalse(app.staticTexts["history.pending"].exists)
        XCTAssertFalse(app.buttons["Mark completed"].exists)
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
    private func launch(appearance: String, many: Bool = false, palette: Bool = false) throws -> XCUIApplication {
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
