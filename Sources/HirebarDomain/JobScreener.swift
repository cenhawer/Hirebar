import Foundation

public enum Screening: Equatable, Sendable {
    case keep(Fit)
    case reject(String)
}

public enum TitleGate: Equatable, Sendable {
    case blocked(String)
    case open(Fit)
}

public enum JobScreener {
    public static func titleGate(_ title: String, company: String = "", profile: JobProfile) -> TitleGate {
        let normalizedTitle = TextTools.normalize(title)
        if let word = profile.blocked.first(where: { TextTools.containsWord(normalizedTitle, $0) }) { return .blocked(word) }
        let normalizedCompany = TextTools.normalize(company)
        let blockedCompany = profile.blockedCompanies.first {
            TextTools.containsWord(normalizedCompany, $0) || TextTools.containsWord(normalizedTitle, $0)
        }
        if let name = blockedCompany {
            return .blocked(name)
        }
        return .open(classify(title, company: company, profile: profile) ?? .stretch)
    }

    public static func titleOffProfile(_ title: String, profile: JobProfile) -> Bool {
        let normalizedTitle = TextTools.normalize(title)
        func hits(_ words: [String]) -> Int { words.filter { TextTools.containsWord(normalizedTitle, $0) }.count }
        if hits(profile.blocked) > 0 { return true }
        return hits(profile.frontendOnly) > 0 && hits(profile.strong) == 0 && hits(profile.screening.backendRoles) == 0
    }

    public static func descriptionFit(title: String, description: String, profile: JobProfile) -> Fit? {
        let text = TextTools.normalize(title + " " + description)
        func hits(_ words: [String]) -> Int { words.filter { TextTools.containsWord(text, $0) }.count }
        let strong = hits(profile.strong)
        let generic = hits(profile.generic)
        let weak = hits(profile.weak)
        if strong >= 1 { return .strong }
        if generic >= 1 && weak == 0 { return .strong }
        if generic + weak >= 1 { return .stretch }
        return nil
    }

    public static func screen(_ raw: String, location: String = "", requireRemote: Bool = false, profile: JobProfile) -> Screening {
        let t = TextTools.normalize(raw)
        let loc = TextTools.normalize(location)
        let country = profile.country.lowercased()
        if loc.contains(" brasil ") || loc.contains(" brazil ") { return .reject("es de Brasil") }
        if TextTools.countWords(t, profile.screening.portuguese) >= 4 { return .reject("oferta en portugués") }
        let en = TextTools.countWords(t, profile.screening.englishWords)
        let es = TextTools.countWords(t, profile.screening.spanishWords)
        if en >= 8 && en > es { return .reject("oferta en inglés") }
        if profile.screening.englishRequired.contains(where: { TextTools.containsWord(t, $0) }) { return .reject("pide inglés alto") }

        let saysFullyRemote = profile.screening.fullyRemote.contains(where: { t.contains($0) })
        if profile.screening.hybrid.contains(where: { t.contains($0) }) && !saysFullyRemote { return .reject("híbrida o presencial") }
        let saysRemote = saysFullyRemote || profile.screening.remoteHints.contains(where: { t.contains($0) })
        if requireRemote && !saysRemote { return .reject("no dice que sea remota") }
        if !loc.trimmingCharacters(in: .whitespaces).isEmpty {
            switch locationAcceptance(t, loc: loc, rawLocation: location, saysRemote: saysRemote, profile: profile) {
            case .sameCityOrNoCity: break
            case .sameCountryWrongCity: return .reject("sede en \(location) y no dice 100% remoto")
            case .regionWideOnly: break
            case .noMatch: return .reject("remoto solo para \(location)")
            }
        }
        for place in profile.screening.otherPlaces where place != country {
            for prefix in profile.screening.residencyPatterns where t.contains(" \(prefix) \(place) ") {
                if !TextTools.containsWord(t, country) && !t.contains(" latam ") && !t.contains(" latinoamerica ") {
                    return .reject("remoto solo para \(place)")
                }
            }
        }
        if !profile.hasProfessionalCard && t.contains(" tarjeta profesional ") { return .reject("exige tarjeta profesional") }
        if let top = maxYears(t), top > profile.maxYearsRequired { return .reject("pide \(top)+ años") }

        let mine = TextTools.countWords(t, profile.ownStack)
        let other = TextTools.countWords(t, profile.otherStack)
        if mine == 0 && other >= 2 { return .reject("su stack principal no es el tuyo") }
        if other > mine * 2 { return .keep(.stretch) }
        return .keep(.strong)
    }

    enum LocationAcceptance {
        case sameCityOrNoCity
        case sameCountryWrongCity
        case regionWideOnly
        case noMatch
    }

    static func locationAcceptance(
        _ normalizedText: String, loc: String, rawLocation: String, saysRemote: Bool, profile: JobProfile
    ) -> LocationAcceptance {
        let country = profile.country.lowercased()
        if TextTools.containsWord(loc, country) {
            let wrongCity = rawLocation.contains(",") && !TextTools.containsWord(loc, profile.homeCity) && !saysRemote
            return wrongCity ? .sameCountryWrongCity : .sameCityOrNoCity
        }
        let regional = profile.screening.regionWide.contains(where: { normalizedText.contains($0) })
        return (regional || TextTools.containsWord(normalizedText, country)) ? .regionWideOnly : .noMatch
    }

