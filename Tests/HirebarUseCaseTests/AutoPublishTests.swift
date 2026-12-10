import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class AutoPublishTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-auto-\(UUID().uuidString)")
    var account = ContentAccount(
        id: "empresa", networks: ContentFixtures.everyNetwork(), video: true, voiceId: "voz-1", autoPublish: true)
    var harness: EngineHarness!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        try? FileManager.default.removeItem(at: Self.home)
        harness = EngineHarness(chatConfigured: true)
        harness.anchorOwner()
        harness.stores.agents.update(.content) { $0.practice = false }
        harness.media.narration = "Tres errores que te cuestan clientes."
    }

    func prepare() throws {
        try harness.stores.contentAccounts.save([account])
        try ContentFixtures.preparePost(account)
        try ContentFixtures.prepareVideo(account)
        harness.media.voicedVideo = account.finalVideo
    }

    func expectReply(containing text: String) -> XCTestExpectation {
        let arrived = expectation(description: text)
        harness.onReply = { reply in
            if reply.contains(text) { arrived.fulfill() }
        }
        return arrived
    }

    func publishRequest() -> AIRunRequest? {
        harness.runner.requests.last { harness.batchMode(of: $0) == .linkedInPublish }
    }

    func preparedAndPublished() async throws -> (AIRunRequest, [Proposal]) {
        try prepare()
        let started = expectReply(containing: "lo publico ya")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [started], timeout: 2)
        let request = try XCTUnwrap(publishRequest())
        let approved = harness.controller.executionGuard.approvedItems(batch: request.runId).map(\.proposal)
        return (request, approved)
    }

    func testWithPublishOnItsOwnTheNarratedVideoGoesFirstToEveryNetworkWithoutAskingSC001() async throws {
        let (request, approved) = try await preparedAndPublished()
        XCTAssertEqual(approved.count, 4)
        XCTAssertTrue(approved.allSatisfy { $0.id.hasSuffix(".video") })
        XCTAssertEqual(Set(approved.map(\.target)).count, 4)
        XCTAssertTrue(request.prompt.contains("Publicar solo"))
        XCTAssertFalse(harness.replies.contains { $0.contains("¿Lo subo a") })
        XCTAssertEqual(harness.voice.texts.count, 1)
    }

    func testEachPublicationIsAnnouncedWithItsLink() async throws {
        let (request, approved) = try await preparedAndPublished()
        let now = harness.clock.now()
        try ContentFixtures.writeLog(
            approved.map { ContentFixtures.record($0, .done, at: now, url: "https://red.example/\($0.id)") }, batch: request.runId)
        harness.runner.finish(AIRunResult(code: 0, output: "Listo", authFailed: false, restoredFiles: []))
        let notice = try XCTUnwrap(harness.replies.last { $0.contains("Publicado en TikTok") })
        XCTAssertTrue(notice.contains("https://red.example/empresa.tiktok.video"))
        XCTAssertTrue(notice.contains("Publicado en Instagram: https://red.example/empresa.instagram.video"))
        XCTAssertFalse(harness.replies.contains("Listo"))
        XCTAssertTrue(harness.controller.executionGuard.pauses().isEmpty)
    }

    func testAClosedSessionIsUrgentAndTheOtherNetworksStillPublish() async throws {
        let (request, approved) = try await preparedAndPublished()
        let now = harness.clock.now()
        let records = approved.map { proposal in
            proposal.target == .account(network: "tiktok", handle: "@vm")
                ? ContentFixtures.record(proposal, .pending, at: now, reason: "Sesión cerrada en TikTok")
                : ContentFixtures.record(proposal, .done, at: now, url: "https://red.example/\(proposal.id)")
        }
        try ContentFixtures.writeLog(records, batch: request.runId)
        harness.runner.finish(AIRunResult(code: 0, output: "", authFailed: false, restoredFiles: []))
        let notice = try XCTUnwrap(harness.replies.last { $0.contains("Publicado en") })
        XCTAssertTrue(notice.hasPrefix("URGENTE: sesión cerrada en TikTok"))
        XCTAssertTrue(notice.contains("Publicado en YouTube"))
    }

    func testMissingAttachmentsAreReportedWithoutUrgency() {
        let proposal = Proposal(
            id: "empresa.instagram.post", action: .publish, target: .account(network: "instagram", handle: "@empresa"), title: "VM",
            source: "Instagram")
        let lines = PublicationReport.lines(
            for: [ContentFixtures.record(proposal, .pending, at: Date(), reason: "No pude adjuntar las imágenes")],
            catalog: harness.controller.networks)
        XCTAssertEqual(lines, ["No se publicó en Instagram: No pude adjuntar las imágenes"])
    }

    func testWithPublishOnItsOwnOffEverythingWaitsForPublica() async throws {
        account.autoPublish = false
        try prepare()
        let asked = expectReply(containing: "¿Lo subo a")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [asked], timeout: 2)
        XCTAssertNil(publishRequest())
        harness.controller.runScheduled(.linkedInPublish, manual: false, account: account.id)
        XCTAssertNil(publishRequest())
        XCTAssertTrue(harness.replies.contains { $0.contains("solo salen cuando respondes \"publica\"") })
    }

    func testInPracticeNothingIsPublishedAndWhatWouldBeIsRecorded() async throws {
        harness.stores.agents.update(.content) { $0.practice = true }
        try prepare()
        let simulated = expectReply(containing: "Modo práctica:")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [simulated], timeout: 2)
        XCTAssertNil(publishRequest())
        XCTAssertTrue(harness.replies.contains { $0.contains("Habría hecho 4") })
    }

    func testANetworkWithoutHandleIsSkippedWithANotice() async throws {
        account.networks = ContentFixtures.everyNetwork(handles: ["instagram": "@empresa", "linkedin": "vm-software", "youtube": "vm"])
        let (_, approved) = try await preparedAndPublished()
        XCTAssertFalse(approved.contains { $0.id.contains("tiktok") })
        XCTAssertTrue(harness.replies.contains("TikTok no tiene usuario en Ajustes → Contenido; no publiqué ahí."))
    }

    func testTurningItOnIsDetectedAndExplainedPerAccount() {
        var edited = account
        edited.autoPublish = true
        var saved = account
        saved.autoPublish = false
        XCTAssertEqual(AutoPublish.newlyEnabled(saved: [saved], edited: [edited]).map(\.id), ["empresa"])
        XCTAssertEqual(AutoPublish.newlyDisabled(saved: [edited], edited: [saved]).map(\.id), ["empresa"])
        XCTAssertTrue(AutoPublish.newlyEnabled(saved: [edited], edited: [edited]).isEmpty)
        let text = AutoPublish.explanation(for: [edited], networks: harness.controller.networks)
        XCTAssertTrue(text.contains("Instagram, LinkedIn, YouTube, TikTok"))
    }

    func testTheCarouselWaitsAndGoesOutAloneWhenItsTimeComes() async throws {
        let (request, approved) = try await preparedAndPublished()
        XCTAssertTrue(harness.replies.contains { $0.contains("Subo primero el video") })
        let now = harness.clock.now()
        try ContentFixtures.writeLog(
            approved.map { ContentFixtures.record($0, .done, at: now, url: "https://red.example/\($0.id)") }, batch: request.runId)
        harness.runner.finish(AIRunResult(code: 0, output: "Listo", authFailed: false, restoredFiles: []))
        harness.controller.publishDeferredPosts(at: now.addingTimeInterval(60))
        XCTAssertEqual(publishRequest()?.runId, request.runId)
        harness.controller.publishDeferredPosts(at: now.addingTimeInterval(2 * 86_400))
        let later = try XCTUnwrap(publishRequest())
        XCTAssertNotEqual(later.runId, request.runId)
        let posts = harness.controller.executionGuard.approvedItems(batch: later.runId).map(\.proposal)
        XCTAssertEqual(posts.count, 4)
        XCTAssertTrue(posts.allSatisfy { $0.id.hasSuffix(".post") })
    }

    func testTheCarouselNeverLandsAtNight() throws {
        let policy = harness.controller.policy.programador
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Bogota"))
        let afternoon = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 14)))
        XCTAssertEqual(calendar.component(.hour, from: StaggeredPublish.postTime(after: afternoon, policy: policy, calendar: calendar)), 18)
        let evening = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 19)))
        let next = StaggeredPublish.postTime(after: evening, policy: policy, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: next), 12)
        XCTAssertEqual(calendar.component(.day, from: next), 3)
        let lateNight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 0)))
        let sameDay = StaggeredPublish.postTime(after: lateNight, policy: policy, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: sameDay), 12)
        XCTAssertEqual(calendar.component(.day, from: sameDay), 3)
    }

    func testUpdatingThePolicyChangesTheCarouselScheduleWithoutRecreatingTheController() throws {
        try prepare()
        var policy = harness.controller.policy
        policy.programador.carruselSilencioDesde = 0
        policy.programador.carruselSilencioHasta = 24
        policy.programador.carruselHoraAlterna = 9
        harness.controller.updatePolicy(policy)
        harness.controller.publishVideoFirst(account)
        let firstScheduled = try XCTUnwrap(harness.stores.runState.seen(StaggeredPublish.key)[account.id])
        XCTAssertEqual(Calendar.current.component(.hour, from: firstScheduled), 9)

        policy.programador.carruselHoraAlterna = 14
        harness.controller.updatePolicy(policy)
        harness.controller.publishVideoFirst(account)
        let secondScheduled = try XCTUnwrap(harness.stores.runState.seen(StaggeredPublish.key)[account.id])
        XCTAssertEqual(
            Calendar.current.component(.hour, from: secondScheduled), 14,
            "un cambio de horario en Ajustes debe aplicarse de inmediato, sin reiniciar Hirebar")
    }

    func testFinishingOneAccountsBatchDoesNotEraseAnotherAccountsPublishOnlyRestriction() throws {
        let batch = Batch(mode: .linkedInPublish, status: .running, account: "cuenta-b")
        harness.stores.batches.upsert(batch)
        harness.controller.publishOnly["cuenta-a"] = [ContentNetwork(rawValue: "linkedin"): [.video]]
        harness.controller.publishOnly["cuenta-b"] = [ContentNetwork(rawValue: "tiktok"): [.post]]
        harness.controller.finished(
            batch.id, mode: .linkedInPublish, items: [],
            result: AIRunResult(code: 0, output: "Listo", authFailed: false, restoredFiles: []))
        XCTAssertEqual(harness.controller.publishOnly["cuenta-a"], [ContentNetwork(rawValue: "linkedin"): [.video]])
        XCTAssertNil(harness.controller.publishOnly["cuenta-b"])
    }
}
