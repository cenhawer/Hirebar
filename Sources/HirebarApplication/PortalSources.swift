import Foundation
import HirebarDomain

public struct SourceResult: Sendable {
    public var hits: [Hit]
    public var backup: [Hit]
    public var discarded: [FreelanceDiscardNote]
    public var titleBlocked: Int

    public init(hits: [Hit] = [], backup: [Hit] = [], discarded: [FreelanceDiscardNote] = [], titleBlocked: Int = 0) {
        self.hits = hits
        self.backup = backup
        self.discarded = discarded
        self.titleBlocked = titleBlocked
    }
}

public protocol ListingSource: Sendable {
    var id: String { get }
    var name: String { get }
    var announcesBackup: Bool { get }
    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult
}

extension ListingSource {
    public var announcesBackup: Bool { false }
}

public enum DescriptionCheck: Sendable {
    case skip
    case read(address: String)
}

public protocol JobSource: ListingSource {
    var hitPrefix: String { get }
    var requiresRemoteInDescription: Bool { get }
    func descriptionCheck(for hit: Hit) -> DescriptionCheck
    func descriptionText(from page: String) -> String?
    func location(from page: String) -> String
    func staleReason(page: String, profile: JobProfile) -> String?
}

extension JobSource {
    public var requiresRemoteInDescription: Bool { false }
    public func descriptionCheck(for hit: Hit) -> DescriptionCheck { .read(address: hit.url) }
    public func descriptionText(from page: String) -> String? { TextTools.clean(page) }
    public func location(from page: String) -> String { "" }
    public func staleReason(page: String, profile: JobProfile) -> String? { nil }

    public func owns(_ hit: Hit) -> Bool { hit.id.hasPrefix(hitPrefix + ":") }
}

public struct TitleBlockLog: Sendable {
    private let portal: String
    private let write: @Sendable (String) -> Void
    public private(set) var count = 0

    public init(portal: String, write: @escaping @Sendable (String) -> Void) {
        self.portal = portal
        self.write = write
    }

    public mutating func open(_ title: String, company: String = "", profile: JobProfile) -> Fit? {
        switch JobRules.title(title, company: company, profile: profile) {
        case .pass(let fit):
            return fit
        case .fail(let rule, let word):
            count += 1
            write("Empleo: descartada \(portal) · \(title): \(rule.rawValue) título: \(word)")
            return nil
        }
    }

    public static func legacyBlock(title: String, company: String, profile: JobProfile) -> String? {
        guard case .blocked(let word) = JobScreener.titleGate(title, company: company, profile: profile) else { return nil }
        return String(localized: "título o empresa bloqueada: \(word)")
    }
}

public protocol WebPageFetcher: Sendable {
    func data(_ url: URL) async -> Data?
    func pause(_ seconds: Double) async
}

extension WebPageFetcher {
    public func text(_ address: String) async -> String? {
        guard let url = URL(string: address), let data = await data(url) else { return nil }
        return String(bytes: data, encoding: .utf8)
    }
}

public typealias PortalClock = @Sendable () -> Date

public struct PortalAccess: Sendable {
    public let jobs: [JobSource]
    public let freelance: [ListingSource]
    public let fetcher: WebPageFetcher

    public init(jobs: [JobSource], freelance: [ListingSource], fetcher: WebPageFetcher) {
        self.jobs = jobs
        self.freelance = freelance
        self.fetcher = fetcher
    }
}
