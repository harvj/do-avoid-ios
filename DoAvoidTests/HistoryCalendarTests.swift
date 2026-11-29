import XCTest
@testable import DoAvoid

final class HistoryCalendarTests: XCTestCase {
    let origin = CivilDay(containing: ISO8601DateFormatter().date(from: "2024-02-24T12:00:00Z")!, in: CivilDay.utc)

    func testScheduledHistoryUsesEnteringLevelsAcrossSchedules() throws {
        for schedule in [PracticeSchedule.daily, PracticeSchedule(cadence: .weekly),
                         PracticeSchedule(cadence: .alternate), PracticeSchedule(cadence: .custom, weekdays: [2, 4, 6])] {
            for kind in [DoAvoidKind.doItem, .avoidItem] {
                var item = make(kind, on: origin)
                item.enableSchedule(schedule)
                var dates: [CivilDay] = []
                var day = origin
                for _ in 0..<16 {
                    day = schedule.next(onOrAfter: day, starting: origin)
                    dates.append(day)
                    day = day.advanced(by: 1)
                }
                for (index, date) in dates.enumerated() {
                    item.recordOutcome((7...9).contains(index) ? .unsuccessful : .successful, on: date, attempt: nil)
                }
                let today = dates[15]
                let row = HistoryRow(item: item, today: today)
                XCTAssertEqual(row[dates[0]].level, 0)
                XCTAssertEqual(row[dates[0]].mark, .success)
                XCTAssertEqual(row[dates[1]].level, 1)
                for offset in 0...origin.distance(to: today) {
                    let date = origin.advanced(by: offset)
                    XCTAssertEqual(row[date].level, item.projection(on: today, through: date.advanced(by: -1)).level)
                    if !schedule.includes(date, starting: origin) { XCTAssertEqual(row[date].mark, .unscheduled) }
                }
                XCTAssertLessThan(try XCTUnwrap(row[dates[10]].level), try XCTUnwrap(row[dates[7]].level))
                XCTAssertGreaterThan(try XCTUnwrap(row[dates[15]].level), try XCTUnwrap(row[dates[10]].level))
                let draft = try XCTUnwrap(HistoryDraft(item: item, day: dates[7], today: today, outcome: .successful))
                let preview = HistoryRow(item: item, today: today, drafts: [draft])
                XCTAssertEqual(preview[dates[7]].level, row[dates[7]].level)
                XCTAssertEqual(preview[dates[7]].mark, .success)
            }
        }
    }

    func testCalendarStartsAtEarliestItemOfEitherTypeIncludingArchive() {
        let today = origin.advanced(by: 1_100)
        for kind in [DoAvoidKind.doItem, .avoidItem] {
            var early = make(kind, on: origin)
            early.archive(on: origin.advanced(by: 12))
            let later = make(kind == .doItem ? .avoidItem : .doItem, on: origin.advanced(by: 250))
            let calendar = HistoryCalendar(items: [later, early], today: today)
            XCTAssertEqual(calendar.start, origin)
            XCTAssertEqual(calendar.count, 1_101)
            XCTAssertEqual(calendar.day(at: 5).dayOfMonth, 29)
            XCTAssertNotEqual(calendar.day(at: 5).monthKey, calendar.day(at: 6).monthKey)
            XCTAssertEqual(calendar.day(at: 1_100), today)
            XCTAssertEqual(HistoryRow(item: later, today: today)[origin].mark, .beforeCreation)
        }
    }

