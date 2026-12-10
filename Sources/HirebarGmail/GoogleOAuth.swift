import AppKit
import CryptoKit
import Foundation
import HirebarApplication
import Network

private let log = Log(.ai)

public final class GoogleOAuth: GoogleOAuthFlow, @unchecked Sendable {
    static let clientIdAccount = "google-oauth-client-id"
    static let clientSecretAccount = "google-oauth-client-secret"
    static let refreshTokenAccount = "google-oauth-refresh-token"
    static let scope =
        "https://www.googleapis.com/auth/gmail.send https://www.googleapis.com/auth/gmail.settings.basic openid email"
    static let authorizationEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"
    static let listenerTimeout: TimeInterval = 120

    let secrets: SecretStore

    public init(secrets: SecretStore) {
        self.secrets = secrets
    }

    public var isConnected: Bool { secrets.secret(for: Self.refreshTokenAccount) != nil }
    public var savedClientId: String? { secrets.secret(for: Self.clientIdAccount) }
    public var savedClientSecret: String? { secrets.secret(for: Self.clientSecretAccount) }

    public func signOut() {
        _ = secrets.delete(Self.refreshTokenAccount)
        _ = secrets.delete(Self.clientIdAccount)
        _ = secrets.delete(Self.clientSecretAccount)
    }

    public func authorize(clientId: String, clientSecret: String) async -> Result<GoogleAccount, GoogleAuthError> {
        guard !clientId.isEmpty, !clientSecret.isEmpty else { return .failure(.missingCredentials) }
        let verifier = Self.randomURLSafeString(length: 64)
        let challenge = Self.codeChallenge(for: verifier)
        let state = Self.randomURLSafeString(length: 24)
        guard let listener = try? OAuthLoopbackListener() else { return .failure(.network) }
        let redirectURI = "http://127.0.0.1:\(listener.port)/callback"
        guard let authURL = Self.authorizationURL(clientId: clientId, redirectURI: redirectURI, state: state, challenge: challenge)
        else {
            listener.cancel()
            return .failure(.network)
        }
        NSWorkspace.shared.open(authURL)
        guard let code = await listener.waitForCode(expectedState: state, timeout: Self.listenerTimeout) else {
            return .failure(.cancelled)
        }
        guard
            let tokens = await Self.exchange(
                code: code, verifier: verifier, clientId: clientId, clientSecret: clientSecret, redirectURI: redirectURI)
        else { return .failure(.network) }
        guard let email = Self.email(fromIdToken: tokens.idToken) else { return .failure(.network) }
        guard secrets.save(clientId, for: Self.clientIdAccount), secrets.save(clientSecret, for: Self.clientSecretAccount),
            secrets.save(tokens.refreshToken, for: Self.refreshTokenAccount)
        else { return .failure(.keychainFailed) }
        return .success(GoogleAccount(email: email))
    }

    static func authorizationURL(clientId: String, redirectURI: String, state: String, challenge: String) -> URL? {
        var components = URLComponents(string: authorizationEndpoint)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        return components?.url
    }

    struct TokenExchange {
        let refreshToken: String
        let idToken: String
    }

    static func exchange(
        code: String, verifier: String, clientId: String, clientSecret: String, redirectURI: String
    ) async -> TokenExchange? {
        guard let url = URL(string: tokenEndpoint) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let parameters = [
            "code": code, "client_id": clientId, "client_secret": clientSecret, "redirect_uri": redirectURI,
            "grant_type": "authorization_code", "code_verifier": verifier,
        ]
        request.httpBody = Self.formEncode(parameters).data(using: .utf8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let http = response as? HTTPURLResponse, http.statusCode == 200,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let refreshToken = json["refresh_token"] as? String, let idToken = json["id_token"] as? String
        else {
            log.write("Google OAuth: el intercambio de token falló")
            return nil
        }
        return TokenExchange(refreshToken: refreshToken, idToken: idToken)
    }

    static func email(fromIdToken idToken: String) -> String? {
        let segments = idToken.split(separator: ".")
        guard segments.count >= 2 else { return nil }
        var payload = String(segments[1])
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let email = json["email"] as? String
        else { return nil }
        return email
    }

    static func randomURLSafeString(length: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func formEncode(_ parameters: [String: String]) -> String {
        parameters.map { key, value in
            let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+"))
            let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(key)=\(encoded)"
        }.joined(separator: "&")
    }
}
