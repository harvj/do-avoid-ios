import SwiftUI

enum FieldLevelLabel {
    static func text(for projection: LifecycleProjection) -> String {
        projection.completed ? "COMPLETE" : "L\(projection.level)"
    }
}

struct BarView: View {
    let item: DoAvoidItem
    let projection: LifecycleProjection
    let day: CivilDay
    let display: FieldDisplay
    let onToggle: () -> Void
    var onDetails: (() -> Void)?

    private var status: DailyStatus { item.status(on: day) }
    private var ink: Color { ProgressionSkin.ink(for: item.kind, level: projection.level) }
    private var type: String { item.kind == .doItem ? "DO" : "AVOID" }
    private var provisional: Bool { display.provisional && projection.provisionalDays > 0 && !projection.completed }
    private var previous: Bool { display.previous && item.previousTrophies > 0 }
    private var forecast: ProgressionForecast? { display.clocks ? projection.forecast : nil }
    private var titleInset: CGFloat {
        if display.labels && projection.completed { return 76 }
        return display.labels || forecast != nil || projection.completed || onDetails != nil ? 52 : 12
    }
    private var accessibleStatus: String {
        if projection.completed { return "Level 7, complete, trophy earned" }
        var values = ["Level \(projection.level)", status.label]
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
        Button {
            if projection.completed { onDetails?() } else { onToggle() }
        } label: {
            VStack(spacing: 5) {
                Text(item.title)
                    .font(.system(.title, design: .rounded).weight(.semibold))
                    .textCase(.uppercase)
                    .multilineTextAlignment(.center)
                if !projection.completed && (status == .completed || status == .violated) {
                    Image(systemName: status.symbol)
                }
            }
            .padding(.vertical, 15)
            .padding(.horizontal, titleInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(display.labels ? "\(type), \(item.title)" : item.title)
        .accessibilityValue(accessibleStatus)
        .accessibilityHint(projection.completed ? "Opens completion details" : (item.kind == .doItem ? "Toggles today’s completion" : "Toggles today’s violation"))
        .overlay(alignment: .topLeading) {
            if display.labels {
                VStack(alignment: .leading, spacing: 2) {
                    Text(type)
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .tracking(0.8)
                    Text(FieldLevelLabel.text(for: projection))
                        .font(.system(.caption2, design: .rounded).monospacedDigit())
                }
                    .fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    .padding(12)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .topTrailing) {
            if projection.completed {
                Image(systemName: "trophy.fill").font(.body.weight(.semibold)).padding(13)
                    .accessibilityHidden(true)
            } else if let forecast {
                clock(forecast).padding(10).accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 7) {
                if provisional { Image(systemName: "circle.dotted") }
                if previous { Image(systemName: "trophy") }
            }
            .font(.caption.weight(.semibold))
            .padding(12)
            .accessibilityHidden(true)
        }
        .overlay(alignment: .bottomTrailing) {
            if let onDetails {
                Button(action: onDetails) {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Details for \(item.title)")
            }
        }
        .foregroundStyle(ink)
        .background(ProgressionSkin.fill(for: item.kind, level: projection.level))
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
