import SwiftUI

struct ItemDetailsView: View {
    @ObservedObject var store: DoAvoidStore
    let itemID: UUID

    @State private var showsHistory = false
    @State private var showsReconciliation = false
    @State private var showsReactivation = false
    @State private var showsArchiveConfirmation = false
    @State private var guideExpanded = false
    @Environment(\.dismiss) private var dismiss
    @State private var showsSchedule = false
    @State private var proposedSchedule = PracticeSchedule.daily

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }) {
            let projection = item.projection(on: store.today)
            let theme = ItemPresentationTheme(kind: item.kind, colorScheme: colorScheme)
            Form {
                if projection.completed && !item.isRetired {
                    Section {
                        Button("Established — Move on") {
                            if store.acknowledgeCompletion(for: itemID, continuing: false) { dismiss() }
                        }
                        .font(.body.weight(.semibold))
                        .listRowBackground(theme.surface)
                        Button("Keep practicing") {
                            if store.acknowledgeCompletion(for: itemID, continuing: true) { dismiss() }
                        }
                    } header: {
                        Text("Practice established")
                    } footer: {
                        Text("You established this behavior. Move it to the archive with its history, or begin another practice cycle tomorrow.")
                    }
                } else if item.isRetired && projection.completed {
                    Section {
                        Button("Practice again") { showsReactivation = true }
                    }
                }
                Section {
                    LabeledContent("Type") {
                        Text(item.kind == .doItem ? "DO" : "AVOID").foregroundStyle(theme.ink)
                    }
                    .listRowBackground(theme.surface)
                    LabeledContent("State", value: projection.completed ? "Level 7 · Established" : "Level \(projection.level)")
                    LabeledContent("Schedule", value: item.lifecycle.schedule?.title ?? "Daily")
                    if item.supportsDailyCompletions {
                        DailyRequirementPicker(selection: Binding(
                            get: { item.nextDailyRequirement ?? item.lifecycle.dailyRequirement(on: max(store.today, item.lifecycle.start)) },
                            set: { store.changeDailyRequirement(for: item.id, to: $0) }
                        ))
                    }
                    if let schedule = item.lifecycle.schedule {
                        LabeledContent("Ideal cycle", value: "\(schedule.goal) opportunities")
                        if !item.isRetired && !projection.completed {
                            let next = schedule.next(onOrAfter: store.today, starting: item.lifecycle.start)
                            LabeledContent("Next opportunity", value: next.formatted())
                        }
                    } else {
                        LabeledContent("Cycle length", value: "\(projection.target.rawValue) days")
                    }
                    if !projection.completed {
                        Button("Change schedule") {
                            proposedSchedule = item.lifecycle.schedule ?? .daily
                            showsSchedule = true
                        }
                    }
                    if projection.warnsOfRetirement(on: store.today, lifecycle: item.lifecycle) {
                        Label("Another miss tomorrow will retire this practice", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                    }
                    if store.today < item.lifecycle.start {
                        Text("Your next cycle starts \(item.lifecycle.start.formatted()).")
                            .foregroundStyle(.secondary)
                    }
                    if let forecast = projection.forecast, !item.isRetired {
                        LabeledContent("Next level", value: forecast.days.map {
                            "\($0) successful \(item.lifecycle.schedule == nil ? ($0 == 1 ? "day" : "days") : ($0 == 1 ? "opportunity" : "opportunities"))"
                        } ?? "Awaiting confirmation")
                    }
                    if projection.canRecover && !projection.completed && !item.isRetired {
                        Label(projection.recovering ? "Recovering toward previous progress" : "Recovery available",
                              systemImage: "arrow.up.right")
                    }
                    if item.isRetired {
                        if let archived = item.lifecycle.closedOn {
                            LabeledContent(item.lifecycle.automaticallyRetired == true ? "Retired on" : "Archived on", value: archived.formatted())
                        } else {
                            Label("Archived", systemImage: "archivebox")
                        }
                    }
                }
                Section("Activity") {
                    Button("View and edit daily history") { showsHistory = true }
                    if item.kind == .avoidItem,
                       let bounds = store.dates(for: item, attempt: nil), bounds.lowerBound < store.today,
                       item.canEditHistory(on: bounds.lowerBound, today: store.today) {
                        Button {
                            showsReconciliation = true
                        } label: {
                            Label("Review avoidance dates", systemImage: "circle.dotted")
                        }
                        if projection.provisionalDays > 0 {
                            Text("\(projection.provisionalDays) unconfirmed \(projection.provisionalDays == 1 ? "day" : "days") in this attempt. Confirm earlier dates to finish this cycle.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    DisclosureGroup("How to read the Field", isExpanded: $guideExpanded) {
                        FieldReadingGuide()
                    }
                }
                Section("Practice history") {
                    LabeledContent("Completed cycles", value: "\(item.trophyCount)")
                    if item.trophyCount > 0 {
                        trophyCollection(TrophyDisplay(completedCycles: item.trophyCount))
                    }
                    if let earned = item.lifecycle.trophy?.earnedOn {
                        LabeledContent("Established on", value: earned.formatted())
                    }
                }
                if !projection.completed {
                    Section {
                        if item.isRetired {
                            Button(item.lifecycle.automaticallyRetired == true ? "Resume" : "Restore archived item") {
                                if store.setArchived(false, for: itemID) { dismiss() }
                            }
                        } else {
                            Button("Archive this attempt") { showsArchiveConfirmation = true }
                        }
                    }
                }
            }
            .tint(theme.ink)
            .accessibilityHidden(showsArchiveConfirmation)
            .overlay {
                if showsArchiveConfirmation {
                    ItemContextPanel(kind: item.kind, title: item.title, subtitle: nil,
                                     message: "Archive this attempt and keep its daily history.",
                                     onDismiss: { showsArchiveConfirmation = false }) {
                        Button("Archive") {
                            if store.setArchived(true, for: itemID) {
                                showsArchiveConfirmation = false
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { ItemContextTitle(title: item.title, kind: item.kind) } }
            .navigationDestination(isPresented: $showsHistory) {
                ItemHistoryView(store: store, itemID: itemID,
                                initialCycle: store.today < item.lifecycle.start ? item.pastLifecycles.indices.last : nil)
            }
            .sheet(isPresented: $showsReconciliation) {
                NavigationStack { AvoidReconciliationView(store: store, itemID: itemID, attempt: nil) }
            }
            .sheet(isPresented: $showsSchedule) {
                NavigationStack {
                    Form {
                        ScheduleFields(schedule: $proposedSchedule,
                                       anchor: max(store.today, (item.lifecycle.closedOn ?? store.today).advanced(by: 1)))
                        Text("Changing the schedule starts a new cycle and keeps the current cycle in history.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button("Start new cycle") {
                            if store.startSchedule(proposedSchedule, for: itemID) { showsSchedule = false }
                        }
                        .disabled(!proposedSchedule.valid || item.lifecycle.schedule == proposedSchedule)
                    }
                    .tint(theme.ink)
                    .toolbar {
                        ToolbarItem(placement: .principal) { ItemContextTitle(title: "Schedule", kind: item.kind) }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showsSchedule = false }.tint(.primary)
                        }
                    }
                }
            }
            .sheet(isPresented: $showsReactivation) {
                NavigationStack {
                    Form {
                        Button("Start at Level 0") {
                            if store.reactivate(itemID) {
                                showsReactivation = false
                                dismiss()
                            }
                        }
                        Text("A fresh cycle starts at Level 0. Your previous practice stays in history.")
                            .font(.footnote).foregroundStyle(.secondary)
                            .listRowBackground(theme.surface)
                    }
                    .tint(theme.ink)
                    .navigationTitle("Practice again")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) { ItemContextTitle(title: "Practice again", kind: item.kind) }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showsReactivation = false }.tint(.primary)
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
        (text: "The clock estimates successful opportunities to the next level. Its ring shows progress within this level.", icon: "circle"),
        (text: "A dotted circle marks today’s provisional avoidance or earlier unconfirmed avoidance. Confirm earlier dates to qualify for completion.", icon: "circle.dotted"),
        (text: "Setbacks can lower the level. Recovery is fastest when you first resume after a substantial setback.", icon: "arrow.up.right"),
        (text: "Gold means a behavior is established. Tap it to move on or keep practicing.", icon: "checkmark.circle"),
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
    @State private var selectedDay: CivilDay?
    @Environment(\.colorScheme) private var colorScheme

    init(store: DoAvoidStore, itemID: UUID, initialCycle: Int?) {
        self.store = store
        self.itemID = itemID
        _attempt = State(initialValue: initialCycle)
    }

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }),
           let bounds = store.dates(for: item, attempt: attempt) {
            let theme = ItemPresentationTheme(kind: item.kind, colorScheme: colorScheme)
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
                if item.kind == .avoidItem && attempt == nil && bounds.lowerBound < store.today &&
                    item.canEditHistory(on: bounds.lowerBound, today: store.today) {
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
            .tint(theme.ink)
            .accessibilityHidden(selectedDay != nil)
            .overlay {
                if let day = selectedDay {
                    dayEditor(day, item: item, entry: entries[day])
                }
            }
            .navigationTitle("Activity history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { ItemContextTitle(title: "Activity history", kind: item.kind) } }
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
        let editable = attempt == nil && item.canEditHistory(on: day, today: store.today)
        let state = HistoryDraft.recordedOutcome(kind: item.kind, entry: entry, day: day, today: store.today)
        let row = VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                let lifecycle = attempt.map { item.pastLifecycles[$0].lifecycle } ?? item.lifecycle
                if item.kind == .doItem, (lifecycle.schedule?.cadence ?? .daily) == .daily, lifecycle.isScheduled(day) {
                    let required = entry?.dailyRequirement ?? lifecycle.dailyRequirement(on: day)
                    Text("\(entry?.completedCount ?? 0) of \(required)").foregroundStyle(.secondary)
                } else {
                    Text(label(state, kind: item.kind, current: current)).foregroundStyle(.secondary)
                }
                if editable {
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                        .foregroundStyle(ItemPresentationTheme(kind: item.kind, colorScheme: colorScheme).ink)
                }
            }
            if let note = entry?.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            if let count = entry?.count { Text("Count: \(count)").font(.footnote).foregroundStyle(.secondary) }
        }
        return Group {
            if editable {
                Button { selectedDay = day } label: { row }
                    .buttonStyle(.plain)
            } else {
                row
            }
        }
    }

    private func dayEditor(_ day: CivilDay, item: DoAvoidItem, entry: DayEntry?) -> some View {
        let current = day == store.today
        let state = HistoryDraft.recordedOutcome(kind: item.kind, entry: entry, day: day, today: store.today)
        return ItemContextPanel(kind: item.kind, title: item.title, subtitle: day.formatted(),
                                message: entry?.dailyRequirement.map { "\(entry?.completedCount ?? 0) of \($0)" }
                                    ?? label(state, kind: item.kind, current: current),
                                onDismiss: { selectedDay = nil }) {
            if item.supportsDailyCompletions,
               item.lifecycle.schedule == .daily || entry?.dailyRequirement != nil
                   || item.lifecycle.dailyRequirement(on: day) > 1 {
                let required = item.lifecycle.dailyRequirement(on: day)
                ForEach(0...required, id: \.self) { count in
                    Button("\(count) of \(required)") {
                        if let draft = HistoryDraft(item: item, day: day, today: store.today, completedCount: count) {
                            _ = store.saveHistoryDrafts([draft.date: draft])
                        }
                        selectedDay = nil
                    }
                }
            } else if item.kind == .doItem {
                outcomeButton("Completed", outcome: .successful, day: day)
                outcomeButton("Unmarked", outcome: .unsuccessful, day: day)
            } else {
                if !current { outcomeButton("Confirm avoidance", outcome: .successful, day: day) }
                outcomeButton("Record violation", outcome: .unsuccessful, day: day)
                if current && state == .unsuccessful { outcomeButton("Clear violation", outcome: .provisional, day: day) }
            }
        }
    }

    private func label(_ outcome: DailyOutcome, kind: DoAvoidKind, current: Bool) -> String {
        if kind == .doItem {
            if outcome == .successful { return "Completed" }
            if outcome == .unsuccessful { return "Not completed" }
            return current ? "Pending" : "Unmarked"
        }
        switch outcome {
        case .successful: return "Confirmed"
        case .unsuccessful: return "Violation"
        case .provisional: return "Provisional"
        default: return "Unconfirmed"
        }
    }

    private func outcomeButton(_ title: String, outcome: DailyOutcome, day: CivilDay) -> some View {
        Button(title) {
            store.record(outcome, for: itemID, on: day, attempt: attempt)
            selectedDay = nil
        }
    }
}

struct AvoidReconciliationView: View {
    @ObservedObject var store: DoAvoidStore
    let itemID: UUID
    let attempt: Int?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var first: Date?
    @State private var last: Date?

    var body: some View {
        if let item = store.items.first(where: { $0.id == itemID }),
           let bounds = store.dates(for: item, attempt: attempt), bounds.lowerBound < store.today {
            let theme = ItemPresentationTheme(kind: item.kind, colorScheme: colorScheme)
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
                .listRowBackground(theme.surface)
            }
            .tint(theme.ink)
            .environment(\.timeZone, CivilDay.utc)
            .navigationTitle("Review avoidance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { ItemContextTitle(title: "Review avoidance", kind: item.kind) }
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.tint(.primary) }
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
                Text("Archived behaviors and their practice history appear here.").foregroundStyle(.secondary)
            }
            ForEach(archived) { item in
                NavigationLink {
                    ItemDetailsView(store: store, itemID: item.id)
                } label: {
                    HStack {
                        let complete = item.lifecycle.trophy != nil
                        Image(systemName: complete ? "checkmark.circle.fill" : "archivebox")
                            .foregroundStyle(complete ? ProgressionSkin.fill(for: item.kind, level: 7) : .secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                            Text(complete ? "Established" : "Archived attempt")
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

/// A ring distinguishes silver. Gold adds a sparkle to the ring and cup.
private struct TrophyEmblem: View {
    let tier: TrophyTier

    private var metal: Color {
        switch tier {
        case .yellow: return Color(red: 0.98, green: 0.81, blue: 0.26)
        case .silver: return Color(red: 0.86, green: 0.91, blue: 0.96)
        case .gold: return Color(red: 1, green: 0.66, blue: 0.19)
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.18))
            if tier != .yellow {
                Circle().strokeBorder(metal.opacity(0.85), lineWidth: 0.7).padding(1.4)
            }
            Image(systemName: "trophy.fill")
                .resizable()
                .scaledToFit()
                .padding(tier == .yellow ? 3 : 4.4)
            if tier == .gold {
                Image(systemName: "sparkle")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .foregroundStyle(metal)
        .frame(width: 17, height: 16)
        .accessibilityHidden(true)
    }
}
