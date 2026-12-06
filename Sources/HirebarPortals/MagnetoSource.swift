import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct MagnetoSource: JobSource {
    public let id = "magneto"
    public let name = "Magneto"
    public let hitPrefix = "mg"
    public let requiresRemoteInDescription = true
    static let base = "https://www.magneto365.com"

    let fetcher: WebPageFetcher
    let now: PortalClock

    public init(fetcher: WebPageFetcher, now: @escaping PortalClock) {
        self.fetcher = fetcher
        self.now = now
    }

    public func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        let jobs = profile.jobs
        var hits: [Hit] = []
        var seenAcrossSearches = Set<String>()
        var pages = 0
        var cards = 0
        for role in jobs.magnetoRoles {
            var seenHere = Set<String>()
            for page in 1...max(1, jobs.portals.magnetoPages) {
                let suffix = page == 1 ? "" : "?page=\(page)"
                guard let url = URL(string: "\(Self.base)/co/trabajos/ofertas-empleo-de-\(role)\(suffix)"),
                    let data = await fetcher.data(url)
                else { break }
                let html = String(bytes: data, encoding: .utf8) ?? ""
                guard let regex = try? NSRegularExpression(pattern: "/co/empleos/([a-z0-9-]+?)-(\\d{5,})") else { break }
                pages += 1
                var newOnThisPage = 0
                for match in regex.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
                    guard let slugRange = Range(match.range(at: 1), in: html), let idRange = Range(match.range(at: 2), in: html)
                    else { continue }
                    let offerId = String(html[idRange])
                    let id = "mg:" + offerId
                    guard seenHere.insert(id).inserted else { continue }
                    cards += 1
                    guard !skip.contains(id) else { continue }
                    newOnThisPage += 1
                    guard seenAcrossSearches.insert(id).inserted else { continue }
                    let title = String(html[slugRange]).replacingOccurrences(of: "-", with: " ").capitalized
                    if let reason = JobScreener.obviousBlock(title, profile: jobs) {
                        log.write("Empleo: descartada Magneto · \(title): título obvio (\(reason))")
                        continue
                    }
                    let fit = JobScreener.classify(title, profile: jobs) ?? .strong
                    hits.append(
                        Hit(
                            id: id, platform: name, fit: fit, title: title,
                            url: "\(Self.base)/co/empleos/\(html[slugRange])-\(offerId)",
                            detail: String(localized: "Magneto · revisar salario"), score: 300))
                }
                await fetcher.pause(1)
                guard newOnThisPage > 0 else { break }
            }
        }
        log.write("Empleo · Magneto: \(pages) páginas leídas, \(cards) ofertas vistas, \(hits.count) pasan el filtro de título")
        return SourceResult(hits: hits)
    }

    public func descriptionText(from page: String) -> String? {
        PageSlice.between(page, from: "\"@type\":\"JobPosting\"", to: "\"hiringOrganization\"", max: 20000)
    }

    public func staleReason(page: String, profile: JobProfile) -> String? {
        guard let posted = TextTools.first(page, "\"datePosted\":\"(\\d{4}-\\d{2}-\\d{2})") else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        guard let date = formatter.date(from: posted),
            now().timeIntervalSince(date) > TimeInterval(profile.portals.magnetoMaxAgeDays) * 86400
        else { return nil }
        return String(localized: "publicada el \(posted)")
    }
}
