import SwiftUI

struct CreateItemView: View {
    @ObservedObject var store: DoAvoidStore
    let onDone: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var titleFocused: Bool
    @State private var title = ""
    @State private var kind: DoAvoidKind = .doItem

    @State private var schedule = PracticeSchedule.daily
    @State private var dailyRequirement = 1

    private var theme: ItemPresentationTheme { ItemPresentationTheme(kind: kind, colorScheme: colorScheme) }
    private var accent: Color { theme.accent }
    private var support: Color { theme.support }
    private var headingInk: Color { theme.ink }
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
                }
                .padding(15)
                .background(theme.surface,
                            in: RoundedRectangle(cornerRadius: 18))

                VStack(alignment: .leading, spacing: 12) {
                    ScheduleFields(schedule: $schedule, anchor: store.today)
                    if kind == .doItem && schedule.cadence == .daily {
                        LabeledContent("Completions per day") {
                            DailyRequirementPicker(selection: $dailyRequirement)
                                .labelsHidden()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(15)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 18))

                Button {
                    if store.createItem(title: title, kind: kind, schedule: schedule, dailyRequirement: dailyRequirement) { onDone() }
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
                .disabled(invalidTitle || !schedule.valid)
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

struct ScheduleFields: View {
    @Binding var schedule: PracticeSchedule
    let anchor: CivilDay

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Schedule", selection: Binding(get: { schedule.cadence }, set: {
                schedule = PracticeSchedule(cadence: $0, weekdays: schedule.weekdays)
            })) {
                ForEach(PracticeSchedule.Cadence.allCases) { cadence in
                    Text(cadence.title).tag(cadence)
                }
            }
            .pickerStyle(.menu)
            if schedule.cadence == .custom {
                ForEach(Array(Calendar.current.weekdaySymbols.enumerated()), id: \.offset) { index, name in
                    Toggle(name, isOn: Binding(get: { schedule.weekdays.contains(index + 1) }, set: { selected in
                        if selected { schedule.weekdays.insert(index + 1) }
                        else { schedule.weekdays.remove(index + 1) }
                    }))
                }
            }
            if schedule.valid {
                Text("First opportunity: \(schedule.next(onOrAfter: anchor, starting: anchor).formatted())")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("Select at least one weekday.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

struct ItemPresentationTheme {
    let kind: DoAvoidKind
    let colorScheme: ColorScheme

    var accent: Color { ProgressionSkin.fill(for: kind, level: kind == .doItem ? 6 : 1) }
    var support: Color { ProgressionSkin.fill(for: kind, level: kind == .doItem ? 5 : 2) }
    var ink: Color {
        guard colorScheme == .dark else { return accent }
        return kind == .doItem ? Color(red: 0.62, green: 0.83, blue: 0.70)
            : Color(red: 0.94, green: 0.69, blue: 0.69)
    }
    var surface: Color { accent.opacity(colorScheme == .dark ? 0.22 : 0.065) }
}

struct ItemContextPanel<Actions: View>: View {
    let kind: DoAvoidKind
    let title: String
    let subtitle: String?
    let message: String
    var dismissTitle = "Cancel"
    let onDismiss: () -> Void
    @ViewBuilder let actions: () -> Actions

    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var headingFocused: Bool

    var body: some View {
        let theme = ItemPresentationTheme(kind: kind, colorScheme: colorScheme)
        GeometryReader { viewport in
            ZStack {
                Color.black.opacity(colorScheme == .dark ? 0.38 : 0.16)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onDismiss)
                    .accessibilityHidden(true)
                ViewThatFits(in: .vertical) {
                    panel(theme).fixedSize(horizontal: false, vertical: true)
                    ScrollView { panel(theme) }
                        .frame(height: max(1, viewport.size.height - 24))
                }
                .frame(maxWidth: 400)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(theme.support.opacity(0.35), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("item.context.panel")
                .accessibilityAction(.escape, onDismiss)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { headingFocused = true }
    }

    private func panel(_ theme: ItemPresentationTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Text(message)
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
                .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            actions()
                .buttonStyle(ItemContextActionStyle(theme: theme))
            Button(dismissTitle, action: onDismiss)
                .buttonStyle(ItemContextDismissStyle())
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ItemContextActionStyle: ButtonStyle {
    let theme: ItemPresentationTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.leading)
            .foregroundStyle(theme.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

private struct ItemContextDismissStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 14)
            .frame(minWidth: 44, minHeight: 44)
            .background(Color.primary.opacity(configuration.isPressed ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.secondary.opacity(0.55), lineWidth: 1)
            }
    }
}

struct ItemContextTitle: View {
    let title: String
    let kind: DoAvoidKind
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(ItemPresentationTheme(kind: kind, colorScheme: colorScheme).ink)
            .accessibilityAddTraits(.isHeader)
    }
}

struct DailyRequirementPicker: View {
    @Binding var selection: Int

    var body: some View {
        Picker("Completions per day", selection: $selection) {
            ForEach(1...4, id: \.self) { count in
                Text("\(count)").tag(count)
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("daily.requirement")
    }
}
