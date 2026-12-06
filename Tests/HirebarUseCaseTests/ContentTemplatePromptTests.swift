import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class ContentTemplatePromptTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent(
        "hirebar-templates-\(UUID().uuidString)")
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

    func prompt(_ mode: Mode, account: String? = nil) -> String {
        let batch = Batch(mode: mode, status: .pending, account: account)
        return controller.prompts.prompt(for: batch, items: [], owner: "Ana")
    }

    func saveTemplates(_ templates: [ContentTemplate]) throws {
        try ContentTemplateStore.save(templates)
    }

    func testWithNoTemplatesSavedTheProspectingPromptHasNoCatalog() {
        XCTAssertFalse(prompt(.prospecting).contains("Plantillas guardadas"))
    }

    func testWithNoTemplatesSavedTheFollowUpPromptHasNoCatalog() {
        XCTAssertFalse(prompt(.followUp).contains("Plantillas guardadas"))
    }

    func testWithNoTemplatesSavedTheLinkedInDraftPromptHasNoCatalog() {
        XCTAssertFalse(prompt(.linkedInDraft).contains("Plantillas guardadas"))
    }

    func testAnEmailTemplateAppearsInProspectingAndFollowUp() throws {
        let template = ContentTemplate(
            kind: .email, name: "Tech sin contacto", whenToUse: "Primer contacto con una empresa de software",
            skeleton: "Riesgo técnico, cómo lo haría, pregunta")
        try saveTemplates([template])
        for mode in [Mode.prospecting, .followUp] {
            let text = prompt(mode)
            XCTAssertTrue(text.contains("Plantillas guardadas"))
            XCTAssertTrue(text.contains("Tech sin contacto"))
            XCTAssertTrue(text.contains("Primer contacto con una empresa de software"))
            XCTAssertTrue(text.contains("Riesgo técnico, cómo lo haría, pregunta"))
        }
    }

    func testAPostTemplateAppearsInTheLinkedInDraftPromptNotInProspecting() throws {
        let template = ContentTemplate(
            kind: .post, name: "Logro reciente", whenToUse: "Cuando hay un resultado concreto que mostrar",
            skeleton: "Gancho, logro, lección, pregunta")
        try saveTemplates([template])
        let draft = prompt(.linkedInDraft)
        XCTAssertTrue(draft.contains("Plantillas guardadas"))
        XCTAssertTrue(draft.contains("Logro reciente"))
        XCTAssertFalse(prompt(.prospecting).contains("Logro reciente"))
    }

    func testAnEmailTemplateNeverAppearsInTheLinkedInDraftPrompt() throws {
        try saveTemplates([ContentTemplate(kind: .email, name: "Solo correo", whenToUse: "x", skeleton: "y")])
        XCTAssertFalse(prompt(.linkedInDraft).contains("Solo correo"))
    }
}
