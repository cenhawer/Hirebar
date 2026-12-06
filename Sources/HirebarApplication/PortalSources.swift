import Foundation
import HirebarDomain

public struct SourceResult: Sendable {
    public var hits: [Hit]
    public var backup: [Hit]
    public var discarded: [FreelanceDiscardNote]

    public init(hits: [Hit] = [], backup: [Hit] = [], discarded: [FreelanceDiscardNote] = []) {
        self.hits = hits
        self.backup = backup
        self.discarded = discarded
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
