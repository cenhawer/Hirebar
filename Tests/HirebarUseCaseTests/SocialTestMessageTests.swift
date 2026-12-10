import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class SocialTestMessageTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-social-test-\(UUID().uuidString)")

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() {
        var config = Config()
        config.channelOwner = ChannelOwner(userId: 7, chatId: 7, name: "Ana", username: "ana")
        config.socialChannel = SocialChannel(botUsername: "redes_bot", chatId: 9)
        config.save()
    }

    func testSendsThroughTheSocialChatNotTheWorkOne() {
        var workSent: [(String, Int64)] = []
        var socialSent: [(String, Int64)] = []
        let work = TestChatChannel(isConfigured: { true }, send: { text, chat in workSent.append((text, chat)) })
        let social = TestChatChannel(isConfigured: { true }, send: { text, chat in socialSent.append((text, chat)) })
        let controller = Controller.forTests(chat: work, socialChat: social)

        controller.sendSocialTestMessage()

        XCTAssertEqual(socialSent.count, 1)
        XCTAssertEqual(socialSent.first?.1, 9)
        XCTAssertTrue(workSent.isEmpty)
    }
}
