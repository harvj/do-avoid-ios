import SwiftUI

struct ItemDetailsView: View {
    @ObservedObject var store: DoAvoidStore
    let itemID: UUID

    @State private var showsHistory = false
    @State private var showsReconciliation = false
    @State private var showsReactivation = false
    @State private var guideExpanded = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }) {
            let projection = item.projection(on: store.today)
            Form {
                Section {
                    LabeledContent("Type", value: item.kind == .doItem ? "DO" : "AVOID")
                    LabeledContent("State", value: projection.completed ? "Level 7 · Complete" : "Level \(projection.level)")
                    LabeledContent("Cycle length", value: "\(projection.target.rawValue) days")
                    LabeledContent("Completed cycles", value: "\(item.trophyCount)")
                    if item.trophyCount > 0 {
                        trophyCollection(TrophyDisplay(completedCycles: item.trophyCount))
                    }
                    if store.today < item.lifecycle.start {
                        Text("Your next cycle starts \(item.lifecycle.start.formatted()).")
                            .foregroundStyle(.secondary)
                    }
                    if let forecast = projection.forecast, !item.isRetired {
                        LabeledContent("Next level", value: forecast.days.map {
                            "\($0) successful \($0 == 1 ? "day" : "days")"
                        } ?? "Awaiting confirmation")
                    }
                    if projection.position.canRecover && !projection.completed && !item.isRetired {
                        Label(projection.position.recovering ? "Recovery is accelerating" : "Recovery available",
                              systemImage: "arrow.up.right")
                    }
                    if let earned = item.lifecycle.trophy?.earnedOn {
                        Label("Trophy earned \(earned.formatted())", systemImage: "trophy.fill")
                    }
                    if item.isRetired { Label("Archived", systemImage: "archivebox") }

                }
                Section("Activity") {
                    Button("View and edit daily history") { showsHistory = true }
                    if item.kind == .avoidItem,
                       let bounds = store.dates(for: item, attempt: nil), bounds.lowerBound < store.today {
                        Button {
                            showsReconciliation = true
                        } label: {
                            Label("Review avoidance dates", systemImage: "circle.dotted")
                        }
                        if projection.provisionalDays > 0 {
                            Text("\(projection.provisionalDays) provisional \(projection.provisionalDays == 1 ? "day" : "days") in this attempt. Confirmed days can earn a trophy.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    DisclosureGroup("How to read the Field", isExpanded: $guideExpanded) {
                        FieldReadingGuide()
                    }
                }
                Section {
                    if item.isRetired {
                        if item.lifecycle.trophy == nil {
                            Button("Restore archived item") {
                                if store.setArchived(false, for: itemID) { dismiss() }
                            }
                        } else {
                            Button("Reactivate for a new cycle") {
                                showsReactivation = true
                            }
                        }
                    } else if projection.completed {
                        Button("Continue with a new cycle") {
                            if store.acknowledgeCompletion(for: itemID, continuing: true) { dismiss() }
                        }
                        Button("Stop and archive") {
                            if store.acknowledgeCompletion(for: itemID, continuing: false) { dismiss() }
                        }
                    } else {
                        Button("Archive this attempt") {
                            if store.setArchived(true, for: itemID) { dismiss() }
                        }
                    }
                } footer: {
                    if projection.completed && !item.isRetired {
                        Text("Your trophy and activity stay with this item. If you continue, the next 30-day cycle starts tomorrow.")
                    }
                }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showsHistory) {
                ItemHistoryView(store: store, itemID: itemID,
                                initialCycle: store.today < item.lifecycle.start ? item.pastLifecycles.indices.last : nil)
            }
            .sheet(isPresented: $showsReconciliation) {
                NavigationStack { AvoidReconciliationView(store: store, itemID: itemID, attempt: nil) }
            }
            .sheet(isPresented: $showsReactivation) {
                NavigationStack {
                    Form {
                        Button("Start at Level 1") {
                            if store.reactivate(itemID) {
                                showsReactivation = false
                                dismiss()
                            }
                        }
                        Text("Previous history and trophies stay with the item. The new attempt starts with zero progress.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .navigationTitle("Reactivate")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showsReactivation = false }
                        }
                    }
                }
            }
        }
    }

    private func trophyCollection(_ collection: TrophyDisplay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(TrophyTier.allCases.filter { collection[$0] > 0 }, id: \.self) { tier in
                HStack(spacing: 9) {
                    TrophyEmblem(tier: tier)
                        .scaleEffect(1.4)
                        .frame(width: 25, height: 24)
                    Text(tier.rawValue.capitalized)
                    Spacer()
                    Text(collection[tier].formatted()).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

}

struct FieldReadingGuide: View {
    static let entries = [
        (text: "DO marks a completion. AVOID marks a violation.", icon: "hand.tap"),
        (text: "The bar color shows the current level. Gold is Level 7.", icon: "square.stack"),
        (text: "The clock estimates successful days to the next level. Its ring shows progress within this level.", icon: "circle"),
        (text: "A dotted circle marks provisional avoidance. Confirm earlier dates to qualify for completion.", icon: "circle.dotted"),
        (text: "Setbacks can lower the level. Success speeds up recovery until the previous best is reached.", icon: "arrow.up.right"),
        (text: "The trophy by the clock marks a cycle awaiting your choice. The trophies below the title show your collection from previous cycles.", icon: "trophy"),
        (text: "Archived items stay in history and leave the active Field.", icon: "archivebox"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Self.entries.indices, id: \.self) { index in
                let entry = Self.entries[index]
                Label(entry.text, systemImage: entry.icon)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.vertical, 5)
    }
}

struct ItemHistoryView: View {
    @ObservedObject var store: DoAvoidStore
    let itemID: UUID
    @State private var attempt: Int?
    @State private var page = 0
    @State private var showsReconciliation = false

    init(store: DoAvoidStore, itemID: UUID, initialCycle: Int?) {
        self.store = store
        self.itemID = itemID
        _attempt = State(initialValue: initialCycle)
    }

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }),
           let bounds = store.dates(for: item, attempt: attempt) {
            let previous = attempt.map { item.pastLifecycles[$0] }
            let metadata = previous?.lifecycle ?? item.lifecycle
            let entries = previous.map { Dictionary(uniqueKeysWithValues: $0.entries.map { ($0.day, $0) }) } ?? item.entries
            let latest = max(bounds.lowerBound, bounds.upperBound.advanced(by: -page * 30))
            let oldest = max(bounds.lowerBound, latest.advanced(by: -29))
            Form {
                if !item.pastLifecycles.isEmpty {
                    Picker("Attempt", selection: $attempt) {
                        if store.dates(for: item, attempt: nil) != nil { Text("Latest").tag(nil as Int?) }
                        ForEach(item.pastLifecycles.indices.reversed(), id: \.self) { index in
                            Text("Attempt \(index + 1) · \(item.pastLifecycles[index].lifecycle.start.formatted())").tag(Optional(index))
                        }
                    }
                }
                if let original = metadata.originalTarget ?? (metadata.target == .thirty ? nil : metadata.target) {
                    LabeledContent("Original target", value: "\(original.rawValue) days")
                }
                if let trophy = metadata.trophy {
                    Label("Trophy earned \(trophy.earnedOn.formatted())", systemImage: "trophy.fill")
                }
                if item.kind == .avoidItem && bounds.lowerBound < store.today {
                    Button("Review avoidance dates") { showsReconciliation = true }
                }
                Section {
                    ForEach(0...oldest.distance(to: latest), id: \.self) { offset in
                        let day = latest.advanced(by: -offset)
                        dayRow(day, item: item, entry: entries[day])
                    }
                } header: {
                    Text("Daily activity")
                } footer: {
                    HStack {
                        Button("Newer dates") { page -= 1 }.disabled(page == 0)
                        Spacer()
                        Button("Earlier dates") { page += 1 }.disabled(oldest == bounds.lowerBound)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .navigationTitle("Activity history")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: attempt) { _ in page = 0 }
            .onChange(of: bounds) { _ in page = 0 }
            .sheet(isPresented: $showsReconciliation) {
                NavigationStack { AvoidReconciliationView(store: store, itemID: itemID, attempt: attempt) }
            }
        }
    }

    private func dayRow(_ day: CivilDay, item: DoAvoidItem, entry: DayEntry?) -> some View {
        let current = day == store.today
        let title = day.formatted()
        let state: DailyOutcome = entry?.isMarked == true
            ? (item.kind == .doItem ? .successful : .unsuccessful)
            : item.kind == .doItem ? .pending : entry?.avoidConfirmed == true ? .successful : .provisional
        return Menu {
            if item.kind == .doItem {
                outcomeButton("Completed", outcome: .successful, day: day)
                outcomeButton("Unmarked", outcome: .unsuccessful, day: day)
            } else {
                if !current { outcomeButton("Confirm avoidance", outcome: .successful, day: day) }
                outcomeButton("Record violation", outcome: .unsuccessful, day: day)
                outcomeButton(current ? "Clear violation" : "Set to provisional", outcome: .provisional, day: day)
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                    Spacer()
                    Text(label(state, kind: item.kind, current: current)).foregroundStyle(.secondary)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }
                if let note = entry?.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                if let count = entry?.count { Text("Count: \(count)").font(.footnote).foregroundStyle(.secondary) }
            }
            .foregroundStyle(.primary)
        }
    }

    private func label(_ outcome: DailyOutcome, kind: DoAvoidKind, current: Bool) -> String {
        if kind == .doItem { return outcome == .successful ? "Completed" : current ? "Pending" : "Unmarked" }
        switch outcome {
        case .successful: return "Confirmed"
        case .unsuccessful: return "Violation"
        default: return "Provisional"
        }
    }

    private func outcomeButton(_ title: String, outcome: DailyOutcome, day: CivilDay) -> some View {
        Button(title) { store.record(outcome, for: itemID, on: day, attempt: attempt) }
    }
}

struct AvoidReconciliationView: View {
    @ObservedObject var store: DoAvoidStore
    let itemID: UUID
    let attempt: Int?

    @Environment(\.dismiss) private var dismiss
    @State private var first: Date?
    @State private var last: Date?

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }),
           let bounds = store.dates(for: item, attempt: attempt), bounds.lowerBound < store.today {
            let earliest = bounds.lowerBound.utcDate
            let latest = min(bounds.upperBound, store.today.advanced(by: -1)).utcDate
            let start = min(max(earliest, first ?? earliest), latest)
            let end = max(start, min(last ?? latest, latest))
            Form {
                Section {
                    DatePicker("From", selection: Binding(get: { start }, set: { first = $0 }),
                               in: earliest...latest, displayedComponents: .date)
                    DatePicker("Through", selection: Binding(get: { end }, set: { last = $0 }),
                               in: start...latest, displayedComponents: .date)
                } footer: {
                    Text("Confirm dates when the avoidance was successful. Recorded violations stay in place. Use Activity history to correct individual dates.")
                }
                Button("Confirm date range") {
                    if store.confirmAvoidance(for: itemID,
                        from: CivilDay(containing: start, in: CivilDay.utc),
                        through: CivilDay(containing: end, in: CivilDay.utc), attempt: attempt) { dismiss() }
                }
            }
            .environment(\.timeZone, CivilDay.utc)
            .navigationTitle("Review avoidance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

struct ItemArchiveView: View {
    @ObservedObject var store: DoAvoidStore

    var body: some View {
        List {
            let archived = store.items.filter(\.isRetired)
            if archived.isEmpty {
                Text("Archived items and their trophies appear here.").foregroundStyle(.secondary)
            }
            ForEach(archived) { item in
                NavigationLink {
                    ItemDetailsView(store: store, itemID: item.id)
                } label: {
                    HStack {
                        let complete = item.lifecycle.trophy != nil
                        Image(systemName: complete ? "trophy.fill" : "archivebox")
                            .foregroundStyle(complete ? ProgressionSkin.fill(for: item.kind, level: 7) : .secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                            Text(complete ? "Completed · Trophy retained" : "Archived attempt")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Archive")
        .navigationBarTitleDisplayMode(.inline)
    }
}
