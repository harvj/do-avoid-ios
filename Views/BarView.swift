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

    private var opensDetails: Bool { projection.completed || day < item.lifecycle.start }
    private var fill: Color { ProgressionSkin.fill(for: item.kind, level: projection.level) }

    private var daily: FieldDailyIndicator {
        FieldDailyIndicator(status: item.status(on: day), completed: projection.completed)
    }
    private var statusDiameter: CGFloat { textSize.isAccessibilitySize ? 34 : 32 }
    private var ink: Color { ProgressionSkin.ink(for: item.kind, level: projection.level) }
    private var type: String { item.kind == .doItem ? "DO" : "AVOID" }
    private var provisional: Bool { display.provisional && projection.provisionalDays > 0 && !projection.completed }
    private var earnedTrophies: TrophyDisplay? {
        guard display.previous, item.previousTrophies > 0 else { return nil }
        return TrophyDisplay(completedCycles: item.previousTrophies)
    }
    private var forecast: ProgressionForecast? { display.clocks ? projection.forecast : nil }
    private var accessibleStatus: String {
        var values: [String]
        if projection.completed {
            values = [daily.accessibilityValue]
        } else if day < item.lifecycle.start {
            values = ["Level 1, next cycle starts tomorrow"]
        } else {
            values = ["Level \(projection.level)", daily.accessibilityValue]
            if provisional { values.append("Includes provisional avoidance") }
            if display.clocks, let forecast {
                if let days = forecast.days {
                    values.append("\(days) estimated successful \(days == 1 ? "day" : "days") to level \(forecast.nextLevel)")
                    if forecast.nextLevel == 7 && item.kind == .avoidItem { values.append("Completion requires confirmation") }
                } else {
                    values.append("Completion awaiting confirmation")
                }
            }
        }
        if let earnedTrophies {
            let counts = TrophyTier.allCases.compactMap { tier -> String? in
                let count = earnedTrophies[tier]
                return count > 0 ? "\(count) \(tier.rawValue)" : nil
            }
            values.append("\(item.previousTrophies) previous completions: \(counts.joined(separator: ", "))")
        }
        return values.joined(separator: ", ")
    }

    var body: some View {
        if display.appearance == .glass {
            let motion = GlassPaneMotion(pressed: panePressed, reduceMotion: reduceMotion)
            pane.overlay {
                GlassOptics(material: GlassPaneMaterial(id: item.id),
                            reflectionScale: ink == .white ? 0.45 : 1,
                            compression: motion.compression)
                    .animation(motion.animation, value: motion.compression)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        } else {
            pane
        }
    }

    private var pane: some View {
        HStack(spacing: 0) {
            Button {
                if opensDetails { onDetails?() } else { onToggle() }
            } label: {
                HStack(spacing: textSize.isAccessibilitySize ? 4 : 6) {
                    if display.labels || provisional { helperColumn }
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
                    titleGroup
                    statusColumn
                }
                .padding(.leading, textSize.isAccessibilitySize ? 8 : 12)
                .padding(.trailing, onDetails == nil ? 12 : 0)
                .padding(.vertical, earnedTrophies == nil ? 12 : 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .modifier(FieldPaneButtonStyle(appearance: display.appearance, pressed: $panePressed))
            .accessibilityLabel(display.labels ? "\(type), \(item.title)" : item.title)
            .accessibilityValue(accessibleStatus)
            .accessibilityHint(opensDetails ? "Opens item details" : (item.kind == .doItem ? "Toggles today’s completion" : "Toggles today’s violation"))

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

    private var titleGroup: some View {
        VStack(spacing: 3) {
            Text(item.title)
                .font(.system(textSize.isAccessibilitySize ? .title2 : .title, design: .rounded).weight(.semibold))
                .textCase(.uppercase)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            if let earnedTrophies {
                TrophyRow(collection: earnedTrophies)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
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
            if provisional {
                Image(systemName: "circle.dotted")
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

    var compression: CGFloat { pressed ? 1 : 0 }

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

enum GlassOpticalProfile {
    static func edgeDepth(compression: CGFloat) -> CGFloat {
        3.8 * (1 - 0.64 * compression)
    }
}

struct GlassPaneMaterial: Equatable {
    let centerX: CGFloat
    let centerY: CGFloat
    let intensity: Double

    init(id: UUID) {
        // Use explicit bytes and wrapping arithmetic so identity is stable across launches.
        var bytes = id.uuid
        var seed: UInt64 = 14_695_981_039_346_656_037
        withUnsafeBytes(of: &bytes) { buffer in
            for byte in buffer { seed = (seed ^ UInt64(byte)) &* 1_099_511_628_211 }
        }
        func next() -> Double {
            seed = seed &+ 0x9E3779B97F4A7C15
            var value = seed
            value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
            value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
            return Double((value ^ (value >> 31)) >> 48) / 65_535
        }
        centerX = 0.13 + 0.75 * next()
        centerY = 0.18 + 0.60 * next()
        _ = next() // Preserve the evaluated Diffuse intensity seed slot.
        intensity = 0.10 + 0.10 * next()
    }
}

private struct GlassOptics: View, Animatable {
    @Environment(\.displayScale) private var displayScale
    let material: GlassPaneMaterial
    let reflectionScale: Double
    var compression: CGFloat

    var animatableData: CGFloat {
        get { compression }
        set { compression = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let pixel = 1 / displayScale
            let depth = GlassOpticalProfile.edgeDepth(compression: compression)
            let press = Double(compression)
            let width = size.width
            let bottom = size.height

            func stripe(_ rect: CGRect, _ color: Color) {
                context.fill(Path(rect), with: .color(color))
            }

            drawReflections(in: context, size: size)

            // The exposed front edge and refracted lip define the pane's thickness.
            stripe(CGRect(x: 0, y: 0, width: width, height: pixel),
                   .white.opacity(0.66 - 0.27 * press))
            stripe(CGRect(x: 0, y: depth, width: width, height: pixel),
                   .black.opacity(0.25 - 0.10 * press))

            // A localized edge shadow separates the glass from the printed surface.
            let shadowStart = depth + pixel
            context.fill(Path(CGRect(x: 0, y: shadowStart, width: width, height: depth)), with: .linearGradient(
                Gradient(colors: [.black.opacity(0.28 - 0.12 * press), .clear]),
                startPoint: CGPoint(x: 0, y: shadowStart),
                endPoint: CGPoint(x: 0, y: shadowStart + depth)
            ))

            // One directional reflection, confined to the top edge face.
            context.fill(Path(CGRect(x: 0, y: pixel, width: width, height: max(pixel, depth - pixel))),
                         with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(0.38 - 0.13 * press), location: 0),
                    .init(color: .white.opacity(0.09), location: 0.50),
                    .init(color: .clear, location: 0.83)
                ]),
                startPoint: .zero, endPoint: CGPoint(x: width, y: 0)
            ))

            // The lower edge faces away from the light and resolves to a dark seam.
            let lowerLip = bottom - depth
            stripe(CGRect(x: 0, y: lowerLip, width: width, height: pixel), .white.opacity(0.27))
            context.fill(Path(CGRect(x: 0, y: lowerLip + pixel, width: width, height: max(pixel, depth - pixel))),
                         with: .linearGradient(
                Gradient(colors: [.clear, .black.opacity(0.34 + 0.07 * press)]),
                startPoint: CGPoint(x: 0, y: lowerLip), endPoint: CGPoint(x: 0, y: bottom)
            ))
        }
    }

    private func drawReflections(in context: GraphicsContext, size: CGSize) {
        let map = context.resolve(Image("GlassReflection-diffuse"))
        var light = context
        light.opacity = (0.35 + material.intensity * 0.38) * reflectionScale
            * (1 - 0.28 * Double(compression))

        // Sample one oversized image per pane. Identity controls the crop even when
        // a pane moves within the Field. Tall panes reveal more of the same map.
        let height = max(245, size.height * 1.27)
        let horizontalOffset = (material.centerX - 0.62) * size.width * 0.70
        let verticalAnchor = (material.centerY - 0.5) * 0.85
        let top = (size.height - height) * (0.5 + verticalAnchor)
        light.draw(map, in: CGRect(x: horizontalOffset - size.width * 0.18 - 4 * compression,
                                   y: top + 4 * compression,
                                   width: size.width * 1.35, height: height))
    }
}

private struct TrophyRow: View {
    let collection: TrophyDisplay

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(limit: 5)
            row(limit: 4)
            row(limit: 3)
            row(limit: 2)
            row(limit: 1)
            overflow(collection.emblemCount)
        }
    }

    private func row(limit: Int) -> some View {
        let tiers = collection.visibleTiers(limit: limit)
        return HStack(spacing: 4) {
            ForEach(tiers.indices, id: \.self) { index in
                TrophyEmblem(tier: tiers[index])
            }
            if collection.emblemCount > tiers.count {
                overflow(collection.emblemCount - tiers.count)
            }
        }
        .fixedSize()
    }

    private func overflow(_ count: Int) -> some View {
        Text("+\(count.formatted())")
            .font(.caption2.monospacedDigit().weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// A ring distinguishes silver. Gold adds a sparkle to the ring and cup.
struct TrophyEmblem: View {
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
