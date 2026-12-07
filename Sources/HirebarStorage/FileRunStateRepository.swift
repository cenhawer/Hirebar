import Foundation
import HirebarApplication

public final class FileRunStateRepository: RunStateRepository, ChatOffsetStore, @unchecked Sendable {
    static let lock = NSLock()

    struct Snapshot: Codable {
        var schemaVersion = WorkspaceSchema.current
        var seen: [String: [String: Date]] = [:]
        var claimed: [String: Date] = [:]
        var waitingVoiceAccount: String?
        var chatOffset = 0
        var socialChatOffset: Int?
    }

    public static var standardFile: URL { Paths.state.appendingPathComponent("corrida.json") }

    let file: URL
    let now: @Sendable () -> Date
    let claimRetention: TimeInterval

    public init(
        file: URL = FileRunStateRepository.standardFile, now: @escaping @Sendable () -> Date = Date.init,
        claimRetention: TimeInterval
    ) {
        self.file = file
        self.now = now
        self.claimRetention = claimRetention
    }

    func read() -> Snapshot {
        guard let data = try? Data(contentsOf: file) else { return Snapshot() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(Snapshot.self, from: data)) ?? Snapshot()
    }

    func change<Result>(_ body: (inout Snapshot) -> Result) -> Result {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        var snapshot = read()
        let result = body(&snapshot)
        snapshot.schemaVersion = WorkspaceSchema.current
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? encoder.encode(snapshot) { try? data.write(to: file, options: .atomic) }
        return result
    }

    func snapshot() -> Snapshot {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        return read()
    }

    public func seen(_ key: String) -> [String: Date] { snapshot().seen[key] ?? [:] }

    public func saveSeen(_ seen: [String: Date], key: String) {
        change { $0.seen[key] = seen }
    }

    public func claim(_ key: String) -> Bool {
        let moment = now()
        return change { snapshot in
            snapshot.claimed = snapshot.claimed.filter { moment.timeIntervalSince($0.value) < claimRetention }
            guard snapshot.claimed[key] == nil else { return false }
            snapshot.claimed[key] = moment
            return true
        }
    }

    public func waitingVoiceAccount() -> String? { snapshot().waitingVoiceAccount }

    public func setWaitingVoiceAccount(_ id: String) {
        change { $0.waitingVoiceAccount = id }
    }

    public func chatOffset() -> Int { snapshot().chatOffset }

    public func saveChatOffset(_ offset: Int) {
        change { $0.chatOffset = offset }
    }

    public func socialChatOffset() -> Int { snapshot().socialChatOffset ?? 0 }

    public func saveSocialChatOffset(_ offset: Int) {
        change { $0.socialChatOffset = offset }
    }

    public var socialOffsets: ChatOffsetStore { SocialChatOffsets(repository: self) }

    func absorb(seen: [String: [String: Date]], claimed: [String], waitingVoiceAccount: String?, chatOffset: Int) {
        let moment = now()
        change { snapshot in
            for (key, values) in seen { snapshot.seen[key, default: [:]].merge(values) { current, _ in current } }
            for key in claimed where snapshot.claimed[key] == nil { snapshot.claimed[key] = moment }
            if snapshot.waitingVoiceAccount == nil { snapshot.waitingVoiceAccount = waitingVoiceAccount }
            snapshot.chatOffset = max(snapshot.chatOffset, chatOffset)
        }
    }
}

struct SocialChatOffsets: ChatOffsetStore {
    let repository: FileRunStateRepository

    func chatOffset() -> Int { repository.socialChatOffset() }

    func saveChatOffset(_ offset: Int) { repository.saveSocialChatOffset(offset) }
}
