import Foundation
import HirebarApplication

private let log = Log(.ai)

public final class GmailSender: EmailSender, @unchecked Sendable {
    static let sendEndpoint = "https://gmail.googleapis.com/gmail/v1/users/me/messages/send"

    let secrets: SecretStore

    public init(secrets: SecretStore) {
        self.secrets = secrets
    }

    public var isConnected: Bool { secrets.secret(for: GoogleOAuth.refreshTokenAccount) != nil }

    public func send(_ message: EmailMessage) async -> EmailSendResult {
        guard let clientId = secrets.secret(for: GoogleOAuth.clientIdAccount),
            let clientSecret = secrets.secret(for: GoogleOAuth.clientSecretAccount),
            let refreshToken = secrets.secret(for: GoogleOAuth.refreshTokenAccount)
        else { return .notConnected }
        guard let accessToken = await Self.refreshAccessToken(clientId: clientId, clientSecret: clientSecret, refreshToken: refreshToken)
        else { return .authExpired }
        let signature = await Self.fetchSignature(accessToken: accessToken)
        let raw = Self.encodedMessage(message, signature: signature)
        guard let url = URL(string: Self.sendEndpoint) else { return .rejected("url") }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["raw": raw])
        guard let (data, response) = try? await URLSession.shared.data(for: request), let http = response as? HTTPURLResponse else {
            return .rejected("sin-respuesta")
        }
        if http.statusCode == 200 { return .sent }
        if http.statusCode == 401 { return .authExpired }
        let detail = String(data: data, encoding: .utf8) ?? "\(http.statusCode)"
        log.write("Gmail: envío rechazado (\(http.statusCode))")
        return .rejected(detail)
    }

    static func refreshAccessToken(clientId: String, clientSecret: String, refreshToken: String) async -> String? {
        guard let url = URL(string: GoogleOAuth.tokenEndpoint) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let parameters = [
            "client_id": clientId, "client_secret": clientSecret, "refresh_token": refreshToken, "grant_type": "refresh_token",
        ]
        request.httpBody = GoogleOAuth.formEncode(parameters).data(using: .utf8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let http = response as? HTTPURLResponse, http.statusCode == 200,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let token = json["access_token"] as? String
        else { return nil }
        return token
    }

    static let settingsEndpoint = "https://gmail.googleapis.com/gmail/v1/users/me/settings/sendAs"

    static func fetchSignature(accessToken: String) async -> String? {
        guard let url = URL(string: settingsEndpoint) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let http = response as? HTTPURLResponse, http.statusCode == 200,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let sendAs = json["sendAs"] as? [[String: Any]]
        else { return nil }
        let entry = sendAs.first { ($0["isDefault"] as? Bool) == true } ?? sendAs.first
        guard let signature = entry?["signature"] as? String, !signature.isEmpty else { return nil }
        return signature
    }

    static func htmlBody(_ text: String) -> String {
        let escaped =
            text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return escaped.replacingOccurrences(of: "\n", with: "<br>")
    }

    static func encodedMessage(_ message: EmailMessage, signature: String?) -> String {
        let subject = "=?UTF-8?B?\(Data(message.subject.utf8).base64EncodedString())?="
        let boundary = "hirebar-\(UUID().uuidString)"
        let htmlPart = signature.map { "\(htmlBody(message.body))<br><br>\($0)" } ?? htmlBody(message.body)
        let raw =
            "To: \(message.to)\r\nSubject: \(subject)\r\nContent-Type: multipart/alternative; boundary=\"\(boundary)\"\r\n\r\n"
            + "--\(boundary)\r\nContent-Type: text/plain; charset=utf-8\r\n\r\n\(message.body)\r\n\r\n"
            + "--\(boundary)\r\nContent-Type: text/html; charset=utf-8\r\n\r\n\(htmlPart)\r\n\r\n"
            + "--\(boundary)--"
        return Data(raw.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
