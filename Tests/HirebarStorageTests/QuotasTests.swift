import Foundation
import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class QuotasTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: Paths.workspace, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: Quotas.url)
    }

    func testWithoutAFileLoadReturnsEmpty() {
        XCTAssertTrue(Quotas.load().isEmpty)
    }

    func testSavingIsSeenByTheNextLoad() throws {
        let quota = PlatformQuota(restantes: 3, total: 10, renueva: "2026-12-14", revisado: "2026-12-08")
        try Quotas.save(["workana": quota])
        XCTAssertEqual(Quotas.load()["workana"]?.restantes, 3)
        XCTAssertEqual(Quotas.load()["workana"]?.renueva, "2026-12-14")
    }
}
