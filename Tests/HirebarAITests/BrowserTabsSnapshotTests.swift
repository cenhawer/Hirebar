import Foundation
import XCTest

@testable import HirebarAI
@testable import HirebarApplication

final class BrowserTabsSnapshotTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-tabs-\(UUID().uuidString)")

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() {
        try? FileManager.default.removeItem(at: Paths.runs)
        try? FileManager.default.createDirectory(at: Paths.runs, withIntermediateDirectories: true)
    }

    func writeSnapshotFile(runId: String, allowedHosts: [String]?) throws {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [], allowedHosts: allowedHosts)
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: Paths.runs.appendingPathComponent("\(runId).pestanas-previas.json"))
    }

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

    func testARestartedChromeIsNeverTrustedToCleanUp() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1], allowedHosts: nil, chromeSession: "pid-antes-del-reinicio")
        XCTAssertTrue(BrowserTabsSnapshot.chromeRestartedSince(snapshot, currentSession: "pid-nuevo-tras-el-reinicio"))
    }

    func testTheSameChromeSessionIsTrustedToCleanUp() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1], allowedHosts: nil, chromeSession: "pid-actual")
        XCTAssertFalse(BrowserTabsSnapshot.chromeRestartedSince(snapshot, currentSession: "pid-actual"))
    }

    func testNoRecordedSessionIsNeverTreatedAsARestart() {
        let snapshot = BrowserTabsSnapshot.Snapshot(tabIds: [1], allowedHosts: nil, chromeSession: nil)
        XCTAssertFalse(BrowserTabsSnapshot.chromeRestartedSince(snapshot, currentSession: "cualquiera"))
    }

    func testTwoBatchesWithOverlappingHostsNeverCloseEachOthersTabs() throws {
        try writeSnapshotFile(runId: "loteA", allowedHosts: ["linkedin.com"])
        try writeSnapshotFile(runId: "loteB", allowedHosts: ["linkedin.com"])

        XCTAssertTrue(BrowserTabsSnapshot.overlapsAnotherActiveBatch(runId: "loteA", allowedHosts: ["linkedin.com"]))
    }

    func testBatchesWithUnrelatedHostsDoNotBlockEachOther() throws {
        try writeSnapshotFile(runId: "loteContenido", allowedHosts: ["linkedin.com"])
        try writeSnapshotFile(runId: "loteGmail", allowedHosts: ["mail.google.com"])

        XCTAssertFalse(
            BrowserTabsSnapshot.overlapsAnotherActiveBatch(runId: "loteContenido", allowedHosts: ["linkedin.com"]))
    }
}
