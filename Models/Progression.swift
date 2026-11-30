import Foundation

enum TargetLifetime: Int, Codable, CaseIterable, Identifiable {
    case thirty = 30
    case sixty = 60
    case ninety = 90

    static let standard = Self.sixty
    var id: Int { rawValue }
    var interval: Int { rawValue / 6 }
}

enum DailyOutcome: String {
    case successful
    case unsuccessful
    case provisional
    case unconfirmed
    case pending
    case partial
}

/// Replayable, shared mathematics. Only the daily outcome adapter knows the item kind.
struct ProgressionPosition: Equatable {
    private(set) var progress = 0.0
    private(set) var highWater = 0.0
    private(set) var successes = 0
    private(set) var setbacks = 0

    private var setbackStart = 0.0
    private var recoveryDays = 0
    private var recoveryCeiling = 0.0

    var canRecover: Bool { progress > 0 && progress < recoveryCeiling }
    var recovering: Bool { canRecover && successes > 0 }

    mutating func apply(_ outcome: DailyOutcome, target: TargetLifetime) {
        let goal = Double(target.rawValue)
        switch outcome {
        case .pending, .partial:
            return
        case .successful, .provisional, .unconfirmed:
            successes += 1
            setbacks = 0
            if canRecover {
                recoveryDays += 1
                let gain = 1 + Double(recoveryDays - 1) * goal / 30
                progress = min(recoveryCeiling, progress + gain)
            } else {
                recoveryDays = 0
                progress = min(goal, progress + 1)
                highWater = max(highWater, progress)
                recoveryCeiling = max(recoveryCeiling, progress)
            }
        case .unsuccessful:
            if setbacks == 0 { setbackStart = progress }
            setbacks += 1
            successes = 0
            recoveryDays = 0
            let resilience = setbackStart / goal
            let horizon = ceil(Double(target.interval) * (0.4 + 0.6 * resilience))
            let elapsed = min(1, Double(setbacks) / horizon)
            progress = setbackStart * (1 - pow(elapsed, 2 + resilience))
            if progress == 0 { recoveryCeiling = 0 }
        }
    }

    func level(target: TargetLifetime) -> Int {
        min(7, Int((progress + 1e-9) / Double(target.interval)) + 1)
    }
}

struct ProgressionForecast: Equatable {
    let days: Int?
    let fraction: Double
    let nextLevel: Int
    let conditionalOnConfirmation: Bool
}

struct LifecycleProjection: Equatable {
    let target: TargetLifetime
    let position: ProgressionPosition
    let confirmed: ProgressionPosition
    let provisionalDays: Int
    let eligibleOn: CivilDay?
    let completed: Bool

    var scheduled: ScheduledPosition? = nil
    var scheduleGoal: Int? = nil
    var missedAtLevelZero = false

    var level: Int {
        if completed { return 7 }
        if let scheduled, let scheduleGoal {
            return min(6, PracticeSchedule.level(progress: scheduled.progress, goal: scheduleGoal))
        }
        return min(6, position.level(target: target))
    }

    func warnsOfRetirement(on day: CivilDay, lifecycle: ItemLifecycle) -> Bool {
        lifecycle.closedOn == nil && lifecycle.schedule != nil && level == 0 && missedAtLevelZero
            && lifecycle.isScheduled(day.advanced(by: 1))
    }

    var canRecover: Bool { scheduled.map { $0.progress < $0.highWater && !$0.retired } ?? position.canRecover }
    var recovering: Bool { scheduled.map { $0.recoveryRun > 0 && canRecover } ?? position.recovering }


    var forecast: ProgressionForecast? {
        guard !completed else { return nil }
        if var future = scheduled, let goal = scheduleGoal {
            guard !future.retired else { return nil }
            let thresholds = PracticeSchedule.milestones(goal: goal)
            let lower = Double(thresholds[level])
            let upper = Double(thresholds[level + 1])
            let fraction = min(1, max(0, (future.progress - lower) / (upper - lower)))
            var successes = 0
            while future.progress < upper - 1e-9 {
                future.advance(success: true, goal: goal)
                successes += 1
            }
            return ProgressionForecast(days: successes == 0 ? nil : successes, fraction: fraction,
                                       nextLevel: level + 1, conditionalOnConfirmation: provisionalDays > 0)
        }
        let boundary = Double(level * target.interval)
        let fraction = max(0, min(1, 1 - (boundary - position.progress) / Double(target.interval)))
        var future = position
        var days = 0
        while future.level(target: target) < level + 1 {
            future.apply(.successful, target: target)
            days += 1
        }
        return ProgressionForecast(
            days: days == 0 ? nil : days, fraction: fraction, nextLevel: level + 1,
            conditionalOnConfirmation: provisionalDays > 0
        )
    }
}

/// Shared one-pass replay for live projections and the civil-day history chart.
struct LifecycleReplay {
    let lifecycle: ItemLifecycle
    let kind: DoAvoidKind
    let today: CivilDay
    private(set) var position = ProgressionPosition()
    private(set) var confirmed = ProgressionPosition()
    private(set) var provisionalDays = 0
    private(set) var eligibleOn: CivilDay?
    private(set) var retirementOn: CivilDay?
    private var scheduled = ScheduledPosition()
    private var confirmedSchedule = ScheduledPosition()

    init(lifecycle: ItemLifecycle, kind: DoAvoidKind, today: CivilDay) {
        self.lifecycle = lifecycle
        self.kind = kind
        self.today = today
    }

    var provisionalLevel: Bool {
        lifecycle.schedule == nil ? position.progress != confirmed.progress : scheduled.progress != confirmedSchedule.progress
    }


