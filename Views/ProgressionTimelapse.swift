#if DOAVOID_LAB && targetEnvironment(simulator)
import CryptoKit
import SwiftUI
import UIKit

/// Export the real Field from the Dev simulator with an injected civil clock and private store.
@available(iOS 16.0, *)
@MainActor
enum ProgressionTimelapse {
    private struct Scenario {
        let name: String
        let kind: DoAvoidKind
        let policy: String
        var movesOnAfterCompletion = false
        var successful: (Int) -> Bool
    }

    private static let scenarios: [Scenario] = [
        .init(name: "Read daily", kind: .doItem, policy: "Complete every day and choose Keep practicing", successful: { _ in true }),
        .init(name: "Skip soda", kind: .avoidItem, policy: "Avoid every day, confirm yesterday, and keep practicing", successful: { _ in true }),
        .init(name: "Stretch", kind: .doItem, policy: "Miss every thirteenth day", successful: { $0 % 13 != 0 }),
        .init(name: "Skip late coffee", kind: .avoidItem, policy: "Violate every seventeenth day", successful: { $0 % 17 != 0 }),
        .init(name: "Practice piano", kind: .doItem, policy: "Three consecutive misses every 27 days", successful: { ![19, 20, 21].contains($0 % 27) }),
        .init(name: "Avoid late snacks", kind: .avoidItem, policy: "Two violations on days 22 and 23, then recover", successful: { ![22, 23].contains($0) }),
        .init(name: "Study Spanish", kind: .doItem, policy: "Alternate nine successful and three missed days", successful: { ($0 - 1) % 12 < 9 }),
        .init(name: "Walk at lunch", kind: .doItem, policy: "Move on after completion, return on day 180, and move on after the second cycle", movesOnAfterCompletion: true, successful: { _ in true }),
        .init(name: "Avoid scrolling", kind: .avoidItem, policy: "Avoid six days, violate one, and keep practicing", successful: { $0 % 7 != 0 }),
        .init(name: "Sketch", kind: .doItem, policy: "Miss days 20 through 24, then resume daily", successful: { !(20...24).contains($0) }),
    ]

    private struct Tally {
        var days = 0
        var successes = 0
        var failures = 0
        var highest = 1
        var regressions = 0
        var previousLevel = 1
        var start: CivilDay?
    }

    private struct Frame: Encodable {
        let file: String
        let day: Int
        let caption: String
    }

    static func run(days: Int, output: URL) throws {
        guard [365, 750].contains(days) else { throw ExportFailure.invalidDuration }
        let fm = FileManager.default
        try fm.createDirectory(at: output, withIntermediateDirectories: false)
        for name in ["flat", "glass"] {
            try fm.createDirectory(at: output.appendingPathComponent(name), withIntermediateDirectories: false)
        }

        let first = try replay(days: days, output: output)
        let second = try replay(days: days, output: nil)
        guard first == second else { throw ExportFailure.nondeterministic }
        try first.report.write(to: output.appendingPathComponent("verification.md"), atomically: true, encoding: .utf8)
        try Data().write(to: output.appendingPathComponent("done"))
    }

    private enum ExportFailure: Error {
        case invalidDuration, storeWrite, render, trophyCount, nondeterministic, missingMilestone
    }

