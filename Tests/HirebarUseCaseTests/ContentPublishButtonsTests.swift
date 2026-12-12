import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class ContentPublishButtonsTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-botones-\(UUID().uuidString)")
    var account = ContentAccount(id: "empresa", networks: ContentFixtures.everyNetwork(), autoPublish: false)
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
    }

    func prepare() throws {
        try harness.stores.contentAccounts.save([account])
        try ContentFixtures.preparePost(account)
    }

    func publishRequest() -> AIRunRequest? {
        harness.runner.requests.last { harness.batchMode(of: $0) == .linkedInPublish }
    }

    func testAskingToPublishBringsApproveAndSkipButtons() throws {
        try prepare()
        harness.controller.sendSlides(account.id)
        let asked = try XCTUnwrap(harness.askedButtons.last)
        XCTAssertTrue(asked.text.contains("¿Lo subo a"))
        XCTAssertEqual(asked.buttons.count, 1)
        XCTAssertEqual(asked.buttons.first?.map(\.1), ["publicasi:\(account.id)", "publicano:\(account.id)"])
    }

    func testTappingApproveButtonPublishesTheAccount() throws {
        try prepare()
        harness.controller.sendSlides(account.id)
        harness.controller.handle(harness.buttonMessage("publicasi:\(account.id)"))
        XCTAssertNotNil(publishRequest())
    }

    func testTappingSkipButtonDiscardsTheDraft() throws {
        try prepare()
        harness.controller.sendSlides(account.id)
        harness.controller.handle(harness.buttonMessage("publicano:\(account.id)"))
        XCTAssertNil(publishRequest())
        XCTAssertFalse(harness.stores.contentAccounts.hasDraft(account))
        XCTAssertTrue(harness.replies.contains { $0.contains("Listo, no se publica en") })
    }

    func testWithPublishOnItsOwnNoButtonsAreAsked() throws {
        account.autoPublish = true
        try prepare()
        harness.controller.sendSlides(account.id)
        XCTAssertTrue(harness.askedButtons.isEmpty)
        XCTAssertNotNil(publishRequest())
    }

    func testWritingPublicaStillApprovesTheAccount() throws {
        try prepare()
        harness.controller.sendSlides(account.id)
        harness.controller.handle(harness.message("publica"))
        XCTAssertNotNil(publishRequest())
    }

    func testPublicaMentioningANetworkApprovesThePendingDraftInstead() throws {
        try prepare()
        harness.controller.sendSlides(account.id)
        harness.controller.handle(harness.message("publica linkedin"))
        XCTAssertNotNil(publishRequest())
        XCTAssertFalse(harness.replies.contains { $0.contains("No encontré la última publicación") })
    }

    func testPublicaWithANetworkStillRetriesWhenNothingIsPending() throws {
        try harness.stores.contentAccounts.save([account])
        try ContentFixtures.publishPreviousPost(account)
        harness.controller.handle(harness.message("publica linkedin"))
        XCTAssertTrue(harness.replies.contains { $0.contains("Vuelvo a subir la publicación de") })
        XCTAssertNotNil(publishRequest())
    }

    func testRetryWithNoResultAnswersInTheOnlyChatWhenThereIsNoSocialChannel() throws {
        try harness.stores.contentAccounts.save([account])
        var workSent: [String] = []
        let work = TestChatChannel(isConfigured: { true }, send: { text, _ in workSent.append(text) })
        let controller = Controller.forTests(stores: harness.stores, chat: work, clock: harness.clock)
        var config = harness.stores.config.load()
        config.channelOwner = ChannelOwner(userId: 7, chatId: 7, name: "Ana", username: "ana")
        harness.stores.config.save(config)

        controller.handle(harness.message("publica linkedin"), from: .work)
        XCTAssertTrue(workSent.contains { $0.contains("No encontré la última publicación") })
    }

    func testRetryWithNoResultAnswersInTheSocialChannelWhenOneIsConfigured() throws {
        try harness.stores.contentAccounts.save([account])
        var workSent: [String] = []
        var socialSent: [String] = []
        let work = TestChatChannel(isConfigured: { true }, send: { text, _ in workSent.append(text) })
        let social = TestChatChannel(isConfigured: { true }, send: { text, _ in socialSent.append(text) })
        let controller = Controller.forTests(stores: harness.stores, chat: work, socialChat: social, clock: harness.clock)
        var config = harness.stores.config.load()
        config.channelOwner = ChannelOwner(userId: 7, chatId: 7, name: "Ana", username: "ana")
        config.socialChannel = SocialChannel(botUsername: "redes_bot", chatId: 9)
        harness.stores.config.save(config)

        let sender = ChannelSender(
            userId: 7, chatId: 9, name: "Ana", username: "ana", isPrivateChat: true, sentAt: harness.clock.now(), viaButton: false)
        let socialMessage = ChatMessage(chatId: 9, text: "publica linkedin", replyTo: nil, callbackId: nil, sender: sender)
        controller.handle(socialMessage, from: .social)
        XCTAssertTrue(socialSent.contains { $0.contains("No encontré la última publicación") })
        XCTAssertTrue(workSent.isEmpty)
    }
}
