import XCTest
@testable import DoAvoid

final class TrophyDisplayTests: XCTestCase {
    func testConsolidationKeepsEveryCompletedCycle() {
        let cases = [(0, 0, 0, 0), (1, 1, 0, 0), (4, 4, 0, 0), (5, 0, 1, 0),
                     (6, 1, 1, 0), (9, 4, 1, 0), (10, 0, 0, 1), (17, 2, 1, 1),
                     (25, 0, 1, 2), (30, 0, 0, 3)]
        for (cycles, yellow, silver, gold) in cases {
            let display = TrophyDisplay(completedCycles: cycles)
            XCTAssertEqual(display.yellow, yellow, "Cycles: \(cycles)")
            XCTAssertEqual(display.silver, silver, "Cycles: \(cycles)")
            XCTAssertEqual(display.gold, gold, "Cycles: \(cycles)")
            XCTAssertEqual(display.yellow + display.silver * 5 + display.gold * 10, cycles)
        }
    }

    func testFieldRowsDisplayIndividualTiersInOrderAndBoundLargeCollections() {
        XCTAssertEqual(TrophyDisplay(completedCycles: 3).visibleTiers(limit: 5), [.yellow, .yellow, .yellow])
        XCTAssertEqual(TrophyDisplay(completedCycles: 8).visibleTiers(limit: 5), [.silver, .yellow, .yellow, .yellow])
        XCTAssertEqual(TrophyDisplay(completedCycles: 17).visibleTiers(limit: 5), [.gold, .silver, .yellow, .yellow])
        XCTAssertEqual(TrophyDisplay(completedCycles: 25).visibleTiers(limit: 5), [.gold, .gold, .silver])
        let large = TrophyDisplay(completedCycles: 1_017)
        XCTAssertEqual(large.visibleTiers(limit: 5), Array(repeating: .gold, count: 5))
        XCTAssertEqual(large.emblemCount - large.visibleTiers(limit: 5).count, 99)
        XCTAssertEqual(large.visibleTiers(limit: 0), [])
    }
}
