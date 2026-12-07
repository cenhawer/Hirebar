import Foundation
import HirebarApplication
import HirebarDomain

public struct FileShadowRepository: ShadowRepository {
    static var url: URL { Paths.workspaceFile("sombra.json") }

    public init() {}

    static var coder: (JSONEncoder, JSONDecoder) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (encoder, decoder)
    }

    public func load() -> ShadowState? {
        guard let data = try? Data(contentsOf: Self.url) else { return nil }
        return try? Self.coder.1.decode(ShadowState.self, from: data)
    }

    public func save(_ state: ShadowState) throws {
        Paths.ensure()
        try Self.coder.0.encode(state).write(to: Self.url, options: .atomic)
    }
}
