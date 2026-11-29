#if DOAVOID_LAB && DOAVOID_PRODUCTION
#error("Progression Lab must be excluded from production builds")
#endif
#if DOAVOID_LAB
import SwiftUI
import Charts

struct ProgressionLab: View {
    @Environment(\.dismiss) private var dismiss
    @State private var scenario: LabScenario = .ideal
    @State private var target: TargetLifetime = .thirty
    @State private var kind: DoAvoidKind = .doItem
    @State private var offset = 0.0
    @State private var sample = LabScenario.ideal.item(target: .thirty, kind: .doItem)
    @State private var showsTable = false
    @State private var showsScheduleExperiment = false

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        _showsScheduleExperiment = State(initialValue: arguments.contains("--lab-schedule"))
        if arguments.contains("--lab-setback") {
            let afterSetback = LabScenario.five.successDays(target: .thirty) + LabScenario.five.missDays(target: .thirty)
            var fixture = LabScenario.five.item(target: .thirty, kind: .doItem)
            fixture.recordOutcome(.unsuccessful, on: LabScenario.start.advanced(by: afterSetback), attempt: nil)
            _scenario = State(initialValue: .five)
            _sample = State(initialValue: fixture)
            _offset = State(initialValue: Double(afterSetback))
        }
        if arguments.contains("--lab-recovered") {
            _scenario = State(initialValue: .five)
            _sample = State(initialValue: LabScenario.five.item(target: .thirty, kind: .doItem))
            _offset = State(initialValue: 62)
            _showsTable = State(initialValue: true)
        }
    }

    private var day: CivilDay { LabScenario.start.advanced(by: Int(offset)) }
    private var maximumOffset: Double { Double(target.rawValue * 2 + target.interval + 2) }
    private var projectedItem: DoAvoidItem {
        var item = sample
        item.awardIfEligible(on: day)
        return item
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("Engine", selection: $showsScheduleExperiment) {
                        Text("Daily engine").tag(false)
                        Text("Scheduled experiment").tag(true)
                    }
                    .pickerStyle(.segmented)

                    if showsScheduleExperiment {
                        ScheduleExperimentLab()
                    } else {
                        controls
                        let item = projectedItem
                        let state = item.projection(on: day)
                        if item.isRetired {
                            Label(item.lifecycle.trophy == nil ? "Archived attempt" : "Archived trophy",
                                  systemImage: item.lifecycle.trophy == nil ? "archivebox" : "trophy.fill")
                                .padding(.vertical)
                        } else {
                            BarView(item: item, projection: state, day: day, display: FieldDisplay()) {
                                if sample.lifecycle.trophy == nil { sample.toggleMarked(on: day) }
                            }
                            .frame(minHeight: 132)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            HStack {
                                Text("Level \(state.level) · \(state.position.progress, format: .number.precision(.fractionLength(2))) / \(state.target.rawValue)")
                                Spacer()
                                if state.position.canRecover && !state.completed {
                                    Text(state.position.recovering ? "Accelerating" : "Recovery available")
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                        actions
                        if showsTable {
                            Text("Swipe the table for recovery, clock and activity.")
                                .font(.caption).foregroundStyle(.secondary)
                            timeline
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Progression Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .onChange(of: scenario) { _ in reset() }
        .onChange(of: target) { _ in reset() }
        .onChange(of: kind) { _ in reset() }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("Scenario", selection: $scenario) {
                    ForEach(LabScenario.allCases) { Text($0.rawValue).tag($0) }
                }
                Spacer()
                Picker("Kind", selection: $kind) {
                    Text("Do").tag(DoAvoidKind.doItem)
                    Text("Avoid").tag(DoAvoidKind.avoidItem)
                }
                .disabled(scenario == .unattended)
            }
            Picker("Simulation duration", selection: $target) {
                ForEach(TargetLifetime.allCases) { Text("\($0.rawValue) days").tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                Button { offset = max(0, offset - 1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Previous day")
                Spacer()
                Text("Day \(Int(offset) + 1)").font(.subheadline.monospacedDigit())
                Spacer()
                Button { offset = min(maximumOffset, offset + 1) } label: { Image(systemName: "chevron.right") }
                    .accessibilityLabel("Next day")
            }
            Slider(value: $offset, in: 0...maximumOffset, step: 1) { Text("Simulated day") }
            Toggle("Day-by-day table", isOn: $showsTable)
        }
    }

    private var actions: some View {
        let item = projectedItem
        return VStack(alignment: .leading, spacing: 12) {
            if item.isRetired {
                Button("Reactivate at Level 1") {
                    sample = item
                    sample.reactivate(on: day, target: target)
                }
            } else if item.lifecycle.trophy != nil {
                Button("Acknowledge trophy and archive") {
                    sample = item
                    sample.archive(on: day)
                }
            }
            if item.kind == .avoidItem && day > sample.lifecycle.start && !item.isRetired {
                Button("Confirm past unmarked days") {
                    let count = sample.lifecycle.start.distance(to: day)
                    for offset in 0..<count {
                        let date = sample.lifecycle.start.advanced(by: offset)
                        if sample.entries[date]?.isMarked != true {
                            sample.recordOutcome(.successful, on: date, attempt: nil)
                        }
                    }
                }
            }
            if day > sample.lifecycle.start && !item.isRetired {
                Button("Change yesterday’s mark") { sample.toggleMarked(on: day.advanced(by: -1)) }
            }
            Button("Reset scenario") { reset() }.foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .font(.callout)
    }

    private var timeline: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .trailing, horizontalSpacing: 15, verticalSpacing: 8) {
                GridRow {
                    Text("Day"); Text("Position"); Text("Level"); Text("Best")
                    Text("Success"); Text("Setback"); Text("Recovery"); Text("Clock"); Text("Activity")
                }
                .fontWeight(.semibold)
                ForEach(max(0, Int(offset) - 9)...Int(offset), id: \.self) { index in
                    timelineRow(index)
                }
            }
            .font(.caption.monospacedDigit())
            .padding(.vertical, 4)
        }
    }

    private func timelineRow(_ index: Int) -> some View {
        let date = LabScenario.start.advanced(by: index)
        let item = projectedItem
        let state = item.projection(on: day, through: date)
        let recovery = state.position.recovering ? "Accelerating" : state.position.canRecover ? "Eligible" : "—"
        let clock = state.forecast?.days.map(String.init) ?? "—"
        let observation = day
        return GridRow {
            Text("\(index + 1)")
            Text(state.position.progress, format: .number.precision(.fractionLength(2)))
            Text("\(state.level)")
            Text(state.position.highWater, format: .number.precision(.fractionLength(2)))
            Text("\(state.position.successes)")
            Text("\(state.position.setbacks)")
            Text(recovery)
            Text(clock)
            Text(item.outcome(on: date, asOf: observation).rawValue.capitalized)
        }
    }

    private func reset() {
        sample = scenario.item(target: target, kind: kind)
        offset = 0
    }
}
private struct ScheduleExperimentLab: View {
    @State private var schedule: ScheduleExperiment.Schedule = .weekly
    @State private var pattern: ScheduleExperiment.Pattern = .recoverAtZero

    var body: some View {
        let rows = ScheduleExperiment.run(schedule: schedule, pattern: pattern)
        VStack(alignment: .leading, spacing: 12) {
            Picker("Simulation", selection: $pattern) {
                ForEach(ScheduleExperiment.Pattern.allCases) { Text($0.rawValue).tag($0) }
            }
            .accessibilityIdentifier("lab.schedule.pattern")
            Picker("Calendar", selection: $schedule) {
                ForEach(ScheduleExperiment.Schedule.allCases) { Text($0.rawValue).tag($0) }
            }
            .accessibilityIdentifier("lab.schedule")

            Text("Progress toward establishment")
                .font(.headline)
            HStack(alignment: .top, spacing: 9) {
                ForEach(ScheduleExperiment.comparison) { schedule in
                    plot(schedule)
                }
            }
            Text("Solid: confirmed. Dashed: what-if older avoidance were confirmed.")
                .font(.caption).foregroundStyle(.secondary)

            if let last = rows.last {
                Text("\(schedule.rawValue) · L\(last.level) · \(last.phase.rawValue)")
                    .font(.headline)
                    .accessibilityIdentifier("lab.schedule.result")
                Text("Ideal \(schedule.goal) · \(last.elapsedOpportunities) elapsed opportunities · \(last.elapsedDays) calendar days")
                    .font(.caption).foregroundStyle(.secondary)
            }

            LazyVStack(alignment: .leading, spacing: 7) {
                traceRow("Date", "Opp.", "Outcome", "Level / progress", "Run")
                    .fontWeight(.semibold)
                Divider()
                ForEach(rows) { row in
                    traceRow(row.date.formatted(includeYear: false),
                             row.opportunity.map(String.init) ?? "—",
                             row.phase == .retired && row.event == .noOpportunity ? "Inactive" : row.event.rawValue,
                             "L\(row.level) / \(row.confirmed.formatted(.number.precision(.fractionLength(2))))",
                             runLabel(row))
                        .foregroundStyle(row.event == .noOpportunity ? .secondary : .primary)
                        .overlay(alignment: .trailing) {
                            if row.warnsForTomorrow {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .accessibilityLabel("Missing tomorrow’s scheduled opportunity will retire this practice")
                            }
                        }
                }
            }
            .font(.caption.monospacedDigit())
        }
    }

    private func traceRow(_ date: String, _ opportunity: String, _ outcome: String, _ level: String, _ run: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Text(date).frame(width: 44, alignment: .leading)
            Text(opportunity).frame(width: 34, alignment: .leading)
            Text(outcome).frame(maxWidth: .infinity, alignment: .leading)
            Text(level).frame(maxWidth: .infinity, alignment: .leading)
            Text(run).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0).frame(width: 13).accessibilityHidden(true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func runLabel(_ row: ScheduleExperiment.Row) -> String {
        if row.event == .noOpportunity || row.event == .todayProvisional { return "—" }
        if row.phase != .active { return row.phase.rawValue }
        if row.failureRun > 0 { return "F\(row.failureRun)" }
        if row.recoveryRun > 0 { return "R\(row.recoveryRun)" }
        return "—"
    }

    private func plot(_ schedule: ScheduleExperiment.Schedule) -> some View {
        let rows = ScheduleExperiment.run(schedule: schedule, pattern: pattern)
        let points = rows.filter { $0.opportunity != nil }
        let end = points.last?.opportunity ?? 1
        let showsConditional = points.contains { $0.confirmed != $0.conditional }
        return VStack(alignment: .leading, spacing: 4) {
            Text(schedule.rawValue).font(.caption.weight(.semibold))
            Chart {
                if showsConditional {
                    LineMark(x: .value("Opportunity", 0), y: .value("Conditional", 0.0),
                             series: .value("Series", "Conditional"))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                LineMark(x: .value("Opportunity", 0), y: .value("Confirmed", 0.0),
                         series: .value("Series", "Confirmed"))
                    .foregroundStyle(Color.accentColor)
                ForEach(points) { row in
                    let index = row.opportunity ?? 0
                    if showsConditional {
                        LineMark(x: .value("Opportunity", index), y: .value("Conditional", row.conditional),
                                 series: .value("Series", "Conditional"))
                            .foregroundStyle(.secondary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    LineMark(x: .value("Opportunity", index), y: .value("Confirmed", row.confirmed),
                             series: .value("Series", "Confirmed"))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .chartXScale(domain: 0...end)
            .chartYScale(domain: 0...Double(schedule.goal))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 82)
            .padding(4)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel("\(schedule.rawValue) progress in opportunity units")
            Text("0–\(end) opp.").font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
#endif
