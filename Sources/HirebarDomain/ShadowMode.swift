import Foundation

public enum ShadowMode: String, Codable, Sendable {
    case shadow = "sombra"
    case active = "activo"
}

public enum ShadowSide: String, Codable, Sendable {
    case newOnly = "soloNuevas"
    case currentOnly = "soloActuales"
}

public struct ShadowEntry: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let url: String
    public let portal: String
    public let side: ShadowSide
    public let rule: String
    public let reason: String
    public let at: Date

    public init(id: String, title: String, url: String, portal: String, side: ShadowSide, rule: String, reason: String, at: Date) {
        self.id = id
        self.title = title
        self.url = url
        self.portal = portal
        self.side = side
        self.rule = rule
        self.reason = reason
        self.at = at
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title = "titulo"
        case url = "enlace"
        case portal
        case side = "pasaCon"
        case rule = "regla"
        case reason = "motivo"
        case at = "fecha"
    }
}

public struct ShadowComparison: Equatable, Sendable {
    public let hit: ShadowHit
    public let current: RuleVerdictSummary
    public let new: RuleVerdict

    public init(hit: ShadowHit, current: RuleVerdictSummary, new: RuleVerdict) {
        self.hit = hit
        self.current = current
        self.new = new
    }
}

public struct ShadowHit: Equatable, Sendable {
    public let id: String
    public let title: String
    public let url: String
    public let portal: String

    public init(id: String, title: String, url: String, portal: String) {
        self.id = id
        self.title = title
        self.url = url
        self.portal = portal
    }
}

public enum RuleVerdictSummary: Equatable, Sendable {
    case pass
    case fail(String)

    public var passes: Bool { self == .pass }
}

public struct ShadowState: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1
    static let secondsPerDay: TimeInterval = 86_400
    static let daysPerWeek = 7.0

    public var schemaVersion: Int
    public var mode: ShadowMode
    public var startedAt: Date
    public var summarySentAt: Date?
    public var evaluated: Int
    public var passCurrent: Int
    public var passNew: Int
    public var entries: [ShadowEntry]

    public init(
        mode: ShadowMode = .shadow, startedAt: Date, summarySentAt: Date? = nil, evaluated: Int = 0, passCurrent: Int = 0,
        passNew: Int = 0, entries: [ShadowEntry] = []
    ) {
        schemaVersion = Self.currentSchemaVersion
        self.mode = mode
        self.startedAt = startedAt
        self.summarySentAt = summarySentAt
        self.evaluated = evaluated
        self.passCurrent = passCurrent
        self.passNew = passNew
        self.entries = entries
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case mode = "modo"
        case startedAt = "inicio"
        case summarySentAt = "resumenEnviado"
        case evaluated = "evaluadas"
        case passCurrent = "pasanActuales"
        case passNew = "pasanNuevas"
        case entries = "ofertas"
    }

    public var isShadow: Bool { mode == .shadow }

    public mutating func record(_ comparisons: [ShadowComparison], at date: Date) {
        let known = Set(entries.map(\.id))
        for comparison in comparisons {
            evaluated += 1
            if comparison.current.passes { passCurrent += 1 }
            if comparison.new.passes { passNew += 1 }
            guard !known.contains(comparison.hit.id) else { continue }
            let hit = comparison.hit
            switch (comparison.current, comparison.new) {
            case (.fail(let reason), .pass):
                entries.append(
                    ShadowEntry(
                        id: hit.id, title: hit.title, url: hit.url, portal: hit.portal, side: .newOnly, rule: "", reason: reason, at: date))
            case (.pass, .fail(let rule, let reason)):
                entries.append(
                    ShadowEntry(
                        id: hit.id, title: hit.title, url: hit.url, portal: hit.portal, side: .currentOnly, rule: rule.rawValue,
                        reason: reason, at: date))
            default:
                continue
            }
        }
    }

    public func summaryDue(at now: Date, days: Int, hour: Int, calendar: Calendar = .current) -> Bool {
        guard isShadow, summarySentAt == nil else { return false }
        let firstDay = calendar.startOfDay(for: startedAt)
        guard let lastDay = calendar.date(byAdding: .day, value: max(days, 1) - 1, to: firstDay),
            let due = calendar.date(byAdding: .hour, value: hour, to: lastDay)
        else { return false }
        return now >= due
    }

    public func observedDays(until now: Date) -> Double {
        max(now.timeIntervalSince(startedAt) / Self.secondsPerDay, 1)
    }

    public func perWeek(_ count: Int, until now: Date) -> Int {
        Int((Double(count) * Self.daysPerWeek / observedDays(until: now)).rounded())
    }

    public func sample(_ side: ShadowSide, size: Int) -> [ShadowEntry] {
        Array(entries.filter { $0.side == side }.sorted { $0.at > $1.at }.prefix(size))
    }

    public mutating func activate() {
        mode = .active
    }

    public mutating func restart(at date: Date) {
        self = ShadowState(startedAt: date)
    }
}
