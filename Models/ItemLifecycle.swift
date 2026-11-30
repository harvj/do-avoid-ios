import Foundation

struct CompletionTrophy: Codable, Equatable {
    let earnedOn: CivilDay
    var acknowledgedOn: CivilDay?
}

struct DailyRequirementChange: Codable, Equatable {
    let day: CivilDay
    let required: Int
}

struct ItemLifecycle: Codable, Equatable {
    let start: CivilDay
    var target: TargetLifetime
    var originalTarget: TargetLifetime?
    var closedOn: CivilDay?
    var endUncertain: Bool?
    var trophy: CompletionTrophy?
    var schedule: PracticeSchedule?
    var dailyRequirementChanges: [DailyRequirementChange]?

    func dailyRequirement(on day: CivilDay) -> Int {
        dailyRequirementChanges?.last { $0.day <= day }?.required ?? 1
    }
    var appliesRetirementFrom: CivilDay?
    var automaticallyRetired: Bool?
    var prematureRetirementGap: ClosedRange<CivilDay>?

    func isMissingDuringRetirementGap(_ day: CivilDay, entry: DayEntry?) -> Bool {
        entry == nil && prematureRetirementGap?.contains(day) == true
    }

    func isScheduled(_ day: CivilDay) -> Bool {
        day >= start && (schedule?.includes(day, starting: start) ?? true)
    }

}

struct PastLifecycle: Codable, Equatable {
    let lifecycle: ItemLifecycle
    var entries: [DayEntry]
}

enum TrophyTier: String, CaseIterable {
    case gold, silver, yellow
}

struct TrophyDisplay: Equatable {
    let yellow: Int
    let silver: Int
    let gold: Int

    init(completedCycles: Int) {
        let remainder = completedCycles % 10
        gold = completedCycles / 10
        silver = remainder / 5
        yellow = remainder % 5
    }

    subscript(tier: TrophyTier) -> Int {
        switch tier {
        case .yellow: return yellow
        case .silver: return silver
        case .gold: return gold
        }
    }
}


struct PracticeSchedule: Codable, Equatable {
    enum Cadence: String, Codable, CaseIterable, Identifiable {
        case daily, alternate, weekly, custom
        var id: Self { self }
        var title: String {
            switch self {
            case .daily: return "Daily"
            case .alternate: return "Every other day"
            case .weekly: return "Weekly"
            case .custom: return "Custom weekdays"
            }
        }
    }

    static let daily = Self(cadence: .daily)
    let cadence: Cadence
    var weekdays: Set<Int> = []

    var valid: Bool {
        cadence != .custom || (!weekdays.isEmpty && weekdays.allSatisfy { (1...7).contains($0) })
    }

    var title: String {
        guard cadence == .custom else { return cadence.title }
        let names = Calendar.current.shortWeekdaySymbols
        return weekdays.sorted().map { names[$0 - 1] }.joined(separator: ", ")
    }

    var goal: Int {
        let frequency: Double
        switch cadence {
        case .daily: frequency = 7
        case .alternate: frequency = 3.5
        case .weekly: frequency = 1
        case .custom: frequency = Double(weekdays.count)
        }
        return Self.goal(frequency: frequency)
    }

    func includes(_ day: CivilDay, starting anchor: CivilDay) -> Bool {
        guard day >= anchor else { return false }
        let distance = anchor.distance(to: day)
        switch cadence {
        case .daily: return true
        case .alternate: return distance.isMultiple(of: 2)
        case .weekly: return distance.isMultiple(of: 7)
        case .custom:
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = CivilDay.utc
            return weekdays.contains(calendar.component(.weekday, from: day.utcDate))
        }
    }

    func next(onOrAfter day: CivilDay, starting anchor: CivilDay) -> CivilDay {
        let first = max(day, anchor)
        return (0..<7).map { first.advanced(by: $0) }.first { includes($0, starting: anchor) } ?? first
    }

    static func goal(frequency: Double) -> Int {
        Int((9 + 3 * frequency).rounded(.toNearestOrAwayFromZero))
    }

    static func milestones(goal: Int) -> [Int] {
        [0, 1] + (1...6).map { ($0 * goal + 5) / 6 }
    }

    static func level(progress: Double, goal: Int) -> Int {
        milestones(goal: goal).lastIndex { Double($0) <= progress + 1e-9 } ?? 0
    }
}

struct ScheduledPosition: Equatable {
    private(set) var progress = 0.0
    private(set) var highWater = 0.0
    private(set) var failures = 0
    private(set) var recoveryRun = 0
    private var setbackStart = 0.0
    private(set) var retired = false
    private(set) var missedAtLevelZero = false

    static func horizon(at position: Double, goal: Int, base: Double = 4) -> Double {
        base + 2 * position / Double(goal)
    }

    mutating func advance(success: Bool, goal: Int, canRetire: Bool = true, enteringLevelZero: Bool? = nil) {
        guard !retired else { return }
        if success {
            failures = 0
            missedAtLevelZero = false
            let gap = highWater - progress
            if gap > 0 {
                recoveryRun += 1
                progress = min(highWater, progress + max(1, gap / 2))
            } else {
                recoveryRun = 0
                progress = min(Double(goal), progress + 1)
                highWater = progress
            }
        } else {
            let wasLevelZero = enteringLevelZero ?? (PracticeSchedule.level(progress: progress, goal: goal) == 0)
            if failures == 0 { setbackStart = progress }
            failures += 1
            recoveryRun = 0
            let elapsed = min(1, Double(failures) / Self.horizon(at: setbackStart, goal: goal))
            progress = setbackStart * (1 - elapsed * elapsed)
            if canRetire {
                retired = wasLevelZero && missedAtLevelZero
                missedAtLevelZero = wasLevelZero
            }
        }
    }
}