    private static func replay(days: Int, output: URL?) throws -> (digest: String, report: String) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = CivilDay(containing: Date(timeIntervalSince1970: 1_704_067_200), in: CivilDay.utc)
        var day = first
        let items = scenarios.enumerated().map { index, scenario in
            DoAvoidItem(id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(index))),
                        title: scenario.name, kind: scenario.kind, createdAt: first.utcDate,
                        createdDay: first, entries: [:], isRetired: false)
        }
        let persistence = PersistenceStore(baseDirectory: directory)
        _ = try persistence.save(items, replacing: nil)
        let store = DoAvoidStore(persistence: persistence, now: { day.utcDate }, timeZone: { CivilDay.utc })
        var results = Array(repeating: Tally(), count: items.count)
        var frames: [Frame] = []
        var digest = SHA256()
        var foundRegression = false
        var foundRecovery = false
        var foundContinuation = false
        let walk = items[7].id
        let returnDay = 180
        var firstArchivedCycle: PastLifecycle?
        var walkedAgain = false
        let keyDays: Set<Int> = [1, 5, 10, 15, 20, 25, 30, 31, 365, days]

        func frame(dayNumber: Int, caption: String) throws {
            let file = String(format: "%04d.png", frames.count)
            let marker = Frame(file: file, day: dayNumber, caption: caption)
            frames.append(marker)
            for item in store.items {
                let state = item.projection(on: day)
                let tiers = TrophyDisplay(completedCycles: item.trophyCount)
                guard tiers.yellow + 5 * tiers.silver + 10 * tiers.gold == item.trophyCount else {
                    throw ExportFailure.trophyCount
                }
                let line = "\(dayNumber)|\(caption)|\(item.id)|\(state)|\(item.status(on: day))|\(item.lifecycle)|\(tiers)|\(item.isRetired)\n"
                digest.update(data: Data(line.utf8))
            }
            if let output {
                for appearance: FieldAppearance in [.flat, .glass] {
                    try render(items: store.items, day: day, marker: marker, appearance: appearance,
                               to: output.appendingPathComponent(appearance.rawValue.lowercased()).appendingPathComponent(file))
                }
            }
        }

        for number in 1...days {
            day = first.advanced(by: number - 1)
            store.foreground() // Confirms only yesterday's unviolated AVOID days.
            guard store.notice == nil else { throw ExportFailure.storeWrite }
            if number == returnDay {
                guard let firstArchivedCycle, store.items[7].isRetired,
                      store.reactivate(walk), store.items[7].id == walk,
                      store.items[7].lifecycle.start == day, store.items[7].trophyCount == 1,
                      store.items[7].pastLifecycles == [firstArchivedCycle],
                      store.items[7].projection(on: day).level == 1 else {
                    throw ExportFailure.missingMilestone
                }
                walkedAgain = true
                try frame(dayNumber: number, caption: "Walk at lunch returns to practice at Level 1")
            }
            for (index, scenario) in scenarios.enumerated() {
                let item = store.items[index]
                guard !item.isRetired, item.lifecycle.trophy == nil, day >= item.lifecycle.start else { continue }
                let success = scenario.successful(number)
                results[index].days += 1
                if success { results[index].successes += 1 } else { results[index].failures += 1 }
                if success == (scenario.kind == .doItem) {
                    guard store.toggleToday(for: item.id) else { throw ExportFailure.storeWrite }
                }
            }

            var captions: [String] = []
            if keyDays.contains(number) { captions.append(number == 365 ? "One year" : "Day \(number)") }
            for index in store.items.indices {
                let item = store.items[index]
                let state = item.projection(on: day)
                let old = results[index]
                if old.start == item.lifecycle.start && state.level < old.previousLevel {
                    results[index].regressions += 1
                    if !foundRegression && item.title == "Sketch" && state.level <= 2 {
                        captions.append("Sketch regresses after consecutive misses")
                        foundRegression = true
                    }
                }
                if !foundRecovery && item.title == "Avoid late snacks"
                    && state.position.successes > 0
                    && state.position.highWater >= 20
                    && state.position.progress == state.position.highWater
                    && number > 23 && number < 30 {
                    captions.append("Avoid late snacks recovers its prior best")
                    foundRecovery = true
                }
                results[index].highest = max(old.highest, state.level)
                results[index].previousLevel = state.level
                results[index].start = item.lifecycle.start
            }

            let completed = store.items.filter { !$0.isRetired && $0.lifecycle.trophy != nil }
            let establishedWalk = completed.first { $0.id == walk }
            if let establishedWalk {
                captions.append(establishedWalk.trophyCount == 1 ? "Walk at lunch is established"
                                : "Walk at lunch is established again")
            }
            if number == returnDay - 1 {
                guard store.items[7].isRetired, store.items[7].trophyCount == 1 else {
                    throw ExportFailure.missingMilestone
                }
                captions.append("Walk at lunch remains in the archive")
            }
            try frame(dayNumber: number, caption: captions.joined(separator: " · "))

            for item in completed {
                guard let index = items.firstIndex(where: { $0.id == item.id }),
                      store.acknowledgeCompletion(for: item.id, continuing: !scenarios[index].movesOnAfterCompletion) else {
                    throw ExportFailure.storeWrite
                }
            }
            if let establishedWalk {
                guard store.items[7].isRetired else { throw ExportFailure.missingMilestone }
                if establishedWalk.trophyCount == 1 {
                    guard number == 30, store.items[7].entries.count == 30 else {
                        throw ExportFailure.missingMilestone
                    }
                    firstArchivedCycle = PastLifecycle(lifecycle: store.items[7].lifecycle,
                                                       entries: store.items[7].allEntriesSorted)
                    try frame(dayNumber: number, caption: "Established — Move on · Read daily keeps practicing")
                } else {
                    guard number == returnDay + 29 else { throw ExportFailure.missingMilestone }
                    try frame(dayNumber: number, caption: "Walk at lunch moves on with both cycles in history")
                }
            }
            if !foundContinuation && completed.contains(where: { $0.id == items[0].id }) {
                guard store.items[0].lifecycle.start == day.advanced(by: 1) else {
                    throw ExportFailure.missingMilestone
                }
                foundContinuation = true
            }
        }

        guard let firstArchivedCycle, walkedAgain, foundRegression, foundRecovery, foundContinuation,
              store.items[0].trophyCount == days / 30,
              store.items[7].isRetired, store.items[7].id == walk, store.items[7].trophyCount == 2,
              store.items[7].pastLifecycles == [firstArchivedCycle],
              store.items[7].entries.count == 30 else { throw ExportFailure.missingMilestone }
        let hash = digest.finalize().map { String(format: "%02x", $0) }.joined()
        var report = """
        # \(days)-day production replay

        Gregorian UTC from January 1, 2024. Two independently seeded runs matched. Rendered state SHA-256 `\(hash)`.

        Walk at lunch moved on after day 30, stayed archived for days 31–179, and returned on day 180 with the same item ID and unchanged first-cycle records. It completed a second cycle on day 209 and moved on again. Read daily chose Keep practicing and began the next cycle on the following civil day.

        Successful/unsuccessful counts describe eligible simulated activity. A successful AVOID is provisional until the next foreground confirmation. Regressions count decreases in displayed level within the same cycle.

        | Item | Type | Pattern | Eligible days | Success | Miss / violation | Highest | Regressions | Cycles | Yellow | Silver | Gold | Final |
        | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |

        """
        for (index, item) in store.items.enumerated() {
            let tally = results[index]
            let scenario = scenarios[index]
            let tiers = TrophyDisplay(completedCycles: item.trophyCount)
            report += "| \(item.title) | \(item.kind == .doItem ? "DO" : "AVOID") | \(scenario.policy) | \(tally.days) | \(tally.successes) | \(tally.failures) | \(tally.highest) | \(tally.regressions) | \(item.trophyCount) | \(tiers.yellow) | \(tiers.silver) | \(tiers.gold) | \(item.isRetired ? "Archived" : "Active") |\n"
        }

        if let output {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(frames).write(to: output.appendingPathComponent("frames.json"))
        }
        return (hash, report)
    }

    private static func render(items: [DoAvoidItem], day: CivilDay, marker: Frame,
                               appearance: FieldAppearance, to url: URL) throws {
        let view = VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Day \(marker.day) · \(day.formatted())").font(.headline.monospacedDigit())
                    Text(marker.caption.isEmpty ? "Do/Avoid progression" : marker.caption)
                        .font(.caption).lineLimit(1)
                }
                Spacer(minLength: 8)

            }
            .frame(height: 51)
            .padding(.horizontal, 14)
            .background(.background)

            FieldView(items: items, day: day, filter: .constant(.all), tipIndex: .constant(0),
                      display: FieldDisplay(appearance: appearance), rendersFullStack: true, onAdd: {}, onDisplaySettings: {},
                      onArchive: {}, onDetails: { _ in }, onToggle: { _ in })
        }
        .frame(width: 480, height: 1100)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        .environment(\.dynamicTypeSize, .large)
        .environment(\.locale, Locale(identifier: "en_US"))
        let renderer = ImageRenderer(content: view)
        renderer.isOpaque = true
        guard let png = renderer.uiImage?.pngData() else { throw ExportFailure.render }
        try png.write(to: url)
    }
}
#endif