    func testReplaysAndReconcilesUsingSameEngine() throws {
        var item = make(.doItem, on: origin)
        for offset in 0..<18 where offset != 4 && offset != 13 {
            item.recordOutcome(.successful, on: origin.advanced(by: offset), attempt: nil)
        }
        item.recordOutcome(.unsuccessful, on: origin.advanced(by: 19), attempt: nil)
        let today = origin.advanced(by: 24)
        let day = origin.advanced(by: 4)
        let row = HistoryRow(item: item, today: today)
        XCTAssertEqual(row[day].mark, .missing)
        XCTAssertEqual(row[origin.advanced(by: 19)].mark, .failure)
        for offset in 0...24 {
            let date = origin.advanced(by: offset)
            XCTAssertEqual(row[date].level, item.projection(on: today, through: date.advanced(by: -1)).level)
        }
        XCTAssertNotNil(HistoryDraft(item: item, day: origin, today: today, outcome: .unsuccessful))
        XCTAssertNotNil(HistoryDraft(item: item, day: today, today: today, outcome: .successful))
        let draft = try XCTUnwrap(HistoryDraft(item: item, day: day, today: today, outcome: .successful))
        let preview = HistoryRow(item: item, today: today, drafts: [draft])
        XCTAssertEqual(preview[day].mark, .success)
        XCTAssertEqual(preview[day].level, row[day].level)
        XCTAssertEqual(preview[day.advanced(by: 1)].level, 2)
        XCTAssertGreaterThan((4...18).filter {
            let date = origin.advanced(by: $0)
            return preview[date].level != row[date].level
        }.count, 2)
        XCTAssertNil(item.entries[day])
    }

    func testArchiveReactivationAndProvisionalAvoid() throws {
        var item = make(.avoidItem, on: origin)
        let closed = origin.advanced(by: 35)
        for offset in 0..<30 {
            item.recordOutcome(.successful, on: origin.advanced(by: offset), attempt: nil)
        }
        item.awardIfEligible(on: closed)
        item.archive(on: closed)
        let returnDate = origin.advanced(by: 100)
        item.reactivate(on: returnDate, target: .thirty)
        let today = returnDate.advanced(by: 8)
        let row = HistoryRow(item: item, today: today)
        XCTAssertEqual(row[origin.advanced(by: 29)].level, 6)
        XCTAssertEqual(row[closed].level, 7)
        XCTAssertEqual(row[closed.advanced(by: 1)], .outside)
        XCTAssertEqual(row[returnDate].level, 1)
        XCTAssertEqual(row[today].mark, .provisional)
        XCTAssertTrue(row[today].provisionalLevel)
        XCTAssertTrue(row[today].editable)
        XCTAssertFalse(row[closed].editable)
        let draft = try XCTUnwrap(HistoryDraft(item: item, day: returnDate, today: today, outcome: .unsuccessful))
        XCTAssertEqual(HistoryRow(item: item, today: today, drafts: [draft])[returnDate].mark, .failure)
        XCTAssertEqual(item.trophyCount, 1)
    }

