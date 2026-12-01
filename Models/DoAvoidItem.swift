import Foundation

enum DailyStatus: Equatable {
    case outsideLifetime
    case neutral
    case completed
    case successful
    case violated
}

struct DoAvoidItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    let kind: DoAvoidKind
    let createdAt: Date
    let createdDay: CivilDay
    private(set) var entries: [CivilDay: DayEntry]
    var isRetired: Bool
    var nextDailyRequirement: Int?
    var lifecycle: ItemLifecycle
    private(set) var pastLifecycles: [PastLifecycle]
    private(set) var corrections: [HistoryCorrection] = []

    init(
        title: String,
        kind: DoAvoidKind,
        createdAt: Date = Date(),
        timeZone: TimeZone = .autoupdatingCurrent,
        target: TargetLifetime = .thirty
    ) {
        self.init(
            id: UUID(), title: title, kind: kind, createdAt: createdAt,
            createdDay: CivilDay(containing: createdAt, in: timeZone), entries: [:], isRetired: false, target: target
        )
    }

    init(
        id: UUID, title: String, kind: DoAvoidKind, createdAt: Date,
        createdDay: CivilDay, entries: [CivilDay: DayEntry], isRetired: Bool, target: TargetLifetime = .thirty
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.createdAt = createdAt
        self.createdDay = createdDay
        self.entries = entries
        self.isRetired = isRetired
        lifecycle = ItemLifecycle(start: createdDay, target: target)
        pastLifecycles = []
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, kind, createdAt, createdDay, entries, isRetired, lifecycle, pastLifecycles, corrections, nextDailyRequirement
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let records = try container.decode([DayEntry].self, forKey: .entries)
        var entries: [CivilDay: DayEntry] = [:]
        var ids: Set<UUID> = []
        for entry in records {
            guard entry.validDailyCompletions else {
                throw DecodingError.dataCorruptedError(forKey: .entries, in: container, debugDescription: "Invalid daily count")
            }
            guard entries[entry.day] == nil, ids.insert(entry.id).inserted else {
                throw DecodingError.dataCorruptedError(
                    forKey: .entries, in: container, debugDescription: "Duplicate day or entry ID"
                )
            }
            entries[entry.day] = entry
        }
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            title: try container.decode(String.self, forKey: .title),
            kind: try container.decode(DoAvoidKind.self, forKey: .kind),
            createdAt: try container.decode(Date.self, forKey: .createdAt),
            createdDay: try container.decode(CivilDay.self, forKey: .createdDay),
            entries: entries,
            isRetired: try container.decode(Bool.self, forKey: .isRetired)
        )
        nextDailyRequirement = try container.decodeIfPresent(Int.self, forKey: .nextDailyRequirement)
        if let nextDailyRequirement, !(1...4).contains(nextDailyRequirement) {
            throw DecodingError.dataCorruptedError(forKey: .nextDailyRequirement, in: container, debugDescription: "Invalid daily requirement")
        }
        corrections = try container.decodeIfPresent([HistoryCorrection].self, forKey: .corrections) ?? []
        guard corrections.allSatisfy({ $0.day >= $0.cycleStart &&
            ($0.before == nil || $0.before?.day == $0.day) &&
            ($0.after == nil || $0.after?.day == $0.day) }) else {
            throw DecodingError.dataCorruptedError(forKey: .corrections, in: container, debugDescription: "Invalid correction")
        }
        if decoder.userInfo[.requiresLifecycle] as? Bool == true {
            lifecycle = try container.decode(ItemLifecycle.self, forKey: .lifecycle)
            pastLifecycles = try container.decode([PastLifecycle].self, forKey: .pastLifecycles)
            guard lifecycle.start >= createdDay,
                  Self.valid(lifecycle),
                  (!isRetired || lifecycle.trophy == nil || lifecycle.trophy?.acknowledgedOn != nil),
                  (isRetired || lifecycle.closedOn == nil),
                  kind == .avoidItem || !records.contains(where: { $0.avoidConfirmed != nil }) else {
                throw DecodingError.dataCorruptedError(forKey: .lifecycle, in: container, debugDescription: "Invalid lifecycle")
            }
            var start = createdDay
            for past in pastLifecycles {
                guard past.lifecycle.start >= start, let end = past.lifecycle.closedOn,
                      end <= lifecycle.start, Self.valid(past.lifecycle),
                      Set(past.entries.map(\.day)).count == past.entries.count,
                      past.entries.allSatisfy({ $0.validDailyCompletions && ids.insert($0.id).inserted }) else {
                    throw DecodingError.dataCorruptedError(forKey: .pastLifecycles, in: container, debugDescription: "Invalid past lifecycle")
                }
                start = end
            }
            guard lifecycle.start >= start else {
                throw DecodingError.dataCorruptedError(forKey: .lifecycle, in: container, debugDescription: "Overlapping lifecycles")
            }
        } else {
            lifecycle = try container.decodeIfPresent(ItemLifecycle.self, forKey: .lifecycle) ?? lifecycle
            pastLifecycles = try container.decodeIfPresent([PastLifecycle].self, forKey: .pastLifecycles) ?? []
        }
    }

    private static func valid(_ lifecycle: ItemLifecycle) -> Bool {
        if lifecycle.schedule?.valid == false { return false }
        if let changes = lifecycle.dailyRequirementChanges {
            guard (lifecycle.schedule?.cadence ?? .daily) == .daily,
                  changes.allSatisfy({ $0.day >= lifecycle.start && (1...4).contains($0.required) }),
                  zip(changes, changes.dropFirst()).allSatisfy({ $0.day < $1.day }) else { return false }
        }
        if let end = lifecycle.closedOn, end < lifecycle.start { return false }
        if let trophy = lifecycle.trophy {
            if trophy.earnedOn < lifecycle.start { return false }
            if let end = lifecycle.closedOn, end < trophy.earnedOn { return false }
            if let acknowledged = trophy.acknowledgedOn {
                return acknowledged >= trophy.earnedOn && acknowledged == lifecycle.closedOn
            }
        }
        return true
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(kind, forKey: .kind)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(createdDay, forKey: .createdDay)
        try container.encode(allEntriesSorted, forKey: .entries)
        try container.encode(isRetired, forKey: .isRetired)
        try container.encode(lifecycle, forKey: .lifecycle)
        try container.encode(pastLifecycles, forKey: .pastLifecycles)
        try container.encodeIfPresent(nextDailyRequirement, forKey: .nextDailyRequirement)
        if !corrections.isEmpty { try container.encode(corrections, forKey: .corrections) }
    }

    var allEntriesSorted: [DayEntry] {
        entries.values.sorted { $0.day < $1.day }
    }

    var trophyCount: Int { previousTrophies + (lifecycle.trophy == nil ? 0 : 1) }

    mutating func migrateToThirtyDayCycle(asOf day: CivilDay) {
        // Achieved cycles retain the rules under which they were recorded.
        guard lifecycle.trophy == nil else { return }
        if lifecycle.target != .thirty {
            lifecycle.originalTarget = lifecycle.target
            lifecycle.target = .thirty
        }
        awardIfEligible(on: day)
    }

    var previousTrophies: Int { pastLifecycles.filter { $0.lifecycle.trophy != nil }.count }

    func status(on day: CivilDay) -> DailyStatus {
        let entry = entries[day]
        guard lifecycle.isScheduled(day) else { return .outsideLifetime }
        return status(for: entry)
    }

    func timelineStatus(on day: CivilDay) -> DailyStatus {
        if let entry = entries[day] { return status(for: entry) }
        if day >= lifecycle.start && day <= (lifecycle.closedOn ?? day) { return status(for: nil) }
        if let attempt = pastLifecycles.last(where: { $0.lifecycle.start <= day && day <= ($0.lifecycle.closedOn ?? day) }) {
            return status(for: attempt.entries.first { $0.day == day })
        }
        return .outsideLifetime
    }

    private func status(for entry: DayEntry?) -> DailyStatus {
        let marked = entry?.isMarked ?? false
        switch kind {
        case .doItem: return marked ? .completed : .neutral
        case .avoidItem: return marked ? .violated : .successful
        }
    }

    var supportsDailyCompletions: Bool {
        kind == .doItem && (lifecycle.schedule?.cadence ?? .daily) == .daily
    }

    func canResetTodayTrophy(on day: CivilDay) -> Bool {
        supportsDailyCompletions && !isRetired && lifecycle.closedOn == nil
            && lifecycle.trophy?.earnedOn == day && lifecycle.trophy?.acknowledgedOn == nil
            && entries[day]?.isMarked == true
    }

    mutating func cycleDailyCompletions(on day: CivilDay, timestamp: Date) {
        let completed = entries[day]?.completedCount ?? 0
        let reset = completed >= lifecycle.dailyRequirement(on: day)
        if reset && canResetTodayTrophy(on: day) { lifecycle.trophy = nil }
        setDailyCompletions(reset ? 0 : completed + 1, on: day, timestamp: reset ? timestamp : nil)
        awardIfEligible(on: day)
    }

    mutating func changeDailyRequirement(to required: Int, on day: CivilDay) {
        let effectiveDay = max(day, lifecycle.start)
        var changes = lifecycle.dailyRequirementChanges ?? []
        changes.removeAll { $0.day == effectiveDay }
        changes.append(DailyRequirementChange(day: effectiveDay, required: required))
        lifecycle.dailyRequirementChanges = changes.sorted { $0.day < $1.day }
        guard effectiveDay == day else { return }
        if var entry = entries[day] {
            entry.setDailyCompletions(entry.completedCount, required: required)
            entries[day] = entry
        }
        if lifecycle.trophy?.earnedOn == day, lifecycle.closedOn == nil, entries[day]?.isMarked != true {
            lifecycle.trophy = nil
        }
        awardIfEligible(on: day)
    }

    mutating func setDailyCompletions(_ completed: Int, on day: CivilDay, timestamp: Date? = nil) {
        let before = entries[day]
        var entry = before ?? DayEntry(day: day)
        entry.setDailyCompletions(completed, required: lifecycle.dailyRequirement(on: day))
        entries[day] = entry
        if let timestamp, before != entry {
            corrections.append(HistoryCorrection(cycleStart: lifecycle.start, day: day, timestamp: timestamp,
                                                 before: before, after: entry))
        }
    }

    mutating func toggleMarked(on day: CivilDay) {
        var entry = entries[day] ?? DayEntry(day: day)
        if let required = entry.dailyRequirement {
            entry.setDailyCompletions(entry.isMarked ? 0 : required, required: required)
        } else {
            entry.isMarked.toggle()
        }
        entry.outcomeUnrecorded = nil
        if kind == .avoidItem { entry.avoidConfirmed = nil }
        entries[day] = entry
    }

    mutating func updateEntry(on day: CivilDay, isMarked: Bool, note: String?, count: Int?) {
        if supportsDailyCompletions, let previous = entries[day], let required = previous.dailyRequirement {
            var entry = previous
            if entry.isMarked != isMarked { entry.setDailyCompletions(isMarked ? required : 0, required: required) }
            entry.note = note
            entry.count = count
            entries[day] = entry
            return
        }
        let confirmation = isMarked ? nil : entries[day]?.avoidConfirmed
        entries[day] = DayEntry(
            id: entries[day]?.id ?? UUID(), day: day, isMarked: isMarked, note: note,
            count: count, avoidConfirmed: confirmation
        )
    }

    mutating func recordOutcome(_ outcome: DailyOutcome, on day: CivilDay, attempt: Int?) {
        guard outcome == .successful || outcome == .unsuccessful else { return }
        if let attempt {
            let index = pastLifecycles[attempt].entries.firstIndex { $0.day == day }
            var entry = index.map { pastLifecycles[attempt].entries[$0] } ?? DayEntry(day: day)
            apply(outcome, to: &entry)
            if let index {
                pastLifecycles[attempt].entries[index] = entry
            } else {
                pastLifecycles[attempt].entries.append(entry)
                pastLifecycles[attempt].entries.sort { $0.day < $1.day }
            }
        } else {
            var entry = entries[day] ?? DayEntry(day: day)
            apply(outcome, to: &entry)
            entries[day] = entry
        }
    }

    @discardableResult
    mutating func applyCorrection(_ outcome: DailyOutcome, on day: CivilDay, today: CivilDay, timestamp: Date?) -> Bool {
        guard canEditHistory(on: day, today: today),
              HistoryDraft.choices(kind: kind, day: day, today: today).contains(outcome) else { return false }
        let before = entries[day]
        if supportsDailyCompletions, before?.dailyRequirement != nil || lifecycle.dailyRequirement(on: day) > 1 {
            setDailyCompletions(outcome == .successful ? lifecycle.dailyRequirement(on: day) : 0,
                                on: day, timestamp: timestamp)
            return true
        }
        if kind == .doItem && outcome == .pending {
            if var entry = before, entry.note != nil || entry.count != nil {
                entry.isMarked = false
                entry.outcomeUnrecorded = true
                entries[day] = entry
            } else {
                entries[day] = nil
            }
        } else if outcome == .provisional {
            var entry = before ?? DayEntry(day: day)
            entry.isMarked = false
            entry.avoidConfirmed = nil
            entries[day] = entry
        } else {
            recordOutcome(outcome, on: day, attempt: nil)
        }
        if let timestamp, before != entries[day] {
            corrections.append(HistoryCorrection(cycleStart: lifecycle.start, day: day, timestamp: timestamp,
                                                 before: before, after: entries[day]))
        }
        return true
    }

    private func apply(_ outcome: DailyOutcome, to entry: inout DayEntry) {
        entry.outcomeUnrecorded = nil
        if let required = entry.dailyRequirement {
            entry.setDailyCompletions(outcome == .successful ? required : 0, required: required)
        } else if kind == .doItem {
            entry.isMarked = outcome == .successful
        } else {
            entry.isMarked = outcome == .unsuccessful
            entry.avoidConfirmed = entry.isMarked ? nil : true
        }
    }

    mutating func repairPrematureAutomaticRetirement(asOf today: CivilDay) {
        guard isRetired, lifecycle.automaticallyRetired == true, lifecycle.schedule != nil,
              lifecycle.trophy == nil, let closed = lifecycle.closedOn else { return }
        let replay = replay(on: max(today, closed.advanced(by: 1)), through: closed)
        guard replay.retirementOn == nil else { return }
        let firstUnavailable = closed.advanced(by: 1)
        if firstUnavailable < today {
            lifecycle.prematureRetirementGap = firstUnavailable...today.advanced(by: -1)
        }
        lifecycle.closedOn = nil
        lifecycle.automaticallyRetired = nil
        isRetired = false
    }

    mutating func enableSchedule(_ schedule: PracticeSchedule, retirementFrom: CivilDay? = nil) {
        lifecycle.schedule = schedule
        lifecycle.appliesRetirementFrom = retirementFrom
    }

    /// Finalize evidence and lifecycle in date order so an award or retirement fences off later dates.
    mutating func finalizeScheduledHistory(on today: CivilDay, confirmAvoidance: Bool) {
        guard lifecycle.schedule != nil, !isRetired, lifecycle.trophy == nil, today >= lifecycle.start else { return }
        var replay = LifecycleReplay(lifecycle: lifecycle, kind: kind, today: today)
        for offset in 0...lifecycle.start.distance(to: today) {
            let day = lifecycle.start.advanced(by: offset)
            guard lifecycle.isScheduled(day), !lifecycle.isMissingDuringRetirementGap(day, entry: entries[day]) else { continue }
            if confirmAvoidance, kind == .avoidItem, day < today,
               day >= (lifecycle.appliesRetirementFrom ?? lifecycle.start),
               entries[day]?.isMarked != true, entries[day]?.avoidConfirmed != true {
                recordOutcome(.successful, on: day, attempt: nil)
            }
            replay.advance(day: day, entry: entries[day])
            if let closed = replay.retirementOn {
                lifecycle.automaticallyRetired = true
                archive(on: closed)
                return
            }
            if let earned = replay.eligibleOn {
                lifecycle.trophy = CompletionTrophy(earnedOn: earned)
                return
            }
        }
    }

    mutating func awardIfEligible(on day: CivilDay) {
        if lifecycle.schedule != nil {
            finalizeScheduledHistory(on: day, confirmAvoidance: false)
            return
        }
        guard !isRetired, lifecycle.trophy == nil, let earned = projection(on: day).eligibleOn else { return }
        lifecycle.trophy = CompletionTrophy(earnedOn: earned)
    }

    mutating func archive(on day: CivilDay) {
        if let earned = lifecycle.trophy?.earnedOn {
            let acknowledgment = max(day, earned)
            lifecycle.trophy?.acknowledgedOn = acknowledgment
            lifecycle.closedOn = acknowledgment
        } else {
            lifecycle.closedOn = max(day, lifecycle.start)
        }
        isRetired = true
    }

    mutating func reactivate(on day: CivilDay, target: TargetLifetime, schedule: PracticeSchedule? = nil) {
        let start = max(day, lifecycle.closedOn?.advanced(by: 1) ?? lifecycle.start)
        var closed = lifecycle
        if closed.closedOn == nil {
            closed.endUncertain = true
            closed.closedOn = start
        }
        pastLifecycles.append(PastLifecycle(lifecycle: closed, entries: allEntriesSorted))
        entries = [:]
        lifecycle = ItemLifecycle(start: start, target: target, schedule: schedule ?? closed.schedule)
        if supportsDailyCompletions {
            let required = nextDailyRequirement ?? closed.dailyRequirement(on: day)
            if required > 1 {
                lifecycle.dailyRequirementChanges = [DailyRequirementChange(day: start, required: required)]
            }
        }
        nextDailyRequirement = nil
        isRetired = false
    }
}

extension CodingUserInfoKey {
    static let requiresLifecycle = Self(rawValue: "requiresLifecycle")!
}
