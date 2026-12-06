import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class ClientSignaturePromptTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent(
        "hirebar-signature-\(UUID().uuidString)")
    var controller: Controller!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        try? FileManager.default.removeItem(at: Self.home)
        Paths.ensure()
        controller = Controller.forTests()
    }

    func prompt(_ mode: Mode) -> String {
        let batch = Batch(mode: mode, status: .pending, account: nil)
        return controller.prompts.prompt(for: batch, items: [], owner: "Ana")
    }

    func saveSignature(_ json: String) throws {
        try json.write(to: Profile.url, atomically: true, encoding: .utf8)
    }

    func testWithoutASignatureTheProspectingPromptSaysSo() {
        XCTAssertTrue(prompt(.prospecting).contains("no hay"))
    }

    func testWithASignatureTheProspectingPromptIncludesOnlyFilledFields() throws {
        try saveSignature(#"{"clientSignature": {"name": "Ana", "brand": "", "web": "https://ana.dev", "contact": ""}}"#)
        let text = prompt(.prospecting)
        XCTAssertTrue(text.contains("Nombre: Ana"))
        XCTAssertTrue(text.contains("Web: https://ana.dev"))
        XCTAssertFalse(text.contains("Marca:"))
        XCTAssertFalse(text.contains("Contacto:"))
    }
}
