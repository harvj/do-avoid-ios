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
    case success, failure, provisional, unconfirmed, missing, unscheduled, retirementGap, beforeCreation, outside, uncertain, awaitingAcknowledgment

    case partial(completed: Int, required: Int)

    var label: String {
        switch self {
        case let .partial(completed, required): return "\(completed) of \(required) completed"
        case .success: return "Successful"
        case .failure: return "Unsuccessful"
        case .provisional: return "Provisional avoidance"
        case .unconfirmed: return "Unconfirmed avoidance"
        case .missing: return "Unrecorded"
        case .unscheduled: return "Unscheduled"
        case .retirementGap: return "Unrecorded during earlier retirement"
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
        case .provisional, .unconfirmed: return "circle.dotted"
        case .uncertain: return "questionmark"
        case .beforeCreation, .unscheduled, .partial: return nil
        case .outside, .retirementGap: return "minus"
        case .awaitingAcknowledgment: return "hourglass"
        case .missing: return nil
        }
    }

    static func recorded(kind: DoAvoidKind, entry: DayEntry?, day: CivilDay, today: CivilDay) -> Self {
        if kind == .doItem, let entry, let required = entry.dailyRequirement {
            let completed = entry.completedCount
            if completed >= required { return .success }
            if completed > 0 { return .partial(completed: completed, required: required) }
            return day == today ? .missing : .failure
        }
        switch (kind, entry) {
        case (.doItem, .some(let entry)):
            return entry.isMarked ? .success : entry.outcomeUnrecorded == true ? .missing : .failure
        case (.doItem, nil): return .missing
        case (.avoidItem, .some(let entry)) where entry.isMarked: return .failure
        case (.avoidItem, .some(let entry)) where day != today && entry.avoidConfirmed == true: return .success
        default: return day == today ? .provisional : .unconfirmed
        }
    }
}

struct HistoryCell: Equatable {
    let level: Int?
    let mark: HistoryMark
    var provisionalLevel = false
    var editable = false
    var usesScheduledLevels = false
    var dailyCount: String?

    func showsFailure(on day: CivilDay, today: CivilDay) -> Bool {
        mark == .failure || (mark == .missing && level != nil && level != 7 && day < today)
    }

    static let outside = Self(level: nil, mark: .outside)
}

struct HistoryDate: Hashable {
    let item: UUID
    let day: CivilDay
}

struct HistoryCorrection: Codable, Equatable {
    let cycleStart: CivilDay
    let day: CivilDay
    let timestamp: Date
    let before: DayEntry?
    let after: DayEntry?
}

struct HistoryDraft: Equatable {
    let date: HistoryDate
    let cycleStart: CivilDay
    let original: DayEntry?
    let outcome: DailyOutcome
    var completedCount: Int?
    var requiredCount: Int?

    static func recordedOutcome(kind: DoAvoidKind, entry: DayEntry?, day: CivilDay, today: CivilDay) -> DailyOutcome {
        switch HistoryMark.recorded(kind: kind, entry: entry, day: day, today: today) {
        case .partial: return .partial
        case .success: return .successful
        case .failure: return .unsuccessful
        case .provisional: return .provisional
        case .unconfirmed: return .unconfirmed
        default: return .pending
        }
    }

    static func choices(kind: DoAvoidKind, day: CivilDay, today: CivilDay) -> [DailyOutcome] {
        guard day <= today else { return [] }
        if kind == .doItem { return [.successful, .unsuccessful, .pending] }
        return day == today ? [.unsuccessful, .provisional] : [.successful, .unsuccessful]
    }

    init?(item: DoAvoidItem, day: CivilDay, today: CivilDay, outcome: DailyOutcome) {
        guard item.canEditHistory(on: day, today: today),
              Self.choices(kind: item.kind, day: day, today: today).contains(outcome),
              Self.recordedOutcome(kind: item.kind, entry: item.entries[day], day: day, today: today) != outcome else { return nil }
        date = HistoryDate(item: item.id, day: day)
        cycleStart = item.lifecycle.start
        original = item.entries[day]
        self.outcome = outcome
    }

