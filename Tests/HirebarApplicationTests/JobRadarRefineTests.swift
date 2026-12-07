import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

private struct ScriptedFetcher: WebPageFetcher {
    let pages: [String: String]
    func data(_ url: URL) async -> Data? { pages[url.absoluteString].map { Data($0.utf8) } }
    func pause(_ seconds: Double) async {}
}

private struct DescribedJobSource: JobSource {
    let id = "test"
    let name = "Portal de prueba"
    let hitPrefix = "d"
    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult { SourceResult() }
}

@MainActor
final class JobRadarRefineTests: XCTestCase {
    let profile: JobProfile = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/perfil-busqueda.json")
        guard let data = try? Data(contentsOf: url), let profile = try? SearchProfile.decode(data, over: nil) else {
            fatalError("Resources/perfil-busqueda.json no se pudo leer")
        }
        return profile.jobs
    }()

    func hit(_ id: Int, facts: OfferFacts = OfferFacts()) -> Hit {
        Hit(
            id: "d:\(id)", platform: "Portal de prueba", fit: .strong, title: "Desarrollador Backend",
            url: "https://portal.test/vacante/\(id)", detail: "Portal", score: id, facts: facts)
    }

    func refine(_ hits: [Hit], pages: [String: String]) async -> (kept: [Hit], examined: [Hit]) {
        let portals = PortalAccess(jobs: [DescribedJobSource()], freelance: [], fetcher: ScriptedFetcher(pages: pages))
        let refined = await JobRadar.refine(hits, profile: profile, portals: portals, reviewed: 40)
        return (refined.kept, refined.examined)
    }

    func testListingRuleDiscardsAnOverAgedOfferWithoutFetchingTheDescription() async {
        let stale = hit(1, facts: OfferFacts(ageMinutes: 30 * 1440))
        let refined = await refine([stale], pages: ["https://portal.test/vacante/1": "no debería leerse"])
        XCTAssertTrue(refined.kept.isEmpty)
    }

    func testListingRuleDiscardsALowSalaryOfferWithoutFetchingTheDescription() async {
        let lowPay = hit(2, facts: OfferFacts(salary: "$ 2.000.000"))
        let refined = await refine([lowPay], pages: ["https://portal.test/vacante/2": "no debería leerse"])
        XCTAssertTrue(refined.kept.isEmpty)
    }

    func testDescriptionRuleKeepsAnOfferThatPassesEveryRule() async {
        let offer = hit(3, facts: OfferFacts(location: "Colombia", portalRemote: true))
        let body = "Backend con Node.js y NestJS para el equipo de pagos. Trabajo 100 % remoto desde Colombia."
        let refined = await refine([offer], pages: ["https://portal.test/vacante/3": body])
        XCTAssertEqual(refined.kept.map(\.id), ["d:3"])
    }

    func testDescriptionRuleDiscardsAHybridOfferEvenIfTheListingLooksFine() async {
        let hybrid = hit(4, facts: OfferFacts(location: "Colombia", portalRemote: true))
        let body = "Backend con Node.js y NestJS desde Colombia. Modalidad híbrida, 2 días en oficina."
        let refined = await refine([hybrid], pages: ["https://portal.test/vacante/4": body])
        XCTAssertTrue(refined.kept.isEmpty)
    }

    func testAlreadyDescribedOffersAreEvaluatedWithoutAnExtraFetch() async {
        let described = hit(
            5, facts: OfferFacts(location: "Colombia", portalRemote: true, description: "Modalidad híbrida, 2 días en oficina."))
        let refined = await refine([described], pages: [:])
        XCTAssertTrue(refined.kept.isEmpty)
    }
}
