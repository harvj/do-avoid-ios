import XCTest
@testable import DoAvoid

final class FieldIndicatorTests: XCTestCase {
    func testGlassPressCompressesOnlyOpticalDepthAndAllowsReduceMotion() {
        let resting = GlassPaneMotion(pressed: false, reduceMotion: false)
        let pressed = GlassPaneMotion(pressed: true, reduceMotion: false)
        let reduced = GlassPaneMotion(pressed: true, reduceMotion: true)
        for profile in GlassOpticalProfile.allCases {
            let atRest = profile.edgeDepth(compression: resting.compression)
            let held = profile.edgeDepth(compression: pressed.compression)
            XCTAssertGreaterThan(held, 0)
            XCTAssertLessThan(held, atRest)
            XCTAssertEqual(profile.edgeDepth(compression: reduced.compression), held)
        }
        XCTAssertNotNil(pressed.animation)
        XCTAssertNil(reduced.animation)
        XCTAssertLessThan(GlassOpticalProfile.subtle.edgeDepth(compression: 0),
                          GlassOpticalProfile.balanced.edgeDepth(compression: 0))
        XCTAssertLessThan(GlassOpticalProfile.balanced.edgeDepth(compression: 0),
                          GlassOpticalProfile.pronounced.edgeDepth(compression: 0))
    }

    func testBuildInformationDistinguishesEditionsAndSourceStates() {
        let sha = String(repeating: "abcdef0123", count: 4)
        let clean = AppBuildInformation(bundleIdentifier: "com.jimharvey.DoAvoid", version: "0.4.1",
                                        build: "2523.20.43", sourceFile: "\(sha)\nclean\n")
        XCTAssertEqual(clean.designation, "Production")
        XCTAssertEqual(clean.source, "abcdef01")
        XCTAssertTrue(clean.report.contains("Version 0.4.1"))
        let dirty = AppBuildInformation(bundleIdentifier: "com.jimharvey.DoAvoid.dev", version: "0.4.1",
                                        build: "1", sourceFile: "\(sha)\ndirty\n")
        XCTAssertEqual(dirty.name, "Do/Avoid Dev")
        XCTAssertEqual(dirty.source, "abcdef01 · modified working tree")
        let changed = AppBuildInformation(bundleIdentifier: nil, version: nil, build: nil, sourceFile: "\nchanged\n")
        XCTAssertEqual(changed.source, "Source changed during build")
    }

    func testDailyIndicatorUsesCurrentCivilDayAndRecordedCorrections() {
        let instant = Date(timeIntervalSince1970: 1_735_689_600)
        let today = CivilDay(containing: instant, in: CivilDay.utc)
        var doing = DoAvoidItem(title: "Read", kind: .doItem, createdAt: instant, timeZone: CivilDay.utc)
        var avoiding = DoAvoidItem(title: "Late caffeine", kind: .avoidItem, createdAt: instant, timeZone: CivilDay.utc)
        func indicator(_ item: DoAvoidItem, on day: CivilDay = today, completed: Bool = false) -> FieldDailyIndicator {
            FieldDailyIndicator(status: item.status(on: day), completed: completed)
        }
        XCTAssertEqual(indicator(doing), .pendingDo)
        XCTAssertFalse(indicator(doing).showsSymbol)
        doing.toggleMarked(on: today)
        XCTAssertEqual(indicator(doing), .completedDo)
        XCTAssertTrue(indicator(doing).showsSymbol)
        XCTAssertEqual(indicator(doing, on: today.advanced(by: 1)), .pendingDo)
        doing.toggleMarked(on: today)
        XCTAssertEqual(indicator(doing), .pendingDo)
        doing.recordOutcome(.successful, on: today, attempt: nil)
        XCTAssertEqual(indicator(doing), .completedDo)

        XCTAssertEqual(indicator(avoiding), .provisionalAvoid)
        XCTAssertTrue(indicator(avoiding).accessibilityValue.contains("provisionally successful today"))
        avoiding.toggleMarked(on: today)
        XCTAssertEqual(indicator(avoiding), .violatedAvoid)
        XCTAssertEqual(indicator(avoiding, on: today.advanced(by: 1)), .provisionalAvoid)
        avoiding.recordOutcome(.pending, on: today, attempt: nil)
        XCTAssertEqual(indicator(avoiding), .provisionalAvoid)
        XCTAssertEqual(indicator(avoiding, completed: true), .complete)
        XCTAssertFalse(indicator(avoiding, completed: true).showsSymbol)
        XCTAssertTrue(indicator(avoiding, completed: true).accessibilityValue.contains("awaiting acknowledgment"))
    }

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
        XCTAssertEqual(settings.appearance, .flat)
        settings.appearance = .glass
        XCTAssertEqual(FieldIndicatorSettings(store: defaults).display.appearance, .glass)
        XCTAssertTrue(settings.showsTypeLabels)
        XCTAssertTrue(settings.showsClocks)
        XCTAssertTrue(settings.showsProvisional)
        XCTAssertTrue(settings.showsPrevious)
        XCTAssertTrue(settings.showsHelp)
        settings.showsHelp = false
        XCTAssertFalse(FieldIndicatorSettings(store: defaults).showsHelp)
        XCTAssertTrue(FieldIndicatorSettings(store: defaults).showsClocks)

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
