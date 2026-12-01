import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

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
        case .complete: return "Level 7, established, awaiting your choice"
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
    var observesPress = true

    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panePressed = false

    private var opensDetails: Bool {
        !item.lifecycle.isScheduled(day) || (projection.completed && !item.canResetTodayTrophy(on: day))
    }
    private var actionHint: String {
        if opensDetails { return "Opens item details" }
        if item.supportsDailyCompletions {
            return completedCount >= requiredCount ? "Resets today’s completions" : "Records one completion"
        }
        return item.kind == .doItem ? "Toggles today’s completion" : "Toggles today’s violation"
    }
    private var fill: Color { ProgressionSkin.fill(for: item.kind, level: projection.level, scheduled: item.lifecycle.schedule != nil) }

    private var showsCompletionOnAwardDay: Bool {
        requiredCount > 1 && item.lifecycle.trophy?.earnedOn == day && item.status(on: day) == .completed
    }
    private var daily: FieldDailyIndicator {
        FieldDailyIndicator(status: item.status(on: day), completed: projection.completed && !showsCompletionOnAwardDay)
    }
    private var requiredCount: Int { item.supportsDailyCompletions ? item.lifecycle.dailyRequirement(on: day) : 1 }
    private var completedCount: Int { item.entries[day]?.completedCount ?? 0 }
    private var statusDiameter: CGFloat { textSize.isAccessibilitySize ? 34 : 32 }
    private var ink: Color { ProgressionSkin.ink(for: item.kind, level: projection.level, scheduled: item.lifecycle.schedule != nil) }
    private var type: String { item.kind == .doItem ? "DO" : "AVOID" }
    private var provisional: Bool { display.provisional && projection.provisionalDays > 0 && !projection.completed }
    private var retirementWarning: Bool {
        !item.isRetired && projection.warnsOfRetirement(on: day, lifecycle: item.lifecycle)
    }
    private var forecast: ProgressionForecast? { display.clocks ? projection.forecast : nil }
    private var accessibleStatus: String {
        var values: [String]
        if projection.completed {
            values = [FieldDailyIndicator.complete.accessibilityValue]
            if showsCompletionOnAwardDay { values.append("\(completedCount) of \(requiredCount) completed today") }
        } else if day < item.lifecycle.start {
            values = ["Level \(projection.level), next cycle starts tomorrow"]
        } else {
            let count = requiredCount > 1
                ? "\(completedCount) of \(requiredCount) completed today" : daily.accessibilityValue
            values = ["Level \(projection.level)", item.lifecycle.isScheduled(day) ? count : "Unscheduled today"]
            if provisional { values.append("Includes provisional avoidance") }
            if display.clocks, let forecast {
                if let days = forecast.days {
                    values.append("\(days) estimated successful \(item.lifecycle.schedule == nil ? (days == 1 ? "day" : "days") : (days == 1 ? "opportunity" : "opportunities")) to level \(forecast.nextLevel)")
                    if forecast.nextLevel == 7 && item.kind == .avoidItem { values.append("Completion requires confirmation") }
                } else {
                    values.append("Completion awaiting confirmation")
                }
            }
        }
        if retirementWarning { values.append("Another miss tomorrow will retire this practice automatically and close the current cycle") }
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
                    if let forecast { clock(forecast) }
                    VStack(spacing: 3) {
                        Text(item.title)
                            .font(.system(textSize.isAccessibilitySize ? .title2 : .title, design: .rounded).weight(.semibold))
                            .textCase(.uppercase)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        if requiredCount > 1 {
                            HStack(spacing: 4) {
                                ForEach(0..<requiredCount, id: \.self) { index in
                                    Circle()
                                        .fill(index < completedCount ? ink : .clear)
                                        .overlay { Circle().strokeBorder(ink, lineWidth: 1) }
                                        .frame(width: 6, height: 6)
                                }
                            }
                            .accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    if !projection.completed || showsCompletionOnAwardDay { statusColumn }
                }
                .padding(.leading, textSize.isAccessibilitySize ? 8 : 12)
                .padding(.trailing, onDetails == nil ? 12 : 0)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .background {
                    if display.appearance == .glass && observesPress {
                        GlassPressFeedback { panePressed = $0 }
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(display.labels ? "\(type), \(item.title)" : item.title)
            .accessibilityValue(accessibleStatus)
            .accessibilityHint(actionHint)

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
                    .overlay(alignment: .leading) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(FieldLevelLabel.text(for: projection))
                            if retirementWarning {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.caption2.weight(.semibold))
                            }
                        }
                    }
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

/// Observes a touch while the button, scrolling, and quick-filter gestures arbitrate.
struct GlassPressFeedback: UIViewRepresentable {
    let onPress: (Bool) -> Void

    func makeUIView(context: Context) -> GlassPressAnchor { GlassPressAnchor() }

    func updateUIView(_ view: GlassPressAnchor, context: Context) {
        view.onPress = onPress
    }

    static func dismantleUIView(_ view: GlassPressAnchor, coordinator: ()) {
        view.detach()
    }
}

final class GlassPressAnchor: UIView, UIGestureRecognizerDelegate {
    var onPress: (Bool) -> Void = { _ in }
    private lazy var observer: GlassTouchObserver = {
        let gesture = GlassTouchObserver()
        gesture.delegate = self
        gesture.cancelsTouchesInView = false
        gesture.delaysTouchesBegan = false
        gesture.delaysTouchesEnded = false
        gesture.onPress = { [weak self] isPressed in self?.onPress(isPressed) }
        return gesture
    }()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        detach()
        guard window != nil else { return }
        var ancestor = superview
        while let view = ancestor {
            if let scroll = view as? UIScrollView {
                scroll.addGestureRecognizer(observer)
                return
            }
            ancestor = view.superview
        }
    }

    func detach() {
        observer.view?.removeGestureRecognizer(observer)
        observer.releasePress()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        bounds.contains(touch.location(in: self))
    }
}

