import XCTest
@testable import DoAvoid

final class LifecycleStoreTests: XCTestCase {
    @MainActor
    func testDailyCountsReplayAcrossRequirementChangesCorrectionAndRestart() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let first = CivilDay(containing: Date(), in: CivilDay.utc)
        var day = first
        let store = DoAvoidStore(persistence: persistence, now: { day.utcDate }, timeZone: { CivilDay.utc })
        for required in 1...4 {
            XCTAssertTrue(store.createItem(title: "Daily \(required)", kind: .doItem, dailyRequirement: required))
        }
        for (index, item) in store.items.enumerated() {
            let required = index + 1
            for completed in 1...required {
                XCTAssertTrue(store.toggleToday(for: item.id))
                XCTAssertEqual(store.items[index].entries[first]?.completedCount, completed)
                XCTAssertEqual(store.items[index].projection(on: first).level, completed == required ? 1 : 0)
            }
            XCTAssertTrue(store.toggleToday(for: item.id))
            XCTAssertEqual(store.items[index].entries[first]?.completedCount, 0)
            XCTAssertEqual(store.items[index].outcome(on: first, asOf: first), .pending)
            XCTAssertEqual(store.items[index].projection(on: first).level, 0)
            XCTAssertFalse(store.items[index].isRetired)
            XCTAssertEqual(store.items[index].corrections.last?.before?.completedCount, required)
            XCTAssertEqual(store.items[index].corrections.last?.after?.completedCount, 0)
            let restarted = DoAvoidStore(persistence: persistence, now: { first.utcDate }, timeZone: { CivilDay.utc })
            XCTAssertEqual(restarted.items[index].entries[first]?.completedCount, 0)
            for _ in 1...required { XCTAssertTrue(store.toggleToday(for: item.id)) }
            XCTAssertEqual(store.items[index].projection(on: first).scheduled?.progress, 1)
        }
        let id = store.items[3].id
        day = first.advanced(by: 1)
        store.foreground()
        XCTAssertTrue(store.changeDailyRequirement(for: id, to: 3))
        XCTAssertTrue(store.toggleToday(for: id))
        XCTAssertTrue(store.toggleToday(for: id))
        XCTAssertTrue(store.changeDailyRequirement(for: id, to: 1))
        XCTAssertEqual(store.items[3].entries[day]?.completedCount, 2)
        XCTAssertEqual(store.items[3].outcome(on: day, asOf: day), .successful)
        XCTAssertTrue(store.changeDailyRequirement(for: id, to: 4))
        XCTAssertEqual(store.items[3].outcome(on: day, asOf: day), .partial)
        XCTAssertEqual(store.items[3].entries[first]?.dailyRequirement, 4)
        let partialDay = day
        day = day.advanced(by: 1)
        let reopened = DoAvoidStore(persistence: persistence, now: { day.utcDate }, timeZone: { CivilDay.utc })
        reopened.foreground()
        let original = reopened.items[3]
        XCTAssertEqual(original.outcome(on: partialDay, asOf: day), .partial)
        XCTAssertEqual(original.projection(on: day).scheduled?.progress, 1)
        XCTAssertEqual(original.projection(on: day).scheduled?.failures, 0)
        XCTAssertEqual(original.outcome(on: day, asOf: day), .pending)
        let draft = try XCTUnwrap(HistoryDraft(item: original, day: partialDay, today: day, completedCount: 3))
        XCTAssertEqual(HistoryRow(item: original, today: day, drafts: [draft])[partialDay].mark,
                       .partial(completed: 3, required: 4))
        XCTAssertEqual(HistoryRow(item: original, today: day)[partialDay].mark, .partial(completed: 2, required: 4))
        XCTAssertTrue(reopened.saveHistoryDrafts([draft.date: draft]))
        XCTAssertEqual(reopened.items[3].corrections.last?.before?.completedCount, 2)
        XCTAssertEqual(reopened.items[3].corrections.last?.after?.completedCount, 3)
        let missed = day
        day = day.advanced(by: 1)
        reopened.civilDayChanged()
        XCTAssertEqual(reopened.items[3].outcome(on: missed, asOf: day), .unsuccessful)
        XCTAssertEqual(reopened.items[3].projection(on: day).scheduled?.failures, 1)
        XCTAssertLessThan(reopened.items[3].projection(on: day).scheduled?.progress ?? 0, 1)
    }

    func testReevaluatingTodayDoesNotDuplicateTrophyOrRewritePriorDates() {
        let today = CivilDay(containing: Date(), in: CivilDay.utc)
        let first = today.advanced(by: -29)
        var item = DoAvoidItem(title: "Read", kind: .doItem, createdAt: first.utcDate, timeZone: CivilDay.utc)
        item.enableSchedule(.daily)
        for offset in 0...29 { item.setDailyCompletions(1, on: first.advanced(by: offset)) }
        item.awardIfEligible(on: today)
        XCTAssertEqual(item.trophyCount, 1)

        item.changeDailyRequirement(to: 3, on: today)
        XCTAssertEqual(item.trophyCount, 0)
        XCTAssertEqual(item.lifecycle.start, first)
        XCTAssertEqual(item.projection(on: today).scheduled?.progress, 29)
        XCTAssertEqual(item.entries[today.advanced(by: -1)]?.dailyRequirement, 1)
        XCTAssertEqual(item.entries[today]?.completedCount, 1)

        item.changeDailyRequirement(to: 1, on: today)
        item.awardIfEligible(on: today)
        XCTAssertEqual(item.trophyCount, 1)
        XCTAssertEqual(item.lifecycle.trophy?.earnedOn, today)
        XCTAssertTrue(item.pastLifecycles.isEmpty)
    }

    func testPartialDayDoesNotTriggerRetirementAndResumeKeepsRequirement() {
        let first = CivilDay(containing: Date(), in: CivilDay.utc)
        let partialDay = first.advanced(by: 1)
        let missedDay = first.advanced(by: 2)
        var item = DoAvoidItem(title: "Take Meds", kind: .doItem, createdAt: first.utcDate, timeZone: CivilDay.utc)
        item.enableSchedule(.daily)
        item.changeDailyRequirement(to: 2, on: first)
        item.setDailyCompletions(1, on: partialDay)
        item.finalizeScheduledHistory(on: missedDay, confirmAvoidance: false)
        XCTAssertFalse(item.isRetired)
        XCTAssertEqual(item.projection(on: missedDay).scheduled?.failures, 1)
        let resumed = missedDay.advanced(by: 1)
        item.finalizeScheduledHistory(on: resumed, confirmAvoidance: false)
        XCTAssertEqual(item.lifecycle.closedOn, missedDay)
        item.reactivate(on: resumed, target: .thirty)
        XCTAssertEqual(item.lifecycle.dailyRequirement(on: resumed), 2)
        XCTAssertEqual(HistoryRow(item: item, today: resumed)[partialDay].mark, .partial(completed: 1, required: 2))
        XCTAssertNil(HistoryDraft(item: item, day: partialDay, today: resumed, completedCount: 0))
    }

    func testL0MissSequenceAcrossNonDailySchedulesAndConfirmedSuccess() {
        let first = CivilDay(containing: ISO8601DateFormatter().date(from: "2026-11-30T12:00:00Z")!, in: CivilDay.utc)
        for schedule in [PracticeSchedule(cadence: .weekly), PracticeSchedule(cadence: .alternate),
                         PracticeSchedule(cadence: .custom, weekdays: [2, 4, 6])] {
            var item = DoAvoidItem(title: "M&Ms", kind: .avoidItem, createdAt: first.utcDate, timeZone: CivilDay.utc)
            item.enableSchedule(schedule)
            item.recordOutcome(.unsuccessful, on: first, attempt: nil)
            let second = schedule.next(onOrAfter: first.advanced(by: 1), starting: first)
            let warningDay = second.advanced(by: -1)
            item.finalizeScheduledHistory(on: warningDay, confirmAvoidance: true)
            XCTAssertFalse(item.isRetired)
            XCTAssertTrue(item.projection(on: warningDay).warnsOfRetirement(on: warningDay, lifecycle: item.lifecycle))
            var success = item
            item.recordOutcome(.unsuccessful, on: second, attempt: nil)
            item.finalizeScheduledHistory(on: second, confirmAvoidance: true)
            XCTAssertFalse(item.isRetired)
            let nextDay = second.advanced(by: 1)
            item.finalizeScheduledHistory(on: nextDay, confirmAvoidance: true)
            XCTAssertTrue(item.isRetired)
            XCTAssertEqual(item.lifecycle.closedOn, second)
            success.finalizeScheduledHistory(on: nextDay, confirmAvoidance: true)
            XCTAssertFalse(success.isRetired)
            XCTAssertEqual(success.projection(on: nextDay).level, 1)
            XCTAssertFalse(success.projection(on: nextDay).missedAtLevelZero)
        }
    }

    @MainActor
    func testV5RepairOnlyReopensErroneousCurrentAutomaticClosures() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let start = CivilDay(containing: ISO8601DateFormatter().date(from: "2026-11-28T12:00:00Z")!, in: CivilDay.utc)
        let yesterday = start.advanced(by: 1)
        let today = yesterday.advanced(by: 1)
        var premature = DoAvoidItem(title: "M&Ms", kind: .avoidItem, createdAt: start.utcDate, timeZone: CivilDay.utc)
        premature.enableSchedule(.daily)
        XCTAssertTrue(premature.applyCorrection(.unsuccessful, on: start, today: start, timestamp: start.utcDate))
        var legitimate = DoAvoidItem(title: "Two misses", kind: .avoidItem, createdAt: start.utcDate, timeZone: CivilDay.utc)
        legitimate.enableSchedule(.daily)
        legitimate.recordOutcome(.unsuccessful, on: start, attempt: nil)
        legitimate.recordOutcome(.unsuccessful, on: yesterday, attempt: nil)
        var manual = DoAvoidItem(title: "Manually archived", kind: .avoidItem, createdAt: start.utcDate, timeZone: CivilDay.utc)
        manual.enableSchedule(.daily)
        manual.archive(on: yesterday)
        premature.archive(on: start)
        premature.lifecycle.automaticallyRetired = true
        legitimate.archive(on: yesterday)
        legitimate.lifecycle.automaticallyRetired = true
        let items = try JSONSerialization.jsonObject(with: JSONEncoder().encode([premature, legitimate, manual]))
        let v5 = try JSONSerialization.data(withJSONObject: ["version": 5, "items": items])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = directory.appendingPathComponent("doavoid.json")
        try v5.write(to: data)
        let migrated = try persistence.load(asOf: today)
        XCTAssertEqual(migrated.items.map(\.isRetired), [false, true, true])
        XCTAssertEqual(migrated.items[0].id, premature.id)
        XCTAssertEqual(migrated.items[0].entries, premature.entries)
        XCTAssertEqual(migrated.items[0].corrections, premature.corrections)
        var reopened = migrated.items[0]
        reopened.finalizeScheduledHistory(on: today, confirmAvoidance: true)
        XCTAssertNil(reopened.entries[yesterday])
        XCTAssertEqual(reopened.projection(on: today).level, 0)
        XCTAssertTrue(reopened.projection(on: today).missedAtLevelZero)
        XCTAssertEqual(HistoryRow(item: reopened, today: today)[yesterday].mark, .retirementGap)
        XCTAssertFalse(reopened.canEditHistory(on: yesterday, today: today))
        XCTAssertEqual(migrated.items[1], legitimate)
        XCTAssertEqual(migrated.items[2], manual)
        XCTAssertEqual(try persistence.load(asOf: today).items, migrated.items)
        try Data("bad".utf8).write(to: data)
        XCTAssertEqual(try persistence.load(asOf: today).items, migrated.items)
    }

    @MainActor
    func testV4MigrationAndBackupKeepClosedCyclesAndProvenance() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let start = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)
        let today = start.advanced(by: 31)
        var archived = DoAvoidItem(title: "Archived reading", kind: .doItem, createdAt: start.utcDate, timeZone: CivilDay.utc)
        for offset in 0..<30 { archived.toggleMarked(on: start.advanced(by: offset)) }
        archived.awardIfEligible(on: start.advanced(by: 29))
        archived.archive(on: start.advanced(by: 30))
        var active = DoAvoidItem(title: "M&Ms", kind: .avoidItem,
                                 createdAt: start.advanced(by: 30).utcDate, timeZone: CivilDay.utc)
        let yesterday = today.advanced(by: -1)
        XCTAssertTrue(active.applyCorrection(.unsuccessful, on: yesterday, today: yesterday, timestamp: yesterday.utcDate))
        let items = try JSONSerialization.jsonObject(with: JSONEncoder().encode([archived, active]))
        let v4 = try JSONSerialization.data(withJSONObject: ["version": 4, "items": items])
        let path = directory.appendingPathComponent("doavoid.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try v4.write(to: path)
        let store = DoAvoidStore(persistence: persistence, now: { today.utcDate }, timeZone: { CivilDay.utc })
        XCTAssertEqual(store.items[0], archived)
        XCTAssertEqual(store.items[1].corrections, active.corrections)
        XCTAssertEqual(store.items[1].lifecycle.schedule, .daily)
        store.foreground()
        XCTAssertFalse(store.items[1].isRetired)
        let saved = store.items
        _ = try persistence.save(saved, replacing: Data(contentsOf: path))
        try Data("invalid".utf8).write(to: path)
        let restored = try persistence.load(asOf: today)
        XCTAssertTrue(restored.didRecoverBackup)
        XCTAssertEqual(restored.items, saved)
        XCTAssertEqual(restored.items[0].trophyCount, 1)
        XCTAssertEqual(restored.items[1].entries[yesterday], active.entries[yesterday])
    }

    @MainActor
    func testPersistedAVOIDRolloverAndRetirement() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        let start = store.today
        XCTAssertTrue(store.createItem(title: "M&Ms", kind: .avoidItem))
        XCTAssertTrue(store.createItem(title: "Muffins", kind: .avoidItem))
        XCTAssertTrue(store.createItem(title: "Code", kind: .doItem))
        let ids = store.items.map(\.id)
        XCTAssertEqual(store.items.map { $0.projection(on: start).level }, [0, 0, 0])
        XCTAssertTrue(store.toggleToday(for: ids[0]))
        XCTAssertTrue(store.toggleToday(for: ids[2]))
        XCTAssertEqual(store.items[2].projection(on: start).level, 1)
        XCTAssertFalse(store.items[0].isRetired)
        now = start.advanced(by: 1).utcDate
        store.civilDayChanged()
        XCTAssertFalse(store.items[0].isRetired)
        XCTAssertTrue(store.items[0].projection(on: store.today).warnsOfRetirement(on: store.today, lifecycle: store.items[0].lifecycle))
        XCTAssertNil(store.items[0].lifecycle.closedOn)
        XCTAssertEqual(HistoryRow(item: store.items[0], today: store.today)[start].level, 0)
        XCTAssertEqual(store.items[1].projection(on: store.today).level, 1)
        XCTAssertNil(store.items[1].entries[start])
        XCTAssertEqual(HistoryRow(item: store.items[1], today: store.today)[start].level, 0)
        XCTAssertTrue(HistoryRow(item: store.items[1], today: store.today)[store.today].provisionalLevel)

        let reopened = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        reopened.foreground()
        XCTAssertEqual(reopened.items[0].entries[start]?.isMarked, true)
        XCTAssertEqual(reopened.items[1].entries[start]?.avoidConfirmed, true)
        XCTAssertEqual(reopened.items[1].outcome(on: reopened.today, asOf: reopened.today), .provisional)
        let finalized = reopened.items
        reopened.foreground()
        XCTAssertEqual(reopened.items, finalized)
        XCTAssertTrue(reopened.toggleToday(for: ids[0]))
        XCTAssertFalse(reopened.items[0].isRetired)
        now = start.advanced(by: 2).utcDate
        reopened.foreground()
        XCTAssertTrue(reopened.items[0].isRetired)
        XCTAssertEqual(reopened.items[0].lifecycle.closedOn, start.advanced(by: 1))
        XCTAssertTrue(reopened.reactivate(ids[0]))
        XCTAssertEqual(reopened.items[0].lifecycle.schedule, .daily)
        XCTAssertEqual(reopened.items[0].projection(on: reopened.today).level, 0)
        XCTAssertEqual(reopened.items[0].pastLifecycles[0].entries.first?.isMarked, true)
    }

    @MainActor
    func testScheduledWeekdaysDrivePersistedProgression() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        let mwf = PracticeSchedule(cadence: .custom, weekdays: [2, 4, 6])
        let alternate = PracticeSchedule(cadence: .alternate)
        let weekly = PracticeSchedule(cadence: .weekly)
        XCTAssertTrue(store.createItem(title: "MWF", kind: .avoidItem, schedule: mwf))
        XCTAssertTrue(store.createItem(title: "Weekly", kind: .avoidItem, schedule: weekly))
        XCTAssertTrue(store.createItem(title: "Alternate", kind: .avoidItem, schedule: alternate))
        let first = store.today
        now = first.advanced(by: 7).utcDate
        store.foreground()
        XCTAssertEqual(store.items.map { $0.entries.count }, [3, 1, 4])
        XCTAssertEqual(store.items.map { $0.projection(on: store.today).level }, [2, 1, 2])
        XCTAssertEqual(try persistence.load().items.map(\.lifecycle.schedule), [mwf, weekly, alternate])
        let id = store.items[0].id
        XCTAssertTrue(store.startSchedule(weekly, for: id))
        XCTAssertEqual(store.items[0].id, id)
        XCTAssertEqual(store.items[0].pastLifecycles[0].lifecycle.schedule, mwf)
        XCTAssertEqual(store.items[0].projection(on: store.today).level, 0)
    }

    @MainActor
    func testNewItemsAlwaysUseThirtyDayCycles() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let store = DoAvoidStore(persistence: persistence)
        XCTAssertTrue(store.createItem(title: "Do", kind: .doItem))
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem))
        XCTAssertEqual(try persistence.load().items.map(\.lifecycle.target), [.thirty, .thirty])
    }

    @MainActor
    func testOpeningAcknowledgesElapsedDaysAcrossDSTAndRespectsCorrections() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let iso = ISO8601DateFormatter()
        var now = try XCTUnwrap(iso.date(from: "2025-03-07T20:00:00Z"))
        let store = DoAvoidStore(persistence: PersistenceStore(baseDirectory: directory), now: { now }, timeZone: { zone })
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem))
        let id = store.items[0].id
        let first = store.today
        now = try XCTUnwrap(iso.date(from: "2025-03-10T07:05:00Z"))
        store.foreground()
        let yesterday = store.today.advanced(by: -1)
        XCTAssertEqual(first.distance(to: yesterday), 2)
        XCTAssertEqual(store.items[0].entries[yesterday]?.avoidConfirmed, true)
        XCTAssertEqual(store.items[0].entries[first]?.avoidConfirmed, true)
        XCTAssertEqual(store.items[0].entries[first.advanced(by: 1)]?.avoidConfirmed, true)
        XCTAssertEqual(store.items[0].projection(on: store.today).provisionalDays, 0)
        XCTAssertFalse(store.record(.provisional, for: id, on: yesterday))
        store.foreground()
        XCTAssertEqual(store.items[0].entries[yesterday]?.avoidConfirmed, true)
        XCTAssertTrue(store.record(.unsuccessful, for: id, on: yesterday))
        store.foreground()
        XCTAssertTrue(store.items[0].entries[yesterday]!.isMarked)
        XCTAssertTrue(store.confirmAvoidance(for: id, from: first, through: yesterday))
        XCTAssertTrue(store.items[0].entries[yesterday]!.isMarked)
        XCTAssertEqual(store.items[0].entries[first]?.avoidConfirmed, true)
        XCTAssertFalse(store.confirmAvoidance(for: id, from: first, through: store.today))
    }

    @MainActor
    func testClearingTodayFinalizesWithoutOverwritingOldEvidence() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem))
        let original = store.items[0]
        let first = store.today
        XCTAssertTrue(store.record(.unsuccessful, for: original.id, on: first))
        let marked = store.items[0]
        let stale = try XCTUnwrap(HistoryDraft(item: marked, day: first, today: first, outcome: .provisional))
        XCTAssertTrue(store.saveHistoryDrafts([stale.date: stale]))
        XCTAssertNil(store.items[0].entries[first]?.avoidConfirmed)
        XCTAssertEqual(store.items[0].outcome(on: first, asOf: first), .provisional)
        XCTAssertFalse(store.record(.successful, for: original.id, on: first))
        now = first.advanced(by: 1).utcDate
        XCTAssertFalse(store.saveHistoryDrafts([stale.date: stale]))
        var replay = marked
        XCTAssertFalse(stale.apply(to: &replay, today: store.today))
        XCTAssertFalse(replay.applyCorrection(.provisional, on: first, today: store.today, timestamp: nil))
        store.foreground()
        XCTAssertEqual(store.items[0].outcome(on: first, asOf: store.today), .successful)
        XCTAssertEqual(store.items[0].corrections.last?.after?.avoidConfirmed, nil)
        XCTAssertTrue(store.record(.unsuccessful, for: original.id, on: first))
        XCTAssertFalse(store.items[0].isRetired)
        XCTAssertTrue(store.record(.successful, for: original.id, on: first))
        XCTAssertEqual(try persistence.load().items[0].entries[first]?.avoidConfirmed, true)
    }

    @MainActor
    func testBackupRestoresLegacyUnconfirmedEvidenceWithoutReclassifyingItAsToday() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let start = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)
        let legacy = DayEntry(day: start, avoidConfirmed: false)
        let item = DoAvoidItem(id: UUID(), title: "Avoid", kind: .avoidItem, createdAt: start.utcDate,
                              createdDay: start, entries: [start: legacy], isRetired: false)
        let first = try persistence.save([item], replacing: nil)
        _ = try persistence.save([item], replacing: first)
        try Data("damaged".utf8).write(to: directory.appendingPathComponent("doavoid.json"))
        let today = start.advanced(by: 1)
        let restored = try persistence.load(asOf: today)
        XCTAssertTrue(restored.didRecoverBackup)
        XCTAssertEqual(restored.items[0].entries[start], legacy)
        XCTAssertEqual(restored.items[0].outcome(on: start, asOf: today), .unconfirmed)
        XCTAssertEqual(HistoryRow(item: restored.items[0], today: today)[start].mark, .unconfirmed)
        let store = DoAvoidStore(persistence: persistence, now: { today.utcDate }, timeZone: { CivilDay.utc })
        store.foreground()
        XCTAssertEqual(store.items[0].entries[start], legacy)
        XCTAssertFalse(store.record(.provisional, for: item.id, on: start))
    }

    @MainActor
    func testRangeConfirmationAwardsOnceAndReactivationRetainsPermanentTrophy() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem))
        let item = try XCTUnwrap(store.items.first)
        let start = store.today
        now = start.advanced(by: 30).utcDate
        store.civilDayChanged()
        XCTAssertEqual(store.items[0].projection(on: store.today).level, 6)
        XCTAssertNil(store.items[0].lifecycle.trophy)
        XCTAssertTrue(store.confirmAvoidance(for: item.id, from: start, through: store.today.advanced(by: -1)))
        let award = try XCTUnwrap(store.items[0].lifecycle.trophy)
        XCTAssertEqual(award.earnedOn, start.advanced(by: 29))
        XCTAssertNil(award.acknowledgedOn)
        XCTAssertFalse(store.items[0].isRetired)
        XCTAssertFalse(store.setArchived(true, for: item.id))
        XCTAssertFalse(store.record(.unsuccessful, for: item.id, on: start))
        XCTAssertEqual(store.items[0].lifecycle.trophy, award)
        XCTAssertTrue(store.acknowledgeCompletion(for: item.id, continuing: false))
        XCTAssertFalse(store.acknowledgeCompletion(for: item.id, continuing: false))
        XCTAssertEqual(store.items[0].lifecycle.trophy?.acknowledgedOn, store.today)
        XCTAssertTrue(store.items[0].isRetired)
        XCTAssertTrue(store.reactivate(item.id))
        XCTAssertEqual(store.items[0].id, item.id)
        XCTAssertEqual(store.items[0].lifecycle.target, .thirty)
        XCTAssertEqual(store.items[0].projection(on: store.today).level, 0)
        XCTAssertEqual(store.items[0].projection(on: store.today).position.progress, 0)
        XCTAssertEqual(store.items[0].previousTrophies, 1)
        XCTAssertTrue(store.items[0].entries.isEmpty)
        XCTAssertFalse(store.record(.unsuccessful, for: item.id, on: start, attempt: 0))
        XCTAssertEqual(store.items[0].pastLifecycles.first?.entries.first?.avoidConfirmed, true)
        XCTAssertEqual(store.items[0].previousTrophies, 1)
        XCTAssertEqual(try persistence.load().items, store.items)
    }

    @MainActor
    func testEstablishedBehaviorReturnsMonthsLaterWithItsHistory() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Walk", kind: .doItem))
        let item = try XCTUnwrap(store.items.first)
        let first = store.today
        for offset in 0..<30 {
            now = first.advanced(by: offset).utcDate
            XCTAssertTrue(store.toggleToday(for: item.id))
        }
        XCTAssertTrue(store.acknowledgeCompletion(for: item.id, continuing: false))
        let archived = try XCTUnwrap(store.items.first)
        XCTAssertTrue(archived.isRetired)
        XCTAssertEqual(archived.trophyCount, 1)

        let returnDay = first.advanced(by: 179)
        now = returnDay.utcDate
        store.foreground()
        XCTAssertEqual(store.items, [archived])
        XCTAssertTrue(store.reactivate(item.id))
        let returned = try XCTUnwrap(store.items.first)
        XCTAssertEqual(returned.id, item.id)
        XCTAssertEqual(returned.lifecycle.start, returnDay)
        XCTAssertEqual(returned.projection(on: returnDay).level, 0)
        XCTAssertEqual(returned.pastLifecycles, [PastLifecycle(lifecycle: archived.lifecycle, entries: archived.allEntriesSorted)])

        for offset in 0..<30 {
            now = returnDay.advanced(by: offset).utcDate
            XCTAssertTrue(store.toggleToday(for: item.id))
        }
        XCTAssertEqual(store.items[0].trophyCount, 2)
        XCTAssertEqual(store.items[0].pastLifecycles, returned.pastLifecycles)
        XCTAssertEqual(try persistence.load().items, store.items)
    }

    @MainActor
    func testDoLatestMarkIsAtomicWithTrophyAndIncompleteArchiveHasNoAward() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Read", kind: .doItem))
        let item = store.items[0]
        let start = store.today
        for offset in 0..<29 {
            now = start.advanced(by: offset).utcDate
            XCTAssertTrue(store.toggleToday(for: item.id))
        }
        XCTAssertTrue(store.setArchived(true, for: item.id))
        XCTAssertNil(store.items[0].lifecycle.trophy)
        XCTAssertTrue(store.setArchived(false, for: item.id))
        let fresh = start.advanced(by: 29)
        for offset in 0..<30 {
            now = fresh.advanced(by: offset).utcDate
            XCTAssertTrue(store.toggleToday(for: item.id))
        }
        XCTAssertEqual(store.items[0].pastLifecycles.first?.entries.count, 29)
        XCTAssertEqual(store.items[0].lifecycle.trophy?.earnedOn, fresh.advanced(by: 29))
        XCTAssertTrue(store.toggleToday(for: item.id))
        XCTAssertNil(store.items[0].lifecycle.trophy)
        XCTAssertEqual(store.items[0].projection(on: store.today).scheduled?.progress, 29)
        XCTAssertTrue(store.toggleToday(for: item.id))
        XCTAssertEqual(store.items[0].trophyCount, 1)
        XCTAssertEqual(try persistence.load().items, store.items)
    }

    func testVersionOneMigrationPreservesOriginalSnapshotAndNeverInfersConfirmation() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let primary = directory.appendingPathComponent("doavoid.json")
        let raw = Data("""
            {"version":1,"items":[
              {"id":"5099B771-40D9-4FAD-A4F5-D053B379740A","title":"Late caffeine","kind":"avoidItem",
               "createdAt":757382400,"createdDay":20250101,"isRetired":true,"entries":[
                {"id":"5099B771-40D9-4FAD-A4F5-D053B379740B","day":20250103,"isMarked":false,"note":"Diary","count":4},
                {"id":"5099B771-40D9-4FAD-A4F5-D053B379740C","day":20250104,"isMarked":true}]}
            ]}
            """.utf8)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try raw.write(to: primary)
        let persistence = PersistenceStore(baseDirectory: directory)
        let loaded = try persistence.load()
        let item = try XCTUnwrap(loaded.items.first)
        XCTAssertEqual(item.id.uuidString, "5099B771-40D9-4FAD-A4F5-D053B379740A")
        XCTAssertTrue(item.isRetired)
        XCTAssertNil(item.lifecycle.closedOn)
        XCTAssertEqual(item.lifecycle.target, .thirty)
        XCTAssertNil(item.lifecycle.originalTarget)
        XCTAssertTrue(item.pastLifecycles.isEmpty)
        XCTAssertEqual(item.allEntriesSorted.first?.id.uuidString, "5099B771-40D9-4FAD-A4F5-D053B379740B")
        XCTAssertEqual(item.allEntriesSorted.first?.note, "Diary")
        XCTAssertEqual(item.allEntriesSorted.first?.count, 4)
        XCTAssertTrue(item.allEntriesSorted.last!.isMarked)
        XCTAssertTrue(item.entries.values.allSatisfy { $0.avoidConfirmed == nil })
        XCTAssertNil(item.lifecycle.trophy)
        let retained = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("doavoid-legacy-") }
        XCTAssertEqual(retained.count, 1)
        XCTAssertEqual(try Data(contentsOf: retained[0]), raw)
        XCTAssertEqual(try persistence.load().items, loaded.items)
    }

    func testVersionTwoRequiresLifecycleMetadata() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let invalid = Data("""
            {"version":2,"items":[
              {"id":"5099B771-40D9-4FAD-A4F5-D053B379740A","title":"Read","kind":"doItem",
               "createdAt":757382400,"createdDay":20250101,"isRetired":false,"entries":[]}
            ]}
            """.utf8)
        try invalid.write(to: directory.appendingPathComponent("doavoid.json"))
        XCTAssertThrowsError(try PersistenceStore(baseDirectory: directory).load())
    }

    @MainActor
    func testTenCyclesRetainIdentityEntriesAndTrophiesWithoutCountingADayTwice() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Read", kind: .doItem))
        let original = try XCTUnwrap(store.items.first)
        for cycle in 1...10 {
            let start = store.items[0].lifecycle.start
            for offset in 0..<30 {
                now = start.advanced(by: offset).utcDate
                XCTAssertTrue(store.toggleToday(for: original.id))
            }
            XCTAssertEqual(store.items[0].trophyCount, cycle)
            XCTAssertTrue(store.toggleToday(for: original.id))
            XCTAssertEqual(store.items[0].trophyCount, cycle - 1)
            XCTAssertTrue(store.toggleToday(for: original.id))
            XCTAssertEqual(store.items[0].trophyCount, cycle)
            let choiceDay = store.today
            XCTAssertTrue(store.acknowledgeCompletion(for: original.id, continuing: cycle < 10))
            XCTAssertFalse(store.acknowledgeCompletion(for: original.id, continuing: true))
            if cycle < 10 {
                XCTAssertEqual(store.items[0].lifecycle.start, choiceDay.advanced(by: 1))
                XCTAssertEqual(store.items[0].projection(on: choiceDay).level, 0)
                XCTAssertFalse(store.toggleToday(for: original.id))
            }
        }
        let archived = store.items[0]
        XCTAssertTrue(archived.isRetired)
        XCTAssertEqual(archived.id, original.id)
        XCTAssertEqual(archived.createdAt, original.createdAt)
        XCTAssertEqual(archived.trophyCount, 10)
        XCTAssertEqual(archived.pastLifecycles.flatMap(\.entries).count + archived.entries.count, 300)
        XCTAssertEqual(try persistence.load().items, [archived])
    }

    func testVersionTwoReplaysEvidenceAndRestoresOldBackupWithoutDuplicatingTrophies() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let start = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)
        let day = start.advanced(by: 39)
        var sixty = DoAvoidItem(title: "Prior 60", kind: .doItem, createdAt: start.utcDate,
                                timeZone: CivilDay.utc, target: .sixty)
        for offset in 0..<37 { sixty.toggleMarked(on: start.advanced(by: offset)) }
        sixty.updateEntry(on: start, isMarked: true, note: "Preserve", count: 3)
        var ninety = DoAvoidItem(title: "Prior 90", kind: .avoidItem, createdAt: start.utcDate,
                                 timeZone: CivilDay.utc, target: .ninety)
        for offset in 0..<6 { ninety.recordOutcome(.successful, on: start.advanced(by: offset), attempt: nil) }
        ninety.recordOutcome(.unsuccessful, on: day, attempt: nil)
        var thirty = DoAvoidItem(title: "Prior 30", kind: .doItem, createdAt: start.utcDate, timeZone: CivilDay.utc)
        thirty.toggleMarked(on: day)
        // Encode distinct 60-day pending, historical trophy, and incomplete cases.
        let distinct = DoAvoidItem(title: "Previously completed", kind: .doItem, createdAt: start.utcDate,
                                   timeZone: CivilDay.utc, target: .sixty)
        var awarded = distinct
        awarded.lifecycle.trophy = CompletionTrophy(earnedOn: start.advanced(by: 29))
        awarded.archive(on: day)
        awarded.reactivate(on: day, target: .ninety)
        var archived = DoAvoidItem(title: "Archived without trophy", kind: .doItem,
                                   createdAt: start.utcDate, timeZone: CivilDay.utc, target: .ninety)
        for offset in 0..<37 { archived.toggleMarked(on: start.advanced(by: offset)) }
        archived.archive(on: day)
        let original = [sixty, ninety, thirty, awarded, archived]
        let raw = try JSONSerialization.data(withJSONObject: [
            "version": 2, "items": JSONSerialization.jsonObject(with: JSONEncoder().encode(original))
        ])
        let primary = directory.appendingPathComponent("doavoid.json")
        let backup = directory.appendingPathComponent("doavoid.backup.json")
        try raw.write(to: primary)
        try raw.write(to: backup)
        let persistence = PersistenceStore(baseDirectory: directory)
        let first = try persistence.load(asOf: day)
        XCTAssertEqual(first.items.map(\.id), original.map(\.id))
        XCTAssertEqual(first.items.map(\.entries), original.map(\.entries))
        XCTAssertEqual(first.items.map(\.createdAt), original.map(\.createdAt))
        XCTAssertEqual(first.items.map(\.trophyCount), [1, 0, 0, 1, 0])
        XCTAssertEqual(first.items.map(\.lifecycle.originalTarget), [.sixty, .ninety, nil, .ninety, .ninety])
        XCTAssertEqual(first.items.map(\.lifecycle.target), [.thirty, .thirty, .thirty, .thirty, .thirty])
        XCTAssertEqual(first.items[0].lifecycle.trophy?.earnedOn, start.advanced(by: 29))
        XCTAssertEqual(first.items[3].pastLifecycles, awarded.pastLifecycles)
        XCTAssertTrue(first.items[4].isRetired)
        XCTAssertEqual(first.items[4].lifecycle.closedOn, day)
        XCTAssertNil(first.items[4].lifecycle.trophy)
        XCTAssertEqual(try persistence.load(asOf: day.advanced(by: 10)).primary, first.primary)
        XCTAssertEqual(try Data(contentsOf: backup), raw)
        try Data("damaged".utf8).write(to: primary)
        let restored = try persistence.load(asOf: day)
        XCTAssertTrue(restored.didRecoverBackup)
        XCTAssertEqual(restored.items, first.items)
        XCTAssertEqual(try persistence.load(asOf: day).primary, first.primary)
    }

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
}
