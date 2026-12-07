import Foundation
import HirebarDomain

public enum VoiceFailure: Error, Equatable, Sendable {
    case missingKey
    case invalidKey
    case keyNotSaved
    case quotaExceeded
    case sampleTooShort(seconds: Int, minimum: Int)
    case sampleTooLong(seconds: Int, maximum: Int)
    case unavailable
    case unexpected(status: Int)

    public var explanation: String {
        switch self {
        case .missingKey: return String(localized: "falta la clave de ElevenLabs en Ajustes → Contenido → Voz")
        case .invalidKey: return String(localized: "ElevenLabs no aceptó la clave")
        case .keyNotSaved: return String(localized: "no pude guardar la clave en el Llavero")
        case .quotaExceeded: return String(localized: "se acabaron los créditos de ElevenLabs")
        case .sampleTooShort(let seconds, let minimum):
            return String(localized: "la muestra dura \(seconds) s; necesita al menos \(minimum) s")
        case .sampleTooLong(let seconds, let maximum):
            return String(localized: "la muestra dura \(seconds) s; el máximo es \(maximum) s")
        case .unavailable: return String(localized: "ElevenLabs no respondió")
        case .unexpected(let status): return String(localized: "ElevenLabs respondió con el código \(status)")
        }
    }
}

public protocol VoiceSynthesizer: Sendable {
    func checkKey(_ key: String) async -> Result<Void, VoiceFailure>
    func createVoice(name: String, samples: [URL]) async throws(VoiceFailure) -> String
    func synthesize(_ text: String, voiceId: String, to file: URL) async throws(VoiceFailure)
    func deleteVoice(_ voiceId: String) async throws(VoiceFailure)
}

public struct VoiceSettings: Decodable, Equatable, Sendable {
    public static let fileName = "voz"
    static let supportedSchemaVersion = 1

    public let schemaVersion: Int
    public let urlBase: String
    public let modelo: String
    public let formato: String
    public let estabilidad: Double
    public let similitud: Double
    public let muestraMinimaSegundos: Int
    public let muestraMaximaSegundos: Int
    public let esperaSegundos: Int
    public let cuentaLlavero: String

    public var timeout: TimeInterval { TimeInterval(esperaSegundos) }

    public static func decode(_ data: Data) throws -> VoiceSettings {
        let settings = try JSONDecoder().decode(VoiceSettings.self, from: data)
        guard settings.schemaVersion == supportedSchemaVersion else { throw ResourceFailure.unsupportedVersion(settings.schemaVersion) }
        let unit = 0.0...1.0
        guard URL(string: settings.urlBase)?.scheme == "https", !settings.modelo.isEmpty, !settings.formato.isEmpty,
            unit.contains(settings.estabilidad), unit.contains(settings.similitud),
            settings.muestraMinimaSegundos > 0, settings.muestraMinimaSegundos < settings.muestraMaximaSegundos,
            settings.esperaSegundos > 0, !settings.cuentaLlavero.isEmpty
        else { throw ResourceFailure.invalidValues }
        return settings
    }
}