private final class GlassTouchObserver: UIGestureRecognizer {
    var onPress: (Bool) -> Void = { _ in }
    private var origin: CGPoint?
    private weak var trackedTouch: UITouch?

    // Recognize immediately for visual feedback without participating in gesture arbitration.
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard origin == nil, touches.count == 1, let touch = touches.first else {
            endObservation()
            return
        }
        trackedTouch = touch
        origin = touch.location(in: view)
        onPress(true)
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let origin, let touch = trackedTouch, touches.contains(touch) else { return }
        let location = touch.location(in: view)
        if hypot(location.x - origin.x, location.y - origin.y) > 10 { endObservation() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { endObservation() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { endObservation() }
    override func reset() { releasePress() }

    func releasePress() {
        guard origin != nil else { return }
        origin = nil
        trackedTouch = nil
        onPress(false)
    }

    private func endObservation() {
        releasePress()
        state = state == .began ? .ended : .failed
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

    init(id: UUID, day: CivilDay? = nil) {
        // Use explicit bytes and wrapping arithmetic so identity is stable across launches.
        var bytes = id.uuid
        var seed: UInt64 = 14_695_981_039_346_656_037
        withUnsafeBytes(of: &bytes) { buffer in
            for byte in buffer { seed = (seed ^ UInt64(byte)) &* 1_099_511_628_211 }
        }
        if let day {
            // A civil-day offset is stable across locales and time-zone changes.
            let offset = CivilDay(containing: Date(timeIntervalSinceReferenceDate: 0), in: CivilDay.utc).distance(to: day)
            var encoded = UInt64(bitPattern: Int64(offset)).littleEndian
            withUnsafeBytes(of: &encoded) { buffer in
                for byte in buffer { seed = (seed ^ UInt64(byte)) &* 1_099_511_628_211 }
            }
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

struct GlassOptics: View, Animatable {
    @Environment(\.displayScale) private var displayScale
    let material: GlassPaneMaterial
    let reflectionScale: Double
    var compression: CGFloat
    var fourSided = false

    var animatableData: CGFloat {
        get { compression }
        set { compression = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let pixel = 1 / displayScale
            let depth = GlassOpticalProfile.edgeDepth(compression: compression) * (fourSided ? 0.72 : 1)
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
            if fourSided {
                // Keep the corners clean by meeting the top and bottom faces.
                let sideDepth = max(pixel * 2, depth * 0.65)
                let sideHeight = max(0, bottom - 2 * pixel)
                let leftFace = CGRect(x: 0, y: pixel, width: sideDepth, height: sideHeight)
                let rightFace = leftFace.offsetBy(dx: width - sideDepth, dy: 0)
                context.fill(Path(leftFace), with: .linearGradient(
                    Gradient(colors: [.white.opacity(0.50 - 0.26 * press), .clear]),
                    startPoint: .zero, endPoint: CGPoint(x: sideDepth, y: 0)
                ))
                context.fill(Path(rightFace), with: .linearGradient(
                    Gradient(colors: [.clear, .black.opacity(0.43 - 0.18 * press)]),
                    startPoint: CGPoint(x: width - sideDepth, y: 0), endPoint: CGPoint(x: width, y: 0)
                ))
                stripe(CGRect(x: width - sideDepth, y: pixel, width: pixel, height: sideHeight),
                       .white.opacity(0.19 - 0.11 * press))
            }
        }
    }

    private func drawReflections(in context: GraphicsContext, size: CGSize) {
        let map = context.resolve(Image("GlassReflection-diffuse"))
        var light = context
        // Calendar tiles keep the printed face at the same luminance during the press.
        // Compression remains visible in the four edge faces.
        let surfaceCompression = fourSided ? 0 : compression
        light.opacity = (0.35 + material.intensity * 0.38) * reflectionScale
            * (1 - 0.28 * Double(surfaceCompression))

        // Sample one oversized image per pane. Identity controls the crop even when
        // a pane moves within the Field. Tall panes reveal more of the same map.
        let height = max(245, size.height * 1.27)
        let horizontalOffset = (material.centerX - 0.62) * size.width * 0.70
        let verticalAnchor = (material.centerY - 0.5) * 0.85
        let top = (size.height - height) * (0.5 + verticalAnchor)
        light.draw(map, in: CGRect(x: horizontalOffset - size.width * 0.18 - 4 * surfaceCompression,
                                   y: top + 4 * surfaceCompression,
                                   width: size.width * 1.35, height: height))
    }
}
