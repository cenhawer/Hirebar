import Foundation
import HirebarDomain

private let log = Log(.telegram)

public enum SocialChannelState: Equatable, Sendable {
    case misconfigured
    case workUnlinked
    case notConfigured(dropped: Bool)
    case tokenRejected
    case unlinked(bot: String, dropped: Bool)
    case waitingForHello(bot: String)
    case expired(bot: String)
    case connected(owner: ChannelOwner, bot: String)
}

@MainActor
public final class SocialChannelSetup {
    let settings: ChannelSettings?
    let chat: ChatChannel?
    let configs: ConfigRepository
    let clock: Clock
    private var pairingStartedAt: Date?
    private var guardian: ChannelGuard
    private(set) var dropped = false
    public var onChange: ((SocialChannelState) -> Void)?

    init(settings: ChannelSettings?, chat: ChatChannel?, configs: ConfigRepository, clock: Clock) {
        self.settings = settings
        self.chat = chat
        self.configs = configs
        self.clock = clock
        guardian = ChannelGuard(messagesPerMinute: settings?.messagesPerMinute ?? 0)
    }

    public var state: SocialChannelState {
        guard let settings, let chat else { return .misconfigured }
        let config = configs.load()
        guard let owner = config.channelOwner else { return .workUnlinked }
        guard chat.isConfigured else { return .notConfigured(dropped: dropped) }
        if chat.tokenRejected { return .tokenRejected }
        let bot = config.socialChannel?.botUsername ?? ""
        if config.socialChannel?.isConnected == true { return .connected(owner: owner, bot: bot) }
        guard let started = pairingStartedAt else { return .unlinked(bot: bot, dropped: dropped) }
        if clock.now().timeIntervalSince(started) > settings.pairingWindow { return .expired(bot: bot) }
        return .waitingForHello(bot: bot)
    }

    public var isConnected: Bool {
        guard let chat, chat.isConfigured, !chat.tokenRejected else { return false }
        return configs.load().socialChatId != 0
    }

    public var botUsername: String { configs.load().socialChannel?.botUsername ?? "" }

    public func useToken(_ token: String) async -> BotCheck {
        guard let chat, configs.load().channelOwner != nil else { return .notSaved }
        let check = await chat.checkToken(token)
        guard case .valid(let username) = check else { return check }
        guard username.caseInsensitiveCompare(configs.load().botUsername) != .orderedSame else { return .sameBot }
        guard chat.saveToken(token) else { return .notSaved }
        var config = configs.load()
        config.socialChannel = SocialChannel(botUsername: username)
        configs.save(config)
        dropped = false
        chat.start()
        startPairing()
        return check
    }

    public func startPairing() {
        guard let settings, configs.load().channelOwner != nil else { return }
        let started = clock.now()
        pairingStartedAt = started
        notify()
        clock.after(settings.pairingWindow) { [weak self] in
            guard let self, self.pairingStartedAt == started else { return }
            self.notify()
        }
    }

    public func cancelPairing() {
        pairingStartedAt = nil
        notify()
    }

    func connect(_ sender: ChannelSender, welcome: String) -> Bool {
        var config = configs.load()
        guard let owner = config.channelOwner, let started = pairingStartedAt, let settings,
            sender.isPrivateChat, !sender.viaButton, sender.userId == owner.userId,
            sender.sentAt >= started.addingTimeInterval(-ChannelPairing.clockTolerance),
            clock.now().timeIntervalSince(started) <= settings.pairingWindow
        else { return false }
        config.socialChannel = SocialChannel(botUsername: config.socialChannel?.botUsername ?? "", chatId: sender.chatId)
        configs.save(config)
        pairingStartedAt = nil
        log.write("Telegram: bot de redes conectado a la cuenta anclada")
        chat?.send(welcome, chatId: sender.chatId)
        notify()
        return true
    }

    func admit(_ sender: ChannelSender) -> ChannelDecision {
        let config = configs.load()
        guard let owner = config.channelOwner, let social = config.socialChannel, social.isConnected else { return .notOwner }
        let socialOwner = ChannelOwner(userId: owner.userId, chatId: social.chatId, name: owner.name, username: owner.username)
        return guardian.check(sender, owner: socialOwner, now: clock.now())
    }

    public func removeBot() -> ChannelChange {
        guard let chat else { return .done }
        guard chat.removeToken() else { return .keychainFailed }
        var config = configs.load()
        config.socialChannel = nil
        configs.save(config)
        pairingStartedAt = nil
        dropped = false
        notify()
        return .done
    }

    func ownerChanged() {
        var config = configs.load()
        guard config.socialChannel?.isConnected == true else { return }
        config.socialChannel = SocialChannel(botUsername: config.socialChannel?.botUsername ?? "")
        configs.save(config)
        pairingStartedAt = nil
        dropped = true
        log.write("Telegram: bot de redes desconectado porque cambió la cuenta anclada")
        notify()
    }

    public func completeMissingDetails() async {
        guard let chat, chat.isConfigured, configs.load().socialChannel?.botUsername.isEmpty ?? true,
            let username = await chat.botUsername()
        else { return }
        var config = configs.load()
        config.socialChannel = SocialChannel(botUsername: username, chatId: config.socialChannel?.chatId ?? 0)
        configs.save(config)
        notify()
    }

    func tokenStateChanged() {
        notify()
    }

    private func notify() {
        onChange?(state)
    }
}
