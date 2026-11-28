import XCTest
@testable import DoAvoid

final class ProgressionTests: XCTestCase {
    private let start = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)

    func testAllSevenThresholdsAndIdealTrophyDatesForBothKinds() {
        for target in TargetLifetime.allCases {
            for kind in [DoAvoidKind.doItem, .avoidItem] {
                var item = makeItem(kind, target)
                XCTAssertEqual(item.projection(on: start).level, 1)
                XCTAssertEqual(item.projection(on: start).position.progress, 0)
                for number in 1...target.rawValue {
                    let day = start.advanced(by: number - 1)
                    item.recordOutcome(.successful, on: day, attempt: nil)
                    let asOf = kind == .avoidItem ? day.advanced(by: 1) : day
                    item.awardIfEligible(on: asOf)
                    let projection = item.projection(on: asOf)
                    XCTAssertEqual(projection.position.progress, Double(number))
                    XCTAssertEqual(projection.level, number / target.interval + 1)
                    XCTAssertEqual(item.lifecycle.trophy?.earnedOn, number == target.rawValue ? day : nil)
                    if number < target.rawValue {
                        XCTAssertEqual(projection.forecast?.days, target.interval - number % target.interval)
                    } else {
                        XCTAssertNil(projection.forecast)
                    }
                }
            }
        }
    }

    func testRegressionAcceleratesWithResilienceAndLinearResetHorizons() {
        for target in TargetLifetime.allCases {
            for initial in [target.interval + 1, target.rawValue - 2] {
                var state = established(initial, target)
                let firstDay = state.progress
                let horizon = Int(ceil(Double(target.interval) * (0.4 + 0.6 * firstDay / Double(target.rawValue))))
                var previousLoss = 0.0
                for day in 1...horizon {
                    let previous = state.progress
                    state.apply(.unsuccessful, target: target)
                    let loss = previous - state.progress
                    XCTAssertGreaterThan(loss, previousLoss)
                    XCTAssertEqual(state.setbacks, day)
                    XCTAssertEqual(state.highWater, firstDay)
                    XCTAssertEqual(state.progress == 0, day == horizon)
                    previousLoss = loss
                }
                XCTAssertEqual(horizon == target.interval, initial == target.rawValue - 2)
                XCTAssertFalse(state.canRecover)
                state.apply(.successful, target: target)
                state.apply(.successful, target: target)
                XCTAssertEqual(state.progress, 2)
                XCTAssertEqual(state.highWater, firstDay)
            }
            var low = established(target.interval + 1, target)
            var high = established(target.rawValue - 2, target)
            low.apply(.unsuccessful, target: target)
            high.apply(.unsuccessful, target: target)
            XCTAssertLessThan(Double(target.rawValue - 2) - high.progress, Double(target.interval + 1) - low.progress)
            XCTAssertEqual(high.level(target: target), 6)
        }
    }

    func testRecoveryAcceleratesIsBoundedAndForecastUsesSameStateMachine() {
        let target = TargetLifetime.sixty
        var state = established(58, target)
        for _ in 0..<8 { state.apply(.unsuccessful, target: target) }
        XCTAssertTrue(state.canRecover)
        XCTAssertFalse(state.recovering)
        let projection = LifecycleProjection(target: target, position: state, confirmed: state,
                                             provisionalDays: 0, eligibleOn: nil, completed: false)
        let initial = state.progress
        state.apply(.successful, target: target)
        XCTAssertEqual(state.progress - initial, 1, accuracy: 0.000001)
        XCTAssertTrue(state.recovering)
        let first = state.progress
        state.apply(.successful, target: target)
        XCTAssertEqual(state.progress - first, 3, accuracy: 0.000001)
        let forecast = projection.forecast!
        XCTAssertEqual(forecast.days, 2)
        XCTAssertEqual(state.level(target: target), forecast.nextLevel)
        let second = state.progress
        state.apply(.successful, target: target)
        XCTAssertEqual(state.progress - second, 5, accuracy: 0.000001)
        while state.canRecover { state.apply(.successful, target: target) }
        XCTAssertEqual(state.progress, 58)
        state.apply(.successful, target: target)
        XCTAssertEqual(state.progress, 59)

        var small = established(58, target)
        small.apply(.unsuccessful, target: target)
        small.apply(.successful, target: target)
        XCTAssertEqual(small.progress, 58)
    }

    func testItemInterpretationKeepsTodayPendingAndHistoriesEquivalentWhenConfirmed() {
        var doing = makeItem(.doItem, .thirty)
        var avoiding = makeItem(.avoidItem, .thirty)
        let today = start.advanced(by: 18)
        for offset in 0..<18 where offset != 10 {
            let day = start.advanced(by: offset)
            doing.recordOutcome(.successful, on: day, attempt: nil)
            avoiding.recordOutcome(.successful, on: day, attempt: nil)
        }
        avoiding.recordOutcome(.unsuccessful, on: start.advanced(by: 10), attempt: nil)
        XCTAssertEqual(doing.outcome(on: today, asOf: today), .pending)
        XCTAssertEqual(avoiding.outcome(on: today, asOf: today), .provisional)
        XCTAssertEqual(doing.projection(on: today).position, avoiding.projection(on: today).position)
        XCTAssertEqual(doing.outcome(on: today.advanced(by: 1), asOf: today), .pending)
        XCTAssertEqual(doing.outcome(on: start.advanced(by: -1), asOf: today), .pending)
        doing.updateEntry(on: today, isMarked: false, note: "note", count: 42)
        XCTAssertEqual(doing.projection(on: today).position, avoiding.projection(on: today).position)
        doing.toggleMarked(on: today)
        XCTAssertEqual(doing.outcome(on: today, asOf: today), .successful)
        avoiding.toggleMarked(on: today)
        XCTAssertEqual(avoiding.outcome(on: today, asOf: today), .unsuccessful)
        XCTAssertLessThan(avoiding.projection(on: today).position.progress, avoiding.projection(on: today).position.highWater)
    }

    func testProvisionalProgressCannotEarnTrophyAndCorrectionCanMoveClockBack() {
        var item = makeItem(.avoidItem, .thirty)
        let today = start.advanced(by: 30)
        let nearCompletion = item.projection(on: today.advanced(by: -1))
        XCTAssertEqual(nearCompletion.forecast?.days, 1)
        XCTAssertTrue(nearCompletion.forecast!.conditionalOnConfirmation)
        item.awardIfEligible(on: today)
        let pending = item.projection(on: today)
        XCTAssertEqual(pending.position.progress, 30)
        XCTAssertEqual(pending.confirmed.progress, 0)
        XCTAssertEqual(pending.provisionalDays, 30)
        XCTAssertEqual(pending.level, 6)
        XCTAssertNil(pending.forecast?.days)
        XCTAssertEqual(pending.forecast?.fraction, 1)
        XCTAssertNil(item.lifecycle.trophy)
        item.recordOutcome(.unsuccessful, on: today.advanced(by: -1), attempt: nil)
        XCTAssertLessThan(item.projection(on: today).forecast!.fraction, 1)
        XCTAssertEqual(item.projection(on: today).forecast?.days, 2)
    }

    func testHistoricalCorrectionReplaysPositionAndKeepsEntryPayload() throws {
        var item = makeItem(.doItem, .thirty)
        let today = start.advanced(by: 14)
        for offset in 0...14 { item.toggleMarked(on: start.advanced(by: offset)) }
        let correction = start.advanced(by: 12)
        item.updateEntry(on: correction, isMarked: true, note: "Late", count: 4)
        let original = try XCTUnwrap(item.entries[correction])
        XCTAssertEqual(item.projection(on: today).level, 4)
        item.recordOutcome(.unsuccessful, on: correction, attempt: nil)
        XCTAssertEqual(item.projection(on: today).level, 3)
        XCTAssertEqual(item.entries[correction]?.id, original.id)
        XCTAssertEqual(item.entries[correction]?.note, "Late")
        XCTAssertEqual(item.entries[correction]?.count, 4)
    }

    #if DOAVOID_LAB
    func testLabUsesProductionEngineAcrossTargets() {
        for target in TargetLifetime.allCases {
            var sample = LabScenario.ideal.item(target: target, kind: .doItem)
            sample.awardIfEligible(on: LabScenario.start.advanced(by: target.rawValue - 1))
            XCTAssertNotNil(sample.lifecycle.trophy)
            let full = LabScenario.full.item(target: target, kind: .avoidItem)
            let end = LabScenario.start.advanced(by: target.rawValue - 3 + target.interval)
            XCTAssertEqual(full.projection(on: end).position.progress, 0)
            let unattended = LabScenario.unattended.item(target: target, kind: .doItem)
            XCTAssertEqual(unattended.kind, .avoidItem)
            XCTAssertGreaterThan(unattended.projection(on: end).provisionalDays, 0)
        }
    }
    #endif

    private func makeItem(_ kind: DoAvoidKind, _ target: TargetLifetime) -> DoAvoidItem {
        DoAvoidItem(title: "Example", kind: kind, createdAt: start.utcDate, timeZone: CivilDay.utc, target: target)
    }

    private func established(_ days: Int, _ target: TargetLifetime) -> ProgressionPosition {
        var position = ProgressionPosition()
        for _ in 0..<days { position.apply(.successful, target: target) }
        return position
    }
}
