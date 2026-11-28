import XCTest
@testable import DoAvoid

final class FieldIndicatorTests: XCTestCase {
    func testLevelLabelsFollowAllActiveThresholdsAndAwardedCompletion() {
        let target = TargetLifetime.thirty
        var position = ProgressionPosition()
        func label(provisionalDays: Int = 0, completed: Bool = false) -> String {
            FieldLevelLabel.text(for: LifecycleProjection(
                target: target, position: position, confirmed: ProgressionPosition(),
                provisionalDays: provisionalDays, eligibleOn: nil, completed: completed
            ))
        }

        for level in 1...6 {
            XCTAssertEqual(label(), "L\(level)")
            for _ in 0..<target.interval { position.apply(.successful, target: target) }
        }
        XCTAssertEqual(label(provisionalDays: 30), "L6")
        XCTAssertEqual(label(completed: true), "COMPLETE")
    }

    func testIndicatorsDefaultOnAndPersistIndependently() throws {
        let domain = "FieldIndicatorTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = FieldIndicatorSettings(store: defaults)
        XCTAssertTrue(settings.showsTypeLabels)
        XCTAssertTrue(settings.showsClocks)
        XCTAssertTrue(settings.showsProvisional)
        XCTAssertTrue(settings.showsPrevious)

        settings.showsTypeLabels = false
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsTypeLabels)
        XCTAssertTrue(FieldIndicatorSettings(store: defaults).showsClocks)

        settings.showsClocks = false
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsClocks)
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsTypeLabels)

        settings.showsTypeLabels = true
        XCTAssertTrue(FieldIndicatorSettings(store: defaults).showsTypeLabels)
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsClocks)

        settings.showsProvisional = false
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsProvisional)
        XCTAssertTrue(FieldIndicatorSettings(store: defaults).showsPrevious)
        settings.showsPrevious = false
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsPrevious)
        XCTAssertTrue(FieldIndicatorSettings(store: defaults).showsTypeLabels)
    }

}
