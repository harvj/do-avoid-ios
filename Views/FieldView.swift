import SwiftUI

struct FieldDisplay {
    var labels = true
    var clocks = true
    var provisional = true
    var previous = true
}

struct FieldIndicatorSettings: DynamicProperty {
    @AppStorage var showsTypeLabels: Bool
    @AppStorage var showsClocks: Bool
    @AppStorage var showsProvisional: Bool
    @AppStorage var showsPrevious: Bool

    init(store: UserDefaults? = nil) {
        _showsTypeLabels = AppStorage(wrappedValue: true, "field.showsTypeLabels", store: store)
        _showsClocks = AppStorage(wrappedValue: true, "field.showsClocks", store: store)
        _showsProvisional = AppStorage(wrappedValue: true, "field.showsProvisional", store: store)
        _showsPrevious = AppStorage(wrappedValue: true, "field.showsPrevious", store: store)
    }

    var display: FieldDisplay {
        FieldDisplay(labels: showsTypeLabels, clocks: showsClocks,
                     provisional: showsProvisional, previous: showsPrevious)
    }
}

struct FieldView: View {
    let items: [DoAvoidItem]
    let day: CivilDay
    var display = FieldDisplay()
    var onAdd: (() -> Void)?
    var onDisplaySettings: (() -> Void)?
    var onArchive: (() -> Void)?
    var onDetails: ((UUID) -> Void)?
    let onToggle: (UUID) -> Void

    var body: some View {
        GeometryReader { geometry in
            let visible = items.filter { !$0.isRetired && $0.lifecycle.start <= day }
            let available = geometry.size.height - (onAdd == nil ? 0 : 76)
            let rowHeight = max(90, available / CGFloat(max(1, visible.count)))

            VStack(spacing: 0) {
                if visible.isEmpty {
                    EmptyStateView()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(visible) { item in
                                BarView(item: item, projection: item.projection(on: day), day: day, display: display,
                                        onToggle: { onToggle(item.id) },
                                        onDetails: onDetails.map { action in { action(item.id) } })
                                    .frame(minHeight: rowHeight)
                            }
                        }
                    }
                }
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
