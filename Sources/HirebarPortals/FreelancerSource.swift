import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.portals)

public struct FreelancerSource: ListingSource {
    public let id = "freelancer"
    public let name = "Freelancer"
    public let announcesBackup = true
    static let api = "https://www.freelancer.com/api/projects/0.1/projects/active/"

    let fetcher: WebPageFetcher
    let now: PortalClock

    public init(fetcher: WebPageFetcher, now: @escaping PortalClock) {
        self.fetcher = fetcher
        self.now = now
    }

    public func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        let (projects, users) = await fetchProjects(profile: profile)
        let screened = screen(projects: projects, users: users, skip: skip, profile: profile)
        let hours = profile.freelance.portals.freelancerMaxAgeMinutes / 60
        log.write("Freelance · Freelancer: \(screened.tally.line(hours: hours))")
        if !screened.outcome.discarded.isEmpty {
            log.write(String(localized: "Freelance · Freelancer descartados: \(FreelanceClassifier.summary(screened.outcome.discarded))"))
        }
        return screened.outcome
    }

    func fetchProjects(profile: SearchProfile) async -> (projects: [Int: [String: Any]], users: [String: Any]) {
        let pageSize = max(1, profile.freelance.freelancerPageSize)
        var projects: [Int: [String: Any]] = [:]
        var users: [String: Any] = [:]
        for page in 0..<max(0, profile.freelance.freelancerPages) {
            guard let url = Self.pageURL(offset: page * pageSize, limit: pageSize) else { continue }
            let data = await fetcher.data(url)
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            if let result = json?["result"] as? [String: Any] {
                for project in (result["projects"] as? [[String: Any]]) ?? [] {
                    if let id = (project["id"] as? NSNumber)?.intValue { projects[id] = project }
                }
                if let found = result["users"] as? [String: Any] { users.merge(found) { old, _ in old } }
            }
            await fetcher.pause(0.6)
        }
        return (projects, users)
    }

    func screen(
        projects: [Int: [String: Any]], users: [String: Any], skip: Set<String>, profile: SearchProfile
    ) -> (outcome: SourceResult, tally: FreelancerTally) {
        let now = now().timeIntervalSince1970
        var outcome = SourceResult()
        var tally = FreelancerTally(read: projects.count)
        let reviewer = FreelancerReview(platform: name, users: users, profile: profile)
        for (projectId, project) in projects where !skip.contains("f:\(projectId)") {
            let submitted = (project["time_submitted"] as? NSNumber)?.doubleValue ?? 0
            let age = Int((now - submitted) / 60)
            guard age >= 0, age <= profile.freelance.portals.freelancerMaxAgeMinutes else { continue }
            tally.recent += 1
            switch reviewer.review(project, id: projectId, age: age, tally: &tally) {
            case .skipped: break
            case .discarded(let note): outcome.discarded.append(note)
            case .notified(let hit): outcome.hits.append(hit)
            case .backup(let hit): outcome.backup.append(hit)
            }
        }
        tally.hits = outcome.hits.count
        tally.backup = outcome.backup.count
        return (outcome, tally)
    }

    static func pageURL(offset: Int, limit: Int) -> URL? {
        var components = URLComponents(string: api)
        components?.queryItems = [
            URLQueryItem(name: "limit", value: "\(limit)"), URLQueryItem(name: "offset", value: "\(offset)"),
            URLQueryItem(name: "job_details", value: "true"), URLQueryItem(name: "full_description", value: "true"),
            URLQueryItem(name: "user_details", value: "true"), URLQueryItem(name: "user_status", value: "true"),
            URLQueryItem(name: "upgrade_details", value: "true"),
        ]
        return components?.url
    }
}

struct FreelancerReview {
    let platform: String
    let users: [String: Any]
    let profile: SearchProfile

    enum Screening {
        case skipped
        case discarded(FreelanceDiscardNote)
        case notified(Hit)
        case backup(Hit)
    }

