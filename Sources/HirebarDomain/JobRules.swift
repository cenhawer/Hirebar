import Foundation

public enum JobRule: String, Codable, CaseIterable, Sendable {
    case e1 = "E1"
    case e2 = "E2"
    case e3 = "E3"
    case e4 = "E4"
    case e5 = "E5"
    case e6 = "E6"
    case e7 = "E7"
    case e8 = "E8"
    case e9 = "E9"
    case e10 = "E10"
    case a1 = "A1"
    case a2 = "A2"
    case a3 = "A3"
    case a4 = "A4"

    public var isScanner: Bool { rawValue.hasPrefix("E") }

    public var metricKey: String { "descarte_\(rawValue)" }

    public static func leading(_ text: String) -> JobRule? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return allCases.sorted { $0.rawValue.count > $1.rawValue.count }.first { rule in
            guard trimmed.hasPrefix(rule.rawValue) else { return false }
            let rest = trimmed.dropFirst(rule.rawValue.count)
            return rest.first.map { !$0.isNumber } ?? true
        }
    }
}

public struct OfferFacts: Sendable, Equatable {
    public var company: String
    public var location: String
    public var portalRemote: Bool?
    public var salary: String
    public var maxSalaryUSD: Int?
    public var ageMinutes: Int?
    public var applicants: Int?
    public var description: String?
    public var legacyBlock: String?

    public init(
        company: String = "", location: String = "", portalRemote: Bool? = nil, salary: String = "", maxSalaryUSD: Int? = nil,
        ageMinutes: Int? = nil, applicants: Int? = nil, description: String? = nil, legacyBlock: String? = nil
    ) {
        self.company = company
        self.location = location
        self.portalRemote = portalRemote
        self.salary = salary
        self.maxSalaryUSD = maxSalaryUSD
        self.ageMinutes = ageMinutes
        self.applicants = applicants
        self.description = description
        self.legacyBlock = legacyBlock
    }

    public static func portalRemote(modality: String) -> Bool? {
        let text = TextTools.normalize(modality)
        if text.contains(" presencial") || text.contains(" hibrid") { return false }
        if text.contains(" remot") || text.contains(" teletrabajo ") { return true }
        return nil
    }
}

public enum RuleVerdict: Equatable, Sendable {
    case pass(Fit)
    case fail(JobRule, String)

    public var rule: JobRule? {
        if case .fail(let rule, _) = self { return rule }
        return nil
    }

    public var passes: Bool { rule == nil }
}

public struct JobOffer: Sendable {
    public var title: String
    public var description: String
    public var facts: OfferFacts

    public init(title: String, description: String, facts: OfferFacts = OfferFacts()) {
        self.title = title
        self.description = description
        self.facts = facts
    }
}

public enum JobRules {
    static let minutesPerDay = 1440

    public static func title(_ title: String, company: String = "", profile: JobProfile) -> RuleVerdict {
        let normalized = TextTools.normalize(title)
        if let word = profile.blocked.first(where: { TextTools.containsWord(normalized, $0) }) {
            return .fail(.e5, word)
        }
        if let blocked = profile.blockedCompanies.first(where: { TextTools.containsWord(TextTools.normalize(company), $0) }) {
            return .fail(.e5, String(localized: "empresa: \(blocked)"))
        }
        let fit = JobScreener.classify(title, profile: profile) ?? .stretch
        return .pass(JobScreener.titleOffProfile(title, profile: profile) ? .stretch : fit)
    }

    public static func listing(_ facts: OfferFacts?, profile: JobProfile) -> RuleVerdict? {
        guard let facts else { return nil }
        if let age = facts.ageMinutes, age > profile.rules.maxAgeDays * minutesPerDay {
            return .fail(.e9, String(localized: "publicada hace más de \(profile.rules.maxAgeDays) días"))
        }
        if let applicants = facts.applicants, applicants > profile.rules.maxApplicants {
            return .fail(.e9, String(localized: "más de \(profile.rules.maxApplicants) candidatos"))
        }
        let lowUSD = facts.maxSalaryUSD.map { $0 > 0 && $0 < profile.minSalaryUSD } ?? false
        if lowUSD || JobScreener.lowPay(facts.salary, profile: profile) {
            return .fail(.e8, String(localized: "salario bajo el mínimo"))
        }
        return nil
    }

    public static func evaluate(_ offer: JobOffer, profile: JobProfile) -> RuleVerdict {
        let titleVerdict = title(offer.title, company: offer.facts.company, profile: profile)
        guard case .pass(let titleFit) = titleVerdict else { return titleVerdict }
        if let failed = listing(offer.facts, profile: profile) { return failed }
        let description = TextTools.normalize(offer.description)
        let text = TextTools.normalize(offer.title + " " + offer.description)
        if let reason = language(description, profile: profile) { return .fail(.e1, reason) }
        if asksEnglish(text, profile: profile) { return .fail(.e2, String(localized: "pide inglés")) }
        let stack = stackFit(title: offer.title, description: offer.description, text: text, profile: profile)
        guard case .pass(let stackFit) = stack else { return stack }
        let years = yearsRequired(text, ignoring: profile.rules.companyTenure, window: profile.rules.tenureWindow)
        if let years, years > profile.maxYearsRequired {
            return .fail(.e7, String(localized: "pide \(years) años de experiencia"))
        }
        if !profile.hasProfessionalCard && text.contains(" tarjeta profesional ") {
            return .fail(.e10, String(localized: "exige tarjeta profesional"))
        }
        if let reason = presence(text, portalRemote: offer.facts.portalRemote, profile: profile) { return .fail(.e3, reason) }
        if let reason = place(text, location: offer.facts.location, profile: profile) { return .fail(.e4, reason) }
        return .pass(titleFit == .stretch || stackFit == .stretch ? .stretch : .strong)
    }

