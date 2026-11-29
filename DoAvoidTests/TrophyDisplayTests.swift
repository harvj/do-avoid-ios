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
}
