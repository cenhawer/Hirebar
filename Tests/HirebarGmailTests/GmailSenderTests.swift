import XCTest

@testable import HirebarApplication
@testable import HirebarGmail

final class GmailSenderTests: XCTestCase {
    func testEncodedMessageIsValidBase64URL() {
        let message = EmailMessage(to: "cliente@example.com", subject: "Hola", body: "Cuerpo del correo")
        let raw = GmailSender.encodedMessage(message)
        XCTAssertFalse(raw.contains("+"))
        XCTAssertFalse(raw.contains("/"))
        XCTAssertFalse(raw.contains("="))
        var padded = raw.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while padded.count % 4 != 0 { padded += "=" }
        let decoded = String(data: Data(base64Encoded: padded)!, encoding: .utf8)!
        XCTAssertTrue(decoded.contains("To: cliente@example.com"))
        XCTAssertTrue(decoded.contains("Cuerpo del correo"))
    }

    func testIsConnectedReflectsTheStoredRefreshToken() {
        let secrets = InMemorySecretStore()
        let sender = GmailSender(secrets: secrets)
        XCTAssertFalse(sender.isConnected)
        _ = secrets.save("refresh-token", for: GoogleOAuth.refreshTokenAccount)
        XCTAssertTrue(sender.isConnected)
    }

    func testSendWithoutStoredCredentialsIsNotConnected() async {
        let sender = GmailSender(secrets: InMemorySecretStore())
        let result = await sender.send(EmailMessage(to: "cliente@example.com", subject: "Hola", body: "texto"))
        XCTAssertEqual(result, .notConnected)
    }
}

final class InMemorySecretStore: SecretStore, @unchecked Sendable {
    private var values: [String: String] = [:]

    func secret(for account: String) -> String? { values[account] }
    func save(_ secret: String, for account: String) -> Bool {
        values[account] = secret
        return true
    }
    func delete(_ account: String) -> Bool {
        values[account] = nil
        return true
    }
}
