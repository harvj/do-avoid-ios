import SwiftUI

enum FieldLevelLabel {
    static func text(for projection: LifecycleProjection) -> String {
        projection.completed ? "COMPLETE" : "L\(projection.level)"
    }
}

enum FieldDailyIndicator: Equatable {
    case pendingDo, completedDo, provisionalAvoid, violatedAvoid, complete

    init(status: DailyStatus, completed: Bool) {
        if completed {
            self = .complete
            return
        }
        switch status {
        case .completed: self = .completedDo
        case .successful: self = .provisionalAvoid
        case .violated: self = .violatedAvoid
        case .neutral, .outsideLifetime: self = .pendingDo
        }
    }

    var accessibilityValue: String {
        switch self {
        case .pendingDo: return "DO unmarked today, not yet completed"
        case .completedDo: return "DO completed today"
        case .provisionalAvoid: return "AVOID provisionally successful today"
        case .violatedAvoid: return "AVOID violated today"
        case .complete: return "Level 7, complete, trophy earned, awaiting acknowledgment"
        }
    }

    var showsSymbol: Bool { self != .pendingDo && self != .complete }
}

struct BarView: View {
    let item: DoAvoidItem
    let projection: LifecycleProjection
    let day: CivilDay
    let display: FieldDisplay
    let onToggle: () -> Void
    var onDetails: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panePressed = false

    private var fill: Color { ProgressionSkin.fill(for: item.kind, level: projection.level) }

    private var daily: FieldDailyIndicator {
        FieldDailyIndicator(status: item.status(on: day), completed: projection.completed)
    }
    private var statusDiameter: CGFloat { textSize.isAccessibilitySize ? 34 : 32 }
    private var ink: Color { ProgressionSkin.ink(for: item.kind, level: projection.level) }
    private var type: String { item.kind == .doItem ? "DO" : "AVOID" }
    private var provisional: Bool { display.provisional && projection.provisionalDays > 0 && !projection.completed }
    private var previous: Bool { display.previous && item.previousTrophies > 0 }
    private var forecast: ProgressionForecast? { display.clocks ? projection.forecast : nil }
    private var accessibleStatus: String {
        if projection.completed { return daily.accessibilityValue }
        var values = ["Level \(projection.level)", daily.accessibilityValue]
        if provisional { values.append("Includes provisional avoidance") }
        if display.clocks, let forecast {
            if let days = forecast.days {
                values.append("\(days) estimated successful \(days == 1 ? "day" : "days") to level \(forecast.nextLevel)")
                if forecast.nextLevel == 7 && item.kind == .avoidItem { values.append("Completion requires confirmation") }
            } else {
                values.append("Completion awaiting confirmation")
            }
        }
        if previous { values.append("\(item.previousTrophies) previous completions") }
        return values.joined(separator: ", ")
    }

