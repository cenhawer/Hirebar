import Foundation
import XCTest

@testable import HirebarAI

@MainActor
final class ProcessRunKillTests: XCTestCase {
    func testStopEscalatesToKillWhenTheProcessIgnoresTerminate() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "trap '' TERM; sleep 60"]
        let exited = expectation(description: "process exits")
        process.terminationHandler = { _ in exited.fulfill() }
        try process.run()

        let run = ProcessRun(process: process, runId: "test")
        run.stop()

        wait(for: [exited], timeout: 15)
        XCTAssertFalse(process.isRunning)
    }

    func testStopTerminatesACooperativeProcessWithoutWaitingForTheKillTimer() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 60"]
        let exited = expectation(description: "process exits")
        process.terminationHandler = { _ in exited.fulfill() }
        try process.run()

        let run = ProcessRun(process: process, runId: "test")
        run.stop()

        wait(for: [exited], timeout: 5)
        XCTAssertFalse(process.isRunning)
    }
}
