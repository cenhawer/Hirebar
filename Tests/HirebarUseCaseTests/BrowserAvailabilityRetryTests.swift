import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class BrowserAvailabilityRetryTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-browser-\(UUID().uuidString)")
    var harness: EngineHarness!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        try? FileManager.default.removeItem(at: Self.home)
        harness = EngineHarness()
        harness.anchorOwner()
    }

    func testWhenChromeIsUnavailableTheBatchRetriesAutomaticallyAfterTheConfiguredDelay() throws {
        harness.controller.runScheduled(.weeklyReport, manual: true)
        let batchId = try XCTUnwrap(harness.runner.requests.first).runId
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertTrue(harness.controller.isIdle)
        XCTAssertEqual(harness.stores.batches.find(id: batchId)?.status, .pending)
        XCTAssertTrue(harness.replies.contains { $0.contains("intento 1 de 3") })
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(harness.runner.requests.count, 2)
        XCTAssertEqual(harness.runner.requests.last?.runId, batchId)
    }

    func testAfterTheMaxRetriesItGivesUpAndAsksThePersonToCheckChrome() throws {
        harness.controller.runScheduled(.weeklyReport, manual: true)
        let maxAttempts = harness.controller.policy.corridas.reintentosNavegador
        for _ in 0..<maxAttempts {
            harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
            harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        }
        XCTAssertEqual(harness.runner.requests.count, maxAttempts + 1)
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertTrue(harness.replies.contains { $0.contains("Dejé de reintentar") })
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(harness.runner.requests.count, maxAttempts + 1)
        XCTAssertTrue(harness.controller.isIdle)
    }

    func testTheRetryCounterResetsAfterASuccessfulRun() throws {
        harness.controller.runScheduled(.weeklyReport, manual: true)
        let batchId = try XCTUnwrap(harness.runner.requests.first).runId
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertNotNil(harness.controller.browserRetries[batchId])
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        harness.runner.finish(AIRunResult(code: 0, output: "Informe listo", authFailed: false, restoredFiles: []))
        XCTAssertNil(harness.controller.browserRetries[batchId])
    }

    func approveJobsBatch() -> String {
        harness.stores.agents.update(.jobs) { $0.practice = false }
        let proposal = Proposal(
            id: "li:9", action: .apply, target: .url("https://linkedin.com/jobs/view/9"), title: "Backend", source: "LinkedIn")
        let batch = Batch(mode: .jobs, items: [BatchItem(proposal)], status: .pending)
        harness.stores.batches.upsert(batch)
        harness.controller.handle(harness.message("si"))
        return batch.id
    }

    func testApprovedItemsSurviveARetryAfterChromeFails() throws {
        let batchId = approveJobsBatch()
        XCTAssertFalse(harness.controller.executionGuard.approvedItems(batch: batchId).isEmpty)
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertFalse(
            harness.controller.executionGuard.approvedItems(batch: batchId).isEmpty,
            "lo aprobado no debe borrarse mientras el lote sigue esperando su reintento")
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(harness.runner.requests.count, 2)
        XCTAssertFalse(
            harness.controller.executionGuard.approvedItems(batch: batchId).isEmpty,
            "el reintento debe seguir viendo la lista aprobada")
    }

    func testDiscardingDuringTheRetryWaitCancelsIt() throws {
        let batchId = approveJobsBatch()
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertEqual(harness.stores.batches.find(id: batchId)?.status, .pending)
        harness.controller.handle(harness.message("no"))
        XCTAssertEqual(harness.stores.batches.find(id: batchId)?.status, .discarded)
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(harness.runner.requests.count, 1, "descartar durante la espera no debe dejar que el lote se ejecute de todos modos")
    }

    func testApprovingWhileTheAutomaticRetryIsActuallyRunningDoesNotQueueItTwice() throws {
        let batchId = approveJobsBatch()
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(harness.runner.requests.count, 2, "el reintento automático ya debe estar corriendo")
        XCTAssertEqual(
            harness.stores.batches.find(id: batchId)?.status, .running,
            "mientras el reintento corre de verdad, el lote ya no debe verse como pendiente")
        harness.controller.handle(harness.message("si"))
        harness.runner.finish(AIRunResult(code: 0, output: "Listo", authFailed: false, restoredFiles: []))
        XCTAssertEqual(
            harness.runner.requests.count, 2,
            "responder \"si\" mientras el reintento automático corre no debe encolar una segunda ejecución del mismo lote")
    }

    func testAManualRetryWhileWaitingSurvivesTheStaleAutomaticTimer() throws {
        let batchId = approveJobsBatch()
        harness.runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertEqual(harness.stores.batches.find(id: batchId)?.status, .pending)
        harness.controller.handle(harness.message("si"))
        XCTAssertEqual(harness.stores.batches.find(id: batchId)?.status, .running)
        harness.clock.advance(by: harness.controller.policy.corridas.browserRetryDelay)
        XCTAssertFalse(
            harness.controller.executionGuard.approvedItems(batch: batchId).isEmpty,
            "el reintento manual en curso no debe perder lo aprobado cuando vence el timer automático del intento anterior")
    }
}
