import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct GetOnBoardSource: JobSource {
    public let id = "getonboard"
    public let name = "Get on Board"
    public let hitPrefix = "gob"
    static let api = "https://www.getonbrd.com/api/v0/search/jobs"

    let fetcher: WebPageFetcher
    let now: PortalClock

    public init(fetcher: WebPageFetcher, now: @escaping PortalClock) {
        self.fetcher = fetcher
        self.now = now
    }

    public func descriptionCheck(for hit: Hit) -> DescriptionCheck { .skip }

    public func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        let jobs = profile.jobs
        let now = now().timeIntervalSince1970
        var hits: [Hit] = []
        var pages = 0
        var cards = 0
        var titles = TitleBlockLog(portal: name) { log.write($0) }
        for query in jobs.getOnBoardQueries {
            var seenHere = Set<String>()
            for page in 1...max(1, jobs.portals.getOnBoardPages) {
                guard var components = URLComponents(string: Self.api) else { break }
                components.queryItems = [
                    URLQueryItem(name: "query", value: query),
                    URLQueryItem(name: "per_page", value: "50"),
                    URLQueryItem(name: "page", value: "\(page)"),
                    URLQueryItem(name: "expand", value: "[\"company\"]"),
                ]
                guard let url = components.url, let data = await fetcher.data(url),
                    let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                    let list = json["data"] as? [[String: Any]]
                else { break }
                pages += 1
                var newOnThisPage = 0
                for job in list {
                    cards += 1
                    guard let slug = job["id"] as? String else { continue }
                    let id = "gob:" + slug
                    guard seenHere.insert(slug).inserted else { continue }
                    guard !skip.contains(id) else { continue }
                    newOnThisPage += 1
                    if let hit = hit(job, now: now, jobs: jobs, titles: &titles) { hits.append(hit) }
                }
                await fetcher.pause(0.8)
                guard newOnThisPage > 0 else { break }
            }
        }
        log.write("Empleo · Get on Board: \(pages) páginas leídas, \(cards) ofertas vistas, \(hits.count) pasan el filtro de título")
        return SourceResult(hits: hits, titleBlocked: titles.count)
    }

    static let remoteModalities: Set<String> = ["fully_remote", "remote_local"]

    static func isRemoteInSpanish(_ attributes: [String: Any], country: String) -> Bool {
        let modality = attributes["remote_modality"] as? String ?? ""
        let countries = (attributes["countries"] as? [String]) ?? []
        guard modality == "fully_remote" || (modality == "remote_local" && countries.contains(country)) else { return false }
        let lang = (attributes["lang"] as? String ?? "").lowercased()
        return !(lang == "en" || lang == "lang_en" || lang.hasSuffix("english"))
    }

    func hit(_ job: [String: Any], now: TimeInterval, jobs: JobProfile, titles: inout TitleBlockLog) -> Hit? {
        guard let slug = job["id"] as? String, let attributes = job["attributes"] as? [String: Any] else { return nil }
        let title = TextTools.clean(attributes["title"] as? String ?? slug)
        let company =
            ((((attributes["company"] as? [String: Any])?["data"] as? [String: Any])?["attributes"]
                as? [String: Any])?["name"] as? String) ?? ""
        guard let fit = titles.open(title, company: company, profile: jobs) else { return nil }
        let published = (attributes["published_at"] as? NSNumber)?.doubleValue ?? 0
        let age = max(Int((now - published) / 60), 0)
        let body = ["description", "functions", "desirable", "benefits"]
            .map { TextTools.clean(attributes[$0] as? String ?? "") }.joined(separator: " ")
        let minSalary = (attributes["min_salary"] as? NSNumber)?.intValue ?? 0
        let maxSalary = (attributes["max_salary"] as? NSNumber)?.intValue ?? 0
        let applicants = (attributes["applications_count"] as? NSNumber)?.intValue
        let modality = attributes["remote_modality"] as? String ?? ""
        let countries = (attributes["countries"] as? [String]) ?? []
        var detail = String(
            localized: """
                Get on Board · \(company) · \(TextTools.ageText(age)) · \(applicants ?? 0) postulantes · remoto
                """)
        if maxSalary > 0 { detail += String(localized: " · USD \(minSalary)–\(maxSalary)") }
        let link = (job["links"] as? [String: Any])?["public_url"] as? String ?? "https://www.getonbrd.com/jobs/\(slug)"
        let facts = OfferFacts(
            company: company, location: modality == "fully_remote" ? "" : countries.joined(separator: ", "),
            portalRemote: Self.remoteModalities.contains(modality), maxSalaryUSD: maxSalary, ageMinutes: age, applicants: applicants,
            description: body, legacyBlock: Self.legacyBlock(attributes, title: title, body: body, age: age, jobs: jobs))
        return Hit(id: "gob:" + slug, platform: name, fit: fit, title: title, url: link, detail: detail, score: age, facts: facts)
    }

    static func legacyBlock(_ attributes: [String: Any], title: String, body: String, age: Int, jobs: JobProfile) -> String? {
        if age > jobs.portals.getOnBoardMaxAgeMinutes { return String(localized: "publicada hace más de \(TextTools.ageText(age))") }
        guard isRemoteInSpanish(attributes, country: jobs.country.capitalized) else {
            return String(localized: "no es remota en español para tu país")
        }
        let titleNorm = TextTools.normalize(title)
        if let word = jobs.blockedTitleWords.first(where: { TextTools.containsWord(titleNorm, $0) }) {
            return String(localized: "título bloqueado: \(word)")
        }
        let byText = JobScreener.classify("\(title) \(body)", profile: jobs)
        guard JobScreener.classify(title, profile: jobs) != nil || byText == .strong else {
            return String(localized: "el título no encaja con el perfil")
        }
        if case .reject(let reason) = JobScreener.screen(body, profile: jobs) { return reason }
        let maxSalary = (attributes["max_salary"] as? NSNumber)?.intValue ?? 0
        if maxSalary > 0 && maxSalary < jobs.minSalaryUSD { return String(localized: "salario bajo el mínimo") }
        return nil
    }
}
