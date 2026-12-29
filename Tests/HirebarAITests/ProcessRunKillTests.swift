import Foundation
import XCTest

@testable import HirebarAI

@MainActor
final class ProcessRunKillTests: XCTestCase {
    func makeFile() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        FileManager.default.createFile(atPath: url.path, contents: nil)
        return url
    }

    func testStopEscalatesToKillWhenTheProcessIgnoresTerminate() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "trap '' TERM; sleep 60"]
        let exited = expectation(description: "process exits")
        process.terminationHandler = { _ in exited.fulfill() }
        try process.run()

        let run = ProcessRun(process: process, output: makeFile(), errors: makeFile())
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

        let run = ProcessRun(process: process, output: makeFile(), errors: makeFile())
        run.stop()

        wait(for: [exited], timeout: 5)
        XCTAssertFalse(process.isRunning)
    }

    func testSecondsSinceProgressReflectsTheMostRecentlyWrittenFile() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 60"]
        try process.run()
        defer { process.terminate() }

        let output = makeFile()
        let errors = makeFile()
        let run = ProcessRun(process: process, output: output, errors: errors)
        XCTAssertLessThan(run.secondsSinceProgress, 2)

        try "avanzando".write(to: output, atomically: true, encoding: .utf8)
        XCTAssertLessThan(run.secondsSinceProgress, 2)
    }

    func testLastOutputLineReadsTheLastNonEmptyLine() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 60"]
        try process.run()
        defer { process.terminate() }

        let output = makeFile()
        try "primera línea\nsegunda línea\n".write(to: output, atomically: true, encoding: .utf8)
        let run = ProcessRun(process: process, output: output, errors: makeFile())
        XCTAssertEqual(run.lastOutputLine(), "segunda línea")
    }
}
