import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct LinkedInSource: JobSource {
    public let id = "linkedin"
    public let name = "LinkedIn"
    public let hitPrefix = "li"
    static let searchURL = "https://www.linkedin.com/jobs-guest/jobs/api/seeMoreJobPostings/search"
    static let postingURL = "https://www.linkedin.com/jobs-guest/jobs/api/jobPosting/"
    static let regionName = "Latin America"
    static let pageSize = 10
    static let secondsPerHour = 3600

    let fetcher: WebPageFetcher

    public init(fetcher: WebPageFetcher) {
        self.fetcher = fetcher
    }

    public func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        let jobs = profile.jobs
        let home = jobs.country.capitalized
        let searches =
            jobs.linkedInQueries.map { ($0, home, "") }
            + jobs.linkedInRegionalQueries.map { ($0, Self.regionName, "") }
            + jobs.linkedInContractQueries.map { ($0, home, "C,T") }
            + jobs.linkedInContractQueries.map { ($0, Self.regionName, "C,T") }
        var hits: [Hit] = []
        var seenAcrossSearches = Set<String>()
        var pages = 0
        var cards = 0
        var limited = false
        var titles = TitleBlockLog(portal: name) { log.write($0) }
        for (query, place, jobType) in searches {
            var seenHere = Set<String>()
            let maxPages = max(1, jobs.portals.linkedInPages)
            for page in 0..<maxPages {
                guard var components = URLComponents(string: Self.searchURL) else { break }
                let hours = jobType.isEmpty ? jobs.portals.linkedInJobWindowHours : jobs.portals.linkedInContractWindowHours
                components.queryItems = [
                    URLQueryItem(name: "keywords", value: query),
                    URLQueryItem(name: "location", value: place),
                    URLQueryItem(name: "f_WT", value: "2"),
                    URLQueryItem(name: "f_TPR", value: "r\(hours * Self.secondsPerHour)"),
                    URLQueryItem(name: "start", value: "\(page * Self.pageSize)"),
                ]
                if !jobType.isEmpty { components.queryItems?.append(URLQueryItem(name: "f_JT", value: jobType)) }
                guard let url = components.url, let data = await fetcher.data(url) else {
                    if page == 0 { limited = true }
                    break
                }
                let html = String(bytes: data, encoding: .utf8) ?? ""
                pages += 1
                var newOnThisPage = 0
                for card in html.components(separatedBy: "<li>").dropFirst() {
                    cards += 1
                    guard let jobId = TextTools.first(card, "urn:li:jobPosting:(\\d+)") else { continue }
                    let id = "li:" + jobId
                    guard !seenHere.contains(id) else { continue }
                    seenHere.insert(id)
                    guard !skip.contains(id) else { continue }
                    newOnThisPage += 1
                    guard let rawTitle = TextTools.first(card, "base-search-card__title\">([^<]+)<") else { continue }
                    let title = TextTools.clean(rawTitle)
                    let company = TextTools.clean(TextTools.first(card, "base-search-card__subtitle\">\\s*(?:<a[^>]*>)?([^<]+)<") ?? "")
                    guard let fit = titles.open(title, company: company, profile: jobs) else { continue }
                    let salary = TextTools.clean(TextTools.first(card, "job-search-card__salary-info\">([^<]+)<") ?? "")
                    let when = TextTools.clean(TextTools.first(card, "<time[^>]*>([\\s\\S]*?)</time>") ?? "")
                    let published = TextTools.ageMinutes(when)
                    let age = published ?? 600
                    let cardPlace = TextTools.clean(TextTools.first(card, "job-search-card__location\">\\s*([^<]+)<") ?? "")
                    var legacy = TitleBlockLog.legacyBlock(title: title, company: company, profile: jobs)
                    if JobScreener.lowPay(salary, profile: jobs) { legacy = legacy ?? String(localized: "salario bajo el mínimo") }
                    if TextTools.normalize(cardPlace).contains(" brasil ") { legacy = legacy ?? String(localized: "es de Brasil") }
                    var detail =
                        String(localized: "LinkedIn · \(company) · \(TextTools.ageText(age)) · remoto")
                        + (jobType.isEmpty ? "" : String(localized: " · CONTRATO FREELANCE"))
                    if !cardPlace.isEmpty && !cardPlace.contains(home) { detail += " · \(cardPlace)" }
                    if !salary.isEmpty { detail += " · \(salary)" }
                    guard seenAcrossSearches.insert(id).inserted else { continue }
                    let facts = OfferFacts(
                        company: company, location: cardPlace, portalRemote: true, salary: salary, ageMinutes: published,
                        legacyBlock: legacy)
                    hits.append(
                        Hit(
                            id: id, platform: name, fit: fit, title: title,
                            url: "https://www.linkedin.com/jobs/view/\(jobId)/", detail: detail, score: age, facts: facts))
                }
                await fetcher.pause(1.5)
                guard newOnThisPage > 0 else { break }
            }
        }
        let note = limited ? String(localized: " (límite de LinkedIn alcanzado)") : ""
        log.write(
            "Empleo · LinkedIn: \(pages) páginas leídas, \(cards) ofertas vistas, \(hits.count) pasan el filtro de título\(note)")
        return SourceResult(hits: hits, titleBlocked: titles.count)
    }

    public func descriptionCheck(for hit: Hit) -> DescriptionCheck {
        .read(address: Self.postingURL + hit.id.dropFirst(hitPrefix.count + 1))
    }

    public func descriptionText(from page: String) -> String? {
        PageSlice.between(page, from: "show-more-less-html__markup", to: "description__job-criteria-list", max: 20000)
    }

    public func location(from page: String) -> String {
        TextTools.clean(TextTools.first(page, "topcard__flavor--bullet\">\\s*([^<]+)<") ?? "")
    }
}
