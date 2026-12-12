import Foundation
import XCTest

@testable import HirebarAI

final class BrowserTabsSnapshotTests: XCTestCase {
    func testOnlyNewTabsOnAnAllowedHostAreClosed() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1], allowedHosts: ["linkedin.com"])
        let current = [
            ChromeTabs.Tab(id: 1, url: "https://linkedin.com/feed"),
            ChromeTabs.Tab(id: 2, url: "https://www.linkedin.com/jobs"),
            ChromeTabs.Tab(id: 3, url: "https://gmail.com/inbox"),
        ]
        let matching = BrowserTabsSnapshot.matchingTabIds(current: current, snapshot: snapshot)
        XCTAssertEqual(matching, [2])
    }

    func testWithNoAllowedHostsAnyNewTabIsClosed() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1], allowedHosts: nil)
        let current = [ChromeTabs.Tab(id: 1, url: "https://example.com"), ChromeTabs.Tab(id: 2, url: "https://anything.com")]
        let matching = BrowserTabsSnapshot.matchingTabIds(current: current, snapshot: snapshot)
        XCTAssertEqual(matching, [2])
    }

    func testATabThatAlreadyExistedBeforeTheBatchIsNeverClosed() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1, 2], allowedHosts: nil)
        let current = [ChromeTabs.Tab(id: 1, url: "https://linkedin.com"), ChromeTabs.Tab(id: 2, url: "https://linkedin.com/other")]
        let matching = BrowserTabsSnapshot.matchingTabIds(current: current, snapshot: snapshot)
        XCTAssertTrue(matching.isEmpty)
    }
}