    static func language(_ description: String, profile: JobProfile) -> String? {
        let words = profile.screening
        if TextTools.countWords(description, words.portuguese) >= 4 { return String(localized: "descripción en portugués") }
        let english = TextTools.countWords(description, words.englishWords)
        let spanish = TextTools.countWords(description, words.spanishWords)
        if english >= 8 && english > spanish { return String(localized: "descripción en inglés") }
        return nil
    }

    static func asksEnglish(_ text: String, profile: JobProfile) -> Bool {
        var remaining = text
        for waiver in profile.rules.englishWaivers { remaining = remaining.replacingOccurrences(of: waiver, with: " ") }
        return profile.rules.englishMentions.contains { remaining.contains($0) }
            || profile.screening.englishRequired.contains { TextTools.containsWord(remaining, $0) }
    }

    static func stackFit(title: String, description: String, text: String, profile: JobProfile) -> RuleVerdict {
        let mine = TextTools.countWords(text, profile.ownStack)
        let other = TextTools.countWords(text, profile.otherStack)
        let infra = profile.rules.infraOnly.filter { TextTools.containsWord(text, $0) }
        if mine == 0, let word = infra.first { return .fail(.e6, String(localized: "infraestructura sin desarrollo (\(word))")) }
        if mine == 0 && other >= 1 { return .fail(.e6, String(localized: "su tecnología principal no es la tuya")) }
        guard let described = JobScreener.descriptionFit(title: title, description: description, profile: profile) else {
            return .fail(.e6, String(localized: "sin tecnologías del perfil"))
        }
        return .pass(other > mine * 2 ? .stretch : described)
    }

    public static func yearsRequired(_ normalized: String, ignoring tenure: [String] = [], window: Int = 0) -> Int? {
        let patterns = [
            " (\\d{1,2})\\+? (?:o mas )?(?:anos|years) (?:de |of )?(?:experiencia|experience)",
            " experiencia (?:minima |laboral |comprobada )*(?:de )?(\\d{1,2})\\+? (?:o mas )?anos",
        ]
        let found = patterns.compactMap { try? NSRegularExpression(pattern: $0) }.flatMap { regex in
            regex.matches(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)).compactMap { match -> Int? in
                guard let range = Range(match.range(at: 1), in: normalized) else { return nil }
                let before = normalized[..<range.lowerBound].suffix(window)
                guard !tenure.contains(where: { before.contains($0) }) else { return nil }
                return Int(normalized[range])
            }
        }
        return found.max()
    }

    static func presence(_ text: String, portalRemote: Bool?, profile: JobProfile) -> String? {
        if portalRemote == false { return String(localized: "el portal no la marca remota") }
        var affirmed = text
        for phrase in profile.rules.presenceRequired {
            for negation in profile.rules.negations { affirmed = affirmed.replacingOccurrences(of: negation + phrase, with: " ") }
        }
        if let phrase = profile.rules.presenceRequired.first(where: { affirmed.contains($0) }) {
            return String(localized: "exige ir a la oficina (\(phrase.trimmingCharacters(in: .whitespaces)))")
        }
        let saysRemote = (profile.screening.fullyRemote + profile.screening.remoteHints).contains { text.contains($0) }
        if portalRemote == nil && !saysRemote { return String(localized: "no dice que sea remota") }
        return nil
    }

    static func place(_ text: String, location: String, profile: JobProfile) -> String? {
        let country = TextTools.normalize(profile.country).trimmingCharacters(in: .whitespaces)
        let placed = TextTools.normalize(location)
        let regional = profile.screening.regionWide.contains { text.contains($0) || placed.contains($0) }
        let mentionsCountry = TextTools.containsWord(text, country) || TextTools.containsWord(placed, country)
        for place in profile.screening.otherPlaces where place != country {
            for prefix in profile.screening.residencyPatterns where text.contains(" \(prefix) \(place) ") {
                if !TextTools.containsWord(text, country) && !regional { return String(localized: "remota solo para \(place)") }
            }
        }
        guard !placed.trimmingCharacters(in: .whitespaces).isEmpty, !mentionsCountry, !regional else { return nil }
        if let other = profile.screening.otherPlaces.first(where: { TextTools.containsWord(placed, $0) }) {
            return String(localized: "remota solo para \(other)")
        }
        return nil
    }
}

public enum AgentDiscard: Equatable, Sendable {
    case agentRule(JobRule)
    case scannerMiss(JobRule?)

    public static let agentRules: Set<JobRule> = [.a2, .a3, .a4]

    public static func classify(reason: String?) -> AgentDiscard {
        let rule = JobRule.leading(reason ?? "")
        if let rule, agentRules.contains(rule) { return .agentRule(rule) }
        return .scannerMiss(rule?.isScanner == true ? rule : nil)
    }
}

public struct ScannerMiss: Codable, Equatable, Sendable {
    public let title: String
    public let url: String
    public let rule: String
    public let reason: String

    public static let unknownRule = "?"

    public init(title: String, url: String, rule: JobRule?, reason: String = "") {
        self.title = title
        self.url = url
        self.rule = rule?.rawValue ?? Self.unknownRule
        self.reason = reason
    }
}