    func testHistoricalPaletteAcrossBothCycles() throws {
        let palettes: [(DoAvoidKind, [UInt32])] = [
            (.doItem, [0xD5D6D3, 0xB5C9AD, 0x90BB91, 0x66A879, 0x408C63, 0x24764D, 0xD4AF37]),
            (.avoidItem, [0xA64E4E, 0xC47861, 0xD3A078, 0xB6B38B, 0x8CAE8A, 0x669E80, 0xD4AF37])
        ]
        let returned = origin.advanced(by: 34)
        let today = returned.advanced(by: 20)
        for (kind, palette) in palettes {
            var item = make(kind, on: origin)
            for offset in 0..<30 {
                item.recordOutcome(.successful, on: origin.advanced(by: offset), attempt: nil)
            }
            item.awardIfEligible(on: origin.advanced(by: 30))
            item.archive(on: origin.advanced(by: 31))
            item.reactivate(on: returned, target: .thirty)
            for offset in 0..<19 {
                item.recordOutcome((12...13).contains(offset) ? .unsuccessful : .successful,
                                   on: returned.advanced(by: offset), attempt: nil)
            }
            let row = HistoryRow(item: item, today: today)
            var table = ["day,outcome,cycle,level,expected RGB,chart RGB,status"]
            func add(_ day: CivilDay, outcome: String, cycle: Int?, level: Int?, status: String) {
                let cell = row[day]
                XCTAssertEqual(cell.level, level)
                let expected = level.map { String(format: "#%06X", palette[$0 - 1]) } ?? "neutral"
                let actual = cell.level.map { String(format: "#%06X", ProgressionSkin.rgb(for: kind, level: $0)) } ?? "neutral"
                XCTAssertEqual(actual, expected)
                table.append([ISO8601DateFormatter().string(from: day.utcDate).prefix(10).description, outcome, cycle.map(String.init) ?? "", level.map(String.init) ?? "",
                              expected, actual, status].joined(separator: ","))
            }
            add(origin.advanced(by: -1), outcome: "none", cycle: nil, level: nil, status: "before creation")
            for offset in 0...33 {
                let day = origin.advanced(by: offset)
                let level = offset < 30 ? offset / 5 + 1 : offset <= 31 ? 7 : nil
                add(day, outcome: offset < 30 ? "successful" : "none",
                    cycle: level == nil ? nil : 1, level: level,
                    status: offset < 30 ? "active" : offset <= 31 ? "awaiting acknowledgment" : "archived")
            }
            for offset in 0...20 {
                let day = returned.advanced(by: offset)
                let level = item.projection(on: today, through: day.advanced(by: -1)).level
                add(day, outcome: item.entries[day] == nil ? "unrecorded" : item.outcome(on: day, asOf: today) == .successful
                    ? "successful" : "unsuccessful", cycle: 2, level: level, status: "active")
            }
            XCTAssertEqual(row[origin.advanced(by: 30)].mark, .awaitingAcknowledgment)
            XCTAssertLessThan(try XCTUnwrap(row[returned.advanced(by: 14)].level),
                              try XCTUnwrap(row[returned.advanced(by: 11)].level))
            XCTAssertGreaterThan(try XCTUnwrap(row[returned.advanced(by: 18)].level),
                                 try XCTUnwrap(row[returned.advanced(by: 14)].level))
            let unrecorded = returned.advanced(by: 19)
            XCTAssertEqual(row[unrecorded].showsFailure(on: unrecorded, today: today), kind == .doItem)
            XCTAssertFalse(row[today].showsFailure(on: today, today: today))
            print("COLOR AUDIT \(kind) BEGIN\n" + table.joined(separator: "\n") + "\nCOLOR AUDIT END")
        }
    }

    func testLegacyArchiveWithoutEndDateShowsUncertainty() {
        let day = origin.advanced(by: 3)
        var item = make(.doItem, on: origin)
        item.recordOutcome(.successful, on: day, attempt: nil)
        item.isRetired = true
        let today = origin.advanced(by: 100)
        let row = HistoryRow(item: item, today: today)
        XCTAssertEqual(row[day], HistoryCell(level: nil, mark: .success))
        XCTAssertEqual(row[day.advanced(by: 1)], HistoryCell(level: nil, mark: .uncertain))
        XCTAssertNil(HistoryDraft(item: item, day: day.advanced(by: 1), today: today, outcome: .successful))
    }

