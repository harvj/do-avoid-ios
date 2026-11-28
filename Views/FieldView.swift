import SwiftUI

enum FieldFilter: CaseIterable, Equatable {
    case all, dos, avoids

    var title: String {
        switch self {
        case .all: return "All"
        case .dos: return "DOs"
        case .avoids: return "AVOIDs"
        }
    }

    func includes(_ kind: DoAvoidKind) -> Bool {
        self == .all || (self == .dos ? kind == .doItem : kind == .avoidItem)
    }

    func swipe(_ translation: CGSize) -> Self? {
        guard abs(translation.height) >= 24, abs(translation.height) > abs(translation.width) else { return nil }
        return swiping(up: translation.height < 0)
    }

    func swiping(up: Bool) -> Self? {
        let destination: Self = up ? .avoids : .dos
        if self == .all { return destination }
        return self != destination ? .all : nil
    }
}

struct FieldRow: Identifiable {
    let item: DoAvoidItem
    let projection: LifecycleProjection
    private let days: Int

    var id: UUID { item.id }

    private init(item: DoAvoidItem, day: CivilDay) {
        self.item = item
        projection = item.projection(on: day)
        days = projection.forecast?.days ?? .max
    }

    static func ordered(_ items: [DoAvoidItem], on day: CivilDay, filter: FieldFilter) -> [Self] {
        items.filter { !$0.isRetired && $0.createdDay <= day && filter.includes($0.kind) }
            .map { Self(item: $0, day: day) }
            .sorted { lhs, rhs in
                if lhs.item.kind != rhs.item.kind { return lhs.item.kind == .doItem }
                if lhs.projection.level != rhs.projection.level { return lhs.projection.level > rhs.projection.level }
                if lhs.days != rhs.days { return lhs.days < rhs.days }
                if lhs.item.createdAt != rhs.item.createdAt { return lhs.item.createdAt < rhs.item.createdAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
    }
}

enum FieldAppearance: String, CaseIterable {
    case flat = "Flat"
    case glass = "Glass"
}

struct FieldDisplay {
    var appearance: FieldAppearance = .flat
    var labels = true
    var clocks = true
    var provisional = true
    var previous = true
    var showsHelp = true
}

struct FieldIndicatorSettings: DynamicProperty {
    @AppStorage var appearance: FieldAppearance
    @AppStorage var showsTypeLabels: Bool
    @AppStorage var showsClocks: Bool
    @AppStorage var showsProvisional: Bool
    @AppStorage var showsPrevious: Bool
    @AppStorage var showsHelp: Bool

    init(store: UserDefaults? = nil) {
        _appearance = AppStorage(wrappedValue: FieldAppearance.flat, "field.appearance", store: store)
        _showsTypeLabels = AppStorage(wrappedValue: true, "field.showsTypeLabels", store: store)
        _showsClocks = AppStorage(wrappedValue: true, "field.showsClocks", store: store)
        _showsProvisional = AppStorage(wrappedValue: true, "field.showsProvisional", store: store)
        _showsPrevious = AppStorage(wrappedValue: true, "field.showsPrevious", store: store)
        _showsHelp = AppStorage(wrappedValue: true, "field.showsHelpWithFewItems", store: store)
    }

    var display: FieldDisplay {
        FieldDisplay(appearance: appearance, labels: showsTypeLabels, clocks: showsClocks,
                     provisional: showsProvisional, previous: showsPrevious, showsHelp: showsHelp)
    }
}

private struct FieldContentHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct FieldView: View {
    let items: [DoAvoidItem]
    let day: CivilDay
    @Binding var filter: FieldFilter
    @Binding var tipIndex: Int
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var fieldContentHeight: CGFloat = 0
    var display = FieldDisplay()
    var rendersFullStack = false
    var onAdd: (() -> Void)?
    var onDisplaySettings: (() -> Void)?
    var onArchive: (() -> Void)?
    var onDetails: ((UUID) -> Void)?
    let onToggle: (UUID) -> Void

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let visible = FieldRow.ordered(items, on: day, filter: filter)
                let height = geometry.size.height
                if visible.isEmpty {
                    EmptyStateView(filter: filter)
                        .contentShape(Rectangle())
                        .highPriorityGesture(filterSwipe)
                } else {
                    let rowHeight = max(90, visible.count == 1 ? height / 2 : height / CGFloat(visible.count))
                    #if DOAVOID_LAB && targetEnvironment(simulator)
                    if rendersFullStack {
                        // ImageRenderer cannot rasterize the platform ScrollView. All bars fit
                        // the export viewport, so it draws the same Field stack directly.
                        VStack(spacing: 0) { paneStack(visible, rowHeight: rowHeight, height: height) }
                    } else {
                        scrollingStack(visible, rowHeight: rowHeight, height: height)
                    }
                    #else
                    scrollingStack(visible, rowHeight: rowHeight, height: height)
                    #endif
                }
            }
            filterControl
            if let onAdd {
                HStack(spacing: 0) {
                    if let onArchive { footerIcon("archivebox", label: "Archive", action: onArchive) }
                    Button(action: onAdd) {
                        Text("Add New +")
                            .font(.system(.title, design: .rounded).weight(.semibold))
                            .textCase(.uppercase)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 76)
                            .contentShape(Rectangle())
                    }
                    if let onDisplaySettings {
                        footerIcon("slider.horizontal.3", label: "Field display settings", action: onDisplaySettings)
                    }
                }
                .buttonStyle(.plain)
                .background(.background)
            }
        }
    }

    private func scrollingStack(_ visible: [FieldRow], rowHeight: CGFloat, height: CGFloat) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) { paneStack(visible, rowHeight: rowHeight, height: height) }
                .background {
                    GeometryReader { content in
                        Color.clear.preference(key: FieldContentHeight.self, value: content.size.height)
                    }
                }
        }
        .onPreferenceChange(FieldContentHeight.self) { fieldContentHeight = $0 }
        .highPriorityGesture(filterSwipe, including:
            max(fieldContentHeight, CGFloat(visible.count) * rowHeight) > height + 1 ? .none : .all)
        .accessibilityIdentifier("field.rows")
    }

    @ViewBuilder
    private func paneStack(_ visible: [FieldRow], rowHeight: CGFloat, height: CGFloat) -> some View {
        ForEach(visible) { row in
            BarView(item: row.item, projection: row.projection, day: day, display: display,
                    onToggle: { onToggle(row.id) },
                    onDetails: onDetails.map { action in { action(row.id) } })
                .frame(minHeight: rowHeight)
        }
        if visible.count == 1 {
            fieldHelp.frame(minHeight: height / 2)
        }
    }

    private var fieldHelp: some View {
        VStack(spacing: 14) {
            if display.showsHelp {
                Text("Field tip")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Text(FieldReadingGuide.entries[tipIndex].text)
                    .font(.body)
                    .accessibilityIdentifier("field.tip.text")
                HStack(spacing: 16) {
                    tipButton("Previous tip", symbol: "chevron.backward", offset: -1)
                    tipButton("Next tip", symbol: "chevron.forward", offset: 1)
                }
            } else {
                Text("One thing at a time.")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("Add another behavior whenever you're ready.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 440)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
    }

    private func tipButton(_ label: String, symbol: String, offset: Int) -> some View {
        Button {
            let count = FieldReadingGuide.entries.count
            tipIndex = (tipIndex + offset + count) % count
        } label: {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var filterControl: some View {
        Group {
            if textSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    singleFilterRow
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(spacing: 2) {
                        HStack(spacing: 6) {
                            swipeGrip
                            filterButton(.all)
                        }
                        HStack(spacing: 10) {
                            filterButton(.dos)
                            filterButton(.avoids)
                        }
                    }
                }
            } else {
                singleFilterRow
            }
        }
        .frame(maxWidth: textSize.isAccessibilitySize ? .infinity : 300)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
        .background(.background)
        .overlay(alignment: .top) { Divider() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Field filter")
    }

    private var singleFilterRow: some View {
        HStack(spacing: textSize.isAccessibilitySize ? 10 : 2) {
            swipeGrip
            ForEach(FieldFilter.allCases, id: \.self) { filterButton($0) }
        }
    }

    private var filterSwipe: some Gesture {
        DragGesture(minimumDistance: 24).onEnded { drag in
            if let selection = filter.swipe(drag.translation) { filter = selection }
        }
    }

    private var swipeGrip: some View {
        Image(systemName: "arrow.up.arrow.down")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .gesture(filterSwipe)
            .accessibilityLabel("Quick filter")
            .accessibilityValue(filter.title)
            .accessibilityIdentifier("field.filter.grip")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    if let selection = filter.swiping(up: true) { filter = selection }
                case .decrement:
                    if let selection = filter.swiping(up: false) { filter = selection }
                @unknown default: break
                }
            }
    }

    private func filterButton(_ option: FieldFilter) -> some View {
        Button {
            filter = option
        } label: {
            Text(option.title)
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .padding(.horizontal, 6)
                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                .background {
                    if filter == option {
                        Capsule().fill(.primary.opacity(0.08)).padding(.vertical, 3)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(filter == option ? .isSelected : [])
        .accessibilityIdentifier("field.filter.\(option.title)")
    }

    private func footerIcon(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}
