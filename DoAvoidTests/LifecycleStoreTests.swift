import XCTest
@testable import DoAvoid

final class LifecycleStoreTests: XCTestCase {
    @MainActor
    func testNewTargetDefaultsToThirtyWithoutChangingExistingTarget() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        let existing = DoAvoidItem(title: "Existing", kind: .avoidItem, target: .sixty)
        _ = try persistence.save([existing], replacing: nil)
        let store = DoAvoidStore(persistence: persistence)
        XCTAssertTrue(store.createItem(title: "Do", kind: .doItem))
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem))
        XCTAssertEqual(try persistence.load().items.map(\.lifecycle.target), [.sixty, .thirty, .thirty])
    }

    @MainActor
    func testOpeningAcknowledgesOnlyYesterdayAcrossDSTAndRespectsCorrections() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let iso = ISO8601DateFormatter()
        var now = try XCTUnwrap(iso.date(from: "2025-03-07T20:00:00Z"))
        let store = DoAvoidStore(persistence: PersistenceStore(baseDirectory: directory), now: { now }, timeZone: { zone })
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem, target: .thirty))
        let id = store.items[0].id
        let first = store.today
        now = try XCTUnwrap(iso.date(from: "2025-03-10T07:05:00Z"))
        store.foreground()
        let yesterday = store.today.advanced(by: -1)
        XCTAssertEqual(first.distance(to: yesterday), 2)
        XCTAssertEqual(store.items[0].entries[yesterday]?.avoidConfirmed, true)
        XCTAssertNil(store.items[0].entries[first])
        XCTAssertNil(store.items[0].entries[first.advanced(by: 1)])
        XCTAssertEqual(store.items[0].projection(on: store.today).provisionalDays, 2)
        XCTAssertTrue(store.record(.provisional, for: id, on: yesterday))
        store.foreground()
        XCTAssertEqual(store.items[0].entries[yesterday]?.avoidConfirmed, false)
        XCTAssertTrue(store.record(.unsuccessful, for: id, on: yesterday))
        store.foreground()
        XCTAssertTrue(store.items[0].entries[yesterday]!.isMarked)
        XCTAssertTrue(store.confirmAvoidance(for: id, from: first, through: yesterday))
        XCTAssertTrue(store.items[0].entries[yesterday]!.isMarked)
        XCTAssertEqual(store.items[0].entries[first]?.avoidConfirmed, true)
        XCTAssertFalse(store.confirmAvoidance(for: id, from: first, through: store.today))
    }

    @MainActor
    func testRangeConfirmationAwardsOnceAndReactivationRetainsPermanentTrophy() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Avoid", kind: .avoidItem, target: .thirty))
        let item = try XCTUnwrap(store.items.first)
        let start = store.today
        now = start.advanced(by: 30).utcDate
        store.foreground()
        XCTAssertEqual(store.items[0].projection(on: store.today).level, 6)
        XCTAssertNil(store.items[0].lifecycle.trophy)
        XCTAssertTrue(store.confirmAvoidance(for: item.id, from: start, through: store.today.advanced(by: -1)))
        let award = try XCTUnwrap(store.items[0].lifecycle.trophy)
        XCTAssertEqual(award.earnedOn, start.advanced(by: 29))
        XCTAssertNil(award.acknowledgedOn)
        XCTAssertFalse(store.items[0].isRetired)
        XCTAssertFalse(store.setArchived(true, for: item.id))
        XCTAssertTrue(store.record(.unsuccessful, for: item.id, on: start))
        XCTAssertEqual(store.items[0].lifecycle.trophy, award)
        XCTAssertTrue(store.acknowledgeCompletion(for: item.id))
        XCTAssertFalse(store.acknowledgeCompletion(for: item.id))
        XCTAssertEqual(store.items[0].lifecycle.trophy?.acknowledgedOn, store.today)
        XCTAssertTrue(store.items[0].isRetired)
        XCTAssertTrue(store.reactivate(item.id, target: .ninety))
        XCTAssertEqual(store.items[0].id, item.id)
        XCTAssertEqual(store.items[0].lifecycle.target, .ninety)
        XCTAssertEqual(store.items[0].projection(on: store.today).level, 1)
        XCTAssertEqual(store.items[0].projection(on: store.today).position.progress, 0)
        XCTAssertEqual(store.items[0].previousTrophies, 1)
        XCTAssertTrue(store.items[0].entries.isEmpty)
        XCTAssertTrue(store.record(.successful, for: item.id, on: start, attempt: 0))
        XCTAssertEqual(store.items[0].pastLifecycles.first?.entries.first?.avoidConfirmed, true)
        XCTAssertEqual(store.items[0].previousTrophies, 1)
        XCTAssertEqual(try persistence.load().items, store.items)
    }

    @MainActor
    func testDoLatestMarkIsAtomicWithTrophyAndIncompleteArchiveHasNoAward() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let persistence = PersistenceStore(baseDirectory: directory)
        var now = Date(timeIntervalSince1970: 1_735_689_600)
        let store = DoAvoidStore(persistence: persistence, now: { now }, timeZone: { CivilDay.utc })
        XCTAssertTrue(store.createItem(title: "Read", kind: .doItem, target: .thirty))
        let item = store.items[0]
        let start = store.today
        for offset in 0..<29 {
            now = start.advanced(by: offset).utcDate
            XCTAssertTrue(store.toggleToday(for: item.id))
        }
        XCTAssertTrue(store.setArchived(true, for: item.id))
        XCTAssertNil(store.items[0].lifecycle.trophy)
        XCTAssertTrue(store.setArchived(false, for: item.id))
        now = start.advanced(by: 29).utcDate
        XCTAssertTrue(store.toggleToday(for: item.id))
        XCTAssertEqual(store.items[0].lifecycle.trophy?.earnedOn, start.advanced(by: 29))
        XCTAssertFalse(store.toggleToday(for: item.id))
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
        XCTAssertEqual(item.lifecycle.target, .sixty)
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

    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
}
