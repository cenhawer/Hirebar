import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

struct FakeListingSource: ListingSource {
    let id: String
    let name: String
    let hits: [Hit]

    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        SourceResult(hits: hits.filter { !skip.contains($0.id) })
    }
}

struct FakeListingSourceWithBackup: ListingSource {
    let id: String
    let name: String
    let hits: [Hit]
    let backup: [Hit]
    let announcesBackup = true

    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        SourceResult(hits: hits.filter { !skip.contains($0.id) }, backup: backup.filter { !skip.contains($0.id) })
    }
}

struct FakeJobSource: JobSource {
    let id = "fake-empleo"
    let name = "Portal de prueba"
    let hitPrefix = "fake"
    let hits: [Hit]

    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        SourceResult(hits: hits.filter { !skip.contains($0.id) })
    }

    func descriptionCheck(for hit: Hit) -> DescriptionCheck { .skip }
}

struct FakeReadJobSource: JobSource {
    let id = "fake-read-empleo"
    let name = "Portal de prueba con descripción"
    let hitPrefix = "faker"
    let hits: [Hit]

    func search(skip: Set<String>, profile: SearchProfile) async -> SourceResult {
        SourceResult(hits: hits.filter { !skip.contains($0.id) })
    }
}

struct FixedTextFetcher: WebPageFetcher {
    let text: String
    func data(_ url: URL) async -> Data? { Data(text.utf8) }
    func pause(_ seconds: Double) async {}
}

struct SilentFetcher: WebPageFetcher {
    func data(_ url: URL) async -> Data? { nil }
    func pause(_ seconds: Double) async {}
}

struct KeyedTextFetcher: WebPageFetcher {
    let texts: [String: String]
    func data(_ url: URL) async -> Data? {
        guard let text = texts.first(where: { url.absoluteString.contains($0.key) })?.value else { return nil }
        return Data(text.utf8)
    }
    func pause(_ seconds: Double) async {}
}

