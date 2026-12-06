import Foundation

public enum EmailChannelState: Equatable, Sendable {
    case notConnected
    case connecting
    case connected(address: String)
    case error(GoogleAuthError)
}

@MainActor
public final class EmailChannelSetup {
    let oauth: GoogleOAuthFlow
    let configs: ConfigRepository
    public var onChange: ((EmailChannelState) -> Void)?
    private var connecting = false
    private var lastError: GoogleAuthError?

    public init(oauth: GoogleOAuthFlow, configs: ConfigRepository) {
        self.oauth = oauth
        self.configs = configs
    }

    public var clientId: String { oauth.savedClientId ?? "" }
    public var clientSecret: String { oauth.savedClientSecret ?? "" }

    public var state: EmailChannelState {
        if connecting { return .connecting }
        if let lastError, !oauth.isConnected { return .error(lastError) }
        guard oauth.isConnected else { return .notConnected }
        return .connected(address: configs.load().gmailAddress ?? "")
    }

    public func connect(clientId: String, clientSecret: String) async {
        connecting = true
        lastError = nil
        notify()
        let result = await oauth.authorize(clientId: clientId, clientSecret: clientSecret)
        connecting = false
        switch result {
        case .success(let account):
            var config = configs.load()
            config.gmailAddress = account.email
            configs.save(config)
        case .failure(let error):
            lastError = error
        }
        notify()
    }

    public func disconnect() {
        oauth.signOut()
        var config = configs.load()
        config.gmailAddress = nil
        configs.save(config)
        notify()
    }

    private func notify() {
        onChange?(state)
    }
}