    var body: some View {
        if display.appearance == .glass {
            let motion = GlassPaneMotion(pressed: panePressed, reduceMotion: reduceMotion)
            pane
                .overlay {
                    GlassOptics(pressed: panePressed)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .offset(y: motion.displacement)
                .background(fill)
                .clipped()
                .animation(motion.animation, value: panePressed)
        } else {
            pane
        }
    }

    private var pane: some View {
        HStack(spacing: 0) {
            Button {
                if projection.completed { onDetails?() } else { onToggle() }
            } label: {
                HStack(spacing: textSize.isAccessibilitySize ? 4 : 6) {
                    if display.labels || provisional || previous { helperColumn }
                    if projection.completed {
                        Image(systemName: "trophy.fill")
                            .font(.body.weight(.semibold))
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .frame(width: 34)
                    } else if let forecast {
                        clock(forecast)
                    } else {
                        Color.clear.frame(width: 34, height: 34)
                    }
                    Text(item.title)
                        .font(.system(textSize.isAccessibilitySize ? .title2 : .title, design: .rounded).weight(.semibold))
                        .textCase(.uppercase)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    statusColumn
                }
                .padding(.leading, textSize.isAccessibilitySize ? 8 : 12)
                .padding(.trailing, onDetails == nil ? 12 : 0)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .modifier(FieldPaneButtonStyle(appearance: display.appearance, pressed: $panePressed))
            .accessibilityLabel(display.labels ? "\(type), \(item.title)" : item.title)
            .accessibilityValue(accessibleStatus)
            .accessibilityHint(projection.completed ? "Opens completion details" : (item.kind == .doItem ? "Toggles today’s completion" : "Toggles today’s violation"))

            if let onDetails {
                Button(action: onDetails) {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Details for \(item.title)")
            }
        }
        .foregroundStyle(ink)
        .background(fill)
    }

    private var helperColumn: some View {
        VStack(alignment: .leading, spacing: 2) {
            if display.labels {
                Text(type)
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .tracking(0.8)
                // Reserve the widest label so an award cannot move the title.
                Text("COMPLETE")
                    .hidden()
                    .overlay(alignment: .leading) { Text(FieldLevelLabel.text(for: projection)) }
                    .font(.system(.caption2, design: .rounded).monospacedDigit())
            }
            if provisional || previous {
                HStack(spacing: 4) {
                    if provisional { Image(systemName: "circle.dotted") }
                    if previous { Image(systemName: "trophy") }
                }
                .font(.caption2.weight(.semibold))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    private var statusColumn: some View {
        ZStack {
            if daily.showsSymbol {
                let violation = daily == .violatedAvoid
                let ink = daily == .completedDo
                    ? Color(.sRGB, red: 22 / 255, green: 128 / 255, blue: 68 / 255)
                    : Color(.sRGB, red: 181 / 255, green: 139 / 255, blue: 0)

                Circle()
                    .fill(violation ? Color(.sRGB, red: 200 / 255, green: 63 / 255, blue: 67 / 255) : .white)
                    .overlay {
                        Circle().strokeBorder(violation ? .white : .black.opacity(0.40), lineWidth: 1)
                    }
                Image(systemName: violation ? "xmark" : "checkmark")
                    .font(.system(size: statusDiameter * 0.46, weight: .heavy))
                    .foregroundStyle(violation ? .white : ink)
            }
        }
        .frame(width: statusDiameter, height: statusDiameter)
        .accessibilityHidden(true)
    }

    private func clock(_ forecast: ProgressionForecast) -> some View {
        ZStack {
            Circle().strokeBorder(ink.opacity(0.25), lineWidth: 1.5)
            Circle().trim(from: 0, to: forecast.fraction)
                .stroke(ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round,
                    dash: provisional ? [2, 2] : []))
                .rotationEffect(.degrees(-90))
                .padding(0.75)
            Text(forecast.days.map(String.init) ?? "–")
                .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(width: 34, height: 34)
    }
}


struct GlassPaneMotion {
    let pressed: Bool
    let reduceMotion: Bool

    var displacement: CGFloat { pressed && !reduceMotion ? 1.3 : 0 }

    var animation: Animation? {
        reduceMotion ? nil : .easeOut(duration: pressed ? 0.055 : 0.15)
    }
}

private struct FieldPaneButtonStyle: ViewModifier {
    let appearance: FieldAppearance
    @Binding var pressed: Bool

    func body(content: Content) -> some View {
        if appearance == .glass {
            content.buttonStyle(GlassPaneButtonStyle(pressed: $pressed))
        } else {
            content.buttonStyle(.plain)
        }
    }
}

private struct GlassPaneButtonStyle: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { pressed = $0 }
            .onDisappear { pressed = false }
    }
}

private struct GlassOptics: View {
    @Environment(\.displayScale) private var displayScale
    let pressed: Bool

    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [.white.opacity(pressed ? 0.05 : 0.024), .clear,
                                          .black.opacity(pressed ? 0.012 : 0.022)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(alignment: .top) {
                Rectangle().fill(.white.opacity(pressed ? 0.13 : 0.28))
                    .frame(height: 1 / displayScale)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(.black.opacity(pressed ? 0.22 : 0.17))
                    .frame(height: (pressed ? 1 : 2) / displayScale)
            }
    }
}
