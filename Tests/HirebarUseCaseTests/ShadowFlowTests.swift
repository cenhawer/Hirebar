import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class ShadowFlowTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-sombra-\(UUID().uuidString)")
    var harness: EngineHarness!
    var scheduler: Scheduler!
    var questions: [(String, [[(String, String)]])] = []

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUpWithError() throws {
        try? FileManager.default.removeItem(at: Self.home)
        Paths.ensure()
    }

    func start(at moment: Date) {
        harness = EngineHarness(at: moment)
        harness.anchorOwner()
        questions = []
        harness.controller.questions = { [weak self] text, buttons in self?.questions.append((text, buttons)) }
        scheduler = Scheduler(stores: harness.stores, clock: harness.clock, policy: Controller.repositoryPolicy)
        scheduler.controller = harness.controller
        harness.onlyEnable(.jobs, tasks: [])
    }

    func button(_ data: String) -> ChatMessage {
        ChatMessage(chatId: EngineHarness.ownerId, text: data, replyTo: nil, callbackId: "cb", sender: harness.message(data).sender)
    }

    func comparison(_ id: Int, newOnly: Bool) -> ShadowComparison {
        ShadowComparison(
            hit: ShadowHit(id: "li:\(id)", title: "Backend \(id)", url: "https://www.linkedin.com/jobs/view/\(id)/", portal: "LinkedIn"),
            current: newOnly ? .fail("híbrida o presencial") : .pass, new: newOnly ? .pass(.strong) : .fail(.e2, "pide inglés"))
    }

    func testSC006SevenDaysOfShadowEndWithTheTwentyTwentySummaryAndActivate() throws {
        let installed = EngineHarness.date(day: 3, hour: 10)
        start(at: installed)
        var state = ShadowState(startedAt: installed)
        for index in 1...25 {
            state.record(
                [comparison(index, newOnly: true), comparison(100 + index, newOnly: false)],
                at: installed.addingTimeInterval(Double(index) * 60))
        }
        try harness.stores.shadow.save(state)

        scheduler.start()
        harness.clock.moment = EngineHarness.date(day: 9, hour: 18, minute: 50)
        harness.clock.tick()
        XCTAssertTrue(questions.isEmpty)

        harness.clock.moment = EngineHarness.date(day: 9, hour: 19, minute: 1)
        harness.clock.tick()
        harness.clock.tick()
        XCTAssertEqual(questions.count, 1)
        let (text, buttons) = try XCTUnwrap(questions.first)
        XCTAssertTrue(text.contains("Pasan con las reglas actuales: 25. Con las nuevas: 25."))
        XCTAssertTrue(text.contains("Postulaciones estimadas por semana"))
        XCTAssertTrue(text.contains("Entran con las nuevas (20):"))
        XCTAssertTrue(text.contains("Salen con las nuevas (20):"))
        XCTAssertTrue(text.contains("https://www.linkedin.com/jobs/view/25/"))
        XCTAssertTrue(text.contains("E2: pide inglés"), text)
        XCTAssertFalse(text.contains("https://www.linkedin.com/jobs/view/1/\n"))
        XCTAssertEqual(buttons.map { $0.map(\.1) }, [["sombra:activar"], ["sombra:seguir"]])
        XCTAssertEqual(buttons.map { $0.map(\.0) }, [["Activar"], ["Seguir en sombra"]])
        XCTAssertNotNil(harness.stores.shadow.load()?.summarySentAt)

        harness.controller.handle(button("sombra:activar"))
        XCTAssertEqual(harness.stores.shadow.load()?.mode, .active)
        XCTAssertTrue(harness.replies.last?.contains("solo las reglas nuevas") ?? false)
    }

    func testUS5KeepInShadowStartsAnotherPeriod() throws {
        let installed = EngineHarness.date(day: 3, hour: 10)
        start(at: EngineHarness.date(day: 9, hour: 19, minute: 30))
        var state = ShadowState(startedAt: installed, summarySentAt: installed)
        state.record([comparison(1, newOnly: true)], at: installed)
        try harness.stores.shadow.save(state)
        harness.controller.handle(button("sombra:seguir"))
        let restarted = try XCTUnwrap(harness.stores.shadow.load())
        XCTAssertEqual(restarted.mode, .shadow)
        XCTAssertNil(restarted.summarySentAt)
        XCTAssertTrue(restarted.entries.isEmpty)
        XCTAssertEqual(restarted.startedAt, harness.clock.now())
    }

    func testUS5TheFirstRadarRunStartsTheShadowFileAndCountsDiscardsByRule() async throws {
        start(at: EngineHarness.date(day: 3, hour: 10))
        XCTAssertNil(harness.stores.shadow.load())
        let radar = JobRadar(
            stores: harness.stores, clock: harness.clock, portals: PortalAccess(jobs: [], freelance: [], fetcher: SilentFetcher()),
            policy: Controller.repositoryPolicy)
        let state = radar.shadowState(at: harness.clock.now())
        XCTAssertEqual(state.mode, .shadow)
        XCTAssertEqual(harness.stores.shadow.load()?.startedAt, harness.clock.now())
        var refined = JobRadar.Refined()
        refined.comparisons = [comparison(7, newOnly: true)]
        refined.ruleRejections = [.e3: 2]
        radar.record(refined, titleBlocked: 4)
        XCTAssertEqual(harness.stores.shadow.load()?.entries.map(\.id), ["li:7"])
        let metrics = try String(contentsOf: Paths.workspaceFile("metricas-radar.json"), encoding: .utf8)
        XCTAssertTrue(metrics.contains("\"descarte_E3\" : 2"))
        XCTAssertTrue(metrics.contains("\"descarte_E5\" : 4"))
    }

    func testUS1AgentDiscardsOutsideA2A3A4AreRecordedAsScannerMisses() throws {
        start(at: EngineHarness.date(day: 3, hour: 10))
        let hit = Hit(
            id: "li:1", platform: "LinkedIn", fit: .strong, title: "Backend .NET", url: "https://www.linkedin.com/jobs/view/1/",
            detail: "LinkedIn · Acme · remoto", score: 1)
        let other = Hit(
            id: "li:2", platform: "LinkedIn", fit: .strong, title: "Backend Java", url: "https://www.linkedin.com/jobs/view/2/",
            detail: "LinkedIn · Beta · remoto", score: 1)
        let batch = Batch(mode: .jobs, items: [BatchItem(hit), BatchItem(other)], status: .done)
        harness.stores.batches.upsert(batch)
        func discarded(_ id: String, _ reason: String) -> ActionVerdict {
            .authorized(
                ActionRecord(
                    itemId: id, action: .apply, target: .url("https://www.linkedin.com/jobs/view/\(id.dropFirst(3))/"), outcome: .discarded,
                    reason: reason, at: harness.clock.now()))
        }
        let verification = ExecutionVerification(
            batch: batch.id, unverifiedReason: nil,
            verdicts: [discarded("li:1", "E3: exige 2 días en oficina"), discarded("li:2", "A2: pregunta eliminatoria Kotlin")])
        harness.controller.recordAgentDiscards(batch: batch.id, verification: verification)
        let agent = try String(contentsOf: Paths.workspaceFile("metricas-claude.json"), encoding: .utf8)
        XCTAssertTrue(agent.contains("fallosEscaner"))
        XCTAssertTrue(agent.contains("Backend .NET"))
        XCTAssertFalse(agent.contains("Backend Java"))
        let radar = try String(contentsOf: Paths.workspaceFile("metricas-radar.json"), encoding: .utf8)
        XCTAssertTrue(radar.contains("\"descarte_A2\" : 1"))
        XCTAssertTrue(radar.contains("\"fallos_escaner\" : 1"))
    }
}
