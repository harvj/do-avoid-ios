import SwiftUI
import UIKit

struct TimelineView: View {
    @ObservedObject var store: DoAvoidStore
    let appearance: FieldAppearance
    @Binding var kind: DoAvoidKind
    @Binding var drafts: [HistoryDate: HistoryDraft]

    @State private var rows: [UUID: HistoryRow] = [:]
    @State private var offset = CGPoint.zero
    @State private var editing: HistoryDate?
    @State private var saveConflict = false
    @ScaledMetric(relativeTo: .caption) private var scaledCellWidth = 48.0
    @ScaledMetric(relativeTo: .caption) private var scaledNameWidth = 106.0

    private var cellWidth: CGFloat { max(44, scaledCellWidth) }
    private var rowHeight: CGFloat { max(44, scaledCellWidth * 0.88) }
    private var nameWidth: CGFloat { min(180, scaledNameWidth) }
    private var headerHeight: CGFloat { max(33, rowHeight * 0.7) }
    private var calendar: HistoryCalendar { HistoryCalendar(items: store.items, today: store.today) }
    private var items: [DoAvoidItem] { store.items.filter { $0.kind == kind } }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            if saveConflict {
                Text("The changes could not be saved. Your draft is still open.")
                    .font(.caption)
                    .padding(.vertical, 4)
            }
            GeometryReader { viewport in
                chart(in: viewport.size)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .onAppear(perform: rebuildRows)
        .onChange(of: kind) { _ in rebuildRows() }
        .onChange(of: store.items) { _ in rebuildRows() }
        .onChange(of: store.today) { _ in rebuildRows() }
        .onChange(of: drafts) { _ in rebuildRows() }
        .confirmationDialog(editingTitle, isPresented: Binding(
            get: { editing != nil },
            set: { if !$0 { editing = nil } }
        ), titleVisibility: .visible, presenting: editing) { date in
            Button(dateOutcomeLabel(.successful)) { stage(date, as: .successful) }
            Button(dateOutcomeLabel(.unsuccessful)) { stage(date, as: .unsuccessful) }
            if drafts[date] != nil {
                Button("Remove pending change") { updateDraft(nil, at: date) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var toolbar: some View {
        HStack {
            Picker("Behavior type", selection: $kind) {
                Text("DOs").tag(DoAvoidKind.doItem).accessibilityIdentifier("history.dos")
                Text("AVOIDs").tag(DoAvoidKind.avoidItem).accessibilityIdentifier("history.avoids")
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 225)
            .accessibilityIdentifier("history.type")
            Spacer()
            if drafts.isEmpty {
                Text("History").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("\(drafts.count) pending")
                    .font(.caption)
                    .accessibilityIdentifier("history.pending")
                Button("Cancel") { drafts.removeAll(); saveConflict = false }
                    .accessibilityIdentifier("history.cancel")
                Button("Save") {
                    if store.saveHistoryDrafts(drafts) {
                        drafts.removeAll()
                        saveConflict = false
                    } else {
                        saveConflict = true
                    }
                }
                .fontWeight(.semibold)
                .accessibilityIdentifier("history.save")
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
    }

    private func chart(in viewport: CGSize) -> some View {
        let calendar = calendar
        let selection = items
        let width = max(viewport.width, nameWidth + CGFloat(calendar.count) * cellWidth)
        let height = max(viewport.height, headerHeight + CGFloat(selection.count) * rowHeight)
        let columns = visibleRange(offset: offset.x, span: viewport.width, pitch: cellWidth, count: calendar.count)
        let visibleRows = visibleRange(offset: offset.y, span: viewport.height, pitch: rowHeight, count: selection.count)
        return ScrollViewReader { proxy in
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(width: width, height: height)
                    HStack {
                        Spacer(minLength: 0)
                        Color.clear.frame(width: 1, height: 1).id("history.latest")
                    }
                    .frame(width: width)
                    .accessibilityHidden(true)
                    ForEach(visibleRows, id: \.self) { index in
                        let item = selection[index]
                        ForEach(columns, id: \.self) { column in
                            let date = calendar.day(at: column)
                            let key = HistoryDate(item: item.id, day: date)
                            let x = CGFloat(column) * cellWidth
                            let y = CGFloat(index) * rowHeight
                            let aligned = x >= offset.x - 0.5 && y >= offset.y - 0.5
                            let inViewport = aligned && x + nameWidth - offset.x < viewport.width
                                && y + headerHeight - offset.y < viewport.height
                            TimelineCell(item: item, day: date, cell: rows[item.id]?[date] ?? .outside,
                                         appearance: appearance, pending: drafts[key] != nil,
                                         canInteract: inViewport) {
                                editing = key
                            }
                            .id(key)
                            .frame(width: cellWidth, height: rowHeight)
                            .offset(x: nameWidth + x, y: headerHeight + y)
                            .accessibilityHidden(!inViewport)
                            .allowsHitTesting(inViewport)
                        }
                    }
                }
                .frame(width: width, height: height, alignment: .topLeading)
                .background {
                    HistoryScrollPosition { position in
                        if offset != position { offset = position }
                    }
                }
            }
            .onAppear { proxy.scrollTo("history.latest", anchor: .topTrailing) }
            .clipped()
            .accessibilityIdentifier("history.calendar")
            .overlay(alignment: .topLeading) {
                pinnedLabels(selection: selection, calendar: calendar, columns: columns, visibleRows: visibleRows)
                    .allowsHitTesting(false)
            }
        }
    }

    private func pinnedLabels(selection: [DoAvoidItem], calendar: HistoryCalendar,
                              columns: Range<Int>, visibleRows: Range<Int>) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                Color(uiColor: .systemBackground)
                ForEach(visibleRows, id: \.self) { index in
                    let item = selection[index]
                    Text(item.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(2)
                        .frame(width: nameWidth - 12, height: rowHeight, alignment: .leading)
                        .padding(.horizontal, 6)
                        .accessibilityValue(item.isRetired ? "Archived" : "")
                        .offset(y: headerHeight + CGFloat(index) * rowHeight - offset.y)
                }
            }
            .frame(width: nameWidth)
            .clipped()
            ZStack(alignment: .topLeading) {
                Color(uiColor: .systemBackground)
                ForEach(columns, id: \.self) { column in
                    let date = calendar.day(at: column)
                    VStack(spacing: 0) {
                        if date.dayOfMonth == 1 || column == Int(ceil(offset.x / cellWidth)) {
                            Text(date.formattedMonth())
                                .font(.system(size: 8, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Text(date == calendar.today ? "Today" : date.dayOfMonth.formatted())
                            .font(.caption2.monospacedDigit())
                            .fontWeight(date == calendar.today ? .semibold : .regular)
                    }
                    .frame(width: cellWidth, height: headerHeight)
                    .overlay(alignment: .leading) {
                        if date.dayOfMonth == 1 { Divider().padding(.vertical, 5) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(date == calendar.today ? "Today, \(date.formatted())" : date.formatted())
                    .accessibilityIdentifier(date == calendar.today ? "history.today" : "")
                    .opacity(CGFloat(column) * cellWidth >= offset.x - 0.5 ? 1 : 0)
                    .offset(x: nameWidth + CGFloat(column) * cellWidth - offset.x)
                }
                Text("Item")
                    .font(.caption2.weight(.semibold))
                    .padding(.leading, 6)
                    .frame(width: nameWidth, height: headerHeight, alignment: .leading)
                    .background(Color(uiColor: .systemBackground))
            }
            .frame(height: headerHeight)
            .clipped()
        }
        .clipped()
    }

    private func visibleRange(offset: CGFloat, span: CGFloat, pitch: CGFloat, count: Int) -> Range<Int> {
        let start = min(count, max(0, Int(offset / pitch) - 4))
        let end = min(count, max(start, Int(ceil((offset + span) / pitch)) + 2))
        return start..<end
    }

    private func rebuildRows() {
        let grouped = Dictionary(grouping: drafts.values, by: { $0.date.item })
        rows = Dictionary(uniqueKeysWithValues: items.map { item in
            (item.id, HistoryRow(item: item, today: store.today, drafts: grouped[item.id] ?? []))
        })
    }

    private var editingTitle: String {
        guard let editing, let item = store.items.first(where: { $0.id == editing.item }) else { return "Reconcile day" }
        return "\(item.title) · \(editing.day.formatted())"
    }

    private func dateOutcomeLabel(_ outcome: DailyOutcome) -> String {
        if kind == .avoidItem { return outcome == .successful ? "Confirm avoidance" : "Record violation" }
        return outcome == .successful ? "Mark completed" : "Mark unsuccessful"
    }

    private func stage(_ date: HistoryDate, as outcome: DailyOutcome) {
        guard let item = store.items.first(where: { $0.id == date.item }),
              let draft = HistoryDraft(item: item, day: date.day, today: store.today, outcome: outcome) else { return }
        updateDraft(draft, at: date)
    }

    private func updateDraft(_ draft: HistoryDraft?, at date: HistoryDate) {
        guard drafts[date] != draft else { return }
        drafts[date] = draft
        saveConflict = false
        if appearance == .glass { UISelectionFeedbackGenerator().selectionChanged() }
    }
}

/// Reports the UIKit content offset, including programmatic jumps and both axes.
private struct HistoryScrollPosition: UIViewRepresentable {
    let changed: (CGPoint) -> Void

    func makeUIView(context: Context) -> Anchor { Anchor() }

    func updateUIView(_ view: Anchor, context: Context) {
        view.changed = changed
        view.report()
    }

    final class Anchor: UIView {
        var changed: ((CGPoint) -> Void)?
        private weak var scroll: UIScrollView?
        private var observation: NSKeyValueObservation?
        private var lastReported: CGPoint?

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observation = nil
            lastReported = nil
            scroll = nil
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor {
                if let scroll = view as? UIScrollView {
                    self.scroll = scroll
                    observation = scroll.observe(\.contentOffset, options: [.initial, .new]) { [weak self] _, _ in
                        self?.report()
                    }
                    return
                }
                ancestor = view.superview
            }
        }

        func report() {
            guard let scroll, changed != nil else { return }
            let point = CGPoint(x: max(0, scroll.contentOffset.x + scroll.adjustedContentInset.left),
                                y: max(0, scroll.contentOffset.y + scroll.adjustedContentInset.top))
            guard lastReported != point else { return }
            lastReported = point
            DispatchQueue.main.async { [weak self] in
                guard let self, self.lastReported == point else { return }
                self.changed?(point)
            }
        }
    }
}

private struct TimelineCell: View {
    let item: DoAvoidItem
    let day: CivilDay
    let cell: HistoryCell
    let appearance: FieldAppearance
    let pending: Bool
    let canInteract: Bool
    let edit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false

    private var accessibilityText: String {
        [cell.mark.label, cell.level.map { "Level \($0)" },
         cell.provisionalLevel ? "Provisional progression" : nil,
         pending ? "Pending change" : nil,
         cell.level == nil && cell.mark != .outside ? "Historical level unknown" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    var body: some View {
        Group {
            if cell.editable && canInteract {
                Button(action: edit) {
                    printedCell
                        .contentShape(Rectangle())
                        .background {
                            if appearance == .glass { GlassPressFeedback { pressed = $0 } }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Reconcile this day")
            } else {
                printedCell.accessibilityElement(children: .ignore)
            }
        }
        .overlay {
            if appearance == .glass, let level = cell.level {
                let motion = GlassPaneMotion(pressed: pressed, reduceMotion: reduceMotion)
                GlassOptics(material: GlassPaneMaterial(id: item.id, day: day),
                            reflectionScale: ProgressionSkin.ink(for: item.kind, level: level) == .white ? 0.45 : 1,
                            compression: motion.compression)
                    .animation(motion.animation, value: motion.compression)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel("\(item.title), \(day.formatted())")
        .accessibilityValue(accessibilityText)
        .accessibilityIdentifier(cell.editable ? "history.editable" : "history.cell")
    }

    private var printedCell: some View {
        ZStack {
            if let level = cell.level {
                ProgressionSkin.fill(for: item.kind, level: level)
            } else {
                Color(uiColor: .secondarySystemBackground)
            }
            if let symbol = cell.mark.symbol {
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(cell.level.map { ProgressionSkin.ink(for: item.kind, level: $0) } ?? .secondary)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if pending {
                Image(systemName: "pencil.circle.fill")
                    .font(.caption2)
                    .foregroundStyle(cell.level.map { ProgressionSkin.ink(for: item.kind, level: $0) } ?? .primary)
                    .padding(2)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .leading) {
            if day.dayOfMonth == 1 { Rectangle().fill(.primary.opacity(0.22)).frame(width: 1) }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.12)).frame(height: 1) }
    }
}
