import SwiftUI

enum ProgressionSkin {
    private static let doing: [UInt32] = [0xD5D6D3, 0xB5C9AD, 0x90BB91, 0x66A879, 0x408C63, 0x24764D, 0xD4AF37]
    private static let avoiding: [UInt32] = [0xA64E4E, 0xC47861, 0xD3A078, 0xB6B38B, 0x8CAE8A, 0x669E80, 0xD4AF37]

    private static let scheduledDoing: [UInt32] = [0xD5D6D3, 0xC4CFC1, 0xB5C9AD, 0x90BB91, 0x66A879, 0x408C63, 0x24764D, 0xD4AF37]
    private static let scheduledAvoiding: [UInt32] = [0xA64E4E, 0xB76455, 0xC47861, 0xD3A078, 0xB6B38B, 0x8CAE8A, 0x669E80, 0xD4AF37]

    static func rgb(for kind: DoAvoidKind, level: Int, scheduled: Bool = false) -> UInt32 {
        if scheduled || level == 0 {
            return (kind == .doItem ? scheduledDoing : scheduledAvoiding)[level]
        }
        return (kind == .doItem ? doing : avoiding)[level - 1]
    }

    static func fill(for kind: DoAvoidKind, level: Int, scheduled: Bool = false) -> Color {
        let rgb = rgb(for: kind, level: level, scheduled: scheduled)
        return Color(.sRGB, red: Double(rgb >> 16) / 255,
                     green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static func ink(for kind: DoAvoidKind, level: Int, scheduled: Bool = false) -> Color {
        let darkAvoid = kind == .avoidItem && level == (scheduled ? 0 : 1)
        return (kind == .doItem && level == 6) || darkAvoid || (kind == .avoidItem && level == 0) ? .white : .black
    }
}

extension DailyStatus {
    var label: String {
        switch self {
        case .outsideLifetime: return "Outside lifecycle"
        case .neutral: return "Unmarked"
        case .completed: return "Completed"
        case .successful: return "No violation marked"
        case .violated: return "Violated"
        }
    }

    var symbol: String {
        switch self {
        case .outsideLifetime: return "minus"
        case .neutral: return "circle"
        case .completed, .successful: return "checkmark"
        case .violated: return "xmark"
        }
    }
}
