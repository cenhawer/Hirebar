import Foundation
import HirebarApplication
import HirebarDomain

enum DailySummaryStore {
    static var url: URL { Paths.workspaceFile("resumen-diario.json") }
    static let daysKey = "dias"
    static let keptDays = 10

    static func load() -> [String: [String: Any]] {
        guard let data = try? Data(contentsOf: url),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let days = root[daysKey] as? [String: [String: Any]]
        else { return [:] }
        return days
    }

    static func save(_ days: [String: [String: Any]]) {
        Paths.ensure()
        let kept = Dictionary(uniqueKeysWithValues: days.keys.sorted().suffix(keptDays).map { ($0, days[$0]!) })
        if let data = try? JSONSerialization.data(withJSONObject: [daysKey: kept], options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static let countedKey = "contados"

    static func dayKey(_ date: Date) -> String {
        DateFormatter.hirebarDay.string(from: date)
    }

    static func recordSent(mode: Mode, platform: String, batch: String, itemId: String, at date: Date) {
        guard mode == .jobs || mode == .freelance else { return }
        let token = "\(mode.rawValue):\(batch):\(itemId)"
        var days = load()
        var day = days[dayKey(date)] ?? [:]
        var counted = day[countedKey] as? [String] ?? []
        guard !counted.contains(token) else { return }
        counted.append(token)
        day[countedKey] = counted
        var section = day[mode.rawValue] as? [String: Any] ?? [:]
        section[platform] = ((section[platform] as? NSNumber)?.intValue ?? 0) + 1
        day[mode.rawValue] = section
        days[dayKey(date)] = day
        save(days)
    }

    static func recordReplies(_ count: Int, at date: Date) {
        guard count > 0 else { return }
        var days = load()
        var day = days[dayKey(date)] ?? [:]
        day["respuestas"] = ((day["respuestas"] as? NSNumber)?.intValue ?? 0) + count
        days[dayKey(date)] = day
        save(days)
    }

    static func byPortal(_ mode: Mode, on day: [String: Any]) -> [String: Int] {
        let section = day[mode.rawValue] as? [String: Any] ?? [:]
        return section.compactMapValues { ($0 as? NSNumber)?.intValue }
    }

    static func merge(_ totals: [[String: Int]]) -> [String: Int] {
        totals.reduce(into: [:]) { result, portals in
            for (platform, count) in portals { result[platform, default: 0] += count }
        }
    }

    static func today(at date: Date) -> DailySummarySnapshot {
        let days = load()
        let day = days[dayKey(date)] ?? [:]
        let replies = (day["respuestas"] as? NSNumber)?.intValue ?? 0
        return DailySummarySnapshot(
            jobsByPortal: byPortal(.jobs, on: day), freelanceByPortal: byPortal(.freelance, on: day), replies: replies)
    }

    static func week(at date: Date) -> DailySummarySnapshot {
        let days = load()
        let weekKey = WeekKey.of(date)
        let thisWeek = days.filter { key, _ in
            guard let parsed = DateFormatter.hirebarDay.date(from: key) else { return false }
            return WeekKey.of(parsed) == weekKey
        }.values
        let replies = thisWeek.reduce(0) { $0 + (($1["respuestas"] as? NSNumber)?.intValue ?? 0) }
        let jobs = merge(thisWeek.map { byPortal(.jobs, on: $0) })
        let freelance = merge(thisWeek.map { byPortal(.freelance, on: $0) })
        return DailySummarySnapshot(jobsByPortal: jobs, freelanceByPortal: freelance, replies: replies)
    }
}

extension DateFormatter {
    static let hirebarDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

public struct FileDailySummaryRepository: DailySummaryRepository {
    public init() {}
    public func recordSent(mode: Mode, platform: String, batch: String, itemId: String, at date: Date) {
        DailySummaryStore.recordSent(mode: mode, platform: platform, batch: batch, itemId: itemId, at: date)
    }
    public func recordReplies(_ count: Int, at date: Date) { DailySummaryStore.recordReplies(count, at: date) }
    public func today(at date: Date) -> DailySummarySnapshot { DailySummaryStore.today(at: date) }
    public func week(at date: Date) -> DailySummarySnapshot { DailySummaryStore.week(at: date) }
}
