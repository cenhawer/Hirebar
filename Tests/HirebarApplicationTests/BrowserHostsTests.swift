import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

final class BrowserHostsTests: XCTestCase {
    struct FakePortals: PortalRepository {
        var byAgent: [AgentKind: [CustomPortal]] = [:]
        func load() -> [CustomPortal] { byAgent.values.flatMap { $0 } }
        func save(_ portals: [CustomPortal]) throws {}
        func active(for agent: AgentKind) -> [CustomPortal] { byAgent[agent] ?? [] }
    }

    static let catalogFile = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Resources/redes.json")

    func testContentModeAllowsTheHostsOfTheAccountsEnabledNetworks() throws {
        let catalog = try NetworkCatalog.decode(Data(contentsOf: Self.catalogFile))
        let account = ContentAccount(id: "cuenta", networks: [NetworkAccount(network: ContentNetwork(rawValue: "linkedin"))])
        let hosts = BrowserHosts.allowed(for: .linkedInPublish, account: account, networks: catalog, portals: FakePortals())
        XCTAssertEqual(hosts, ["www.linkedin.com"])
    }

    func testJobsModeAllowsTheHostsOfTheActivePortals() throws {
        let catalog = try NetworkCatalog.decode(Data(contentsOf: Self.catalogFile))
        let portals = FakePortals(byAgent: [
            .jobs: [CustomPortal(name: "Computrabajo", agent: .jobs, url: "https://www.computrabajo.com/buscar")]
        ])
        let hosts = BrowserHosts.allowed(for: .jobs, account: nil, networks: catalog, portals: portals)
        XCTAssertEqual(hosts, ["www.computrabajo.com"])
    }

    func testSocialModeHasNoKnownHostList() throws {
        let catalog = try NetworkCatalog.decode(Data(contentsOf: Self.catalogFile))
        XCTAssertNil(BrowserHosts.allowed(for: .social, account: nil, networks: catalog, portals: FakePortals()))
    }
}
