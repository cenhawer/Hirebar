import Foundation
import HirebarDomain

public struct NetworkCatalog: Decodable, Equatable, Sendable {
    public static let fileName = "redes"
    static let supportedSchemaVersion = 1
    static let handlePlaceholder = "{usuario}"
    static let secondsPerHour: TimeInterval = 3600

    public struct Entry: Decodable, Equatable, Sendable {
        public let id: String
        public let titulo: String
        public let formatos: [ContentFormat]
        public let formatosOpcionales: [ContentFormat]
        public let perfil: String
        public let ayudaBorrar: String

        public var network: ContentNetwork { ContentNetwork(rawValue: id) }
    }

    public let schemaVersion: Int
    public let cuentaPorDefecto: String
    public let ventanaBorrarHoras: Int
    public let motivosSesion: [String]
    public let redes: [Entry]

    public var networks: [ContentNetwork] { redes.map(\.network) }
    public var unpublishWindow: TimeInterval { TimeInterval(ventanaBorrarHoras) * Self.secondsPerHour }

    public static func decode(_ data: Data) throws -> NetworkCatalog {
        let catalog = try JSONDecoder().decode(NetworkCatalog.self, from: data)
        guard catalog.schemaVersion == supportedSchemaVersion else { throw ResourceFailure.unsupportedVersion(catalog.schemaVersion) }
        let ids = catalog.redes.map(\.network.rawValue)
        guard !catalog.redes.isEmpty, Set(ids).count == ids.count, !ids.contains(""),
            catalog.redes.allSatisfy({ !$0.formatos.isEmpty && !$0.titulo.isEmpty }),
            catalog.ventanaBorrarHoras > 0, !catalog.motivosSesion.isEmpty,
            !catalog.cuentaPorDefecto.trimmingCharacters(in: .whitespaces).isEmpty
        else { throw ResourceFailure.invalidValues }
        return catalog
    }

    public func entry(_ network: ContentNetwork) -> Entry? { redes.first { $0.network == network } }

    public func title(of network: ContentNetwork) -> String { entry(network)?.titulo ?? network.rawValue }

    public func formats(of network: ContentNetwork) -> [ContentFormat] {
        guard let entry = entry(network) else { return [] }
        return entry.formatos + entry.formatosOpcionales.filter { !entry.formatos.contains($0) }
    }

    public func isOptional(_ format: ContentFormat, on network: ContentNetwork) -> Bool {
        guard let entry = entry(network) else { return false }
        return !entry.formatos.contains(format) && entry.formatosOpcionales.contains(format)
    }

    public func network(named word: String) -> ContentNetwork? {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "es"))
        guard !key.isEmpty else { return nil }
        return redes.first { entry in
            entry.id == key
                || entry.titulo.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "es")) == key
        }?.network
    }

    public func profileURL(of network: ContentNetwork, handle: String) -> String {
        let bare = handle.trimmingCharacters(in: .whitespacesAndNewlines)
        if bare.contains("/") { return bare.hasPrefix("http") ? bare : "https://" + bare }
        let user = bare.hasPrefix("@") ? String(bare.dropFirst()) : bare
        guard let template = entry(network)?.perfil else { return bare }
        return template.replacingOccurrences(of: Self.handlePlaceholder, with: user)
    }

    public func isSessionProblem(_ reason: String?) -> Bool {
        let text = CommandParser.normalize(reason ?? "")
        return motivosSesion.contains { text.contains(CommandParser.normalize($0)) }
    }

    public func defaultAccount(named name: String) -> ContentAccount {
        ContentAccount(id: cuentaPorDefecto, networks: networks.map { NetworkAccount(network: $0) }, name: name)
    }
}
