import Foundation

struct CompletionTrophy: Codable, Equatable {
    let earnedOn: CivilDay
    var acknowledgedOn: CivilDay?
}

struct ItemLifecycle: Codable, Equatable {
    let start: CivilDay
    let target: TargetLifetime
    var closedOn: CivilDay?
    var trophy: CompletionTrophy?
}

struct PastLifecycle: Codable, Equatable {
    let lifecycle: ItemLifecycle
    var entries: [DayEntry]
}