    static func outcome(kind: DoAvoidKind, entry: DayEntry?, day: CivilDay, today: CivilDay) -> DailyOutcome {
        if entry?.isMarked == true { return kind == .doItem ? .successful : .unsuccessful }
        if kind == .doItem, let completed = entry?.dailyCompletions, completed > 0 { return .partial }
        if day == today { return kind == .avoidItem ? .provisional : .pending }
        if kind == .doItem { return .unsuccessful }
        return entry?.avoidConfirmed == true ? .successful : .unconfirmed
    }

    mutating func advance(day: CivilDay, entry: DayEntry?) {
        let outcome = Self.outcome(kind: kind, entry: entry, day: day, today: today)
        if let schedule = lifecycle.schedule {
            guard lifecycle.isScheduled(day), !lifecycle.isMissingDuringRetirementGap(day, entry: entry),
                  retirementOn == nil, eligibleOn == nil else { return }
            let goal = schedule.goal
            let isFinal = day < today && day >= (lifecycle.appliesRetirementFrom ?? lifecycle.start)
            switch outcome {
            case .provisional, .pending, .partial:
                return
            case .unconfirmed:
                provisionalDays += 1
                scheduled.advance(success: true, goal: goal)
            case .successful, .unsuccessful:
                let success = outcome == .successful
                let enteringLevelZero = PracticeSchedule.level(progress: scheduled.progress, goal: goal) == 0
                scheduled.advance(success: success, goal: goal, canRetire: false)
                confirmedSchedule.advance(success: success, goal: goal, canRetire: isFinal,
                                          enteringLevelZero: enteringLevelZero)
                if confirmedSchedule.retired {
                    retirementOn = day
                } else if confirmedSchedule.progress >= Double(goal),
                          day >= (lifecycle.appliesRetirementFrom ?? lifecycle.start) {
                    eligibleOn = day
                }
            }
            return
        }
        // Today grants no avoidance credit until the day ends. Older unconfirmed evidence
        // still contributes conditionally under the existing progression rules.
        if outcome == .provisional { return }
        position.apply(outcome, target: lifecycle.target)
        if outcome == .unconfirmed {
            provisionalDays += 1
        } else {
            confirmed.apply(outcome, target: lifecycle.target)
        }
        if eligibleOn == nil, position.level(target: lifecycle.target) == 7,
           confirmed.level(target: lifecycle.target) == 7 {
            eligibleOn = day
        }
    }

    func projection(completed: Bool) -> LifecycleProjection {
        LifecycleProjection(target: lifecycle.target, position: position, confirmed: confirmed,
                            provisionalDays: provisionalDays, eligibleOn: eligibleOn, completed: completed,
                            scheduled: lifecycle.schedule == nil ? nil : scheduled, scheduleGoal: lifecycle.schedule?.goal,
                            missedAtLevelZero: confirmedSchedule.missedAtLevelZero)
    }
}

extension DoAvoidItem {
    func outcome(on day: CivilDay, asOf today: CivilDay) -> DailyOutcome {
        guard lifecycle.isScheduled(day), day <= today else { return .pending }
        return LifecycleReplay.outcome(kind: kind, entry: entries[day], day: day, today: today)
    }

    func projection(on today: CivilDay, through lastDay: CivilDay? = nil) -> LifecycleProjection {
        replay(on: today, through: lastDay)
            .projection(completed: lifecycle.trophy.map {
                lastDay == nil || $0.earnedOn <= min(today, lastDay ?? today)
            } ?? false)
    }

    func replay(on today: CivilDay, through lastDay: CivilDay? = nil) -> LifecycleReplay {
        let end = min(today, lastDay ?? today, lifecycle.closedOn ?? today)
        var replay = LifecycleReplay(lifecycle: lifecycle, kind: kind, today: today)
        if end >= lifecycle.start {
            for offset in 0...lifecycle.start.distance(to: end) {
                let day = lifecycle.start.advanced(by: offset)
                replay.advance(day: day, entry: entries[day])
            }
        }
        return replay
    }
}

#if DOAVOID_LAB
enum LabScenario: String, CaseIterable, Identifiable {
    case ideal = "Ideal progression"
    case one = "One-day setback"
    case three = "Three-day setback"
    case five = "Five-day setback"
    case full = "Full regression"
    case early = "Early-level resilience"
    case unattended = "Provisional Avoid"

    static let start = CivilDay(containing: Date(timeIntervalSince1970: 1_735_689_600), in: CivilDay.utc)
    var id: Self { self }

    func successDays(target: TargetLifetime) -> Int {
        switch self {
        case .ideal, .unattended: return target.rawValue
        case .early: return target.interval + 1
        case .five: return target.rawValue - 4
        default: return target.rawValue - 2
        }
    }

    func missDays(target: TargetLifetime) -> Int {
        switch self {
        case .ideal, .unattended: return 0
        case .one, .early: return 1
        case .three: return 3
        case .five: return 5
        case .full: return target.interval
        }
    }

    func item(target: TargetLifetime, kind: DoAvoidKind) -> DoAvoidItem {
        let kind = self == .unattended ? .avoidItem : kind
        var item = DoAvoidItem(title: kind == .doItem ? "Read ten pages" : "Late caffeine", kind: kind,
                               createdAt: Self.start.utcDate, timeZone: CivilDay.utc, target: target)
        let first = successDays(target: target)
        let resumes = first + missDays(target: target)
        for offset in 0..<(resumes + target.rawValue + 2) {
            let day = Self.start.advanced(by: offset)
            if offset >= first && offset < resumes {
                if kind == .avoidItem { item.recordOutcome(.unsuccessful, on: day, attempt: nil) }
            } else if kind == .doItem || self != .unattended || offset == first {
                item.recordOutcome(.successful, on: day, attempt: nil)
            }
        }
        return item
    }
}
#endif
