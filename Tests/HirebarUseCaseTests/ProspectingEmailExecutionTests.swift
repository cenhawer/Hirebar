import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class ProspectingEmailExecutionTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-email-exec-\(UUID().uuidString)")
    var controller: Controller!
    var email: TestEmailSender!
    var replies: [String] = []

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        try? FileManager.default.removeItem(at: Self.home)
        Paths.ensure()
        email = TestEmailSender()
        controller = Controller.forTests(email: email)
        replies = []
        controller.replies = { [weak self] text in self?.replies.append(text) }
    }

    func proposal(id: String, to address: String) -> Proposal {
        Proposal(
            id: id, action: .sendEmail, target: .email(address), title: "Propuesta", source: "prospección", text: "Hola, te escribo...")
    }

    func approve(_ proposals: [Proposal], batch: Batch) throws {
        controller.stores.batches.upsert(batch)
        _ = try controller.executionGuard.approve(
            proposals, batch: batch.id, approvedBy: .person, agent: ExecutionApprovals.agent(of: .prospectingSend), dailyLimit: nil)
    }

    func testSendingAllApprovedEmailsMarksTheBatchAsDoneAndReportsHowMany() async throws {
        let batch = Batch(mode: .prospectingSend, items: [], status: .running)
        try approve([proposal(id: "p1", to: "cliente1@example.com")], batch: batch)
        await controller.sendEmailBatch(batchId: batch.id)
        XCTAssertEqual(email.sent.map(\.to), ["cliente1@example.com"])
        XCTAssertEqual(controller.stores.batches.find(id: batch.id)?.status, .done)
        XCTAssertEqual(replies.last, "Envié 1 correo(s) desde tu Gmail.")
    }

    func testARejectedSendMarksTheBatchAsFailedAndSaysSo() async throws {
        email.result = .rejected("bounce")
        let batch = Batch(mode: .prospectingSend, items: [], status: .running)
        try approve([proposal(id: "p1", to: "cliente1@example.com")], batch: batch)
        await controller.sendEmailBatch(batchId: batch.id)
        XCTAssertEqual(controller.stores.batches.find(id: batch.id)?.status, .failed)
        XCTAssertTrue(replies.last?.contains("No pude enviar") ?? false)
    }

    func testANotConnectedGmailIsRecordedInTheActionLogWithItsReason() async throws {
        email.result = .notConnected
        let batch = Batch(mode: .prospectingSend, items: [], status: .running)
        try approve([proposal(id: "p1", to: "cliente1@example.com")], batch: batch)
        await controller.sendEmailBatch(batchId: batch.id)
        guard case .found(let log) = FileExecutionStateStore.standard.actionLog(batch: batch.id) else {
            return XCTFail("esperaba un registro de acciones")
        }
        XCTAssertEqual(log.actions.first?.outcome, .discarded)
        XCTAssertEqual(log.actions.first?.reason, "gmail-no-conectado")
    }

    func testAClientSignatureConfiguredInTheProfileDoesNotChangeHowTheProspectingEmailIsSent() async throws {
        try #"{"clientSignature": {"name": "Ana", "brand": "", "web": "", "contact": "ana@ana.dev"}}"#.write(
            to: Profile.url, atomically: true, encoding: .utf8)
        let batch = Batch(mode: .prospectingSend, items: [], status: .running)
        try approve([proposal(id: "p1", to: "cliente1@example.com")], batch: batch)
        await controller.sendEmailBatch(batchId: batch.id)
        XCTAssertEqual(email.sent.first?.to, "cliente1@example.com")
        XCTAssertEqual(email.sent.first?.body, "Hola, te escribo...")
        XCTAssertEqual(controller.stores.batches.find(id: batch.id)?.status, .done)
    }
}
