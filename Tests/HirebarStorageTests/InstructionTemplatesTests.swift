import Foundation
import HirebarApplication
import XCTest

@testable import HirebarStorage

final class InstructionTemplatesTests: XCTestCase {
    static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-templates-\(UUID().uuidString)")
    static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures/instrucciones")
    let names = ["instrucciones-contenido.md", "instrucciones-contenido-publicar.md"]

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

    func bundled(_ name: String) throws -> Data {
        try Data(contentsOf: RepositoryDefaults.resources.appendingPathComponent("inicial/\(name)"))
    }

    func testAnUneditedCopyOfThePreviousRulesIsReplacedByTheNewOnes() throws {
        for name in names {
            try FileManager.default.copyItem(
                at: Self.fixtures.appendingPathComponent(name), to: Paths.workspace.appendingPathComponent(name))
        }
        Paths.installTemplates(from: RepositoryDefaults.resources)
        for name in names {
            XCTAssertEqual(try Data(contentsOf: Paths.workspace.appendingPathComponent(name)), try bundled(name), name)
        }
    }

    func testRulesThePersonEditedAreKept() throws {
        for name in names {
            var edited = try Data(contentsOf: Self.fixtures.appendingPathComponent(name))
            edited.append(Data("\n- Mi regla propia.\n".utf8))
            try edited.write(to: Paths.workspace.appendingPathComponent(name))
        }
        Paths.installTemplates(from: RepositoryDefaults.resources)
        for name in names {
            let kept = try String(contentsOf: Paths.workspace.appendingPathComponent(name), encoding: .utf8)
            XCTAssertTrue(kept.hasSuffix("- Mi regla propia.\n"), name)
        }
    }
}
