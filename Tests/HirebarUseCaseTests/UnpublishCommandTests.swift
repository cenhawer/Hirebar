import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class UnpublishCommandTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-borra-\(UUID().uuidString)")
    let proposal = Proposal(
        id: "empresa.tiktok.video", action: .publish, target: .account(network: "tiktok", handle: "@vm"), title: "VM", source: "TikTok")
    var harness: EngineHarness!

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUp() async throws {
        try? FileManager.default.removeItem(at: Self.home)
        harness = EngineHarness()
    }

    func published(hoursAgo: Double) throws {
        let batch = Batch(mode: .linkedInPublish, status: .done, account: "empresa")
        harness.stores.batches.upsert(batch)
        let at = harness.clock.now().addingTimeInterval(-hoursAgo * 3600)
        try ContentFixtures.writeLog(
            [ContentFixtures.record(proposal, .done, at: at, url: "https://www.tiktok.com/@vm/video/1")], batch: batch.id)
    }

    func testWithinTheWindowItGivesTheLinkAndHowToDeleteByHand() throws {
        try published(hoursAgo: 1)
        let answer = harness.controller.unpublishHelp("tiktok")
        XCTAssertTrue(answer.contains("https://www.tiktok.com/@vm/video/1"))
        XCTAssertTrue(answer.contains(harness.controller.networks.entry(ContentNetwork(rawValue: "tiktok"))?.ayudaBorrar ?? "-"))
        XCTAssertTrue(answer.contains("Hirebar no borra por ti"))
    }

    func testAfterTheWindowItSaysSoButStillGivesTheLink() throws {
        try published(hoursAgo: 5)
        let answer = harness.controller.unpublishHelp("TikTok")
        XCTAssertTrue(answer.contains("Ya pasaron más de 2 horas"))
        XCTAssertTrue(answer.contains("https://www.tiktok.com/@vm/video/1"))
    }

    func testANetworkWithoutPublicationsOrAnUnknownOne() throws {
        try published(hoursAgo: 1)
        XCTAssertEqual(harness.controller.unpublishHelp("instagram"), "No tengo una publicación reciente en Instagram.")
        XCTAssertTrue(harness.controller.unpublishHelp("myspace").hasPrefix("Dime de qué red"))
        XCTAssertTrue(harness.controller.unpublishHelp(nil).contains("instagram, linkedin, youtube, tiktok"))
    }

    func testBorraIsASocialBotCommand() throws {
        let vocabulary = try XCTUnwrap(Controller.repositoryResources.commands)
        let parsed = CommandParser(vocabulary: vocabulary).parse(CommandInput(text: "Borra TikTok"))
        XCTAssertEqual(parsed.kind, .unpublish)
        XCTAssertEqual(parsed.words, ["tiktok"])
        XCTAssertTrue(Controller.contentOnlyKinds.contains(.unpublish))
        XCTAssertTrue(Controller.socialHelp.contains("borra <red>"))
    }
}
