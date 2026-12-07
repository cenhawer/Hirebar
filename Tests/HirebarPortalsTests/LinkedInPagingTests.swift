import Foundation
import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarPortals

final class LinkedInPagingTests: XCTestCase {
    func card(_ id: String, title: String = "Backend NestJS") -> String {
        "<li><a href=\"urn:li:jobPosting:\(id)\"></a><h3 class=\"base-search-card__title\">\(title)</h3></li>"
    }

    func profile(pages: Int) -> SearchProfile {
        var jobs = RepositoryDefaults.searchProfile.jobs
        jobs.linkedInQueries = ["nestjs"]
        jobs.linkedInRegionalQueries = []
        jobs.linkedInContractQueries = []
        jobs.portals.linkedInPages = pages
        return SearchProfile(freelance: RepositoryDefaults.searchProfile.freelance, jobs: jobs)
    }

    func testStopsEarlyWhenAPageHasNoNewCards() async {
        let pages = ["<ul>" + card("1") + card("2"), "<ul>" + card("2") + card("3"), "<ul>" + card("1") + card("2") + card("3")]
        let fetcher = PagedFetcher(pages: pages)
        let source = LinkedInSource(fetcher: fetcher)
        let found = await source.search(skip: [], profile: profile(pages: 5)).hits
        XCTAssertEqual(Set(found.map(\.id)), ["li:1", "li:2", "li:3"])
        let requested = await fetcher.requested
        XCTAssertEqual(requested.count, 3)
        XCTAssertTrue(requested[0].contains("start=0"))
        XCTAssertTrue(requested[1].contains("start=10"))
        XCTAssertTrue(requested[2].contains("start=20"))
    }

    func testNeverReadsMorePagesThanConfigured() async {
        let pages = (0..<10).map { "<ul>" + card("\($0)") }
        let fetcher = PagedFetcher(pages: pages)
        let source = LinkedInSource(fetcher: fetcher)
        _ = await source.search(skip: [], profile: profile(pages: 2)).hits
        let requested = await fetcher.requested
        XCTAssertEqual(requested.count, 2)
    }

    func testAFailedFetchStopsThatSearchWithoutRetrying() async {
        let fetcher = PagedFetcher(pages: ["<ul>" + card("1")])
        let source = LinkedInSource(fetcher: fetcher)
        _ = await source.search(skip: [], profile: profile(pages: 5)).hits
        let requested = await fetcher.requested
        XCTAssertEqual(requested.count, 2)
    }
}

actor PagedFetcher: WebPageFetcher {
    private var index = 0
    private(set) var requested: [String] = []
    let pages: [String]

    init(pages: [String]) {
        self.pages = pages
    }

    func data(_ url: URL) async -> Data? {
        requested.append(url.absoluteString)
        defer { index += 1 }
        guard index < pages.count else { return nil }
        return Data(pages[index].utf8)
    }

    func pause(_ seconds: Double) async {}
}