    init?(item: DoAvoidItem, day: CivilDay, today: CivilDay, completedCount: Int) {
        let required = item.lifecycle.dailyRequirement(on: day)
        guard item.supportsDailyCompletions, item.canEditHistory(on: day, today: today),
              (0...required).contains(completedCount),
              completedCount != (item.entries[day]?.completedCount ?? 0) else { return nil }
        date = HistoryDate(item: item.id, day: day)
        cycleStart = item.lifecycle.start
        original = item.entries[day]
        self.completedCount = completedCount
        requiredCount = required
        outcome = completedCount >= required ? .successful
            : completedCount > 0 ? .partial : day == today ? .pending : .unsuccessful
    }

    var countLabel: String? {
        guard let completedCount, let requiredCount else { return nil }
        return "\(completedCount) of \(requiredCount)"
    }

    func apply(to item: inout DoAvoidItem, today: CivilDay, timestamp: Date? = nil) -> Bool {
        guard item.id == date.item, item.lifecycle.start == cycleStart,
              item.canEditHistory(on: date.day, today: today), item.entries[date.day] == original else { return false }
        if let completedCount {
            guard item.supportsDailyCompletions,
                  item.lifecycle.dailyRequirement(on: date.day) == requiredCount else { return false }
            item.setDailyCompletions(completedCount, on: date.day, timestamp: timestamp)
            return true
        }
        return item.applyCorrection(outcome, on: date.day, today: today, timestamp: timestamp)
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

}

extension DoAvoidItem {
    func canEditHistory(on day: CivilDay, today: CivilDay) -> Bool {
        !isRetired && lifecycle.closedOn == nil && lifecycle.trophy == nil
            && lifecycle.isScheduled(day) && day <= today
            && !lifecycle.isMissingDuringRetirementGap(day, entry: entries[day])
    }

    func historyCycleStatus(on day: CivilDay, today: CivilDay) -> String {
        if day < createdDay { return "Before creation" }
        guard let period = historyPeriod(on: day, today: today) else { return "Inactive period" }
        if period.unknownEnd { return "Cycle dates are unknown" }
        if period.lifecycle.closedOn != nil {
            return period.lifecycle.trophy == nil ? "Closed cycle" : "Completed cycle"
        }
        if period.lifecycle.trophy != nil { return "Completion awaiting acknowledgment" }
        return "Open cycle"
    }

    var historyPeriods: [HistoryPeriod] {
        pastLifecycles.enumerated().map { index, past in
            HistoryPeriod(lifecycle: past.lifecycle,
                          entries: Dictionary(uniqueKeysWithValues: past.entries.map { ($0.day, $0) }),
                          attempt: index, unknownEnd: past.lifecycle.closedOn == nil || past.lifecycle.endUncertain == true)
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
        let editable = !original.isRetired && original.lifecycle.closedOn == nil && original.lifecycle.trophy == nil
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
                    cells[day] = HistoryCell(level: nil, mark: .recorded(kind: item.kind, entry: entry, day: day, today: today))
                }
                cells[start] = cells[start] ?? HistoryCell(level: nil, mark: .uncertain)
                continue
            }

            var replay = LifecycleReplay(lifecycle: period.lifecycle, kind: item.kind, today: today)
            for offset in 0...start.distance(to: end) {
                let day = start.advanced(by: offset)
                let entry = period.entries[day]
                let completed = period.lifecycle.trophy.map { day > $0.earnedOn } ?? false
                let projection = replay.projection(completed: completed)
                let daily = item.kind == .doItem && (period.lifecycle.schedule?.cadence ?? .daily) == .daily
                let required = entry?.dailyRequirement ?? period.lifecycle.dailyRequirement(on: day)
                let mark: HistoryMark = period.lifecycle.isMissingDuringRetirementGap(day, entry: entry) ? .retirementGap
                    : !period.lifecycle.isScheduled(day) && entry == nil ? .unscheduled
                    : completed && entry == nil ? .awaitingAcknowledgment
                    : daily && required > 1 && entry == nil && day < today ? .failure
                    : .recorded(kind: item.kind, entry: entry, day: day, today: today)
                let count = daily && mark != .retirementGap && mark != .awaitingAcknowledgment
                    ? "\(entry?.completedCount ?? 0) of \(required)" : nil
                cells[day] = HistoryCell(level: projection.level, mark: mark,
                                         provisionalLevel: !completed && replay.provisionalLevel,
                                         editable: editable && period.attempt == nil && original.canEditHistory(on: day, today: today),
                                         usesScheduledLevels: period.lifecycle.schedule != nil, dailyCount: count)
                replay.advance(day: day, entry: entry)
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
