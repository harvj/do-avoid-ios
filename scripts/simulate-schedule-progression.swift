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
        var csv = ["schedule,pattern,date,opportunity,elapsed_opportunities,elapsed_calendar_days,outcome,confirmed,conditional,level,failure_run,recovery_run,phase"]
        var summary = [
            "# Schedule simulation results", "",
            "The experiment starts on January 1, 2025. Each cell shows final level, confirmed position, elapsed scheduled opportunities, and inclusive calendar days.",
            "Observations end after 365 civil days, at an explicit archive or establishment, or at the snapshot of an unfinished current day. Open and Awaiting confirmation are ongoing states.", "",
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
                                row.opportunity.map(String.init) ?? "", String(row.elapsedOpportunities), String(row.elapsedDays),
                                row.event.rawValue, decimal(row.confirmed),
                                decimal(row.conditional), String(row.level), String(row.failureRun),
                                String(row.recoveryRun), row.phase.rawValue].joined(separator: ","))
                }
                let conditional = last.confirmed == last.conditional ? "" : " (conditional \(decimal(last.conditional)))"
                results.append("L\(last.level), \(decimal(last.confirmed))\(conditional), \(last.elapsedOpportunities) opp. / \(last.elapsedDays) days, \(last.phase.rawValue)")
            }
            summary.append("| " + results.joined(separator: " | ") + " |")
        }
        summary += ["", "The day-by-day CSV includes unscheduled rows, civil dates, failure and recovery runs, and the conditional estimate."]
        try (csv.joined(separator: "\n") + "\n").write(to: directory.appendingPathComponent("day-by-day.csv"), atomically: true, encoding: .utf8)
        try (summary.joined(separator: "\n") + "\n").write(to: directory.appendingPathComponent("simulation-results.md"), atomically: true, encoding: .utf8)
        print("Verified schedules, milestones, recovery, date boundaries, open cycles, and production daily recurrence parity.")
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
                if schedule == .daily {
                    var production = ProgressionPosition()
                    var confirmed = ProgressionPosition()
                    for row in rows {
                        switch row.event {
                        case .success:
                            production.apply(.successful, target: .thirty)
                            confirmed.apply(.successful, target: .thirty)
                        case .failure:
                            production.apply(.unsuccessful, target: .thirty)
                            confirmed.apply(.unsuccessful, target: .thirty)
                        case .unconfirmed:
                            production.apply(.unconfirmed, target: .thirty)
                        case .noOpportunity, .todayProvisional, .archive: break
                        }
                        precondition(abs(production.progress - row.conditional) < 1e-8)
                        precondition(abs(confirmed.progress - row.confirmed) < 1e-8)
                    }
                }
            }
            for pattern: Experiment.Pattern in [.earlyMiss, .lateMiss, .consecutive, .recovery, .repeatedFailures] {
                let rows = Experiment.run(schedule: schedule, pattern: pattern)
                precondition(rows.last?.phase == .established)
                precondition(rows.last!.elapsedOpportunities > schedule.goal)
                precondition(rows.last!.elapsedDays > perfect.last!.elapsedDays)
            }
            let ongoing = Experiment.run(schedule: schedule, pattern: .allFailures, observationDays: 730)
            precondition(ongoing.last?.level == 0 && ongoing.last?.phase == .active)
            precondition(ongoing.last?.elapsedDays == 730 && ongoing.last!.elapsedOpportunities > schedule.goal)
            let archived = Experiment.run(schedule: schedule, pattern: .archived)
            precondition(archived.last?.phase == .archived && archived.last?.elapsedOpportunities == 4)
            precondition(archived.last?.opportunity == nil)
            precondition(Experiment.run(schedule: schedule, pattern: .avoidToday).last?.phase == .active)
            precondition(Experiment.run(schedule: schedule, pattern: .avoidUnconfirmed).last?.phase == .awaitingConfirmation)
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
