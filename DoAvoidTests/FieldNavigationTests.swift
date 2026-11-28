import XCTest
@testable import DoAvoid

final class FieldNavigationTests: XCTestCase {
    private let today = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)

    func testGlassMaterialStaysWithIdentityAfterFilteringAndReordering() throws {
        let items = (1...5).map { index in
            make("Pane \(index)", kind: .doItem, successes: 14,
                 id: "00000000-0000-4000-8000-00000000000\(index)")
        }
        let avoid = make("Avoid", kind: .avoidItem, successes: 14)
        let ids = items.map(\.id)
        let materials = ids.map { GlassPaneMaterial(id: $0) }
        for index in materials.indices {
            XCTAssertFalse(materials.prefix(index).contains(materials[index]))
        }

        var changed = items
        changed[4].toggleMarked(on: today)
        let rows = FieldRow.ordered(([avoid] + changed).reversed(), on: today, filter: .dos)
        XCTAssertEqual(rows.first?.id, ids[4])
        for row in rows {
            let index = try XCTUnwrap(ids.firstIndex(of: row.id))
            let reconstructed = try XCTUnwrap(UUID(uuidString: row.id.uuidString))
            XCTAssertEqual(GlassPaneMaterial(id: reconstructed), materials[index])
        }
        XCTAssertEqual(rows.count, materials.count)
    }

    func testGroupsSortByGoldLevelClockThenCreationAndID() {
        let doGold = finished("Do gold", kind: .doItem)
        let avoidGold = finished("Avoid gold", kind: .avoidItem)
        let fast = make("Fast", kind: .doItem, successes: 18)
        let slow = make("Slow", kind: .doItem, successes: 16)
        let levelOne = make("New", kind: .doItem, successes: 0)
        let avoidSix = make("Awaiting confirmation", kind: .avoidItem, successes: 30)
        var archived = make("Archived", kind: .doItem, successes: 28)
        archived.archive(on: today)
        let input = [avoidSix, levelOne, slow, avoidGold, fast, archived, doGold]
        XCTAssertEqual(order(input), ["Do gold", "Fast", "Slow", "New", "Avoid gold", "Awaiting confirmation"])
        XCTAssertEqual(order(input, .dos), ["Do gold", "Fast", "Slow", "New"])
        XCTAssertEqual(order(input, .avoids), ["Avoid gold", "Awaiting confirmation"])
        XCTAssertEqual(order([fast], .avoids), [])
        XCTAssertEqual(order([avoidGold], .dos), [])
        XCTAssertEqual(order([]), [])
    }

    func testEqualClockUsesCreationInstantThenStableID() {
        let early = make("Early", kind: .doItem, successes: 18, dayOffset: -1)
        let a = make("A", kind: .doItem, successes: 18, id: "00000000-0000-4000-8000-000000000001")
        let b = make("B", kind: .doItem, successes: 18, id: "00000000-0000-4000-8000-000000000002")
        XCTAssertEqual(order([b, a, early]), ["Early", "A", "B"])
        XCTAssertEqual(order([a, early, b]), ["Early", "A", "B"])
    }

    func testClockUnavailableSortsLastWithinLevelAndReconciliationMakesGoldFirst() {
        var full = make("Full provisional", kind: .avoidItem, successes: 30)
        let estimated = make("Estimated", kind: .avoidItem, successes: 27)
        XCTAssertEqual(order([full, estimated], .avoids), ["Estimated", "Full provisional"])
        for offset in 1...30 {
            full.recordOutcome(.successful, on: today.advanced(by: -offset), attempt: nil)
        }
        full.awardIfEligible(on: today)
        XCTAssertEqual(order([full, estimated], .avoids), ["Full provisional", "Estimated"])
        full.archive(on: today)
        XCTAssertEqual(order([full, estimated], .avoids), ["Estimated"])
        full.reactivate(on: today, target: .thirty)
        XCTAssertEqual(order([full, estimated], .avoids), ["Estimated", "Full provisional"])
    }

    func testMarkAndCorrectionReorderWithinActiveFilter() {
        var first = make("First", kind: .doItem, successes: 14, id: "00000000-0000-4000-8000-000000000001")
        var second = make("Second", kind: .doItem, successes: 14, id: "00000000-0000-4000-8000-000000000002")
        XCTAssertEqual(order([second, first], .dos), ["First", "Second"])
        second.toggleMarked(on: today)
        XCTAssertEqual(second.projection(on: today).level, 4)
        XCTAssertEqual(order([second, first], .dos), ["Second", "First"])
        second.recordOutcome(.unsuccessful, on: today, attempt: nil)
        first.recordOutcome(.successful, on: today, attempt: nil)
        XCTAssertEqual(order([second, first], .dos), ["First", "Second"])
        XCTAssertEqual(order([make("Future", kind: .doItem, successes: 0, dayOffset: 41)]), [])
    }

    func testBoundedSwipeMappingAndDirectionDeadZone() {
        let down = CGSize(width: 4, height: 32)
        let up = CGSize(width: 4, height: -32)
        XCTAssertEqual(FieldFilter.all.swipe(down), .dos)
        XCTAssertEqual(FieldFilter.all.swipe(up), .avoids)
        XCTAssertEqual(FieldFilter.dos.swipe(up), .all)
        XCTAssertEqual(FieldFilter.avoids.swipe(down), .all)
        XCTAssertNil(FieldFilter.dos.swipe(down))
        XCTAssertNil(FieldFilter.avoids.swipe(up))
        XCTAssertNil(FieldFilter.all.swipe(CGSize(width: 5, height: -12)))
        XCTAssertNil(FieldFilter.all.swipe(CGSize(width: 40, height: 35)))
    }

    private func order(_ items: [DoAvoidItem], _ filter: FieldFilter = .all) -> [String] {
        FieldRow.ordered(items, on: today, filter: filter).map { $0.item.title }
    }

    private func make(_ title: String, kind: DoAvoidKind, successes: Int, dayOffset: Int = 0,
                      id: String? = nil) -> DoAvoidItem {
        // Avoid credits every past day, whereas a Do can have an earlier inactive period.
        let start = today.advanced(by: kind == .doItem ? -40 + dayOffset : -successes + dayOffset)
        var item = DoAvoidItem(id: id.flatMap(UUID.init(uuidString:)) ?? UUID(), title: title,
                               kind: kind, createdAt: start.utcDate, createdDay: start,
                               entries: [:], isRetired: false, target: .thirty)
        if kind == .doItem {
            for offset in 0..<successes { item.toggleMarked(on: today.advanced(by: -offset - 1)) }
        }
        return item
    }

    private func finished(_ title: String, kind: DoAvoidKind) -> DoAvoidItem {
        var item = make(title, kind: kind, successes: 30)
        if kind == .avoidItem {
            for offset in 1...30 {
                item.recordOutcome(.successful, on: today.advanced(by: -offset), attempt: nil)
            }
        }
        item.awardIfEligible(on: today)
        return item
    }
}
