import Foundation
import HirebarDomain
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class SocialChannelSetupTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-social-\(UUID().uuidString)")
    let started = Date(timeIntervalSince1970: 1_800_000_000)
    let clock = TestClock()
    var sent: [(String, Int64)] = []
    var telegram: TestChatChannel!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    var settings: ChannelSettings {
        get throws { try ChannelSettings.load(from: EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/canal.json")) }
    }

    func makeSetup() throws -> SocialChannelSetup {
        telegram = TestChatChannel(
            isConfigured: { true },
            send: { [unowned self] text, chat in self.sent.append((text, chat)) },
            saveToken: { _ in true }, start: {})
        telegram.check = .valid(username: "redes_bot")
        return SocialChannelSetup(settings: try settings, chat: telegram, configs: FileConfigRepository(), clock: clock)
    }

    override func setUp() async throws {
        var config = Config()
        config.channelOwner = ChannelOwner(userId: 7, chatId: 7, name: "Ana", username: "ana")
        config.save()
        clock.moment = started
        sent = []
    }

    func sender(user: Int64) -> ChannelSender {
        ChannelSender(userId: user, chatId: user, name: "Ana", username: "ana", isPrivateChat: true, sentAt: started, viaButton: false)
    }

    func testOnceConnectedTheStateCarriesTheSameOwnerAnchoredToTheWorkBot() async throws {
        let setup = try makeSetup()
        _ = await setup.useToken("123:redes")
        setup.startPairing()
        XCTAssertTrue(setup.connect(sender(user: 7), welcome: "bienvenida"))
        guard case .connected(let owner, let bot) = setup.state else { return XCTFail("debía quedar conectado") }
        XCTAssertEqual(owner, Config.load().channelOwner)
        XCTAssertEqual(bot, "redes_bot")
    }
}
