import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class VoicedVideoTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-voiced-\(UUID().uuidString)")
    var account = ContentAccount(
        id: "empresa", networks: [NetworkAccount(network: ContentNetwork(rawValue: "tiktok"), handle: "@vm")], video: true,
        voiceId: "voz-1")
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
        harness.media.narration = "Tres errores que te cuestan clientes."
    }

    func save() throws {
        try harness.stores.contentAccounts.save([account])
    }

    func expectReply(containing text: String) -> XCTestExpectation {
        let arrived = expectation(description: text)
        harness.onReply = { reply in
            if reply.contains(text) { arrived.fulfill() }
        }
        return arrived
    }

    func testTheScriptIsNarratedWithTheClonedVoiceThroughTheSameVoiceNoteRendering() async throws {
        try save()
        let video = Self.home.appendingPathComponent("reel.mp4")
        harness.media.voicedVideo = video
        let asked = expectReply(containing: "¿Lo subo a")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [asked], timeout: 2)
        XCTAssertEqual(harness.voice.texts, ["Tres errores que te cuestan clientes."])
        XCTAssertEqual(harness.media.recordings, [account.synthesizedVoice])
        XCTAssertTrue(FileManager.default.fileExists(atPath: account.synthesizedVoice.path))
        XCTAssertEqual(harness.chat.videos, [video])
        XCTAssertTrue(harness.media.previews.isEmpty)
        XCTAssertNil(harness.runState.waitingVoiceAccount())
    }

    func testWhenElevenLabsFailsThePreviewAndScriptArriveWithTheReason() async throws {
        try save()
        harness.voice.synthesisFailure = .quotaExceeded
        let script = expectReply(containing: "El video se sube cuando me mandes tu voz")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [script], timeout: 2)
        XCTAssertTrue(harness.replies.contains { $0.contains("No pude narrar el video con tu voz") && $0.contains("créditos") })
        XCTAssertTrue(harness.replies.contains { $0.hasPrefix("Guion para grabar") })
        XCTAssertEqual(harness.media.previews, [account.id])
        XCTAssertTrue(harness.media.recordings.isEmpty)
        XCTAssertEqual(harness.runState.waitingVoiceAccount(), account.id)
    }

    func testAFailedNarrationPublishesNothingEvenWithAutoPublish() async throws {
        account.autoPublish = true
        try save()
        harness.voice.synthesisFailure = .unavailable
        let script = expectReply(containing: "El video se sube cuando me mandes tu voz")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [script], timeout: 2)
        XCTAssertFalse(harness.runner.requests.contains { harness.batchMode(of: $0) == .linkedInPublish })
        XCTAssertTrue(harness.controller.executionGuard.pauses().isEmpty)
    }

    func testAFailedRenderWithTheClonedVoiceAlsoFallsBackToTheVoiceNote() async throws {
        try save()
        let script = expectReply(containing: "El video se sube cuando me mandes tu voz")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [script], timeout: 2)
        XCTAssertEqual(harness.media.recordings, [account.synthesizedVoice])
        XCTAssertEqual(harness.media.previews, [account.id])
    }

    func testWithoutAClonedVoiceEverythingWorksAsBefore() async throws {
        account.voiceId = nil
        try save()
        let script = expectReply(containing: "El video se sube cuando me mandes tu voz")
        harness.controller.sendSlides(account.id)
        await fulfillment(of: [script], timeout: 2)
        XCTAssertTrue(harness.voice.texts.isEmpty)
        XCTAssertFalse(harness.replies.contains { $0.contains("No pude narrar") })
        XCTAssertEqual(harness.media.previews, [account.id])
    }
}
