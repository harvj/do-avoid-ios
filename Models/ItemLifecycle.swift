import Foundation

struct CompletionTrophy: Codable, Equatable {
    let earnedOn: CivilDay
    var acknowledgedOn: CivilDay?
}

struct ItemLifecycle: Codable, Equatable {
    let start: CivilDay
    var target: TargetLifetime
    var originalTarget: TargetLifetime?
    var closedOn: CivilDay?
    var trophy: CompletionTrophy?
}

struct PastLifecycle: Codable, Equatable {
    let lifecycle: ItemLifecycle
    var entries: [DayEntry]
}

enum TrophyTier: String, CaseIterable {
    case gold, silver, yellow
}

struct TrophyDisplay: Equatable {
    let yellow: Int
    let silver: Int
    let gold: Int

    init(completedCycles: Int) {
        let remainder = completedCycles % 10
        gold = completedCycles / 10
        silver = remainder / 5
        yellow = remainder % 5
    }

    subscript(tier: TrophyTier) -> Int {
        switch tier {
        case .yellow: return yellow
        case .silver: return silver
        case .gold: return gold
        }
    }

    var emblemCount: Int { gold + silver + yellow }

    func visibleTiers(limit: Int) -> [TrophyTier] {
        var tiers: [TrophyTier] = []
        for tier in TrophyTier.allCases {
            tiers.append(contentsOf: repeatElement(tier, count: min(self[tier], limit - tiers.count)))
        }
        return tiers
    }
}