    func review(_ project: [String: Any], id projectId: Int, age: Int, tally: inout FreelancerTally) -> Screening {
        let title = project["title"] as? String ?? ""
        let upgrades = project["upgrades"] as? [String: Any] ?? [:]
        if (upgrades["pf_only"] as? Bool) == true || (project["nonpublic"] as? Bool) == true {
            return .discarded(FreelanceDiscardNote(reason: .preferredOrPrivate, title: title))
        }
        if let state = project["status"] as? String, state != "active" { return .skipped }
        let description = project["description"] as? String ?? (project["preview_description"] as? String ?? "")
        let jobs = ((project["jobs"] as? [[String: Any]]) ?? []).compactMap { $0["name"] as? String }
        let verdict = FreelanceClassifier.classified(
            head: "\(title) \(jobs.joined(separator: " "))", body: description, title: title, profile: profile.freelance,
            allowingEnglishChat: profile.freelance.acceptsEnglishChat)
        tally.count(verdict.language)
        guard let fit = verdict.fit else {
            return verdict.reason.map { .discarded(FreelanceDiscardNote(reason: $0, title: title)) } ?? .skipped
        }
        tally.matching += 1
        let offer = FreelancerOffer(project, users: users)
        if offer.hourly && offer.top < profile.freelance.minHourlyUSD {
            return .discarded(FreelanceDiscardNote(reason: .hourlyTooLow, title: title))
        }
        if !offer.hourly && offer.top < profile.freelance.minFixedUSD {
            return .discarded(FreelanceDiscardNote(reason: .budgetTooLow, title: title))
        }
        let seo = project["seo_url"] as? String ?? "\(projectId)"
        let hit = Hit(
            id: "f:\(projectId)", platform: platform, fit: fit, title: title, url: "https://www.freelancer.com/projects/" + seo,
            detail: offer.detail(age: age), score: offer.bids, englishChat: verdict.englishChat)
        let limits = profile.freelance.portals.freelancerBids
        if (fit == .strong && offer.bids <= limits.strong) || (fit == .stretch && offer.bids <= limits.stretch) {
            return .notified(hit)
        }
        guard offer.bids <= limits.backup else { return .skipped }
        return .backup(hit.with(fit: .stretch, score: offer.bids + (offer.verified ? 0 : 10)))
    }
}

struct FreelancerOffer {
    let bids: Int
    let average: Double
    let minUSD: Double
    let maxUSD: Double
    let hourly: Bool
    let verified: Bool

    init(_ project: [String: Any], users: [String: Any]) {
        let stats = project["bid_stats"] as? [String: Any] ?? [:]
        let rate = ((project["currency"] as? [String: Any])?["exchange_rate"] as? NSNumber)?.doubleValue ?? 1
        let budget = project["budget"] as? [String: Any] ?? [:]
        bids = (stats["bid_count"] as? NSNumber)?.intValue ?? 0
        average = ((stats["bid_avg"] as? NSNumber)?.doubleValue ?? 0) * rate
        minUSD = ((budget["minimum"] as? NSNumber)?.doubleValue ?? 0) * rate
        maxUSD = ((budget["maximum"] as? NSNumber)?.doubleValue ?? 0) * rate
        hourly = (project["type"] as? String) == "hourly"
        let owner = (project["owner_id"] as? NSNumber)?.intValue
        let state = owner.flatMap { (users["\($0)"] as? [String: Any])?["status"] as? [String: Any] }
        verified = (state?["payment_verified"] as? Bool) ?? false
    }

    var top: Double { max(minUSD, maxUSD) }

    func detail(age: Int) -> String {
        let range = maxUSD > 0 ? "USD \(Int(minUSD))–\(Int(maxUSD))" : "USD \(Int(minUSD))+"
        var detail = String(
            localized: "Freelancer · \(TextTools.ageText(age)) · \(bids) ofertas (prom. USD \(Int(average))) · \(range)")
        if hourly { detail += String(localized: " por hora") }
        if verified { detail += String(localized: " · pago verificado") }
        return detail
    }
}

struct FreelancerTally: Equatable {
    var read: Int
    var recent = 0
    var spanish = 0
    var englishChat = 0
    var matching = 0
    var hits = 0
    var backup = 0

    mutating func count(_ language: FreelanceLanguage) {
        switch language {
        case .spanish: spanish += 1
        case .englishChat: englishChat += 1
        case .englishDiscarded: break
        }
    }

    func line(hours: Int) -> String {
        String(
            localized: """
                \(read) proyectos leídos, \(recent) de menos de \(hours) h y no vistos, \(spanish) en español, \
                \(englishChat) en inglés por chat, \(matching) de tu perfil, \(hits) avisables + \(backup) de respaldo
                """)
    }
}
