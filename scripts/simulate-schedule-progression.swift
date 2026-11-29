import Foundation

@main
struct SimulateScheduleProgression {
    typealias Experiment = ScheduleExperiment

    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            print("Usage: simulate-schedule OUTPUT_DIRECTORY")
            throw CocoaError(.fileWriteInvalidFileName)
        }
        verify()
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        var csv = ["schedule,pattern,date,cycle,cycle_opportunity,opportunity,elapsed_opportunities,elapsed_calendar_days,outcome,confirmed,conditional,level,high_water,warns_for_tomorrow,failure_run,recovery_run,phase"]
        var summary = [
            "# Schedule simulation results", "",
            "The experiment starts on January 1, 2025. Each cell shows final level, confirmed position, elapsed scheduled opportunities, and inclusive calendar days.",
            "Observations end after 365 civil days, at retirement, explicit archive, or establishment, or at the snapshot of an unfinished current day. Open and Awaiting confirmation are ongoing states.", "",
            "| Pattern | " + Experiment.Schedule.allCases.map { "\($0.rawValue) (\($0.goal))" }.joined(separator: " | ") + " |",
            "| " + Array(repeating: "---", count: Experiment.Schedule.allCases.count + 1).joined(separator: " | ") + " |"
        ]

        for pattern in Experiment.Pattern.allCases {
            var results = [pattern.rawValue]
            for schedule in Experiment.Schedule.allCases {
                let rows = Experiment.run(schedule: schedule, pattern: pattern)
                let last = rows.last!
                for row in rows {
                    csv.append([schedule.rawValue, pattern.rawValue, formatter.string(from: row.date.utcDate),
                                String(row.cycle), String(row.cycleOpportunity), row.opportunity.map(String.init) ?? "", String(row.elapsedOpportunities), String(row.elapsedDays),
                                row.event.rawValue, decimal(row.confirmed),
                                decimal(row.conditional), String(row.level), decimal(row.highWater), String(row.warnsForTomorrow), String(row.failureRun),
                                String(row.recoveryRun), row.phase.rawValue].joined(separator: ","))
                }
                let conditional = last.confirmed == last.conditional ? "" : " (conditional \(decimal(last.conditional)))"
                results.append("L\(last.level), \(decimal(last.confirmed))\(conditional), \(last.elapsedOpportunities) opp. / \(last.elapsedDays) days, \(last.phase.rawValue)")
            }
            summary.append("| " + results.joined(separator: " | ") + " |")
        }
        summary += ["", "The day-by-day CSV includes unscheduled rows, civil dates, failure and recovery runs, and the conditional estimate."]
        try (csv.joined(separator: "\n") + "\n").write(to: directory.appendingPathComponent("day-by-day.csv"), atomically: true, encoding: .utf8)
        summary += calibration()
        try (summary.joined(separator: "\n") + "\n").write(to: directory.appendingPathComponent("simulation-results.md"), atomically: true, encoding: .utf8)
        print("Verified schedules, milestones, recovery, date boundaries, open cycles, retirement, restart, and recovery bounds.")
    }

    static func calibration() -> [String] {
        let schedules = Experiment.comparison
        var rows = ["", "## Regression calibration", "",
                    "Each cell shows the first loss as a share of current progress, then misses to visible L0 / retirement.",
                    "Peaks are 1, half the goal, or one below establishment. Each run uses consecutive failures.", "",
                    "| Curve | Peak | Weekly | MWF | Daily |", "| --- | --- | --- | --- | --- |"]
        for candidate in ["Previous", "Base 3", "Base 4 (selected)", "Base 5"] {
            for start in ["First success", "Mid-cycle", "Near L7"] {
                let values = schedules.map { schedule in
                    let goal = Double(schedule.goal)
                    let peak = start == "First success" ? 1 : start == "Mid-cycle" ? goal / 2 : goal - 1
                    let previous = candidate == "Previous"
                    let base = candidate == "Base 3" ? 3.0 : candidate == "Base 5" ? 5.0 : 4.0
                    let horizon = previous ? ceil(goal / 6 * (0.4 + 0.6 * peak / goal))
                        : Experiment.Position.horizon(at: peak, goal: schedule.goal, base: base)
                    let exponent = previous ? 2 + peak / goal : 2
                    let losses = (1...Int(ceil(horizon))).map { pow(min(1, Double($0) / horizon), exponent) }
                    let zero = losses.firstIndex { peak * (1 - $0) < 1 }! + 1
                    return "\(decimal(losses[0] * 100))% · \(zero) / \(zero + 1)"
                }
                rows.append("| " + ([candidate, start] + values).joined(separator: " | ") + " |")
            }
        }
        rows += ["", "## Recovery calibration", "",
                 "Starting at exactly zero with the mid-cycle high-water mark intact. Each entry is first gain / successful opportunities to regain the peak.", "",
                 "| Fraction of gap per success | Weekly | MWF | Daily |", "| --- | --- | --- | --- |"]
        for fraction in [1.0 / 3, 0.5, 2.0 / 3] {
            let values = schedules.map { schedule in
                let peak = Double(schedule.goal / 2)
                var gap = peak
                var count = 0
                repeat {
                    gap = max(0, gap - max(1, gap * fraction))
                    count += 1
                } while gap > 0
                return "\(decimal(peak - max(0, peak - max(1, peak * fraction)))) / \(count)"
            }
            rows.append("| " + ([decimal(fraction)] + values).joined(separator: " | ") + " |")
        }
        return rows
    }

    static func decimal(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func verify() {
        precondition((1...7).map { Experiment.goal(frequency: Double($0)) } == [12, 15, 18, 21, 24, 27, 30])
        precondition(Experiment.goal(frequency: 3.5) == 20)
        precondition(Experiment.milestones(goal: 12) == [0, 1, 2, 4, 6, 8, 10, 12])
        precondition(Experiment.milestones(goal: 18) == [0, 1, 3, 6, 9, 12, 15, 18])
        precondition(Experiment.milestones(goal: 30) == [0, 1, 5, 10, 15, 20, 25, 30])
        for schedule in Experiment.Schedule.allCases {
            let perfect = Experiment.run(schedule: schedule, pattern: .perfect)
            let checkpoints = perfect.filter { $0.opportunity != nil }
            precondition(checkpoints.count == schedule.goal)
            precondition(checkpoints.first?.level == 1)
            precondition(checkpoints.last?.level == 7 && checkpoints.last?.phase == .established)
            precondition(checkpoints.first?.date == schedule.next(onOrAfter: Experiment.start, starting: Experiment.start))
            for (level, index) in Experiment.milestones(goal: schedule.goal).enumerated().dropFirst() {
                precondition(checkpoints.first { $0.level == level }?.opportunity == index)
            }
            for pattern in Experiment.Pattern.allCases {
                let rows = Experiment.run(schedule: schedule, pattern: pattern)
                for (prior, row) in zip(rows, rows.dropFirst()) where row.event == .noOpportunity {
                    precondition(prior.confirmed == row.confirmed && prior.conditional == row.conditional)
                    precondition(prior.failureRun == row.failureRun && prior.recoveryRun == row.recoveryRun)
                }
                let outcomes = rows.filter { $0.event == .success && $0.recoveryRun > 0 }
                for row in outcomes {
                    precondition(row.confirmed <= row.highWater)
                }
            }
            let retired = Experiment.run(schedule: schedule, pattern: .sustained)
            let peak = schedule.goal / 2
            let misses = retired.filter { $0.event == .failure }
            precondition(misses.last?.phase == .retired && misses.last?.failureRun == 7)
            let warning = retired[retired.count - 2]
            precondition(warning.level == 0 && warning.warnsForTomorrow)
            precondition(misses.last?.warnsForTomorrow == false)
            precondition(misses.dropLast().allSatisfy { $0.phase == .active && $0.highWater == Double(peak) })
            let loss = zip([Double(peak)] + misses.map(\.confirmed), misses).map { $0 - $1.confirmed }
            precondition(zip(loss.prefix(5), loss.dropFirst().prefix(4)).allSatisfy { $0 < $1 })
            let zero = Experiment.run(schedule: schedule, pattern: .recoverAtZero)
            let firstRecovery = zero.firstIndex { $0.recoveryRun == 1 }!
            let resumed = zero[firstRecovery...].filter { $0.event == .success }
            precondition(zero[..<firstRecovery].last?.confirmed == 0)
            precondition(resumed.first!.confirmed > 1 && resumed.first!.level > 0)
            let recovery = Array(resumed.prefix { $0.recoveryRun > 0 })
            let gains = zip([0.0] + recovery.map(\.confirmed), recovery).map { $1.confirmed - $0 }
            precondition(gains.first! > gains.last!)
            precondition(zip(gains, gains.dropFirst()).allSatisfy { $0 >= $1 })
            precondition(recovery.last?.confirmed == Double(peak))
            precondition(resumed[recovery.count].confirmed == Double(peak + 1))
            let restarted = Experiment.run(schedule: schedule, pattern: .restart)
            let restart = restarted.first { $0.event == .restart }!
            precondition(restart.cycle == 2 && restart.confirmed == 0 && restart.highWater == 0)
            precondition(restart.cycleOpportunity == 0 && restart.failureRun == 0 && restart.recoveryRun == 0)
            precondition(restarted.first { $0.cycle == 2 && $0.event == .success }?.confirmed == 1)
            precondition(restarted.filter { $0.cycle == 1 }.prefix(retired.count).map(\.confirmed) == retired.map(\.confirmed))
            precondition(restarted.last?.phase == .established && restarted.last?.cycleOpportunity == schedule.goal)
            let firstDate = schedule.next(onOrAfter: Experiment.start, starting: Experiment.start)
            for pattern: Experiment.Pattern in [.allFailures, .avoidInitialViolation] {
                let today = Experiment.run(schedule: schedule, pattern: pattern, asOf: firstDate)
                precondition(today.last?.phase == .active && today.last?.event == .pendingFailure)
                precondition(today.last?.elapsedOpportunities == 0 && today.last?.warnsForTomorrow == false)
                let secondDate = schedule.next(onOrAfter: firstDate.advanced(by: 1), starting: Experiment.start)
                let finalized = Experiment.run(schedule: schedule, pattern: pattern, asOf: secondDate.advanced(by: 1))
                precondition(finalized.last?.level == 0 && finalized.last?.phase == .retired)
                precondition(finalized.last?.date == secondDate && finalized.last?.elapsedOpportunities == 2)
                precondition(finalized.filter { $0.warnsForTomorrow }.map(\.date) == [secondDate.advanced(by: -1)])
            }
            let unresolved = Experiment.run(schedule: schedule, pattern: .avoidInitialUnconfirmed)
            precondition(unresolved.last?.level == 0 && unresolved.last?.phase == .awaitingConfirmation)
            precondition(unresolved.allSatisfy { $0.confirmed == 0 && $0.failureRun == 0 })
            let fractional = Experiment.run(schedule: schedule, pattern: .alternating)
            precondition(fractional.contains { $0.level == 0 && $0.confirmed > 0 && $0.phase == .active })
            let resumeMiss = Experiment.run(schedule: schedule, pattern: .resumeMiss)
            precondition(resumeMiss.last?.phase == .retired && resumeMiss.last?.cycle == 2)
            precondition(resumeMiss.last?.cycleOpportunity == 2 && resumeMiss.last?.highWater == 0)
            var fractionalPosition = Experiment.Position()
            fractionalPosition.advance(success: true, goal: schedule.goal)
            fractionalPosition.advance(success: false, goal: schedule.goal)
            precondition(!fractionalPosition.retired && fractionalPosition.progress > 0 && fractionalPosition.progress < 1)
            fractionalPosition.advance(success: false, goal: schedule.goal)
            precondition(!fractionalPosition.retired && fractionalPosition.missedAtLevelZero)
            fractionalPosition.advance(success: false, goal: schedule.goal)
            precondition(fractionalPosition.retired && fractionalPosition.highWater == 1)
            var frozen = Experiment.Position()
            frozen.advance(success: false, goal: schedule.goal)
            frozen.advance(success: false, goal: schedule.goal)
            frozen.advance(success: true, goal: schedule.goal)
            precondition(frozen.retired && frozen.failures == 2 && frozen.progress == 0)
            let archived = Experiment.run(schedule: schedule, pattern: .archived)
            precondition(archived.last?.phase == .archived && archived.last?.elapsedOpportunities == 4)
            precondition(archived.last?.opportunity == nil)
            precondition(Experiment.run(schedule: schedule, pattern: .avoidToday).last?.phase == .active)
            precondition(Experiment.run(schedule: schedule, pattern: .avoidUnconfirmed).last?.phase == .awaitingConfirmation)
            let pending = Experiment.run(schedule: schedule, pattern: .avoidUnconfirmed)
            precondition(pending.filter { $0.event == .unconfirmed }.allSatisfy {
                $0.confirmed == Double(schedule.goal / 2) && $0.recoveryRun == 0
            })
            let recovered = Experiment.run(schedule: schedule, pattern: .recovery)
            precondition(recovered.contains { $0.recoveryRun >= 1 })
        }
        let iso = ISO8601DateFormatter()
        func civil(_ date: String, zone: TimeZone = CivilDay.utc) -> CivilDay {
            CivilDay(containing: iso.date(from: date)!, in: zone)
        }
        let leap = civil("2024-02-28T12:00:00Z")
        precondition(leap.advanced(by: 1).dayOfMonth == 29)
        precondition(Experiment.Schedule.alternate.next(onOrAfter: leap.advanced(by: 1), starting: leap).dayOfMonth == 1)
        let yearEnd = civil("2024-12-31T12:00:00Z")
        precondition(Experiment.Schedule.mwf.next(onOrAfter: yearEnd, starting: yearEnd).monthKey == 202501)
        let western = TimeZone(identifier: "America/Los_Angeles")!
        let beforeDST = civil("2025-03-08T20:00:00Z", zone: western)
        let afterDST = civil("2025-03-10T19:00:00Z", zone: western)
        precondition(beforeDST.distance(to: afterDST) == 2)
        precondition(Experiment.Schedule.alternate.includes(afterDST, starting: beforeDST))
        let instant = "2025-01-02T01:00:00Z"
        precondition(civil(instant, zone: western).advanced(by: 1) == civil(instant))
    }
}
