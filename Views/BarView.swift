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
            pane.overlay {
                GeometryReader { geometry in
                    GlassOptics(profile: .current, reflection: .current,
                                material: GlassPaneMaterial(id: item.id),
                                fieldY: geometry.frame(in: .named(GlassFieldSpace.content)).minY,
                                reflectionScale: ink == .white ? 0.45 : 1,
                                compression: motion.compression)
                        .animation(motion.animation, value: motion.compression)
                }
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

enum GlassOpticalProfile: String, CaseIterable {
    case subtle, balanced, pronounced

    static let current: Self = {
        #if DOAVOID_LAB
        if let name = ProcessInfo.processInfo.environment["DOAVOID_GLASS_PROFILE"],
           let profile = Self(rawValue: name) {
            return profile
        }
        #endif
        return .balanced
    }()

    private var restingDepth: CGFloat {
        switch self {
        case .subtle: return 2
        case .balanced: return 3.8
        case .pronounced: return 5.5
        }
    }

    var strength: Double {
        switch self {
        case .subtle: return 0.62
        case .balanced: return 1
        case .pronounced: return 1.36
        }
    }

    func edgeDepth(compression: CGFloat) -> CGFloat {
        restingDepth * (1 - 0.64 * compression)
    }
}

enum GlassFieldSpace {
    static let content = "field.printed-content"
}

enum GlassReflection: String {
    case edges, environment, individual, combined, map, optical
    case diffuse, streaked, mixed

    static let current: Self = {
        #if DOAVOID_LAB
        if let name = ProcessInfo.processInfo.environment["DOAVOID_GLASS_REFLECTION"],
           let reflection = Self(rawValue: name) {
            return reflection
        }
        #endif
        return .mixed
    }()

    var includesEnvironment: Bool { self == .environment || self == .combined }
    var includesPane: Bool { self == .individual || self == .combined }
}

struct GlassPaneMaterial: Equatable {
    let centerX: CGFloat
    let centerY: CGFloat
    let spread: CGFloat
    let intensity: Double
    let edgeShift: CGFloat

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
        spread = 0.26 + 0.21 * next()
        intensity = 0.10 + 0.10 * next()
        edgeShift = CGFloat(next() - 0.5)
    }
}

private struct GlassOptics: View, Animatable {
    @Environment(\.displayScale) private var displayScale
    let profile: GlassOpticalProfile
    let reflection: GlassReflection
    let material: GlassPaneMaterial
    let fieldY: CGFloat
    let reflectionScale: Double
    var compression: CGFloat

