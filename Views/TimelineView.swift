import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass
#if DOAVOID_LAB
import OSLog
#endif

struct TimelineView: View {
    @ObservedObject var store: DoAvoidStore
    let appearance: FieldAppearance
    @Binding var kind: DoAvoidKind
    @Binding var drafts: [HistoryDate: HistoryDraft]
    @Binding var zoom: Double
    @Binding var savedPosition: CGPoint?

    @State private var rows: [UUID: HistoryRow] = [:]
    @State private var offset = CGPoint.zero
    @State private var editing: HistoryDate?
    @State private var saveConflict = false
    @State private var showsLegend = false
    @State private var showsDrafts = false
    @State private var scrollRequest: ScrollRequest?
    @State private var zooming = false
    @State private var pinchStart = 1.0
    @State private var pinchPosition = CGPoint.zero
    @State private var pinchFocus = CGPoint.zero
    @State private var viewportSize = CGSize.zero
    @State private var touchedDate: HistoryDate?
    @State private var pressedDate: HistoryDate?
    @ScaledMetric(relativeTo: .caption) private var scaledCellWidth = 48.0
    @ScaledMetric(relativeTo: .caption) private var scaledNameWidth = 106.0

    private let tileGap: CGFloat = 3
    private let minimumZoom = 0.75
    private let maximumZoom = 2.5

