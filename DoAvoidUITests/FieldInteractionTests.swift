import XCTest

final class FieldInteractionTests: XCTestCase {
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
        XCTAssertTrue((gold.value as? String)?.contains("awaiting acknowledgment") == true)
        gold.tap()
        XCTAssertTrue(app.buttons["Acknowledge and archive"].waitForExistence(timeout: 4))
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
        XCTAssertTrue(app.buttons.containing(.staticText, identifier: "Earlier").firstMatch.waitForExistence(timeout: 4)
                      || app.buttons["Earlier"].exists)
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
    func testFieldHelpFollowsVisibleCountAndPreference() throws {
        let app = try launch()
        let guide = app.staticTexts["How to read the Field"]
        XCTAssertFalse(guide.exists)
        app.buttons["field.filter.AVOIDs"].tap()
        XCTAssertFalse(guide.exists)

        let empty = try launch(empty: true)
        XCTAssertTrue(empty.staticTexts["How to read the Field"].waitForExistence(timeout: 5))
        empty.buttons["field.filter.DOs"].tap()
        XCTAssertTrue(empty.staticTexts["How to read the Field"].exists)
        empty.buttons["Field display settings"].tap()
        let toggle = empty.switches["Show help in Field with 0–1 items"]
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "0")
        empty.buttons["Done"].tap()
        XCTAssertTrue(empty.staticTexts["One thing at a time."].waitForExistence(timeout: 5))
        XCTAssertFalse(empty.staticTexts["How to read the Field"].exists)
        empty.buttons["field.filter.All"].tap()
        XCTAssertTrue(empty.buttons["field.filter.All"].isSelected)
        empty.buttons["Field display settings"].tap()
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        empty.buttons["Done"].tap()
    }

    @MainActor
    func testThemedCreationDefaultsToThirtyAndRetainsSelectedTarget() throws {
        let app = try launch(empty: true)
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Add New")).firstMatch.tap()
        XCTAssertTrue(app.buttons["30 days"].isSelected)
        XCTAssertFalse(app.buttons["Add DO"].isEnabled)
        app.buttons["90 days"].tap()
        app.buttons["AVOID"].tap()
        XCTAssertTrue(app.buttons["90 days"].isSelected)
        XCTAssertTrue(app.buttons["AVOID"].isSelected)
        XCTAssertFalse(app.buttons["Add AVOID"].isEnabled)
        let title = app.textFields["Avoid what?"]
        title.tap()
        title.typeText("Late coffee")
        app.buttons["Add AVOID"].tap()
        XCTAssertTrue(app.buttons["Details for Late coffee"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["How to read the Field"].exists)
        app.buttons["field.filter.DOs"].tap()
        XCTAssertTrue(app.staticTexts["How to read the Field"].exists)
        XCTAssertFalse(app.buttons["Details for Late coffee"].exists)
        app.buttons["field.filter.AVOIDs"].tap()
        app.buttons["Details for Late coffee"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "90 days")).firstMatch.exists)
    }

    @MainActor
    private func drag(from element: XCUIElement, up: Bool) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.03, thenDragTo: start.withOffset(CGVector(dx: 0, dy: up ? -38 : 38)))
    }

    @MainActor
    private func launch(empty: Bool = false) throws -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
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
        let items = empty ? [] : [
            item("Gold Do", kind: "doItem", age: 30, marks: 30, gold: true),
            item("Read now", kind: "doItem", age: 14, marks: 14)
        ] + (1...11).map { item("Avoid example \($0)", kind: "avoidItem", age: $0) }
        app.launchEnvironment["DOAVOID_UI_TEST_HISTORY"] = String(decoding: try JSONSerialization.data(
            withJSONObject: ["version": 2, "items": items]
        ), as: UTF8.self)
        app.launch()
        return app
    }
}