    var animatableData: CGFloat {
        get { compression }
        set { compression = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let pixel = 1 / displayScale
            let depth = profile.edgeDepth(compression: compression)
                + (reflection.includesPane ? material.edgeShift * (1 - compression) : 0)
            let strength = profile.strength
            let press = Double(compression)
            let width = size.width
            let bottom = size.height

            func stripe(_ rect: CGRect, _ color: Color) {
                context.fill(Path(rect), with: .color(color))
            }

            drawReflections(in: context, size: size)

            // The exposed front edge and refracted lip define the pane's thickness.
            stripe(CGRect(x: 0, y: 0, width: width, height: pixel),
                   .white.opacity(strength * (0.66 - 0.27 * press)))
            stripe(CGRect(x: 0, y: depth, width: width, height: pixel),
                   .black.opacity(strength * (0.25 - 0.10 * press)))

            // A localized edge shadow separates the glass from the printed surface.
            let shadowStart = depth + pixel
            context.fill(Path(CGRect(x: 0, y: shadowStart, width: width, height: depth)), with: .linearGradient(
                Gradient(colors: [.black.opacity(strength * (0.28 - 0.12 * press)), .clear]),
                startPoint: CGPoint(x: 0, y: shadowStart),
                endPoint: CGPoint(x: 0, y: shadowStart + depth)
            ))

            // One directional reflection, confined to the top edge face.
            context.fill(Path(CGRect(x: 0, y: pixel, width: width, height: max(pixel, depth - pixel))),
                         with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(strength * (0.38 - 0.13 * press)), location: 0),
                    .init(color: .white.opacity(strength * 0.09), location: 0.50),
                    .init(color: .clear, location: 0.83)
                ]),
                startPoint: .zero, endPoint: CGPoint(x: width, y: 0)
            ))

            // The lower edge faces away from the light and resolves to a dark seam.
            let lowerLip = bottom - depth
            stripe(CGRect(x: 0, y: lowerLip, width: width, height: pixel), .white.opacity(strength * 0.27))
            context.fill(Path(CGRect(x: 0, y: lowerLip + pixel, width: width, height: max(pixel, depth - pixel))),
                         with: .linearGradient(
                Gradient(colors: [.clear, .black.opacity(strength * (0.34 + 0.07 * press))]),
                startPoint: CGPoint(x: 0, y: lowerLip), endPoint: CGPoint(x: 0, y: bottom)
            ))
        }
    }

    private func drawReflections(in context: GraphicsContext, size: CGSize) {
        switch reflection {
        case .diffuse, .streaked, .mixed:
            drawAbstractReflection(in: context, size: size)
            return
        case .map:
            drawReflectionMap(in: context, size: size)
            return
        case .optical:
            drawOpticalVariation(in: context, size: size)
            return
        case .edges, .environment, .individual, .combined:
            break
        }

        let width = size.width
        let press = Double(compression)
        let brightness = reflectionScale * (1 - 0.24 * press)
        let settling = 2 * compression

        if reflection.includesEnvironment {
            // Sample the same lights in stack coordinates; scrolling does not move those lights.
            let sharedOpacity = reflection == .combined ? 0.15 : 0.23
            softLight(in: context, center: CGPoint(x: width * 0.79, y: 250 - fieldY + settling),
                      radiusX: width * 0.34, radiusY: 415, opacity: brightness * sharedOpacity)
            softLight(in: context, center: CGPoint(x: width * 0.56, y: 290 - fieldY + settling),
                      radiusX: width * 0.10, radiusY: 355, opacity: brightness * sharedOpacity * 0.40)
        }

        if reflection.includesPane {
            let opacity = brightness * material.intensity * (reflection == .combined ? 0.90 : 1.35)
            let center = CGPoint(x: width * material.centerX, y: size.height * material.centerY + settling)
            softLight(in: context, center: center, radiusX: width * material.spread,
                      radiusY: min(44, size.height * 0.45), opacity: opacity)
            softLight(in: context,
                      center: CGPoint(x: center.x + width * 0.09, y: center.y + size.height * 0.13),
                      radiusX: width * material.spread * 0.65, radiusY: min(14, size.height * 0.16),
                      opacity: opacity * 0.40)
        }
    }

    private func drawAbstractReflection(in context: GraphicsContext, size: CGSize) {
        let name = "GlassReflection-" + reflection.rawValue
        let map = context.resolve(Image(name))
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

    private func drawReflectionMap(in context: GraphicsContext, size: CGSize) {
        let period: CGFloat = 174
        let paneOffset = (material.centerY - 0.48) * 96
        let phase = (fieldY + paneOffset - 4 * compression).truncatingRemainder(dividingBy: period)
        let window = context.resolve(Image("GlassWindowReflection"))
        var reflection = context
        reflection.opacity = (0.32 + material.intensity * 0.32) * reflectionScale
            * (1 - 0.28 * Double(compression))
        let horizontalShift = (material.centerX - 0.50) * size.width * 0.50 - 4 * compression
        // Tile the light in Field coordinates and shift its sample per pane.
        for tile in -1...Int(ceil(size.height / period)) + 1 {
            reflection.draw(window, in: CGRect(x: horizontalShift, y: CGFloat(tile) * period - phase,
                                                width: size.width, height: period))
        }
    }

    private func drawOpticalVariation(in context: GraphicsContext, size: CGSize) {
        let center = (0.55 + material.centerX * 0.41) * size.width
        let spread = (0.07 + material.spread * 0.16) * size.width
        let bow = (material.centerY - 0.40) * 125 * (1 - 0.55 * compression)
        let offset = 4 * compression
        let height = size.height

        func bentReflection(shift: CGFloat) -> Path {
            let left = center - spread + shift - offset
            var path = Path()
            path.move(to: CGPoint(x: left, y: -1))
            path.addQuadCurve(to: CGPoint(x: left + bow * 0.72, y: height + 1),
                              control: CGPoint(x: left + bow, y: height * 0.50))
            path.addLine(to: CGPoint(x: left + spread * 1.55 + bow * 0.72, y: height + 1))
            path.addQuadCurve(to: CGPoint(x: left + spread * 1.55, y: -1),
                              control: CGPoint(x: left + spread * 1.55 + bow, y: height * 0.55))
            path.closeSubpath()
            return path
        }

        let strength = reflectionScale * (1 - 0.30 * Double(compression))
        // The fainter displaced return is calculated from the same distorted boundary.
        context.fill(bentReflection(shift: 7), with: .color(.white.opacity(0.07 * strength)))
        context.fill(bentReflection(shift: 0), with: .linearGradient(
            Gradient(colors: [.clear, .white.opacity((0.20 + material.intensity) * strength), .clear]),
            startPoint: CGPoint(x: center - spread, y: 0),
            endPoint: CGPoint(x: center + spread + abs(bow), y: 0)
        ))
    }

    private func softLight(in context: GraphicsContext, center: CGPoint,
                           radiusX: CGFloat, radiusY: CGFloat, opacity: Double) {
        guard radiusX > 0, radiusY > 0 else { return }
        var light = context
        light.translateBy(x: center.x, y: center.y)
        light.scaleBy(x: radiusX, y: radiusY)
        light.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(
            Gradient(stops: [
                .init(color: .white.opacity(opacity), location: 0),
                .init(color: .white.opacity(opacity * 0.58), location: 0.45),
                .init(color: .clear, location: 1)
            ]),
            center: .zero, startRadius: 0, endRadius: 1
        ))
    }
}
