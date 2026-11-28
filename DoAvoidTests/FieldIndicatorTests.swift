import XCTest
@testable import DoAvoid

final class FieldIndicatorTests: XCTestCase {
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