    func testDailyLabelsIgnoreDSTAndMarkYearBoundary() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let formatter = ISO8601DateFormatter()
        let before = CivilDay(containing: try XCTUnwrap(formatter.date(from: "2024-03-10T04:59:00Z")), in: zone)
        let after = CivilDay(containing: try XCTUnwrap(formatter.date(from: "2024-03-11T04:01:00Z")), in: zone)
        XCTAssertEqual(before.distance(to: after), 2)
        let last = CivilDay(containing: try XCTUnwrap(formatter.date(from: "2024-12-31T23:00:00Z")), in: zone)
        XCTAssertEqual(last.advanced(by: 1).dayOfMonth, 1)
        XCTAssertEqual(last.monthKey, 202412)
        XCTAssertEqual(last.advanced(by: 1).monthKey, 202501)
    }

    @MainActor
    func testBatchSaveIsAtomicAndRechecksConflicts() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let a = make(.doItem, on: origin)
        let b = make(.avoidItem, on: origin)
        _ = try persistence.save([a, b], replacing: nil)
        let today = origin.advanced(by: 10)
        let store = DoAvoidStore(persistence: persistence, now: { today.utcDate }, timeZone: { CivilDay.utc })
        let day = today.advanced(by: -1)
        let one = try XCTUnwrap(HistoryDraft(item: a, day: day, today: today, outcome: .successful))
        let two = try XCTUnwrap(HistoryDraft(item: b, day: day, today: today, outcome: .unsuccessful))
        XCTAssertTrue(store.record(.successful, for: b.id, on: day))
        XCTAssertFalse(store.saveHistoryDrafts([one.date: one, two.date: two]))
        XCTAssertNil(store.items.first?.entries[day])
        XCTAssertTrue(store.saveHistoryDrafts([one.date: one]))
        XCTAssertEqual(try persistence.load().items.first?.entries[day]?.isMarked, true)
        XCTAssertFalse(store.saveHistoryDrafts([one.date: one]))
    }

    @MainActor
    func testCorrectionsPersistEvidenceAndSurviveBackupRestore() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let today = origin.advanced(by: 5)
        var doing = make(.doItem, on: origin)
        doing.updateEntry(on: origin, isMarked: true, note: "Keep this", count: 4)
        var avoiding = make(.avoidItem, on: origin)
        avoiding.recordOutcome(.successful, on: origin, attempt: nil)
        avoiding.recordOutcome(.unsuccessful, on: today, attempt: nil)
        _ = try persistence.save([doing, avoiding], replacing: nil)
        let store = DoAvoidStore(persistence: persistence, now: { today.utcDate }, timeZone: { CivilDay.utc })
        XCTAssertNil(HistoryDraft(item: avoiding, day: today, today: today, outcome: .successful))
        let edits = try [
            XCTUnwrap(HistoryDraft(item: doing, day: origin, today: today, outcome: .pending)),
            XCTUnwrap(HistoryDraft(item: doing, day: today, today: today, outcome: .successful)),
            XCTUnwrap(HistoryDraft(item: avoiding, day: origin, today: today, outcome: .unsuccessful)),
            XCTUnwrap(HistoryDraft(item: avoiding, day: today, today: today, outcome: .provisional))
        ]
        let batch = Dictionary(uniqueKeysWithValues: edits.map { ($0.date, $0) })
        XCTAssertTrue(store.saveHistoryDrafts(batch))
        XCTAssertFalse(store.saveHistoryDrafts(batch))
        let corrected = store.items
        XCTAssertEqual(corrected.map { $0.corrections.count }, [2, 2])
        XCTAssertEqual(corrected[0].corrections.first?.before, doing.entries[origin])
        XCTAssertEqual(corrected[0].corrections.first?.after?.note, "Keep this")
        XCTAssertEqual(corrected[0].corrections.first?.timestamp, today.utcDate)
        XCTAssertEqual(corrected[0].entries[origin]?.id, doing.entries[origin]?.id)
        XCTAssertEqual(corrected[0].status(on: today), .completed)
        XCTAssertEqual(corrected[1].status(on: today), .successful)
        XCTAssertEqual(HistoryRow(item: corrected[0], today: today)[origin].mark, .missing)
        XCTAssertEqual(try persistence.load().items, corrected)
        XCTAssertTrue(store.renameItem(doing.id, to: "Changed title"))
        try Data("damaged".utf8).write(to: directory.appendingPathComponent("doavoid.json"))
        let restored = try persistence.load()
        XCTAssertTrue(restored.didRecoverBackup)
        XCTAssertEqual(restored.items, corrected)
    }

    func testMultiYearReplayOfTwentyFiveRows() {
        let today = origin.advanced(by: 1_600)
        let items = (0..<25).map { make($0.isMultiple(of: 2) ? .doItem : .avoidItem, on: origin.advanced(by: $0)) }
        let began = Date()
        let rows = items.map { HistoryRow(item: $0, today: today) }
        print("History replay of 25 rows across 1,601 dates: \(Date().timeIntervalSince(began)) seconds")
        for (item, row) in zip(items, rows) {
            XCTAssertEqual(row[today].level, item.projection(on: today).level)
        }
    }

    func testGlassIdentityVariesByDateAndIsStable() {
        let id = UUID()
        XCTAssertEqual(GlassPaneMaterial(id: id, day: origin), GlassPaneMaterial(id: id, day: origin))
        XCTAssertNotEqual(GlassPaneMaterial(id: id, day: origin), GlassPaneMaterial(id: id, day: origin.advanced(by: 1)))
    }

    private func make(_ kind: DoAvoidKind, on day: CivilDay) -> DoAvoidItem {
        DoAvoidItem(title: "Example", kind: kind, createdAt: day.utcDate, timeZone: CivilDay.utc)
    }
}
