import Foundation

struct DayEntry: Identifiable, Codable, Equatable {
    let id: UUID
    let day: CivilDay

    /// A completion for Do and a violation for Avoid.
    var isMarked: Bool
    var note: String?
    var count: Int?
    var dailyCompletions: Int?
    var dailyRequirement: Int?

    var completedCount: Int { dailyCompletions ?? (isMarked ? 1 : 0) }

    mutating func setDailyCompletions(_ completed: Int, required: Int) {
        dailyCompletions = completed
        dailyRequirement = required
        isMarked = completed >= required
        outcomeUnrecorded = nil
    }

    var validDailyCompletions: Bool {
        switch (dailyCompletions, dailyRequirement) {
        case (nil, nil): return true
        case let (completed?, required?):
            return (0...4).contains(completed) && (1...4).contains(required)
                && isMarked == (completed >= required) && outcomeUnrecorded != true
        default: return false
        }
    }
    /// Nil has no confirmation decision; false is an explicit return to provisional.
    var avoidConfirmed: Bool?
    /// Notes and counts can survive clearing a DO outcome.
    var outcomeUnrecorded: Bool?

    init(id: UUID = UUID(), day: CivilDay, isMarked: Bool = false, note: String? = nil, count: Int? = nil, avoidConfirmed: Bool? = nil) {
        self.id = id
        self.day = day
        self.isMarked = isMarked
        self.note = note
        self.count = count
        self.avoidConfirmed = avoidConfirmed
    }
}
