import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class BrowserTabsRecoveryTests: XCTestCase {
    func testRecoveringARunningBatchAsksTheRunnerToCleanUpItsBrowserTabs() throws {
        let harness = EngineHarness()
        let proposal = Proposal(id: "li:1", action: .apply, target: .url("u"), title: "t", source: "s")
        let batch = Batch(mode: .jobs, items: [BatchItem(proposal)], status: .running)
        harness.stores.batches.upsert(batch)

        harness.controller.recoverInterrupted()

        XCTAssertEqual(harness.runner.cleanedUpRunIds, [batch.id])
    }

    func testABatchThatWasNotRunningIsNeverCleanedUp() throws {
        let harness = EngineHarness()
        let proposal = Proposal(id: "li:2", action: .apply, target: .url("u"), title: "t", source: "s")
        let batch = Batch(mode: .jobs, items: [BatchItem(proposal)], status: .pending)
        harness.stores.batches.upsert(batch)

        harness.controller.recoverInterrupted()

        XCTAssertTrue(harness.runner.cleanedUpRunIds.isEmpty)
    }
}
