#if DOAVOID_LAB && DOAVOID_PRODUCTION
#error("Progression Lab must be excluded from production builds")
#endif
#if DOAVOID_LAB
import SwiftUI

struct ProgressionLab: View {
    @Environment(\.dismiss) private var dismiss
    @State private var scenario: LabScenario = .ideal
    @State private var target: TargetLifetime = .standard
    @State private var kind: DoAvoidKind = .doItem
    @State private var offset = 0.0
    @State private var sample = LabScenario.ideal.item(target: .standard, kind: .doItem)
    @State private var showsTable = false

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--lab-setback") {
            let afterSetback = LabScenario.five.successDays(target: .standard) + LabScenario.five.missDays(target: .standard)
            var fixture = LabScenario.five.item(target: .standard, kind: .doItem)
            fixture.recordOutcome(.unsuccessful, on: LabScenario.start.advanced(by: afterSetback), attempt: nil)
            _scenario = State(initialValue: .five)
            _sample = State(initialValue: fixture)
            _offset = State(initialValue: Double(afterSetback))
        }
        if arguments.contains("--lab-recovered") {
            _scenario = State(initialValue: .five)
            _sample = State(initialValue: LabScenario.five.item(target: .standard, kind: .doItem))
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
            Picker("Target lifetime", selection: $target) {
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
#endif
