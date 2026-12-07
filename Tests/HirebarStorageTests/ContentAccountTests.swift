import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class ContentAccountTests: XCTestCase {
    func testAnAccountFromVersionThreeReadsItsSingleNetworkAndKeepsDefaults() throws {
        let json = #"{"id": "empresa", "network": "instagram", "handle": "@vm", "name": "Mi Empresa"}"#
        let account = try JSONDecoder().decode(ContentAccount.self, from: Data(json.utf8))
        XCTAssertEqual(account.networks, [NetworkAccount(network: ContentNetwork(rawValue: "instagram"), handle: "@vm")])
        XCTAssertEqual(account.name, "Mi Empresa")
        XCTAssertTrue(account.enabled)
        XCTAssertFalse(account.autoPublish)
        XCTAssertNil(account.voiceId)
        XCTAssertEqual(account.palette, PalettePreset.standard.palette)
        XCTAssertEqual(account.title, "Mi Empresa")
    }

    func testNetworksAndUsersChosenInSettingsAreSavedAndOnlyThoseWithAUserPublish() throws {
        let instagram = ContentNetwork(rawValue: "instagram")
        let tiktok = ContentNetwork(rawValue: "tiktok")
        let youtube = ContentNetwork(rawValue: "youtube")
        let account = ContentAccount(
            id: "empresa",
            networks: [
                NetworkAccount(network: instagram, handle: "@vm"), NetworkAccount(network: tiktok, handle: " "),
                NetworkAccount(network: youtube, handle: "@vm", enabled: false),
            ], voiceId: "voz-1", autoPublish: true)
        let data = try JSONEncoder().encode(account)
        let decoded = try JSONDecoder().decode(ContentAccount.self, from: data)
        XCTAssertEqual(decoded, account)
        XCTAssertEqual(decoded.publishingNetworks.map(\.network), [instagram])
        XCTAssertEqual(decoded.networksWithoutHandle.map(\.network), [tiktok])
        let stored = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(stored["network"])
        XCTAssertNil(stored["handle"])
    }

    func testANewInstallationStartsWithTheCompanyAccountOnEveryNetworkOfTheCatalog() {
        let account = RepositoryDefaults.networks.defaultAccount(named: "")
        XCTAssertEqual(account.id, RepositoryDefaults.networks.cuentaPorDefecto)
        XCTAssertEqual(account.networks.map(\.network), RepositoryDefaults.networks.networks)
        XCTAssertFalse(account.autoPublish)
        XCTAssertTrue(account.publishingNetworks.isEmpty)
    }

    func testSlug() {
        XCTAssertEqual(ContentAccountStore.slug("Andrés Peña"), "andres-pena")
        XCTAssertEqual(ContentAccountStore.slug("  Empresa  "), "empresa")
    }

    func testRunsOnChosenDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Bogota")!
        let tuesday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 9))!
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 9))!
        let account = ContentAccount(id: "personal", days: ["mar", "jue"])
        XCTAssertTrue(account.runs(on: tuesday, calendar: calendar))
        XCTAssertFalse(account.runs(on: wednesday, calendar: calendar))
    }
}