@MainActor
final class RadarTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-radar-\(UUID().uuidString)")
    var harness: EngineHarness!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        harness = EngineHarness()
        harness.stores.agents.update(.freelance) {
            $0.enabled = true
            $0.autoApprove = false
        }
        harness.stores.agents.update(.jobs) {
            $0.enabled = true
            $0.autoApprove = false
        }
    }

    func hit(_ id: String, platform: String, fit: Fit = .strong) -> Hit {
        Hit(id: id, platform: platform, fit: fit, title: "App \(id)", url: "https://example.com/\(id)", detail: "remoto", score: 10)
    }

    func portals(freelance: [ListingSource] = [], jobs: [JobSource] = []) -> PortalAccess {
        PortalAccess(jobs: jobs, freelance: freelance, fetcher: SilentFetcher())
    }

    func pendingList(_ mode: Mode) -> Batch? {
        harness.stores.batches.load().last { $0.mode == mode && $0.status == .pending }
    }

    func waitForResult(of radar: Radar) async {
        let finished = expectation(description: "radar")
        radar.onStatusChange = { status in
            if status != "buscando…" { finished.fulfill() }
        }
        radar.checkNow()
        await fulfillment(of: [finished], timeout: 2)
    }

    func testFreelanceFindingsBecomeAPendingListAndAreRemembered() async throws {
        let source = FakeListingSource(id: "fake-freelance", name: "Portal", hits: [hit("p1", platform: "Portal")])
        let radar = FreelanceRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(freelance: [source]), policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        await waitForResult(of: radar)
        let batch = try XCTUnwrap(pendingList(.freelance))
        XCTAssertEqual(batch.items.map(\.id), ["p1"])
        XCTAssertNotNil(harness.runState.seen("radar.seen")["p1"])
    }

    func testFreelanceBackupFillsTheListWhenThereAreNotEnoughMainHits() async throws {
        let source = FakeListingSourceWithBackup(
            id: "fake-freelance", name: "Portal", hits: [hit("p1", platform: "Portal")],
            backup: [hit("p2", platform: "Portal", fit: .stretch)])
        let radar = FreelanceRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(freelance: [source]), policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        await waitForResult(of: radar)
        let batch = try XCTUnwrap(pendingList(.freelance))
        XCTAssertEqual(Set(batch.items.map(\.id)), ["p1", "p2"])
    }

    func testFreelanceBackupIsIgnoredWhenTheSourceDoesNotAnnounceIt() async throws {
        let source = FakeListingSource(id: "fake-freelance", name: "Portal", hits: [hit("p1", platform: "Portal")])
        XCTAssertFalse(source.announcesBackup)
        let radar = FreelanceRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(freelance: [source]), policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        await waitForResult(of: radar)
        let batch = try XCTUnwrap(pendingList(.freelance))
        XCTAssertEqual(batch.items.map(\.id), ["p1"])
    }

    func testAlreadySeenProjectsAreNotAnnouncedAgain() async {
        harness.runState.saveSeen(["p1": harness.clock.now()], key: "radar.seen")
        let before = harness.stores.batches.load().count
        let source = FakeListingSource(id: "fake-freelance", name: "Portal", hits: [hit("p1", platform: "Portal")])
        let radar = FreelanceRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(freelance: [source]), policy: Controller.repositoryPolicy)
        await waitForResult(of: radar)
        XCTAssertTrue(radar.status.hasSuffix("nada nuevo"))
        XCTAssertEqual(harness.stores.batches.load().count, before)
    }

    func testFreelanceProjectsBeyondThePlatformQuotaAreNotedInsteadOfVanishing() async throws {
        try Quotas.save(["fake-freelance": PlatformQuota(restantes: 1, total: 5, renueva: "2099-01-01")])
        let source = FakeListingSource(
            id: "fake-freelance", name: "Portal", hits: [hit("p1", platform: "Portal"), hit("p2", platform: "Portal")])
        let radar = FreelanceRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(freelance: [source]), policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        await waitForResult(of: radar)
        let batch = try XCTUnwrap(pendingList(.freelance))
        XCTAssertEqual(batch.items.map(\.id), ["p1"])
        let reason = try XCTUnwrap(batch.statusReason)
        XCTAssertTrue(reason.contains("Portal"))
    }

    func testJobFindingsPreferStrongFitsOverStretchOnes() async throws {
        let source = FakeJobSource(hits: [
            hit("fake:1", platform: "Portal de prueba"), hit("fake:2", platform: "Portal de prueba", fit: .stretch),
        ])
        let radar = JobRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(jobs: [source]), policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        try harness.stores.shadow.save(ShadowState(mode: .active, startedAt: harness.clock.now()))
        await waitForResult(of: radar)
        let batch = try XCTUnwrap(pendingList(.jobs))
        XCTAssertEqual(batch.items.map(\.id), ["fake:1"])
    }

    func testRejectedVacancyNeverReachesScoring() async throws {
        let rejectableHit = Hit(
            id: "faker:1", platform: "Portal de prueba con descripción", fit: .strong, title: "App faker:1",
            url: "https://example.com/faker:1", detail: "remoto", score: 10)
        let source = FakeReadJobSource(hits: [rejectableHit])
        let rejectableText = "Desarrollador .NET con 7 años de experiencia, 100% remoto."
        let portals = PortalAccess(jobs: [source], freelance: [], fetcher: FixedTextFetcher(text: rejectableText))
        let radar = JobRadar(stores: harness.stores, clock: harness.clock, portals: portals, policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        try harness.stores.shadow.save(ShadowState(mode: .active, startedAt: harness.clock.now()))
        await waitForResult(of: radar)
        let itemIds = pendingList(.jobs)?.items.map(\.id) ?? []
        XCTAssertFalse(itemIds.contains("faker:1"))
    }

    func testAmbiguousTitlesAreDecidedByDescriptionNotJustTitle() async throws {
        let semiSenior = Hit(
            id: "faker:1", platform: "Portal de prueba con descripción", fit: .strong, title: "Desarrollador Semi Senior",
            url: "https://example.com/1", detail: "", score: 10)
        let web = Hit(
            id: "faker:2", platform: "Portal de prueba con descripción", fit: .strong, title: "Desarrollador Web",
            url: "https://example.com/2", detail: "", score: 10)
        let source = FakeReadJobSource(hits: [semiSenior, web])
        let fetcher = KeyedTextFetcher(texts: [
            "/1": "Buscamos desarrollador con experiencia en NestJS y TypeScript, 100% remoto desde Colombia.",
            "/2": "Buscamos desarrollador en Go y PHP, con WordPress para mantenimiento, 100% remoto desde Colombia.",
        ])
        let portals = PortalAccess(jobs: [source], freelance: [], fetcher: fetcher)
        let radar = JobRadar(stores: harness.stores, clock: harness.clock, portals: portals, policy: Controller.repositoryPolicy)
        radar.controller = harness.controller
        try harness.stores.shadow.save(ShadowState(mode: .active, startedAt: harness.clock.now()))
        await waitForResult(of: radar)
        let itemIds = pendingList(.jobs)?.items.map(\.id) ?? []
        XCTAssertEqual(itemIds, ["faker:1"])
    }

    func testOnlyUpToTheConfiguredCapOfDescriptionsAreReadPerRun() async {
        let hits = (0..<60).map { hit("fake:\($0)", platform: "Portal de prueba") }
            .enumerated().map { index, hit in
                Hit(
                    id: hit.id, platform: hit.platform, fit: hit.fit, title: hit.title, url: hit.url, detail: hit.detail,
                    score: index)
            }
        let source = FakeJobSource(hits: hits)
        let profile = harness.stores.profile.effectiveSearch().jobs
        let refined = await JobRadar.refine(hits, profile: profile, portals: portals(jobs: [source]), reviewed: 40)
        XCTAssertEqual(refined.examined.count, 40)
        let examinedIds: [String] = refined.examined.map { $0.id }
        XCTAssertEqual(examinedIds, hits.prefix(40).map { $0.id })
    }

    func testATurnedOffRadarDoesNotSearch() {
        harness.stores.agents.update(.jobs) { $0.enabled = false }
        let radar = JobRadar(
            stores: harness.stores, clock: harness.clock, portals: portals(jobs: [FakeJobSource(hits: [])]),
            policy: Controller.repositoryPolicy)
        radar.checkNow()
        XCTAssertEqual(radar.status, "apagado")
    }
}
