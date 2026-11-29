import Foundation

struct HistoryCalendar {
    let start: CivilDay
    let today: CivilDay

    init(items: [DoAvoidItem], today: CivilDay) {
        self.today = today
        start = min(items.map(\.createdDay).min() ?? today, today)
    }

    var count: Int { start.distance(to: today) + 1 }
    func day(at index: Int) -> CivilDay { start.advanced(by: index) }
}

enum HistoryMark: Equatable {
    case success, failure, provisional, missing, beforeCreation, outside, uncertain, awaitingAcknowledgment

    var label: String {
        switch self {
        case .success: return "Successful"
        case .failure: return "Unsuccessful"
        case .provisional: return "Provisional avoidance"
        case .missing: return "Unrecorded"
        case .beforeCreation: return "Before creation"
        case .outside: return "Inactive"
        case .awaitingAcknowledgment: return "Completed cycle awaiting acknowledgment"
        case .uncertain: return "Practice dates unknown"
        }
    }

    var symbol: String? {
        switch self {
        case .success: return "checkmark"
        case .failure: return "xmark"
        case .provisional: return "circle.dotted"
        case .uncertain: return "questionmark"
        case .beforeCreation: return nil
        case .outside: return "minus"
        case .awaitingAcknowledgment: return "hourglass"
        case .missing: return nil
        }
    }

    static func recorded(kind: DoAvoidKind, entry: DayEntry?) -> Self {
        switch (kind, entry) {
        case (.doItem, .some(let entry)): return entry.isMarked ? .success : .failure
        case (.doItem, nil): return .missing
        case (.avoidItem, .some(let entry)) where entry.isMarked: return .failure
        case (.avoidItem, .some(let entry)) where entry.avoidConfirmed == true: return .success
        default: return .provisional
        }
    }
}

struct HistoryCell: Equatable {
    let level: Int?
    let mark: HistoryMark
    var provisionalLevel = false
    var editable = false

    func showsFailure(on day: CivilDay, today: CivilDay) -> Bool {
        mark == .failure || (mark == .missing && level != nil && level != 7 && day < today)
    }

    static let outside = Self(level: nil, mark: .outside)
}

struct HistoryDate: Hashable {
    let item: UUID
    let day: CivilDay
}

struct HistoryDraft: Equatable {
    let date: HistoryDate
    let cycleStart: CivilDay
    let outcome: DailyOutcome

    init?(item: DoAvoidItem, day: CivilDay, today: CivilDay, outcome: DailyOutcome) {
        guard (outcome == .successful || outcome == .unsuccessful),
              let period = item.historyPeriod(on: day, today: today),
              period.canReconcile(day, kind: item.kind, today: today) else { return nil }
        date = HistoryDate(item: item.id, day: day)
        cycleStart = period.lifecycle.start
        self.outcome = outcome
    }

    func apply(to item: inout DoAvoidItem, today: CivilDay) -> Bool {
        guard item.id == date.item, let period = item.historyPeriod(on: date.day, today: today),
              period.lifecycle.start == cycleStart,
              period.canReconcile(date.day, kind: item.kind, today: today) else { return false }
        item.recordOutcome(outcome, on: date.day, attempt: period.attempt)
        return true
    }
}

struct HistoryPeriod {
    let lifecycle: ItemLifecycle
    let entries: [CivilDay: DayEntry]
    let attempt: Int?
    let unknownEnd: Bool

    func includes(_ day: CivilDay, today: CivilDay) -> Bool {
        lifecycle.start <= day && day <= min(today, lifecycle.closedOn ?? today)
    }

    func canReconcile(_ day: CivilDay, kind: DoAvoidKind, today: CivilDay) -> Bool {
        guard !unknownEnd, day < today, day <= (lifecycle.trophy?.earnedOn ?? today) else { return false }
        let mark = HistoryMark.recorded(kind: kind, entry: entries[day])
        return mark == .missing || mark == .provisional
    }
}

extension DoAvoidItem {
    var historyPeriods: [HistoryPeriod] {
        pastLifecycles.enumerated().map { index, past in
            HistoryPeriod(lifecycle: past.lifecycle,
                          entries: Dictionary(uniqueKeysWithValues: past.entries.map { ($0.day, $0) }),
                          attempt: index, unknownEnd: past.lifecycle.closedOn == nil)
        } + [HistoryPeriod(lifecycle: lifecycle, entries: entries, attempt: nil,
                           unknownEnd: isRetired && lifecycle.closedOn == nil)]
    }

    func historyPeriod(on day: CivilDay, today: CivilDay) -> HistoryPeriod? {
        historyPeriods.last { $0.includes(day, today: today) }
    }
}

/// Replay each practice period once. Entries from periods sharing an old boundary
/// date belong to the newer period on the calendar.
struct HistoryRow {
    private let createdDay: CivilDay
    private let cells: [CivilDay: HistoryCell]
    private let unknownPeriods: [ClosedRange<CivilDay>]

    init(item original: DoAvoidItem, today: CivilDay, drafts: [HistoryDraft] = []) {
        createdDay = original.createdDay
        var item = original
        var staged: Set<CivilDay> = []
        for draft in drafts where draft.apply(to: &item, today: today) { staged.insert(draft.date.day) }
        if !staged.isEmpty { item.awardIfEligible(on: today) }

        var cells: [CivilDay: HistoryCell] = [:]
        var unknownPeriods: [ClosedRange<CivilDay>] = []
        for period in item.historyPeriods {
            let start = period.lifecycle.start
            let end = min(today, period.lifecycle.closedOn ?? today)
            guard start <= end else { continue }

            if period.unknownEnd {
                unknownPeriods.append(start...end)
                for (day, entry) in period.entries where start <= day && day <= end {
                    cells[day] = HistoryCell(level: nil, mark: .recorded(kind: item.kind, entry: entry))
                }
                cells[start] = cells[start] ?? HistoryCell(level: nil, mark: .uncertain)
                continue
            }

            var replay = LifecycleReplay(lifecycle: period.lifecycle, kind: item.kind, today: today)
            for offset in 0...start.distance(to: end) {
                let day = start.advanced(by: offset)
                let entry = period.entries[day]
                replay.advance(day: day, entry: entry)
                let completed = period.lifecycle.trophy.map { day >= $0.earnedOn } ?? false
                let projection = replay.projection(completed: completed)
                let afterAward = period.lifecycle.trophy.map { day > $0.earnedOn } ?? false
                let mark: HistoryMark = afterAward && entry == nil
                    ? .awaitingAcknowledgment : .recorded(kind: item.kind, entry: entry)
                cells[day] = HistoryCell(level: projection.level, mark: mark,
                                         provisionalLevel: !completed && replay.position.progress != replay.confirmed.progress,
                                         editable: staged.contains(day) || period.canReconcile(day, kind: item.kind, today: today))
            }
        }
        self.cells = cells
        self.unknownPeriods = unknownPeriods
    }

    subscript(day: CivilDay) -> HistoryCell {
        if day < createdDay { return HistoryCell(level: nil, mark: .beforeCreation) }
        if let cell = cells[day] { return cell }
        if unknownPeriods.contains(where: { $0.contains(day) }) { return HistoryCell(level: nil, mark: .uncertain) }
        return .outside
    }
}