    private var cellWidth: CGFloat { max(44, scaledCellWidth) * zoom }
    private var rowHeight: CGFloat { max(44, scaledCellWidth * 0.88) * zoom }
    private var nameWidth: CGFloat { min(180, scaledNameWidth) }
    private var headerHeight: CGFloat { max(33, scaledCellWidth * 0.62) }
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
                    .onAppear { viewportSize = viewport.size }
                    .onChange(of: viewport.size) { viewportSize = $0 }
            }
        }
        .background(Color(uiColor: .systemBackground))
        .onAppear(perform: rebuildRows)
        .onChange(of: kind) { _ in rebuildRows() }
        .onChange(of: store.items) { _ in rebuildRows() }
        .onChange(of: store.today) { _ in rebuildRows() }
        .onChange(of: drafts) { _ in rebuildRows() }
        .accessibilityHidden(editing != nil)
        .overlay {
            if let date = editing, let item = items.first(where: { $0.id == date.item }) {
                editor(for: date, item: item)
            }
        }
        .sheet(isPresented: $showsDrafts) {
            NavigationStack {
                List(drafts.values.sorted {
                    ($0.date.day, $0.date.item.uuidString) < ($1.date.day, $1.date.item.uuidString)
                }, id: \.date) { draft in
                    if let item = store.items.first(where: { $0.id == draft.date.item }) {
                        VStack(alignment: .leading) {
                            Text("\(item.title) · \(draft.date.day.formatted())")
                            Text(inspection(for: draft.date)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("Pending corrections")
                .toolbar { Button("Done") { showsDrafts = false } }
            }
        }
    }

    private func editor(for date: HistoryDate, item: DoAvoidItem) -> some View {
        let editable = item.canEditHistory(on: date.day, today: store.today)
        let stored = HistoryDraft.recordedOutcome(kind: item.kind, entry: item.entries[date.day], day: date.day, today: store.today)
        let choices = HistoryDraft.choices(kind: item.kind, day: date.day, today: store.today)
            .filter { $0 != stored && $0 != drafts[date]?.outcome }

        return ItemContextPanel(kind: item.kind, title: item.title, subtitle: date.day.formatted(),
                                message: inspection(for: date), dismissTitle: editable ? "Cancel" : "Done", onDismiss: { editing = nil }) {
            if editable && item.supportsDailyCompletions,
               item.lifecycle.schedule == .daily || item.entries[date.day]?.dailyRequirement != nil
                   || item.lifecycle.dailyRequirement(on: date.day) > 1 {
                let required = item.lifecycle.dailyRequirement(on: date.day)
                let current = drafts[date]?.completedCount ?? item.entries[date.day]?.completedCount ?? 0
                HStack(spacing: 6) {
                    ForEach(0...required, id: \.self) { count in
                        Button("\(count)") {
                            updateDraft(HistoryDraft(item: item, day: date.day, today: store.today, completedCount: count), at: date)
                            editing = nil
                        }
                        .accessibilityLabel("\(count) of \(required)")
                        .disabled(count == current)
                    }
                }
            } else if editable {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        editorActions(choices, for: date, kind: item.kind)
                    }
                    VStack(spacing: 4) {
                        editorActions(choices, for: date, kind: item.kind)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func editorActions(_ choices: [DailyOutcome], for date: HistoryDate, kind: DoAvoidKind) -> some View {
        ForEach(choices, id: \.self) { outcome in
            Button(dateOutcomeLabel(outcome, kind: kind)) {
                stage(date, as: outcome)
                editing = nil
            }
        }
        if drafts[date] != nil {
            Button("Remove pending change") {
                updateDraft(nil, at: date)
                editing = nil
            }
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("History key").font(.headline)
                Spacer()
                Button("Done") { showsLegend = false }
                    .accessibilityIdentifier("history.key.done")
            }
            Label("Successful", systemImage: "checkmark")
            HStack { HistoryFailureSymbol(); Text("Unsuccessful") }
            HStack {
                Circle().fill(.secondary).frame(width: 3, height: 3).frame(width: 12)
                Text("Corner dot: unrecorded DO counted as missed")
            }
            Label("Provisional today or unconfirmed AVOID history", systemImage: "circle.dotted")
            Label("Inactive", systemImage: "minus")
            Label("History unknown", systemImage: "questionmark")
            Label("Completed, awaiting acknowledgment", systemImage: "hourglass")
            Text("Blank neutral tiles precede creation. Blank colored tiles have no recorded outcome. Today is labeled above its column.")
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
        .padding()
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
            Spacer(minLength: 4)
            zoomControl("Zoom out", symbol: "minus.magnifyingglass", direction: -1, disabled: zoom <= minimumZoom)
            zoomControl("Zoom in", symbol: "plus.magnifyingglass", direction: 1, disabled: zoom >= maximumZoom)
            Button {
                showsLegend.toggle()
            } label: {
                Image(systemName: "info.circle").frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("History key")
            .popover(isPresented: $showsLegend) { legend }
            if !drafts.isEmpty {
                Button("\(drafts.count) pending") { showsDrafts = true }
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
                            let inViewport = x + cellWidth > offset.x && y + rowHeight > offset.y
                                && x + nameWidth - offset.x < viewport.width
                                && y + headerHeight - offset.y < viewport.height
                            TimelineCell(item: item, day: date, cell: rows[item.id]?[date] ?? .outside,
                                         appearance: appearance, today: calendar.today, gap: tileGap,
                                         tileHeight: rowHeight - tileGap,
                                         pending: drafts[key] != nil, pressed: pressedDate == key) {
                                open(key)
                            }
                            .id(key)
                            .frame(width: cellWidth, height: rowHeight)
                            .offset(x: nameWidth + x, y: headerHeight + y)
                            .accessibilityHidden(!inViewport)
                        }
                    }
                }
                .frame(width: width, height: height, alignment: .topLeading)
                .contentShape(Rectangle())
                .background {
                    HistoryScrollPosition(request: scrollRequest, contentSize: CGSize(width: width, height: height), changed: { position in
                        if offset != position { offset = position }
                        if !zooming { savedPosition = position }
                    }, pinch: handlePinch, touch: { phase, point, content in
                        routeTouch(phase, point: point, content: content, viewport: viewport)
                    })
                }
            }
            .onAppear {
                if let savedPosition {
                    scrollRequest = ScrollRequest(position: savedPosition)
                } else {
                    proxy.scrollTo("history.latest", anchor: .topTrailing)
                }
            }
            .clipped()
            .accessibilityIdentifier("history.calendar")
            .overlay(alignment: .topLeading) {
                pinnedLabels(selection: selection, calendar: calendar, columns: columns, visibleRows: visibleRows)
                    .allowsHitTesting(false)
            }
        }
    }

    private func routeTouch(_ phase: HistoryTouchPhase, point: CGPoint, content: CGPoint, viewport: CGSize) {
        let initial = touchedDate
        if phase != .down {
            touchedDate = nil
            pressedDate = nil
        }
        guard phase != .cancel, !zooming,
              point.x >= nameWidth, point.y >= headerHeight,
              point.x < viewport.width, point.y < viewport.height else {
            if phase == .up { historyGestureLog("Release outside calendar tiles or during pinch") }
            return
        }
        let column = Int(floor((content.x - nameWidth) / cellWidth))
        let row = Int(floor((content.y - headerHeight) / rowHeight))
        guard (0..<calendar.count).contains(column), items.indices.contains(row) else {
            if phase == .up { historyGestureLog("Release did not hit an item/date") }
            return
        }
        let item = items[row]
        let day = calendar.day(at: column)
        let key = HistoryDate(item: item.id, day: day)
        if phase == .up {
            guard initial == key else {
                historyGestureLog("Release no longer matches the tile at touch-down")
                return
            }
            open(key)
        } else {
            touchedDate = key
            if appearance == .glass && item.canEditHistory(on: day, today: store.today) { pressedDate = key }
        }
    }

    private func open(_ key: HistoryDate) {
        guard !zooming, let item = items.first(where: { $0.id == key.item }) else {
            historyGestureLog("Cell activation suppressed")
            return
        }
        let relativeDay = key.day.distance(to: store.today)
        let editable = item.canEditHistory(on: key.day, today: store.today)
        historyGestureLog("Cell action: \(item.kind.rawValue), days ago \(relativeDay), editable \(editable)")
        editing = key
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

    private func inspection(for date: HistoryDate) -> String {
        guard let item = store.items.first(where: { $0.id == date.item }) else { return "" }
        let status = item.historyCycleStatus(on: date.day, today: store.today)
        let original = HistoryRow(item: item, today: store.today)[date.day]
        let displayed = rows[item.id] ?? HistoryRow(
            item: item, today: store.today, drafts: drafts.values.filter { $0.date.item == item.id }
        )
        let level = displayed[date.day].level.map { "Level \($0)" } ?? "No known level"
        let type = item.kind == .doItem ? "DO" : "AVOID"
        var lines = ["\(type) · \(level) · \(status)", "Recorded outcome: \(original.mark.label)"]
        if let count = original.dailyCount { lines.append(count) }
        if let draft = drafts[date] {
            lines.append("Pending: \(draft.countLabel ?? dateOutcomeLabel(draft.outcome, kind: item.kind))")
        }
        if !original.editable {
            lines.append(status == "Completion awaiting acknowledgment"
                         ? "Acknowledge completion in the Field to protect the earned achievement."
                         : "This date is available for inspection.")
        } else if item.kind == .avoidItem && date.day == store.today {
            lines.append("Today remains provisional until the day ends if there is no violation.")
        }
        return lines.joined(separator: "\n")
    }

    private func dateOutcomeLabel(_ outcome: DailyOutcome, kind: DoAvoidKind) -> String {
        switch (kind, outcome) {
        case (.doItem, .successful): return "Mark completed"
        case (.doItem, .unsuccessful): return "Mark unsuccessful"
        case (.doItem, _): return "Set to unrecorded"
        case (.avoidItem, .successful): return "Confirm avoidance"
        case (.avoidItem, .unsuccessful): return "Record violation"
        case (.avoidItem, _): return "Clear violation"
        }
    }

    private func zoomControl(_ label: String, symbol: String, direction: Double, disabled: Bool) -> some View {
        Button {
            let focus = CGPoint(x: (nameWidth + viewportSize.width) / 2,
                                y: (headerHeight + viewportSize.height) / 2)
            let steps = zoom * 4
            let target = direction > 0 ? floor(steps) + 1 : ceil(steps) - 1
            setZoom(target / 4, from: zoom, position: offset, initialFocus: focus, focus: focus)
        } label: {
            Image(systemName: symbol).frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((zoom * 100).rounded())) percent")
        .disabled(disabled)
    }

    private func handlePinch(_ state: UIGestureRecognizer.State, scale: CGFloat, focus: CGPoint, position: CGPoint) {
        switch state {
        case .began:
            historyGestureLog("Pinch recognized")
            pressedDate = nil
            zooming = true
            pinchStart = zoom
            pinchPosition = position
            pinchFocus = focus
        case .changed:
            setZoom(pinchStart * scale, from: pinchStart, position: pinchPosition, initialFocus: pinchFocus, focus: focus)
        case .ended, .cancelled, .failed:
            historyGestureLog("Pinch finished at scale \(zoom)")
            zooming = false
        default: break
        }
    }

    private func setZoom(_ proposed: Double, from initial: Double, position: CGPoint, initialFocus: CGPoint, focus: CGPoint) {
        let newZoom = min(maximumZoom, max(minimumZoom, proposed))
        let target = CGPoint(
            x: max(0, (position.x + initialFocus.x - nameWidth) * newZoom / initial - focus.x + nameWidth),
            y: max(0, (position.y + initialFocus.y - headerHeight) * newZoom / initial - focus.y + headerHeight)
        )
        zoom = newZoom
        scrollRequest = ScrollRequest(position: target)
    }

    private func stage(_ date: HistoryDate, as outcome: DailyOutcome) {
        guard let item = store.items.first(where: { $0.id == date.item }),
              let draft = HistoryDraft(item: item, day: date.day, today: store.today, outcome: outcome) else {
            historyGestureLog("Model rejected draft or outcome was unchanged")
            return
        }
        historyGestureLog("Model accepted pending correction")
        updateDraft(draft, at: date)
    }

    private func updateDraft(_ draft: HistoryDraft?, at date: HistoryDate) {
        guard drafts[date] != draft else { return }
        drafts[date] = draft
        saveConflict = false
        if appearance == .glass { UISelectionFeedbackGenerator().selectionChanged() }
    }
}

private struct ScrollRequest {
    let id = UUID()
    let position: CGPoint
}

/// Reports the native scroll position and turns a two-finger pinch into grid geometry updates.
private struct HistoryScrollPosition: UIViewRepresentable {
    let request: ScrollRequest?
    let contentSize: CGSize
    let changed: (CGPoint) -> Void
    let pinch: (UIGestureRecognizer.State, CGFloat, CGPoint, CGPoint) -> Void
    let touch: (HistoryTouchPhase, CGPoint, CGPoint) -> Void

    func makeUIView(context: Context) -> Anchor { Anchor() }

    func updateUIView(_ view: Anchor, context: Context) {
        view.changed = changed
        view.pinch = pinch
        view.touch = touch
        view.move(request, expecting: contentSize)
        view.report()
    }

    final class Anchor: UIView, UIGestureRecognizerDelegate {
        var changed: ((CGPoint) -> Void)?
        var pinch: ((UIGestureRecognizer.State, CGFloat, CGPoint, CGPoint) -> Void)?
        var touch: ((HistoryTouchPhase, CGPoint, CGPoint) -> Void)?
        private lazy var recognizer: UIPinchGestureRecognizer = {
            let gesture = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
            gesture.delegate = self
            return gesture
        }()
        private lazy var touchObserver: HistoryTouchObserver = {
            let observer = HistoryTouchObserver()
            observer.cancelsTouchesInView = false
            observer.delaysTouchesBegan = false
            observer.delaysTouchesEnded = false
            observer.onTouch = { [weak self] phase, location in
                guard let self, let scroll = self.scroll else { return }
                let content = self.convert(location, from: scroll)
                let offset = scroll.contentOffset
                let inset = scroll.adjustedContentInset
                self.touch?(phase, CGPoint(x: content.x - max(0, offset.x + inset.left),
                                           y: content.y - max(0, offset.y + inset.top)), content)
            }
            return observer
        }()
        private var lastRequest: UUID?
        private var pending: (request: ScrollRequest, size: CGSize)?
        private weak var scroll: UIScrollView?
        private var observation: NSKeyValueObservation?
        private var sizeObservation: NSKeyValueObservation?
        private var lastReported: CGPoint?

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            scroll?.removeGestureRecognizer(recognizer)
            scroll?.removeGestureRecognizer(touchObserver)
            observation = nil
            sizeObservation = nil
            lastReported = nil
            scroll = nil
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor {
                if let scroll = view as? UIScrollView {
                    self.scroll = scroll
                    scroll.addGestureRecognizer(recognizer)
                    scroll.addGestureRecognizer(touchObserver)
                    historyGestureLog("Calendar touch and pinch recognizers attached")
                    sizeObservation = scroll.observe(\.contentSize, options: [.new]) { [weak self] _, _ in
                        DispatchQueue.main.async { self?.applyPendingMove() }
                    }
                    observation = scroll.observe(\.contentOffset, options: [.initial, .new]) { [weak self] _, _ in
                        self?.report()
                    }
                    return
                }
                ancestor = view.superview
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            other === scroll?.panGestureRecognizer
        }

        @objc private func pinched(_ gesture: UIPinchGestureRecognizer) {
            guard let scroll else { return }
            if gesture.state == .began { touchObserver.cancelTap() }
            let point = gesture.location(in: scroll)
            let origin = scroll.contentOffset
            let inset = scroll.adjustedContentInset
            pinch?(gesture.state, gesture.scale, CGPoint(x: point.x - origin.x, y: point.y - origin.y),
                   CGPoint(x: max(0, origin.x + inset.left), y: max(0, origin.y + inset.top)))
        }

        func move(_ request: ScrollRequest?, expecting size: CGSize) {
            guard let request, lastRequest != request.id else { return }
            lastRequest = request.id
            pending = (request, size)
            DispatchQueue.main.async { [weak self] in self?.applyPendingMove() }
        }

        private func applyPendingMove() {
            guard let pending, let scroll,
                  abs(scroll.contentSize.width - pending.size.width) < 2,
                  abs(scroll.contentSize.height - pending.size.height) < 2 else { return }
            self.pending = nil
            let inset = scroll.adjustedContentInset
            let maxX = max(0, scroll.contentSize.width - scroll.bounds.width + inset.left + inset.right)
            let maxY = max(0, scroll.contentSize.height - scroll.bounds.height + inset.top + inset.bottom)
            scroll.setContentOffset(CGPoint(x: min(maxX, pending.request.position.x) - inset.left,
                                            y: min(maxY, pending.request.position.y) - inset.top), animated: false)
            report()
        }

        func report() {
            guard pending == nil, let scroll, changed != nil else { return }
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

private enum HistoryTouchPhase { case down, up, cancel }

@MainActor
private func historyGestureLog(_ message: @autoclosure () -> String) {
    #if DOAVOID_LAB
    let detail = message()
    Logger(subsystem: "com.jimharvey.DoAvoid.dev", category: "HistoryInteraction")
        .notice("\(detail, privacy: .public)")
    #endif
}

/// Observes the whole calendar. A second finger cancels the tap even when it lands on a different tile.
private final class HistoryTouchObserver: UIGestureRecognizer {
    var onTouch: ((HistoryTouchPhase, CGPoint) -> Void)?
    private weak var first: UITouch?
    private var start: CGPoint?

    override func canPrevent(_ prevented: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventing: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard first == nil, touches.count == 1, let touch = touches.first else {
            historyGestureLog("Second touch delivered to calendar")
            cancelTap()
            return
        }
        historyGestureLog("Single touch delivered to calendar")
        first = touch
        let location = touch.location(in: view)
        start = touch.location(in: nil)
        onTouch?(.down, location)
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let first, let start, touches.contains(first) else { return }
        let position = first.location(in: nil)
        if hypot(position.x - start.x, position.y - start.y) > 10 { cancelTap() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let first, touches.contains(first), start != nil else { return }
        onTouch?(.up, first.location(in: view))
        start = nil
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { cancelTap() }

    override func reset() {
        first = nil
        start = nil
        super.reset()
    }

    func cancelTap() {
        if let first, start != nil {
            historyGestureLog("Calendar tap canceled by gesture")
            onTouch?(.cancel, first.location(in: view))
        }
        start = nil
        state = state == .began ? .cancelled : .failed
    }
}

private struct TimelineCell: View {
    let item: DoAvoidItem
    let day: CivilDay
    let cell: HistoryCell
    let appearance: FieldAppearance
    let today: CivilDay
    let gap: CGFloat
    let tileHeight: CGFloat
    let pending: Bool
    let pressed: Bool
    let edit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accessibilityText: String {
        [cell.mark.label, cell.level.map { "Level \($0)" },
         cell.provisionalLevel ? "Provisional progression" : nil,
         cell.mark == .missing && cell.showsFailure(on: day, today: today) ? "Counted as missed" : nil,
         pending ? "Pending change" : nil,
         cell.level == nil && cell.mark != .outside && cell.mark != .beforeCreation ? "Historical level unknown" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    var body: some View {
        printedCell
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { edit() }
            .accessibilityHint(cell.editable ? "Edit this day" : "Inspect this read-only day")
        .accessibilityLabel("\(item.title), \(day.formatted())")
        .accessibilityValue(accessibilityText)
        .accessibilityIdentifier(cell.editable ? "history.editable" : "history.cell")
    }

    private var printedCell: some View {
        ZStack {
            if let level = cell.level {
                ProgressionSkin.fill(for: item.kind, level: level, scheduled: cell.usesScheduledLevels)
            } else {
                Color.primary.opacity(cell.mark == .beforeCreation ? 0.035 : 0.085)
            }
            if cell.showsFailure(on: day, today: today) {
                HistoryFailureSymbol()
            } else if case let .partial(completed, required) = cell.mark {
                Text("\(completed)/\(required)")
                    .font(.system(size: max(9, tileHeight * 0.29), weight: .semibold, design: .monospaced))
                    .foregroundStyle(cell.level.map { ProgressionSkin.ink(for: item.kind, level: $0, scheduled: cell.usesScheduledLevels) } ?? .secondary)
                    .accessibilityHidden(true)
            } else if let symbol = cell.mark.symbol {
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(cell.level.map { ProgressionSkin.ink(for: item.kind, level: $0, scheduled: cell.usesScheduledLevels) } ?? .secondary)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if cell.mark == .missing && cell.showsFailure(on: day, today: today) {
                Circle().fill(.secondary).frame(width: 3, height: 3).padding(4)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let level = cell.level {
                let size = min(15, max(6, tileHeight * 0.18))
                HStack(spacing: size * 0.18) {
                    if cell.provisionalLevel || cell.mark == .provisional {
                        Circle().frame(width: size * 0.27, height: size * 0.27)
                    }
                    Text("L\(level)")
                        .font(.system(size: size, weight: .semibold, design: .monospaced))
                        .fixedSize()
                }
                .foregroundStyle(ProgressionSkin.ink(for: item.kind, level: level, scheduled: cell.usesScheduledLevels))
                .padding(max(2, size * 0.25))
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topTrailing) {
            if pending {
                Image(systemName: "pencil.circle.fill")
                    .font(.system(size: min(11, max(5, tileHeight * 0.18))))
                    .foregroundStyle(cell.level.map { ProgressionSkin.ink(for: item.kind, level: $0, scheduled: cell.usesScheduledLevels) } ?? .primary)
                    .padding(2)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if appearance == .glass, let level = cell.level {
                let motion = GlassPaneMotion(pressed: pressed, reduceMotion: reduceMotion)
                GlassOptics(material: GlassPaneMaterial(id: item.id, day: day),
                            reflectionScale: ProgressionSkin.ink(for: item.kind, level: level, scheduled: cell.usesScheduledLevels) == .white ? 0.45 : 1,
                            compression: motion.compression, fourSided: true)
                    .clipped()
                    .animation(motion.animation, value: motion.compression)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .padding(gap / 2)
    }
}

private struct HistoryFailureSymbol: View {
    @ScaledMetric(relativeTo: .footnote) private var diameter = 12.0

    var body: some View {
        Circle().fill(.white)
            .frame(width: diameter, height: diameter)
            .overlay {
                Image(systemName: "xmark")
                    .font(.system(size: diameter * 0.57, weight: .semibold))
                    .foregroundStyle(Color(.sRGB, red: 200 / 255, green: 63 / 255, blue: 67 / 255))
            }
            .accessibilityHidden(true)
    }
}
