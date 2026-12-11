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

    func testWithoutAClientSignatureTheProspectingPromptNeverAsksTheAIToWriteOne() {
        let text = prompt(.prospecting)
        XCTAssertFalse(text.contains("Firma para los correos"))
        XCTAssertTrue(text.contains("Gmail la agrega sola al enviarlo"))
        XCTAssertTrue(text.contains("No hay marca ni web configuradas"))
    }

    func testWithAClientSignatureConfiguredTheProspectingPromptTellsTheAIWhichBrandToUseButNeverAsksItToWriteASignature() throws {
        try saveSignature(#"{"clientSignature": {"name": "Pepito", "brand": "Pepito Dev", "web": "https://pepito.dev", "contact": ""}}"#)
        let text = prompt(.prospecting)
        XCTAssertFalse(text.contains("Firma para los correos"))
        XCTAssertTrue(text.contains("Pepito Dev"), "la IA debe saber con qué marca presentarse")
        XCTAssertTrue(text.contains("https://pepito.dev"), "la IA debe saber qué web mencionar en el cuerpo")
        XCTAssertTrue(text.contains("Gmail la agrega sola al enviarlo"))
    }
}
