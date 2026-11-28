import SwiftUI

struct CreateItemView: View {
    @ObservedObject var store: DoAvoidStore
    let onDone: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var titleFocused: Bool
    @State private var title = ""
    @State private var kind: DoAvoidKind = .doItem
    @State private var target: TargetLifetime = .newItemDefault

    private var accent: Color {
        kind == .doItem ? ProgressionSkin.fill(for: .doItem, level: 6) : ProgressionSkin.fill(for: .avoidItem, level: 1)
    }
    private var support: Color {
        kind == .doItem ? ProgressionSkin.fill(for: .doItem, level: 5) : ProgressionSkin.fill(for: .avoidItem, level: 2)
    }
    private var headingInk: Color { colorScheme == .dark ? (kind == .doItem ? Color(red: 0.62, green: 0.83, blue: 0.70) : Color(red: 0.94, green: 0.69, blue: 0.69)) : accent }
    private var invalidTitle: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("New Item")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(headingInk)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button(action: onDone) {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(accent.opacity(0.10), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(headingInk)
                    .accessibilityLabel("Close")
                }

                VStack(alignment: .leading, spacing: 15) {
                    choices([DoAvoidKind.doItem, .avoidItem], selection: $kind) {
                        $0 == .doItem ? "DO" : "AVOID"
                    }
                    TextField(kind == .doItem ? "Do what?" : "Avoid what?", text: $title)
                        .padding(13)
                        .focused($titleFocused)
                        .background(.background, in: RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(titleFocused ? headingInk : support.opacity(0.45),
                                              lineWidth: titleFocused ? 2 : 1)
                                .allowsHitTesting(false)
                        }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Target lifetime")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(headingInk)
                        choices(TargetLifetime.allCases, selection: $target) { "\($0.rawValue) days" }
                        Text("How long this takes with steady success. Setbacks can extend it.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(15)
                .background(accent.opacity(colorScheme == .dark ? 0.22 : 0.065),
                            in: RoundedRectangle(cornerRadius: 18))

                Button {
                    if store.createItem(title: title, kind: kind, target: target) { onDone() }
                } label: {
                    Text(kind == .doItem ? "Add DO" : "Add AVOID")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(invalidTitle ? Color.secondary : Color.white)
                        .padding(.horizontal, 22)
                        .frame(minHeight: 46)
                        .background(invalidTitle ? Color.secondary.opacity(0.12) : accent,
                                    in: RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
                .disabled(invalidTitle)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: 480)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .tint(headingInk)
    }

    private func choices<Value: Hashable>(_ values: [Value], selection: Binding<Value>,
                                          label: @escaping (Value) -> String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(values, id: \.self) { option in
                    choice(option, selection: selection, title: label(option))
                }
            }
            VStack(spacing: 6) {
                ForEach(values, id: \.self) { option in
                    choice(option, selection: selection, title: label(option))
                }
            }
        }
    }

    private func choice<Value: Equatable>(_ option: Value, selection: Binding<Value>, title: String) -> some View {
        let selected = option == selection.wrappedValue
        return Button {
            selection.wrappedValue = option
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? .white : headingInk)
                .background(selected ? accent : support.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
