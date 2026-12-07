import Foundation
import HirebarDomain

public struct VoiceSetup: Sendable {
    let voice: VoiceSynthesizer
    let secrets: SecretStore
    let settings: VoiceSettings
    let accounts: ContentAccountRepository

    public init(voice: VoiceSynthesizer, secrets: SecretStore, settings: VoiceSettings, accounts: ContentAccountRepository) {
        self.voice = voice
        self.secrets = secrets
        self.settings = settings
        self.accounts = accounts
    }

    public var hasKey: Bool { secrets.secret(for: settings.cuentaLlavero) != nil }

    public func saveKey(_ key: String) async -> Result<Void, VoiceFailure> {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return .failure(.invalidKey) }
        if case .failure(let failure) = await voice.checkKey(clean) {
            Log(agent: .content).write("Clave de voz rechazada: \(failure)")
            return .failure(failure)
        }
        guard secrets.save(clean, for: settings.cuentaLlavero) else { return .failure(.keyNotSaved) }
        Log(agent: .content).write("Clave de voz guardada en el Llavero")
        return .success(())
    }

    public func removeKey() -> Bool { secrets.delete(settings.cuentaLlavero) }

    public func recordings(for accountId: String) -> [URL] {
        accounts.find(accountId).map(accounts.latestRecordings) ?? []
    }

    public func createVoice(for accountId: String, samples: [URL]) async -> Result<ContentAccount, VoiceFailure> {
        guard var account = accounts.find(accountId) else { return .failure(.unexpected(status: 0)) }
        do {
            let voiceId = try await voice.createVoice(name: account.title, samples: samples)
            account.voiceId = voiceId
            try save(account)
            Log(agent: .content).write("Voz clonada creada para \(account.id)")
            return .success(account)
        } catch let failure as VoiceFailure {
            return .failure(failure)
        } catch {
            return .failure(.unexpected(status: 0))
        }
    }

    public func removeVoice(for accountId: String) async -> Result<ContentAccount, VoiceFailure> {
        guard var account = accounts.find(accountId), let voiceId = account.voiceId else {
            return .failure(.unexpected(status: 0))
        }
        do {
            try await voice.deleteVoice(voiceId)
        } catch {
            Log(agent: .content).write("No se pudo borrar la voz de \(account.id) en ElevenLabs: \(error)")
        }
        account.voiceId = nil
        do {
            try save(account)
        } catch {
            return .failure(.unexpected(status: 0))
        }
        Log(agent: .content).write("Voz clonada quitada de \(account.id)")
        return .success(account)
    }

    func save(_ account: ContentAccount) throws {
        let updated = accounts.load().map { $0.id == account.id ? account : $0 }
        try accounts.save(updated)
    }
}
