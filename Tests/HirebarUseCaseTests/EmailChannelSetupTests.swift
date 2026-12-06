import Foundation
import HirebarStorage
import XCTest

@testable import HirebarApplication

@MainActor
final class EmailChannelSetupTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-email-\(UUID().uuidString)")

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    func testStartsNotConnectedWhenThereIsNoSession() {
        let setup = EmailChannelSetup(oauth: TestGoogleOAuthFlow(), configs: FileConfigRepository())
        XCTAssertEqual(setup.state, .notConnected)
    }

    func testConnectingSavesTheConnectedAddress() async {
        let oauth = TestGoogleOAuthFlow()
        oauth.result = .success(GoogleAccount(email: "ana@example.com"))
        let setup = EmailChannelSetup(oauth: oauth, configs: FileConfigRepository())
        await setup.connect(clientId: "client", clientSecret: "secret")
        XCTAssertEqual(setup.state, .connected(address: "ana@example.com"))
    }

    func testAFailedConnectionReportsTheErrorAndStaysDisconnected() async {
        let oauth = TestGoogleOAuthFlow()
        oauth.result = .failure(.denied)
        let setup = EmailChannelSetup(oauth: oauth, configs: FileConfigRepository())
        await setup.connect(clientId: "client", clientSecret: "secret")
        XCTAssertEqual(setup.state, .error(.denied))
    }

    func testDisconnectingClearsTheSavedAddress() async {
        let oauth = TestGoogleOAuthFlow()
        oauth.result = .success(GoogleAccount(email: "ana@example.com"))
        let setup = EmailChannelSetup(oauth: oauth, configs: FileConfigRepository())
        await setup.connect(clientId: "client", clientSecret: "secret")
        setup.disconnect()
        XCTAssertEqual(setup.state, .notConnected)
    }
}
