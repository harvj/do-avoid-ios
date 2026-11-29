#if DOAVOID_LAB
import Foundation

/// An isolated model for the Dev Lab. It does not project or mutate stored items.
enum ScheduleExperiment {
    enum Schedule: String, CaseIterable, Identifiable {
        case weekly = "Weekly"
        case twiceWeekly = "Twice weekly"
        case mwf = "MWF"
        case alternate = "Every other day"
        case fourWeekdays = "Four days weekly"
        case weekdays = "Weekdays"
        case sixWeekdays = "Six days weekly"
        case daily = "Daily"

        var id: Self { self }

        var opportunitiesPerWeek: Double {
            switch self {
            case .weekly: return 1
            case .twiceWeekly: return 2
            case .mwf: return 3
            case .alternate: return 3.5
            case .fourWeekdays: return 4
            case .weekdays: return 5
            case .sixWeekdays: return 6
            case .daily: return 7
            }
        }

        var goal: Int { ScheduleExperiment.goal(frequency: opportunitiesPerWeek) }

        func includes(_ day: CivilDay, starting start: CivilDay) -> Bool {
            guard day >= start else { return false }
            let weekday = ScheduleExperiment.calendar.component(.weekday, from: day.utcDate)
            switch self {
            case .weekly: return weekday == 2
            case .twiceWeekly: return weekday == 3 || weekday == 6
            case .mwf: return [2, 4, 6].contains(weekday)
            case .alternate: return start.distance(to: day).isMultiple(of: 2)
            case .fourWeekdays: return [2, 3, 5, 7].contains(weekday)
            case .weekdays: return (2...6).contains(weekday)
            case .sixWeekdays: return (2...7).contains(weekday)
            case .daily: return true
            }
        }

        func next(onOrAfter day: CivilDay, starting start: CivilDay) -> CivilDay {
            var candidate = max(day, start)
            while !includes(candidate, starting: start) { candidate = candidate.advanced(by: 1) }
            return candidate
        }
    }

    enum Pattern: String, CaseIterable, Identifiable {
        case perfect = "Perfect practice"
        case earlyMiss = "One early failure"
        case lateMiss = "One late failure"
        case consecutive = "Consecutive failures"
        case alternating = "Alternating outcomes"
        case recovery = "Recovery after regression"
        case mostlyMissed = "Mostly unsuccessful"
        case avoidToday = "AVOID today provisional"
        case avoidUnconfirmed = "AVOID past unconfirmed"
        case expired = "Expiration at L0"

        var id: Self { self }

        func outcome(at index: Int, goal: Int) -> Event {
            switch self {
            case .perfect: return .success
            case .earlyMiss: return index == 2 ? .failure : .success
            case .lateMiss: return index == goal - 1 ? .failure : .success
            case .consecutive:
                let start = goal / 2 + 1
                return index >= start && index < start + 3 ? .failure : .success
            case .alternating: return index.isMultiple(of: 2) ? .failure : .success
            case .recovery:
                let start = goal / 2 + 1
                return index >= start && index < start + Int(Double(goal) / 12) ? .failure : .success
            case .mostlyMissed: return index.isMultiple(of: 5) ? .success : .failure
            case .avoidToday: return index == goal ? .todayProvisional : .success
            case .avoidUnconfirmed: return index > goal / 2 ? .unconfirmed : .success
            case .expired: return .failure
            }
        }
    }

    enum Event: String {
        case noOpportunity = "Unscheduled"
        case success = "Confirmed success"
        case failure = "Failure"
        case todayProvisional = "Today provisional"
        case unconfirmed = "Past unconfirmed"
    }

    enum Phase: String {
        case active = "Open"
        case established = "Established"
        case expired = "Expired below L7"
        case awaitingConfirmation = "Awaiting confirmation"
    }

    struct Position {
        private(set) var progress = 0.0
        private(set) var highWater = 0.0
        private(set) var failures = 0
        private(set) var recoveryRun = 0
        private var setbackStart = 0.0
        private var recoveryCeiling = 0.0

        var canRecover: Bool { progress > 0 && progress < recoveryCeiling }

        /// Mirrors the production recurrence and substitutes the opportunity goal for its day target.
        mutating func advance(success: Bool, goal: Int) {
            let capacity = Double(goal)
            if success {
                failures = 0
                if canRecover {
                    recoveryRun += 1
                    progress = min(recoveryCeiling, progress + 1 + Double(recoveryRun - 1) * capacity / 30)
                } else {
                    recoveryRun = 0
                    progress = min(capacity, progress + 1)
                    highWater = max(highWater, progress)
                    recoveryCeiling = max(recoveryCeiling, progress)
                }
            } else {
                if failures == 0 { setbackStart = progress }
                failures += 1
                recoveryRun = 0
                let resilience = setbackStart / capacity
                let horizon = ceil(capacity / 6 * (0.4 + 0.6 * resilience))
                let elapsed = min(1, Double(failures) / horizon)
                progress = setbackStart * (1 - pow(elapsed, 2 + resilience))
                if progress == 0 { recoveryCeiling = 0 }
            }
        }
    }

    struct Row: Identifiable {
        let date: CivilDay
        let opportunity: Int?
        let event: Event
        let confirmed: Double
        let conditional: Double
        let level: Int
        let failureRun: Int
        let recoveryRun: Int
        let phase: Phase

        var id: CivilDay { date }
    }

    static let start = LabScenario.start
    static let comparison: [Schedule] = [.weekly, .mwf, .daily]
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = CivilDay.utc
        return calendar
    }()

    static func goal(frequency: Double) -> Int {
        Int((9 + 3 * frequency).rounded(.toNearestOrAwayFromZero))
    }

    static func milestones(goal: Int) -> [Int] {
        [0, 1] + (1...6).map { ($0 * goal + 5) / 6 }
    }

    static func level(progress: Double, goal: Int) -> Int {
        milestones(goal: goal).lastIndex { Double($0) <= progress + 1e-9 } ?? 0
    }

    static func run(schedule: Schedule, pattern: Pattern, starting start: CivilDay = Self.start) -> [Row] {
        let goal = schedule.goal
        var index = 0
        var day = start
        var actual = Position()
        var estimate = Position()
        var rows: [Row] = []

        while index < goal {
            let scheduled = schedule.includes(day, starting: start)
            if scheduled { index += 1 }
            let event = scheduled ? pattern.outcome(at: index, goal: goal) : .noOpportunity
            if event == .success || event == .failure {
                actual.advance(success: event == .success, goal: goal)
            }
            if event == .success || event == .failure || event == .unconfirmed {
                estimate.advance(success: event != .failure, goal: goal)
            }
            let level = level(progress: actual.progress, goal: goal)
            let phase: Phase
            if level == 7 {
                phase = .established
            } else if index == goal && event != .todayProvisional {
                phase = estimate.progress >= Double(goal) ? .awaitingConfirmation : .expired
            } else {
                phase = .active
            }
            rows.append(Row(date: day, opportunity: scheduled ? index : nil, event: event,
                            confirmed: actual.progress, conditional: estimate.progress, level: level,
                            failureRun: actual.failures, recoveryRun: actual.recoveryRun, phase: phase))
            day = day.advanced(by: 1)
        }
        return rows
    }
}
#endif
