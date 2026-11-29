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
        case avoidInitialUnconfirmed = "AVOID unconfirmed at L0"
        case avoidInitialViolation = "AVOID violation at L0"
        case resumeMiss = "Miss after Resume"
        case allFailures = "All failures"
        case repeatedFailures = "Repeated failure runs"
        case archived = "Explicit archive"
        case twoMisses = "Two consecutive failures"
        case severeRecovery = "Recovery near L0"
        case recoverAtZero = "Recovery from zero"
        case sustained = "Sustained failures"
        case restart = "Restart after retirement"

        var id: Self { self }

        func outcome(at index: Int, goal: Int) -> Event {
            switch self {
            case .perfect: return .success
            case .earlyMiss: return index == 2 ? .failure : .success
            case .lateMiss: return index == goal - 1 ? .failure : .success
            case .consecutive, .twoMisses:
                let start = goal / 2 + 1
                return index >= start && index < start + (self == .twoMisses ? 2 : 3) ? .failure : .success
            case .alternating: return index.isMultiple(of: 2) ? .failure : .success
            case .recovery:
                let start = goal / 2 + 1
                return index >= start && index < start + Int(Double(goal) / 12) ? .failure : .success
            case .mostlyMissed: return index.isMultiple(of: 5) ? .success : .failure
            case .avoidToday: return index == goal ? .todayProvisional : .success
            case .avoidUnconfirmed: return index > goal / 2 ? .unconfirmed : .success
            case .allFailures, .avoidInitialViolation: return .failure
            case .avoidInitialUnconfirmed: return .unconfirmed
            case .sustained, .restart, .resumeMiss: return index > goal / 2 ? .failure : .success
            case .severeRecovery, .recoverAtZero:
                let peak = goal / 2
                let failures = self == .recoverAtZero
                    ? Int(ceil(Position.horizon(at: Double(peak), goal: goal)))
                    : Int(ceil(Position.horizon(at: Double(peak), goal: goal))) - 1
                return index > peak && index <= peak + failures ? .failure : .success
            case .archived: return index == 4 ? .failure : .success
            case .repeatedFailures:
                return [goal / 2, goal / 2 + 1, goal - 1, goal].contains(index) ? .failure : .success
            }
        }
    }

    enum Event: String {
        case restart = "Restart"
        case archive = "Explicit archive"
        case noOpportunity = "Unscheduled"
        case success = "Confirmed success"
        case pendingFailure = "Failure pending rollover"
        case failure = "Failure"
        case todayProvisional = "Today provisional"
        case unconfirmed = "Past unconfirmed"
    }

    enum Phase: String {
        case retired = "Retired"
        case active = "Open"
        case established = "Established"
        case archived = "Archived"
        case awaitingConfirmation = "Awaiting confirmation"
    }

    struct Position {
        private(set) var progress = 0.0
        private(set) var highWater = 0.0
        private(set) var failures = 0
        private(set) var recoveryRun = 0
        private var setbackStart = 0.0
        private(set) var retired = false

        static func horizon(at position: Double, goal: Int, base: Double = 4) -> Double {
            base + 2 * position / Double(goal)
        }

        mutating func advance(success: Bool, goal: Int) {
            guard !retired else { return }
            if success {
                failures = 0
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
                let wasLevelZero = ScheduleExperiment.level(progress: progress, goal: goal) == 0
                if failures == 0 { setbackStart = progress }
                failures += 1
                recoveryRun = 0
                let elapsed = min(1, Double(failures) / Self.horizon(at: setbackStart, goal: goal))
                progress = setbackStart * (1 - elapsed * elapsed)
                retired = wasLevelZero
            }
        }
    }

    struct Row: Identifiable {
        let date: CivilDay
        let opportunity: Int?
        let cycle: Int
        let cycleOpportunity: Int
        let highWater: Double
        let warnsForTomorrow: Bool
        let elapsedOpportunities: Int
        let elapsedDays: Int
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

    static func run(
        schedule: Schedule, pattern: Pattern, starting start: CivilDay = Self.start,
        observationDays: Int = 365, asOf today: CivilDay? = nil
    ) -> [Row] {
        let goal = schedule.goal
        var elapsedOpportunities = 0
        var cycle = 1
        var cycleOpportunity = 0
        var anchor = start
        var restartDate: CivilDay?
        var actual = Position()
        var estimate = Position()
        var rows: [Row] = []

        for offset in 0..<observationDays {
            let day = start.advanced(by: offset)
            if let today, day > today { break }
            let restarting = day == restartDate
            if restarting {
                cycle += 1
                cycleOpportunity = 0
                anchor = day.advanced(by: 1)
                actual = Position()
                estimate = Position()
            }
            let archives = pattern == .archived && elapsedOpportunities == 4
            let scheduled = !archives && !actual.retired && schedule.includes(day, starting: anchor)
            let index = scheduled ? elapsedOpportunities + 1 : nil
            let event: Event
            if restarting {
                event = .restart
            } else if archives {
                event = .archive
            } else if scheduled {
                let outcome = cycle == 1 ? pattern.outcome(at: cycleOpportunity + 1, goal: goal)
                    : pattern == .resumeMiss ? .failure : .success
                event = outcome == .failure && day == today ? .pendingFailure : outcome
            } else {
                event = .noOpportunity
            }
            if scheduled && event != .todayProvisional && event != .pendingFailure {
                elapsedOpportunities += 1
                cycleOpportunity += 1
            }
            if event == .success || event == .failure {
                actual.advance(success: event == .success, goal: goal)
            }
            if event == .success || event == .failure || event == .unconfirmed {
                estimate.advance(success: event != .failure, goal: goal)
            }
            let level = level(progress: actual.progress, goal: goal)
            let phase: Phase
            if archives {
                phase = .archived
            } else if actual.retired {
                phase = .retired
                if (pattern == .restart || pattern == .resumeMiss) && restartDate == nil { restartDate = day.advanced(by: 14) }
            } else if level == 7 {
                phase = .established
            } else if estimate.progress >= Double(goal) {
                phase = .awaitingConfirmation
            } else {
                phase = .active
            }
            let warnsForTomorrow = (phase == .active || phase == .awaitingConfirmation) && level == 0
                && event != .pendingFailure && event != .todayProvisional
                && schedule.includes(day.advanced(by: 1), starting: anchor)
            rows.append(Row(date: day, opportunity: index, cycle: cycle, cycleOpportunity: cycleOpportunity,
                            highWater: actual.highWater, warnsForTomorrow: warnsForTomorrow, elapsedOpportunities: elapsedOpportunities,
                            elapsedDays: offset + 1, event: event, confirmed: actual.progress,
                            conditional: estimate.progress, level: level, failureRun: actual.failures,
                            recoveryRun: actual.recoveryRun, phase: phase))
            if phase == .established || phase == .archived || event == .todayProvisional
                || (phase == .retired && (restartDate == nil || cycle > 1)) { break }
        }
        return rows
    }
}
#endif
