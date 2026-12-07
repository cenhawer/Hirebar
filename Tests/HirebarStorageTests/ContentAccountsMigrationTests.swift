import Foundation
import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class ContentAccountsMigrationTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-accounts-\(UUID().uuidString)")
    let moment = Date(timeIntervalSince1970: 1_800_000_000)
    var suite = ""
    var defaults: UserDefaults!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUpWithError() throws {
        try? FileManager.default.removeItem(at: Self.home)
        Paths.ensure()
        suite = "hirebar.accounts.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        try FileManager.default.createDirectory(at: Paths.content, withIntermediateDirectories: true)
        let fixture = RepositoryDefaults.resources.deletingLastPathComponent().appendingPathComponent("Tests/Fixtures/cuentas-v3.json")
        try Data(contentsOf: fixture).write(to: ContentAccountStore.url)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func migrate() {
        WorkspaceMigration.run(
            defaults: defaults, runState: FileRunStateRepository(claimRetention: RepositoryDefaults.retention.claims), upgrades: nil,
            networks: RepositoryDefaults.networks, at: moment)
    }

    func testVersionThreeAccountsMoveToFourWithABackupAndThePersonalAccountOff() throws {
        let original = try Data(contentsOf: ContentAccountStore.url)
        migrate()
        let stored = try Data(contentsOf: ContentAccountStore.url)
        XCTAssertEqual(VersionedJSON.version(of: stored), WorkspaceSchema.contentNetworks)
        let backups = try FileManager.default.contentsOfDirectory(at: Paths.backups, includingPropertiesForKeys: nil)
        let backup = try XCTUnwrap(backups.first { $0.lastPathComponent.hasPrefix("workspace-contenido-cuentas.v3.") })
        XCTAssertEqual(try Data(contentsOf: backup), original)

        let accounts = ContentAccountStore.load(catalog: RepositoryDefaults.networks)
        XCTAssertEqual(accounts.map(\.id), ["personal", "empresa"])
        let personal = accounts[0]
        XCTAssertFalse(personal.enabled)
        XCTAssertEqual(personal.networks.map(\.network.rawValue), ["linkedin"])
        XCTAssertEqual(personal.name, "Ana Pérez")
    }

    func testTheCompanyAccountKeepsItsUserAndGetsEveryNetworkOfTheCatalog() throws {
        migrate()
        let company = try XCTUnwrap(ContentAccountStore.find("empresa", catalog: RepositoryDefaults.networks))
        XCTAssertTrue(company.enabled)
        XCTAssertTrue(company.video)
        XCTAssertFalse(company.autoPublish)
        XCTAssertNil(company.voiceId)
        XCTAssertEqual(Set(company.networks.map(\.network)), Set(RepositoryDefaults.networks.networks))
        XCTAssertEqual(company.networks.first?.network.rawValue, "instagram")
        XCTAssertEqual(company.publishingNetworks.map(\.handle), ["@vmsoftware"])
        XCTAssertEqual(company.networksWithoutHandle.count, RepositoryDefaults.networks.networks.count - 1)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: ContentAccountStore.url)) as? [String: Any])
        let list = try XCTUnwrap(raw["cuentas"] as? [[String: Any]])
        XCTAssertTrue(list.allSatisfy { $0["network"] == nil && $0["handle"] == nil })
    }

    func testTheNetworksStepRunsOnlyOnce() throws {
        migrate()
        var accounts = ContentAccountStore.load(catalog: RepositoryDefaults.networks)
        accounts[0].enabled = true
        accounts[1].networks.removeLast()
        try ContentAccountStore.save(accounts)
        let saved = try Data(contentsOf: ContentAccountStore.url)
        migrate()
        XCTAssertEqual(try Data(contentsOf: ContentAccountStore.url), saved)
    }
}
