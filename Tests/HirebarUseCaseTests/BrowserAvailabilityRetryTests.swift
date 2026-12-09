import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class BrowserAvailabilityRetryTests: XCTestCase {
    var home: URL!
    var runner: TestAIRunner!
    var clock: TestClock!
    var controller: Controller!
    var replies: [String] = []

    override func setUp() async throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-browser-\(UUID().uuidString)")
        setenv("HIREBAR_HOME", home.path, 1)
        runner = TestAIRunner()
        clock = TestClock()
        controller = Controller.forTests(clock: clock, aiRunner: runner)
        replies = []
        controller.replies = { [weak self] text in self?.replies.append(text) }
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: home)
    }

    func testWhenChromeIsUnavailableTheBatchRetriesAutomaticallyAfterTheConfiguredDelay() throws {
        controller.runScheduled(.weeklyReport, manual: true)
        let batchId = try XCTUnwrap(runner.requests.first).runId
        runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertTrue(controller.isIdle)
        XCTAssertEqual(controller.stores.batches.find(id: batchId)?.status, .pending)
        XCTAssertTrue(replies.contains { $0.contains("intento 1 de 3") })
        clock.advance(by: controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(runner.requests.count, 2)
        XCTAssertEqual(runner.requests.last?.runId, batchId)
    }

    func testAfterTheMaxRetriesItGivesUpAndAsksThePersonToCheckChrome() throws {
        controller.runScheduled(.weeklyReport, manual: true)
        let maxAttempts = controller.policy.corridas.reintentosNavegador
        for _ in 0..<maxAttempts {
            runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
            clock.advance(by: controller.policy.corridas.browserRetryDelay)
        }
        XCTAssertEqual(runner.requests.count, maxAttempts + 1)
        runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertTrue(replies.contains { $0.contains("Dejé de reintentar") })
        clock.advance(by: controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(runner.requests.count, maxAttempts + 1)
        XCTAssertTrue(controller.isIdle)
    }

    func testTheRetryCounterResetsAfterASuccessfulRun() throws {
        controller.runScheduled(.weeklyReport, manual: true)
        let batchId = try XCTUnwrap(runner.requests.first).runId
        runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertNotNil(controller.browserRetries[batchId])
        clock.advance(by: controller.policy.corridas.browserRetryDelay)
        runner.finish(AIRunResult(code: 0, output: "Informe listo", authFailed: false, restoredFiles: []))
        XCTAssertNil(controller.browserRetries[batchId])
    }
}