    static func maxYears(_ normalized: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: " (\\d{1,2})\\+? (?:o mas )?(?:anos|years)") else { return nil }
        let range = NSRange(normalized.startIndex..., in: normalized)
        return regex.matches(in: normalized, range: range).compactMap { match -> Int? in
            guard let r = Range(match.range(at: 1), in: normalized) else { return nil }
            return Int(normalized[r])
        }.filter { $0 <= 20 }.max()
    }

    public static func classify(_ text: String, company: String = "", profile: JobProfile) -> Fit? {
        let t = TextTools.normalize(text)
        let c = TextTools.normalize(company)
        func hits(_ words: [String]) -> Int { words.filter { TextTools.containsWord(t, $0) }.count }
        if hits(profile.blocked) > 0 { return nil }
        if profile.blockedCompanies.contains(where: { TextTools.containsWord(c, $0) || TextTools.containsWord(t, $0) }) { return nil }
        let strong = hits(profile.strong)
        let generic = hits(profile.generic)
        let weak = hits(profile.weak)
        let backendRole = hits(profile.screening.backendRoles) > 0
        if hits(profile.frontendOnly) > 0 && strong == 0 && !backendRole { return nil }
        if strong >= 1 { return .strong }
        if generic >= 1 && weak == 0 { return .strong }
        if generic + weak >= 1 { return .stretch }
        return nil
    }

    public static func score(_ text: String, location: String = "", profile: JobProfile) -> JobScoreBreakdown {
        let t = TextTools.normalize(text)
        let loc = TextTools.normalize(location)
        func hits(_ words: [String]) -> Int { words.filter { TextTools.containsWord(t, $0) }.count }

        let mine = TextTools.countWords(t, profile.ownStack)
        let other = TextTools.countWords(t, profile.otherStack)
        let skills: ScoreLevel
        if mine == 0 && other == 0 {
            skills = .sinDatos
        } else if other > mine * 2 {
            skills = .bajo
        } else if mine > 0 && other == 0 {
            skills = .alto
        } else {
            skills = .medio
        }

        let experience: ScoreLevel
        if let top = maxYears(t) {
            experience = top <= profile.maxYearsRequired ? .alto : .bajo
        } else {
            experience = .sinDatos
        }

        let locationLevel: ScoreLevel
        if loc.trimmingCharacters(in: .whitespaces).isEmpty {
            locationLevel = .sinDatos
        } else {
            let saysRemote =
                profile.screening.fullyRemote.contains(where: { t.contains($0) })
                || profile.screening.remoteHints.contains(where: { t.contains($0) })
            switch locationAcceptance(t, loc: loc, rawLocation: location, saysRemote: saysRemote, profile: profile) {
            case .sameCityOrNoCity: locationLevel = .alto
            case .regionWideOnly: locationLevel = .medio
            case .sameCountryWrongCity, .noMatch: locationLevel = .bajo
            }
        }

        let careerFitHits = hits(profile.strong) + hits(profile.generic)
        let careerFit: ScoreLevel
        if careerFitHits == 0 && hits(profile.weak) == 0 {
            careerFit = .sinDatos
        } else if hits(profile.strong) >= 1 {
            careerFit = .alto
        } else if careerFitHits >= 1 {
            careerFit = .medio
        } else {
            careerFit = .bajo
        }

        return JobScoreBreakdown(
            scores: [
                DimensionScore(dimension: .skills, level: skills),
                DimensionScore(dimension: .experience, level: experience),
                DimensionScore(dimension: .location, level: locationLevel),
                DimensionScore(dimension: .careerFit, level: careerFit),
            ],
            weights: profile.scoringWeights
        )
    }

    public static func salaryCOP(_ text: String) -> Double? {
        let t = text.lowercased()
        guard let regex = try? NSRegularExpression(pattern: "\\d[\\d.,]*") else { return nil }
        let values: [Double] = regex.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { match -> Double? in
            guard let range = Range(match.range, in: t) else { return nil }
            var raw = String(t[range])
            if raw.contains(",") && raw.contains(".") {
                raw = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else if raw.filter({ $0 == "." }).count > 1 {
                raw = raw.replacingOccurrences(of: ".", with: "")
            } else {
                raw = raw.replacingOccurrences(of: ",", with: ".")
            }
            return Double(raw)
        }
        guard var top = values.max() else { return nil }
        if t.contains("millon") && top < 1000 { top *= 1_000_000 }
        if t.contains("usd") || t.contains("us$") { top *= 4000 }
        return top
    }

    public static func lowPay(_ salary: String, profile: JobProfile) -> Bool {
        guard let cop = salaryCOP(salary), cop >= 100_000 else { return false }
        return cop < profile.minSalaryCOP
    }
}
