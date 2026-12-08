import Foundation
import HirebarApplication
import XCTest

@testable import HirebarStorage

final class EnginePolicyOverrideTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: Paths.workspace, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: Paths.motorOverride)
        try? FileManager.default.removeItem(at: Paths.retentionOverride)
    }

    func testWithoutAnOverrideFileEffectiveFallsBackToTheValuePassedIn() {
        XCTAssertEqual(EnginePolicy.effective(defaults: RepositoryDefaults.motor).schemaVersion, RepositoryDefaults.motor.schemaVersion)
    }

    func testSavingAnEnginePolicyIsSeenByTheNextEffectiveLookup() throws {
        var policy = RepositoryDefaults.motor
        policy.programador.horaResumenDiario = 7
        try EnginePolicy.save(policy)
        XCTAssertEqual(EnginePolicy.effective(defaults: RepositoryDefaults.motor).programador.horaResumenDiario, 7)
    }

    func testSavingAnOutOfRangeHourIsRejected() {
        var policy = RepositoryDefaults.motor
        policy.programador.horaResumenDiario = 30
        XCTAssertThrowsError(try EnginePolicy.save(policy))
    }

    func testWithoutAnOverrideFileRetentionFallsBackToTheValuePassedIn() {
        XCTAssertEqual(
            RetentionPolicy.effective(defaults: RepositoryDefaults.retention).ejecucionesDias, RepositoryDefaults.retention.ejecucionesDias
        )
    }

    func testSavingARetentionPolicyIsSeenByTheNextEffectiveLookup() throws {
        var policy = RepositoryDefaults.retention
        policy.ejecucionesDias = 5
        try RetentionPolicy.save(policy)
        XCTAssertEqual(RetentionPolicy.effective(defaults: RepositoryDefaults.retention).ejecucionesDias, 5)
    }

    func testSavingAnInvalidRetentionPolicyIsRejected() {
        var policy = RepositoryDefaults.retention
        policy.historialConservaBytes = policy.historialMaximoBytes + 1
        XCTAssertThrowsError(try RetentionPolicy.save(policy))
    }
}
