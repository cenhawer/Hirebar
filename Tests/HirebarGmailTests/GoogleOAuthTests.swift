import XCTest

@testable import HirebarGmail

final class GoogleOAuthTests: XCTestCase {
    func testAuthorizationURLCarriesPKCEAndScope() {
        let url = GoogleOAuth.authorizationURL(
            clientId: "client-1", redirectURI: "http://127.0.0.1:9999/callback", state: "state-1", challenge: "challenge-1")
        let components = URLComponents(url: url!, resolvingAgainstBaseURL: false)!
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["client_id"], "client-1")
        XCTAssertEqual(items["redirect_uri"], "http://127.0.0.1:9999/callback")
        XCTAssertEqual(items["scope"], GoogleOAuth.scope)
        XCTAssertEqual(items["state"], "state-1")
        XCTAssertEqual(items["code_challenge"], "challenge-1")
        XCTAssertEqual(items["code_challenge_method"], "S256")
        XCTAssertEqual(items["access_type"], "offline")
    }

    func testCodeChallengeIsStableForTheSameVerifier() {
        let first = GoogleOAuth.codeChallenge(for: "a-fixed-verifier")
        let second = GoogleOAuth.codeChallenge(for: "a-fixed-verifier")
        XCTAssertEqual(first, second)
        XCTAssertFalse(first.contains("+"))
        XCTAssertFalse(first.contains("/"))
    }

    func testRandomURLSafeStringHasNoPaddingOrUnsafeCharacters() {
        let value = GoogleOAuth.randomURLSafeString(length: 32)
        XCTAssertFalse(value.contains("="))
        XCTAssertFalse(value.contains("+"))
        XCTAssertFalse(value.contains("/"))
    }

    func testEmailIsExtractedFromTheIdTokenPayload() throws {
        let payload = try XCTUnwrap(try? JSONSerialization.data(withJSONObject: ["email": "ana@example.com"]))
        let encoded = payload.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let idToken = "header.\(encoded).signature"
        XCTAssertEqual(GoogleOAuth.email(fromIdToken: idToken), "ana@example.com")
    }

    func testEmailIsNilWhenTheTokenHasNoEmailClaim() throws {
        let payload = try XCTUnwrap(try? JSONSerialization.data(withJSONObject: ["sub": "123"]))
        let encoded = payload.base64EncodedString()
        XCTAssertNil(GoogleOAuth.email(fromIdToken: "header.\(encoded).signature"))
    }

    func testFormEncodeJoinsParametersWithAmpersand() {
        let encoded = GoogleOAuth.formEncode(["a": "1"])
        XCTAssertEqual(encoded, "a=1")
    }

    func testCallbackParsesCodeAndStateFromTheRequestLine() {
        let request = "GET /callback?code=abc123&state=xyz HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n"
        let (code, state) = OAuthLoopbackListener.parseCallback(request)
        XCTAssertEqual(code, "abc123")
        XCTAssertEqual(state, "xyz")
    }

    func testCallbackWithoutCodeReturnsNil() {
        let request = "GET /callback?error=access_denied HTTP/1.1\r\n\r\n"
        let (code, _) = OAuthLoopbackListener.parseCallback(request)
        XCTAssertNil(code)
    }
}
