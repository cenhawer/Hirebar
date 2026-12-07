import Foundation
import HirebarApplication

final class TestVoiceSynthesizer: VoiceSynthesizer, @unchecked Sendable {
    var keyCheck: Result<Void, VoiceFailure> = .success(())
    var creation: Result<String, VoiceFailure> = .success("voz-clonada-1")
    var synthesisFailure: VoiceFailure?
    var deletionFailure: VoiceFailure?
    private(set) var checkedKeys: [String] = []
    private(set) var samples: [[URL]] = []
    private(set) var texts: [String] = []
    private(set) var deleted: [String] = []

    func checkKey(_ key: String) async -> Result<Void, VoiceFailure> {
        checkedKeys.append(key)
        return keyCheck
    }

    func createVoice(name: String, samples files: [URL]) async throws(VoiceFailure) -> String {
        samples.append(files)
        return try creation.get()
    }

    func synthesize(_ text: String, voiceId: String, to file: URL) async throws(VoiceFailure) {
        texts.append(text)
        if let synthesisFailure { throw synthesisFailure }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("audio".utf8).write(to: file)
    }

    func deleteVoice(_ voiceId: String) async throws(VoiceFailure) {
        deleted.append(voiceId)
        if let deletionFailure { throw deletionFailure }
    }
}

final class MemorySecretStore: SecretStore, @unchecked Sendable {
    private(set) var values: [String: String] = [:]
    var saves = true

    func secret(for account: String) -> String? { values[account] }

    func save(_ secret: String, for account: String) -> Bool {
        guard saves else { return false }
        values[account] = secret
        return true
    }

    func delete(_ account: String) -> Bool {
        values[account] = nil
        return true
    }
}
