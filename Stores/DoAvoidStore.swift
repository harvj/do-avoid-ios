import Combine
import Foundation

/// One instance is shared by the app's windows. Publish changes only after persistence succeeds.
@MainActor
final class DoAvoidStore: ObservableObject {
    enum Notice: Identifiable, Equatable {
        case recovered
        case saveFailed(String)

        var id: String {
            switch self {
            case .recovered: return "recovered"
            case .saveFailed: return "write"
            }
        }

        var message: String {
            switch self {
            case .recovered:
                return "The latest saved file was unavailable. The app restored the last valid backup, which may be missing recent changes."
            case .saveFailed(let detail):
                return "The change was not applied. You can try again. \(detail)"
            }
        }
    }

    @Published private(set) var items: [DoAvoidItem] = []
    @Published private(set) var loadError: String?
    @Published var notice: Notice?
    @Published private(set) var today: CivilDay

    private let persistence: PersistenceStore
    private let now: () -> Date
    private let timeZone: () -> TimeZone
    private var primary: Data?

    init(
        persistence: PersistenceStore = PersistenceStore(baseDirectory: AppDirectories.applicationSupport()),
        now: @escaping () -> Date = Date.init,
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent }
    ) {
        self.persistence = persistence
        self.now = now
        self.timeZone = timeZone
        today = CivilDay(containing: now(), in: timeZone())
        reload()
    }

    func reload() {
        do {
            let loaded = try persistence.load(asOf: CivilDay(containing: now(), in: timeZone()))
            guard loaded.primary != nil || primary == nil else {
                throw PersistenceStore.Failure.unavailableHistory
            }
            primary = loaded.primary
            items = loaded.items
            loadError = nil
            notice = loaded.didRecoverBackup ? .recovered : nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    func refreshToday() {
        let current = CivilDay(containing: now(), in: timeZone())
        if current != today { today = current }
    }

    func foreground() {
        refreshToday()
        let yesterday = today.advanced(by: -1)
        var next = items
        for index in next.indices where !next[index].isRetired && next[index].lifecycle.trophy == nil {
            let entry = next[index].entries[yesterday]
            if next[index].kind == .avoidItem, yesterday >= next[index].lifecycle.start,
               entry?.isMarked != true, entry?.avoidConfirmed == nil {
                next[index].recordOutcome(.successful, on: yesterday, attempt: nil)
            }
            next[index].awardIfEligible(on: today)
        }
        if next != items { commit(next) }
    }

    @discardableResult
    func createItem(title: String, kind: DoAvoidKind) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        refreshToday()
        return commit(items + [DoAvoidItem(title: title, kind: kind, createdAt: now(), timeZone: timeZone())])
    }

    @discardableResult
    func toggleToday(for itemID: UUID) -> Bool {
        refreshToday()
        let day = today
        guard let item = items.first(where: { $0.id == itemID }), !item.isRetired,
              item.lifecycle.trophy == nil, day >= item.lifecycle.start else { return false }
        return updateItem(itemID) {
            $0.toggleMarked(on: day)
            $0.awardIfEligible(on: day)
        }
    }

    @discardableResult
    func updateEntry(for itemID: UUID, on day: CivilDay, isMarked: Bool, note: String?, count: Int?) -> Bool {
        refreshToday()
        return updateItem(itemID) {
            $0.updateEntry(on: day, isMarked: isMarked, note: note, count: count)
            $0.awardIfEligible(on: today)
        }
    }

    @discardableResult
    func renameItem(_ itemID: UUID, to title: String) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        return updateItem(itemID) { $0.title = title }
    }

    @discardableResult
    func setArchived(_ archived: Bool, for itemID: UUID) -> Bool {
        refreshToday()
        guard let item = items.first(where: { $0.id == itemID }), item.lifecycle.trophy == nil,
              item.isRetired != archived else { return false }
        return updateItem(itemID) {
            if archived {
                $0.archive(on: today)
            } else {
                $0.isRetired = false
                $0.lifecycle.closedOn = nil
                $0.migrateToThirtyDayCycle(asOf: today)
            }
        }
    }

    @discardableResult
    func acknowledgeCompletion(for itemID: UUID, continuing: Bool) -> Bool {
        refreshToday()
        guard let item = items.first(where: { $0.id == itemID }), !item.isRetired,
              item.lifecycle.trophy != nil else { return false }
        return updateItem(itemID) {
            $0.archive(on: today)
            if continuing { $0.reactivate(on: today, target: .thirty) }
        }
    }

    @discardableResult
    func reactivate(_ itemID: UUID) -> Bool {
        refreshToday()
        guard items.contains(where: { $0.id == itemID && $0.isRetired }) else { return false }
        return updateItem(itemID) { $0.reactivate(on: today, target: .thirty) }
    }

    @discardableResult
    func record(_ outcome: DailyOutcome, for itemID: UUID, on day: CivilDay, attempt: Int? = nil) -> Bool {
        refreshToday()
        guard let item = items.first(where: { $0.id == itemID }),
              let bounds = dates(for: item, attempt: attempt), bounds.contains(day),
              outcome != .pending,
              item.kind == .avoidItem || outcome != .provisional,
              item.kind == .doItem || outcome != .successful || day < today else { return false }
        return updateItem(itemID) {
            $0.recordOutcome(outcome == .provisional && day == today ? .pending : outcome, on: day, attempt: attempt)
            $0.awardIfEligible(on: today)
        }
    }

    @discardableResult
    func confirmAvoidance(for itemID: UUID, from first: CivilDay, through last: CivilDay, attempt: Int? = nil) -> Bool {
        refreshToday()
        guard let item = items.first(where: { $0.id == itemID && $0.kind == .avoidItem }),
              let bounds = dates(for: item, attempt: attempt), first <= last, bounds.contains(first),
              bounds.contains(last), last < today else { return false }
        let entries = attempt.map { Dictionary(uniqueKeysWithValues: item.pastLifecycles[$0].entries.map { ($0.day, $0) }) }
            ?? item.entries
        return updateItem(itemID) {
            for offset in 0...first.distance(to: last) {
                let day = first.advanced(by: offset)
                if entries[day]?.isMarked != true && entries[day]?.avoidConfirmed != true {
                    $0.recordOutcome(.successful, on: day, attempt: attempt)
                }
            }
            $0.awardIfEligible(on: today)
        }
    }

    func dates(for item: DoAvoidItem, attempt: Int?) -> ClosedRange<CivilDay>? {
        let lifecycle: ItemLifecycle
        if let attempt {
            guard item.pastLifecycles.indices.contains(attempt) else { return nil }
            lifecycle = item.pastLifecycles[attempt].lifecycle
        } else {
            lifecycle = item.lifecycle
        }
        let end = min(today, lifecycle.closedOn ?? today)
        return lifecycle.start <= end ? lifecycle.start...end : nil
    }

    func saveHistoryDrafts(_ drafts: [HistoryDate: HistoryDraft]) -> Bool {
        refreshToday()
        var next = items
        for (id, edits) in Dictionary(grouping: drafts.values, by: { $0.date.item }) {
            guard let index = next.firstIndex(where: { $0.id == id }) else { return false }
            for edit in edits where !edit.apply(to: &next[index], today: today) { return false }
            next[index].awardIfEligible(on: today)
        }
        return next == items || commit(next)
    }

    private func updateItem(_ itemID: UUID, edit: (inout DoAvoidItem) -> Void) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == itemID }) else { return false }
        var next = items
        edit(&next[index])
        if next == items { return true }
        return commit(next)
    }

    private func commit(_ next: [DoAvoidItem]) -> Bool {
        guard loadError == nil else { return false }
        do {
            primary = try persistence.save(next, replacing: primary)
            items = next
            notice = nil
            return true
        } catch {
            notice = .saveFailed(error.localizedDescription)
            return false
        }
    }
}
