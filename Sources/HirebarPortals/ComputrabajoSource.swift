import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct ComputrabajoSource: JobSource {
    public let id = "computrabajo"
    public let name = "Computrabajo"
    public let hitPrefix = "ct"
    static let base = "https://co.computrabajo.com"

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
        for slug in jobs.computrabajoSlugs {
            var seenHere = Set<String>()
            for page in 1...max(1, jobs.portals.computrabajoPages) {
                let suffix = page == 1 ? "" : "&p=\(page)"
                guard let html = await fetcher.text("\(Self.base)/trabajo-de-\(slug)?pubdate=1\(suffix)") else { break }
                pages += 1
                var newOnThisPage = 0
                for offer in Self.offers(in: html) {
                    cards += 1
                    guard seenHere.insert(offer.id).inserted else { continue }
                    guard !skip.contains("ct:" + offer.id) else { continue }
                    newOnThisPage += 1
                    if let hit = hit(offer, jobs: jobs, titles: &titles) { hits.append(hit) }
                }
                await fetcher.pause(1)
                guard newOnThisPage > 0 else { break }
            }
        }
        log.write("Empleo · Computrabajo: \(pages) páginas leídas, \(cards) ofertas vistas, \(hits.count) pasan el filtro de título")
        return SourceResult(hits: hits, titleBlocked: titles.count)
    }

    func hit(_ offer: Offer, jobs: JobProfile, titles: inout TitleBlockLog) -> Hit? {
        guard let fit = titles.open(offer.title, company: offer.company, profile: jobs) else { return nil }
        let published = TextTools.ageMinutes(offer.posted)
        let age = published ?? 600
        var detail = String(localized: "Computrabajo · \(offer.company) · \(TextTools.ageText(age)) · \(offer.modality)")
        if !offer.salary.isEmpty { detail += " · \(offer.salary)" }
        let facts = OfferFacts(
            company: offer.company, portalRemote: OfferFacts.portalRemote(modality: offer.modality), salary: offer.salary,
            ageMinutes: published, legacyBlock: Self.legacyBlock(offer, jobs: jobs))
        return Hit(
            id: "ct:" + offer.id, platform: name, fit: fit, title: offer.title, url: Self.base + offer.path, detail: detail, score: age,
            facts: facts)
    }

    static func legacyBlock(_ offer: Offer, jobs: JobProfile) -> String? {
        if let blocked = TitleBlockLog.legacyBlock(title: offer.title, company: offer.company, profile: jobs) { return blocked }
        if !TextTools.normalize("\(offer.modality) \(offer.title)").contains(" remoto ") {
            return String(localized: "no dice remoto en el título ni en la modalidad")
        }
        if JobScreener.lowPay(offer.salary, profile: jobs) { return String(localized: "salario bajo el mínimo") }
        return nil
    }

    struct Offer: Equatable {
        let id: String
        let path: String
        let title: String
        let modality: String
        let salary: String
        let company: String
        let posted: String
    }

    static func offers(in html: String) -> [Offer] {
        html.components(separatedBy: "<article class=\"box_offer").dropFirst().compactMap { card in
            guard let id = TextTools.first(card, "data-id=[\"']([A-F0-9]+)[\"']"),
                let href = TextTools.first(card, "js-o-link[^\"]*\" href=\"([^\"]+)\""),
                let title = TextTools.first(card, "js-o-link[^>]*>([^<]+)<")
            else { return nil }
            let field = { (pattern: String) in TextTools.clean(TextTools.first(card, pattern) ?? "") }
            return Offer(
                id: id, path: href.components(separatedBy: "#").first ?? href, title: TextTools.clean(title),
                modality: field("i_home_office[^\"]*\"></span>([^<]+)<"), salary: field("i_salary[^\"]*\"></span>([^<]+)<"),
                company: field("offer-grid-article-company-url[^>]*>([^<]+)<"), posted: field("fc_aux mt15\">([^<]+)<"))
        }
    }

    public func descriptionText(from page: String) -> String? {
        PageSlice.between(page, from: "Descripción de la oferta", to: nil, max: 8000)
    }
}
