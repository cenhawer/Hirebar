import HirebarApplication

final class TestEmailSender: EmailSender, @unchecked Sendable {
    var isConnected = true
    var result: EmailSendResult = .sent
    private(set) var sent: [EmailMessage] = []

    func send(_ message: EmailMessage) async -> EmailSendResult {
        sent.append(message)
        return result
    }
}

final class TestGoogleOAuthFlow: GoogleOAuthFlow, @unchecked Sendable {
    var isConnected = false
    var savedClientId: String?
    var savedClientSecret: String?
    var result: Result<GoogleAccount, GoogleAuthError> = .failure(.cancelled)

    func authorize(clientId: String, clientSecret: String) async -> Result<GoogleAccount, GoogleAuthError> {
        if case .success = result { isConnected = true }
        return result
    }

    func signOut() {
        isConnected = false
    }
}
