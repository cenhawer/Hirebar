import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class PostulaTuStoreTests: XCTestCase {
    let moment = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-postulatu-\(UUID().uuidString)")
        setenv("HIREBAR_HOME", home.path, 1)
        Paths.ensure()
    }

    override func tearDown() {
        unsetenv("HIREBAR_HOME")
    }

    func entry(_ id: String) -> PostulaTuEntry {
        PostulaTuEntry(id: id, company: "Acme", title: "Backend", url: "https://example.com/\(id)", detectedAt: moment)
    }

    func testAddKeepsNewEntriesAndIgnoresAlreadyKnownOnes() {
        PostulaTuStore.add([entry("a"), entry("b")])
        PostulaTuStore.add([entry("b"), entry("c")])
        XCTAssertEqual(PostulaTuStore.load().map(\.id).sorted(), ["a", "b", "c"])
    }

    func testAddRefreshesAnEntryThatReappearsWithTheSameId() {
        PostulaTuStore.add([entry("li:1")])
        let refreshed = PostulaTuEntry(
            id: "li:1", company: "Acme", title: "Backend Senior", url: "https://example.com/li:1",
            detectedAt: moment.addingTimeInterval(3600))
        PostulaTuStore.add([refreshed])
        let loaded = PostulaTuStore.load()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.title, "Backend Senior")
        XCTAssertEqual(loaded.first?.detectedAt, refreshed.detectedAt)
    }

    func testAddDropsEntriesOlderThanFiveDaysFromStorage() {
        let stale = PostulaTuEntry(
            id: "stale", company: "Acme", title: "Backend", url: "https://example.com/stale",
            detectedAt: Date().addingTimeInterval(-6 * 86400))
        PostulaTuStore.save([stale])
        PostulaTuStore.add([entry("fresh")])
        XCTAssertEqual(PostulaTuStore.load().map(\.id), ["fresh"])
    }

    func testMarkSentRemovesTheEntryAndPrependsAnEnviadaLineToPostulaciones() throws {
        PostulaTuStore.add([entry("li:1")])
        let removed = try XCTUnwrap(PostulaTuStore.markSent("li:1", at: moment))
        XCTAssertEqual(removed.id, "li:1")
        XCTAssertTrue(PostulaTuStore.load().isEmpty)
        let log = try String(contentsOf: PostulaTuStore.logURL, encoding: .utf8)
        XCTAssertTrue(log.contains("Acme"))
        XCTAssertTrue(log.contains("ENVIADA (a mano)"))
    }

    func testMarkSentOnAnUnknownIdDoesNothing() {
        XCTAssertNil(PostulaTuStore.markSent("missing", at: moment))
    }
}
