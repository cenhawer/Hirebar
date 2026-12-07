import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

@MainActor
final class PublishProposalsTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-proposals-\(UUID().uuidString)")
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

    func proposals(_ account: ContentAccount) -> [Proposal] {
        ExecutionApprovals.publishProposals(account, catalog: harness.controller.networks, content: harness.stores.contentAccounts)
    }

    func testEachNetworkGetsOneProposalPerReadyFormatWithItsOwnText() throws {
        let account = ContentAccount(id: "empresa", networks: ContentFixtures.everyNetwork(), video: true)
        try ContentFixtures.preparePost(account)
        try ContentFixtures.prepareVideo(account)
        let ids = proposals(account).map(\.id)
        XCTAssertEqual(
            Set(ids),
            [
                "empresa.instagram.post", "empresa.instagram.video", "empresa.linkedin.post", "empresa.linkedin.video",
                "empresa.youtube.post", "empresa.youtube.video", "empresa.tiktok.post", "empresa.tiktok.video",
            ])
        XCTAssertEqual(ids.count, Set(ids).count)
        let tiktok = proposals(account).first { $0.id == "empresa.tiktok.video" }
        XCTAssertEqual(tiktok?.text?.trimmingCharacters(in: .whitespacesAndNewlines), "Texto corto para TikTok.")
        XCTAssertEqual(tiktok?.target, .account(network: "tiktok", handle: "@vm"))
        let post = proposals(account).first { $0.id == "empresa.linkedin.post" }
        XCTAssertEqual(post?.text, "Tres errores que te cuestan clientes.")
    }

    func testRetryOnlyOffersTheNetworksAndFormatsAsked() throws {
        let account = ContentAccount(id: "empresa", networks: ContentFixtures.everyNetwork(), video: true)
        try ContentFixtures.preparePost(account)
        try ContentFixtures.prepareVideo(account)
        let catalog = harness.controller.networks
        let only = RetryPublish.requested(["tiktok", "video", "youtube", "post"], catalog: catalog)
        let ids = ExecutionApprovals.publishProposals(
            RetryPublish.limited(account, to: only), catalog: catalog, content: harness.stores.contentAccounts, only: only
        ).map(\.id)
        XCTAssertEqual(Set(ids), ["empresa.tiktok.video", "empresa.youtube.post"])
    }

    func testNetworksWithoutHandleOrUnmarkedAreLeftOut() throws {
        var networks = ContentFixtures.everyNetwork(handles: ["instagram": "@empresa", "tiktok": "@vm"])
        networks[0].enabled = false
        let account = ContentAccount(id: "empresa", networks: networks, video: true)
        try ContentFixtures.prepareVideo(account)
        XCTAssertEqual(proposals(account).map(\.id), ["empresa.tiktok.video"])
    }

    func testWithoutTheFinalVideoOnlyThePostIsOffered() throws {
        let account = ContentAccount(id: "empresa", networks: ContentFixtures.everyNetwork(), video: true)
        try ContentFixtures.preparePost(account)
        XCTAssertFalse(proposals(account).contains { $0.id.hasSuffix(".video") })
        XCTAssertEqual(proposals(account).count, 4)
    }
}
