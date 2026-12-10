import Foundation
import HirebarApplication
import HirebarDomain

public enum Metrics {
    public static var url: URL { Paths.workspaceFile("metricas-radar.json") }
    public static var agentURL: URL { Paths.workspaceFile("metricas-claude.json") }

    public static func weekKey(_ date: Date = Date()) -> String {
        WeekKey.of(date)
    }

    static func empty() -> [String: Any] { ["semanas": [String: Any](), "eventos": [[String: Any]]()] }

    public static func load() -> [String: Any]? {
        guard FileManager.default.fileExists(atPath: url.path) else { return empty() }
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return object
    }

    public static func save(_ object: [String: Any]) {
        Paths.ensure()
        if let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public static func bump(_ mode: Mode, _ key: String, _ amount: Int = 1) {
        guard amount > 0, mode == .freelance || mode == .jobs, var root = load() else { return }
        var weeks = root["semanas"] as? [String: Any] ?? [:]
        let week = weekKey()
        var thisWeek = weeks[week] as? [String: Any] ?? [:]
        var section = thisWeek[mode.rawValue] as? [String: Any] ?? [:]
        section[key] = ((section[key] as? NSNumber)?.intValue ?? 0) + amount
        thisWeek[mode.rawValue] = section
        weeks[week] = thisWeek
        root["semanas"] = weeks
        save(root)
    }

    public static func event(_ text: String) {
        guard var root = load() else { return }
        var events = root["eventos"] as? [[String: Any]] ?? []
        events.append(["fecha": ISO8601DateFormatter().string(from: Date()), "semana": weekKey(), "texto": text])
        root["eventos"] = events
        save(root)
    }

    static let jobsSection = "empleo"
    static let scannerMissesKey = "fallosEscaner"

    public static func recordScannerMisses(_ misses: [ScannerMiss], week: String, at url: URL = agentURL) {
        guard !misses.isEmpty else { return }
        Paths.ensure()
        var root = (try? Data(contentsOf: url)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        var thisWeek = root[week] as? [String: Any] ?? [:]
        var section = thisWeek[jobsSection] as? [String: Any] ?? [:]
        var stored = section[scannerMissesKey] as? [[String: Any]] ?? []
        stored += misses.map { ["titulo": $0.title, "enlace": $0.url, "regla": $0.rule, "motivo": $0.reason] }
        section[scannerMissesKey] = stored
        thisWeek[jobsSection] = section
        root[week] = thisWeek
        if let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
