import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct ElempleoSource: JobSource {
    public let id = "elempleo"
    public let name = "elempleo"
    public let hitPrefix = "ee"
    static let base = "https://www.elempleo.com"

    let fetcher: WebPageFetcher

    public init(fetcher: WebPageFetcher) {
        self.fetcher = fetcher
    }

    public func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        let jobs = profile.jobs
        var hits: [Hit] = []
        var pages = 0
        var cards = 0
        var titles = TitleBlockLog(portal: name) { log.write($0) }
        for query in jobs.elempleoQueries {
            var seenHere = Set<String>()
            for page in 1...max(1, jobs.portals.elempleoPages) {
                guard var components = URLComponents(string: "\(Self.base)/co/ofertas-empleo/") else { break }
                components.queryItems = [URLQueryItem(name: "Trabajo", value: query), URLQueryItem(name: "Pagina", value: "\(page)")]
                guard let url = components.url, let data = await fetcher.data(url), let html = String(bytes: data, encoding: .utf8)
                else { break }
                pages += 1
                var newOnThisPage = 0
                for offer in Self.offers(in: html) {
                    cards += 1
                    guard seenHere.insert(offer.id).inserted else { continue }
                    guard !skip.contains("ee:" + offer.id) else { continue }
                    newOnThisPage += 1
                    if let hit = hit(offer, jobs: jobs, titles: &titles) { hits.append(hit) }
                }
                await fetcher.pause(1)
                guard newOnThisPage > 0 else { break }
            }
        }
        log.write("Empleo · elempleo: \(pages) páginas leídas, \(cards) ofertas vistas, \(hits.count) pasan el filtro de título")
        return SourceResult(hits: hits, titleBlocked: titles.count)
    }

    func hit(_ offer: Offer, jobs: JobProfile, titles: inout TitleBlockLog) -> Hit? {
        guard let fit = titles.open(offer.title, company: offer.company, profile: jobs) else { return nil }
        let published = TextTools.ageMinutes(offer.posted)
        let age = published ?? 600
        var detail = String(localized: "elempleo · \(offer.company) · \(TextTools.ageText(age))")
        if !offer.modality.isEmpty { detail += " · \(offer.modality)" }
        if !offer.salary.isEmpty { detail += " · \(offer.salary)" }
        let facts = OfferFacts(
            company: offer.company, portalRemote: OfferFacts.portalRemote(modality: offer.modality), salary: offer.salary,
            ageMinutes: published, legacyBlock: Self.legacyBlock(offer, age: age, jobs: jobs))
        return Hit(
            id: "ee:" + offer.id, platform: name, fit: fit, title: offer.title, url: Self.base + offer.path, detail: detail, score: age,
            facts: facts)
    }

    static func legacyBlock(_ offer: Offer, age: Int, jobs: JobProfile) -> String? {
        if let blocked = TitleBlockLog.legacyBlock(title: offer.title, company: offer.company, profile: jobs) { return blocked }
        if !TextTools.normalize("\(offer.modality) \(offer.title)").contains(" remoto ") {
            return String(localized: "no dice remoto en el título ni en la modalidad")
        }
        if JobScreener.lowPay(offer.salary, profile: jobs) { return String(localized: "salario bajo el mínimo") }
        if age > jobs.portals.elempleoMaxAgeMinutes { return String(localized: "publicada hace más de \(TextTools.ageText(age))") }
        return nil
    }

    struct Offer: Equatable {
        let id: String
        let path: String
        let title: String
        let company: String
        let salary: String
        let modality: String
        let posted: String
    }

    static func offers(in html: String) -> [Offer] {
        html.components(separatedBy: "result-item").dropFirst().compactMap { card in
            guard let path = TextTools.first(card, "data-url=\"([^\"]+)\""),
                let raw = TextTools.first(card, "data-ga4-offerdata=\"([^\"]+)\""),
                let object = try? JSONSerialization.jsonObject(with: Data(TextTools.decodeEntities(raw, numeric: false).utf8))
                    as? [String: Any],
                let id = (object["id"] as? NSNumber)?.stringValue
            else { return nil }
            let text = { (key: String) in TextTools.clean(object[key] as? String ?? "") }
            return Offer(
                id: id, path: path.components(separatedBy: "?").first ?? path, title: text("title"), company: text("company"),
                salary: text("salary"), modality: TextTools.clean(TextTools.first(card, "js-work-modality[^>]*>([^<]*)<") ?? ""),
                posted: TextTools.clean(TextTools.first(card, "js-offer-date[^>]*>(?:\\s*<i[^>]*></i>)?([^<]+)<") ?? ""))
        }
    }

    public func descriptionText(from page: String) -> String? {
        PageSlice.between(page, from: "description-block", to: nil, max: 8000)
    }
}
