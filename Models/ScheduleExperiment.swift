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

        private var practiceSchedule: PracticeSchedule {
            switch self {
            case .weekly: return PracticeSchedule(cadence: .custom, weekdays: [2])
            case .twiceWeekly: return PracticeSchedule(cadence: .custom, weekdays: [3, 6])
            case .mwf: return PracticeSchedule(cadence: .custom, weekdays: [2, 4, 6])
            case .alternate: return PracticeSchedule(cadence: .alternate)
            case .fourWeekdays: return PracticeSchedule(cadence: .custom, weekdays: [2, 3, 5, 7])
            case .weekdays: return PracticeSchedule(cadence: .custom, weekdays: Set(2...6))
            case .sixWeekdays: return PracticeSchedule(cadence: .custom, weekdays: Set(2...7))
            case .daily: return .daily
            }
        }

        var goal: Int { practiceSchedule.goal }

        func includes(_ day: CivilDay, starting start: CivilDay) -> Bool {
            practiceSchedule.includes(day, starting: start)
        }

        func next(onOrAfter day: CivilDay, starting start: CivilDay) -> CivilDay {
            practiceSchedule.next(onOrAfter: day, starting: start)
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

    typealias Position = ScheduledPosition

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
    static func goal(frequency: Double) -> Int { PracticeSchedule.goal(frequency: frequency) }
    static func milestones(goal: Int) -> [Int] { PracticeSchedule.milestones(goal: goal) }
    static func level(progress: Double, goal: Int) -> Int { PracticeSchedule.level(progress: progress, goal: goal) }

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
            let warnsForTomorrow = (phase == .active || phase == .awaitingConfirmation) && level == 0 && actual.missedAtLevelZero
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
