import Foundation

public struct GoogleAccount: Equatable, Sendable {
    public let email: String

    public init(email: String) {
        self.email = email
    }
}

public enum GoogleAuthError: Error, Equatable, Sendable {
    case missingCredentials
    case cancelled
    case network
    case denied
    case keychainFailed
}

public protocol GoogleOAuthFlow: Sendable {
    var isConnected: Bool { get }
    var savedClientId: String? { get }
    var savedClientSecret: String? { get }
    func authorize(clientId: String, clientSecret: String) async -> Result<GoogleAccount, GoogleAuthError>
    func signOut()
}
