import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.ai)

enum BundledResource {
    static func data(_ name: String, in bundle: Bundle) throws -> Data {
        guard let url = bundle.url(forResource: name, withExtension: "json") else { throw ResourceFailure.missing }
        return try Data(contentsOf: url)
    }
}

extension ChannelSettings {
    public static func load(from url: URL) throws -> ChannelSettings { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> ChannelSettings {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension CommandVocabularyFile {
    public static func load(from url: URL) throws -> CommandVocabulary { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> CommandVocabulary {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension TargetRulesFile {
    public static func load(from url: URL, networks: [ContentNetwork]) throws -> TargetRules {
        try decode(Data(contentsOf: url), networks: networks)
    }
    public static func bundled(in bundle: Bundle = .main, networks: [ContentNetwork]) -> TargetRules {
        guard let rules = try? decode(BundledResource.data(fileName, in: bundle), networks: networks) else {
            log.write("Destinos: no encontré \(fileName).json en la app; comparo los enlaces completos")
            return fallback(networks: networks)
        }
        return rules
    }
}

extension NetworkCatalog {
    public static func load(from url: URL) throws -> NetworkCatalog { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> NetworkCatalog {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension VoiceSettings {
    public static func load(from url: URL) throws -> VoiceSettings { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> VoiceSettings {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension EnginePolicy {
    public static func load(from url: URL) throws -> EnginePolicy { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> EnginePolicy {
        try decode(BundledResource.data(fileName, in: bundle))
    }
    public static func effective(defaults: EnginePolicy) -> EnginePolicy { (try? load(from: Paths.motorOverride)) ?? defaults }
    public static func save(_ policy: EnginePolicy) throws { try encoded(policy).write(to: Paths.motorOverride, options: .atomic) }
}

extension RetentionPolicy {
    public static func load(from url: URL) throws -> RetentionPolicy { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> RetentionPolicy {
        try decode(BundledResource.data(fileName, in: bundle))
    }
    public static func effective(defaults: RetentionPolicy) -> RetentionPolicy {
        (try? load(from: Paths.retentionOverride)) ?? defaults
    }
    public static func save(_ policy: RetentionPolicy) throws {
        try encoded(policy).write(to: Paths.retentionOverride, options: .atomic)
    }
}

extension GitHubReleaseSettings {
    public static func load(from url: URL) throws -> GitHubReleaseSettings { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> GitHubReleaseSettings {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension WorkspaceUpgrades {
    public static func load(from url: URL) throws -> WorkspaceUpgrades { try decode(Data(contentsOf: url)) }
    public static func bundled(in bundle: Bundle = .main) throws -> WorkspaceUpgrades {
        try decode(BundledResource.data(fileName, in: bundle))
    }
}

extension EngineResources {
    public static func bundled(in bundle: Bundle = .main) throws -> EngineResources {
        let networks = try NetworkCatalog.bundled(in: bundle)
        return EngineResources(
            targetRules: TargetRulesFile.bundled(in: bundle, networks: networks.networks),
            commands: try? CommandVocabularyFile.bundled(in: bundle),
            channel: try? ChannelSettings.bundled(in: bundle),
            policy: EnginePolicy.effective(defaults: try EnginePolicy.bundled(in: bundle)),
            searchDefaults: try SearchProfile.bundledDefaults(in: bundle),
            retention: RetentionPolicy.effective(defaults: try RetentionPolicy.bundled(in: bundle)),
            networks: networks, voice: try VoiceSettings.bundled(in: bundle),
            release: try? GitHubReleaseSettings.bundled(in: bundle), upgrades: try WorkspaceUpgrades.bundled(in: bundle))
    }
}
