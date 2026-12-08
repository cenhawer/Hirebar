import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class SearchProfileTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    override class func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override class func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    func testMissingFieldsUseDefaults() throws {
        let json = #"{"jobs": {"homeCity": "medellin", "maxYearsRequired": 8}}"#
        let profile = try SearchProfile.decode(Data(json.utf8), over: RepositoryDefaults.searchProfile)
        XCTAssertEqual(profile.jobs.homeCity, "medellin")
        XCTAssertEqual(profile.jobs.maxYearsRequired, 8)
        XCTAssertEqual(profile.jobs.country, RepositoryDefaults.searchProfile.jobs.country)
        XCTAssertEqual(profile.freelance.strong, RepositoryDefaults.searchProfile.freelance.strong)
    }

    func testDefaultsRoundTrip() throws {
        let data = try XCTUnwrap(RepositoryDefaults.searchProfile.encoded())
        let back = try SearchProfile.decode(data, over: nil)
        XCTAssertEqual(back.jobs.linkedInQueries, RepositoryDefaults.searchProfile.jobs.linkedInQueries)
        XCTAssertEqual(back.freelance.minFixedUSD, 50)
    }

    func testTheDefaultsFileMustBeCompleteAndVersioned() throws {
        XCTAssertThrowsError(try SearchProfile.decodeDefaults(Data(#"{"schemaVersion": 1, "jobs": {}}"#.utf8)))
        let unversioned = try XCTUnwrap(RepositoryDefaults.searchProfile.encoded())
        XCTAssertThrowsError(try SearchProfile.decodeDefaults(unversioned)) {
            XCTAssertEqual($0 as? ResourceFailure, .unsupportedVersion(0))
        }
    }

    func testSavingWritesTheFileAndTheNextLoadSeesIt() throws {
        try FileManager.default.createDirectory(at: Paths.workspace, withIntermediateDirectories: true)
        let json = #"{"jobs": {"homeCity": "medellin"}}"#
        let saved = try SearchProfile.save(Data(json.utf8), over: RepositoryDefaults.searchProfile)
        XCTAssertEqual(saved.jobs.homeCity, "medellin")
        XCTAssertEqual(SearchProfile.load(defaults: RepositoryDefaults.searchProfile).jobs.homeCity, "medellin")
    }

    func testSavingInvalidJSONThrowsAndDoesNotTouchTheExistingFile() throws {
        try FileManager.default.createDirectory(at: Paths.workspace, withIntermediateDirectories: true)
        try Data(#"{"jobs": {"homeCity": "bogota"}}"#.utf8).write(to: Paths.searchProfile)
        XCTAssertThrowsError(try SearchProfile.save(Data("not json".utf8), over: RepositoryDefaults.searchProfile)) {
            guard case .invalidJSON = $0 as? SearchProfileFailure else { return XCTFail("expected invalidJSON") }
        }
        XCTAssertEqual(SearchProfile.load(defaults: RepositoryDefaults.searchProfile).jobs.homeCity, "bogota")
    }
}
