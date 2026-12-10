import Foundation
import HirebarDomain
import HirebarStorage

@testable import HirebarApplication

@MainActor
extension Controller {
    nonisolated static var repositoryPolicy: EnginePolicy {
        let file = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/motor.json")
        guard let policy = try? EnginePolicy.load(from: file) else { fatalError("Resources/motor.json no se pudo leer") }
        return policy
    }

    nonisolated static var repositorySearchDefaults: SearchProfile {
        let file = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/perfil-busqueda.json")
        guard let defaults = try? SearchProfile.loadDefaults(from: file) else {
            fatalError("Resources/perfil-busqueda.json no se pudo leer")
        }
        return defaults
    }

    nonisolated static var repositoryRetention: RetentionPolicy {
        let file = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/retencion.json")
        guard let policy = try? RetentionPolicy.load(from: file) else { fatalError("Resources/retencion.json no se pudo leer") }
        return policy
    }

    nonisolated static var repositoryNetworks: NetworkCatalog {
        let file = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/redes.json")
        guard let catalog = try? NetworkCatalog.load(from: file) else { fatalError("Resources/redes.json no se pudo leer") }
        return catalog
    }

    nonisolated static var repositoryVoice: VoiceSettings {
        let file = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources/voz.json")
        guard let settings = try? VoiceSettings.load(from: file) else { fatalError("Resources/voz.json no se pudo leer") }
        return settings
    }

    nonisolated static var repositoryTargetRules: TargetRules {
        let folder = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources")
        let networks = repositoryNetworks.networks
        return (try? TargetRulesFile.load(from: folder.appendingPathComponent("destinos.json"), networks: networks))
            ?? TargetRulesFile.fallback(networks: networks)
    }

    nonisolated static var repositoryResources: EngineResources {
        let folder = EngineProfileTests.repositoryRoot.appendingPathComponent("Resources")
        return EngineResources(
            targetRules: repositoryTargetRules,
            commands: try? CommandVocabularyFile.load(from: folder.appendingPathComponent("comandos.json")),
            channel: try? ChannelSettings.load(from: folder.appendingPathComponent("canal.json")), policy: repositoryPolicy,
            searchDefaults: repositorySearchDefaults, retention: repositoryRetention, networks: repositoryNetworks,
            voice: repositoryVoice)
    }

    static func forTests(
        stores: Repositories = .forTests(), chat: ChatChannel = TestChatChannel(), socialChat: ChatChannel? = nil,
        clock: Clock = TestClock(), aiRunner: AIRunner = TestAIRunner(), media: MediaRenderer = TestMediaRenderer(),
        voice: VoiceSynthesizer? = nil, email: EmailSender = TestEmailSender(), googleOAuth: GoogleOAuthFlow = TestGoogleOAuthFlow()
    ) -> Controller {
        let adapters = EngineAdapters(
            chat: chat, socialChat: socialChat, desktop: TestDesktopNotifications(), clock: clock, aiRunner: aiRunner, media: media,
            voice: voice, email: email, googleOAuth: googleOAuth, resources: repositoryResources)
        return Controller(stores: stores, adapters: adapters)
    }
}
