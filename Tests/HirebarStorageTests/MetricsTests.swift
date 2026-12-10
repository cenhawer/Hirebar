import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class MetricsTests: XCTestCase {
    override func setUp() {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-metrics-\(UUID().uuidString)")
        setenv("HIREBAR_HOME", home.path, 1)
        Paths.ensure()
    }

    override func tearDown() {
        unsetenv("HIREBAR_HOME")
    }

    func testLoadReturnsAnEmptyHistoryOnlyWhenTheFileHasNeverExisted() {
        XCTAssertNotNil(Metrics.load())
    }

    func testLoadReturnsNilWhenTheFileExistsButFailsToParse() throws {
        try Data("{roto".utf8).write(to: Metrics.url)
        XCTAssertNil(Metrics.load())
    }

    func testBumpDoesNotOverwriteACorruptFileWithAnEmptyHistory() throws {
        let corrupt = Data("{roto".utf8)
        try corrupt.write(to: Metrics.url)
        Metrics.bump(.jobs, "postulados", 1)
        XCTAssertEqual(
            try Data(contentsOf: Metrics.url), corrupt,
            "un archivo corrupto (por ejemplo a medio sincronizar por iCloud) no debe perderse por un bump silencioso")
    }

    func testBumpStillWorksNormallyWhenTheFileNeverExisted() {
        Metrics.bump(.jobs, "postulados", 1)
        let root = Metrics.load()
        let weeks = root?["semanas"] as? [String: Any]
        XCTAssertNotNil(weeks)
    }
}
