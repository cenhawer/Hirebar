import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class BrowserAvailabilityRetryTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-browser-\(UUID().uuidString)")
    var runner: TestAIRunner!
    var clock: TestClock!
    var controller: Controller!
    var replies: [String] = []

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        runner = TestAIRunner()
        clock = TestClock()
        controller = Controller.forTests(clock: clock, aiRunner: runner)
        replies = []
        controller.replies = { [weak self] text in self?.replies.append(text) }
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
        for _ in 0..<2 {
            runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
            clock.advance(by: controller.policy.corridas.browserRetryDelay)
        }
        XCTAssertEqual(runner.requests.count, 3)
        runner.finish(AIRunResult(code: 0, output: "HIREBAR_BROWSER_UNAVAILABLE\nnada", authFailed: false, restoredFiles: []))
        XCTAssertTrue(replies.contains { $0.contains("Dejé de reintentar") })
        clock.advance(by: controller.policy.corridas.browserRetryDelay)
        XCTAssertEqual(runner.requests.count, 3)
        XCTAssertTrue(controller.isIdle)
    }
}
