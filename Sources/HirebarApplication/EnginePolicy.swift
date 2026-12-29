import Foundation

public struct EnginePolicy: Codable, Sendable {
    public static let fileName = "motor"
    static let supportedSchemaVersion = 1
    static let secondsPerMinute: TimeInterval = 60
    static let secondsPerDay: TimeInterval = 86400
    static let secondsPerHour: TimeInterval = 3600

    public struct Runs: Codable, Sendable {
        let maximoMinutos: Int
        let avisoSesionVencidaMinutos: Int
        let vigilanciaSegundos: Int
        let recuperacionSegundos: Int
        let propuestasVistasDias: Int
        let revisionMinutos: Int
        let reintentosNavegador: Int
        let recuperacionNavegadorMinutos: Int
        let inactividadMinutos: Int

        public var maximum: TimeInterval { TimeInterval(maximoMinutos) * EnginePolicy.secondsPerMinute }
        public var expiredSessionAlert: TimeInterval { TimeInterval(avisoSesionVencidaMinutos) * EnginePolicy.secondsPerMinute }
        public var watchdog: TimeInterval { TimeInterval(vigilanciaSegundos) }
        public var recoveryDelay: TimeInterval { TimeInterval(recuperacionSegundos) }
        public var proposalSeenWindow: TimeInterval { TimeInterval(propuestasVistasDias) * EnginePolicy.secondsPerDay }
        public var reviewTimeout: TimeInterval { TimeInterval(revisionMinutos) * EnginePolicy.secondsPerMinute }
        public var browserRetryDelay: TimeInterval { TimeInterval(recuperacionNavegadorMinutos) * EnginePolicy.secondsPerMinute }
        public var inactivityLimit: TimeInterval { TimeInterval(inactividadMinutos) * EnginePolicy.secondsPerMinute }
    }

    public struct JobRadar: Codable, Sendable {
        let primeraBusquedaSegundos: Int
        let vistosDias: Int
        public let revisadasPorBusqueda: Int
        public let fuertesPorLista: Int
        public let retoPorLista: Int

        public var firstDelay: TimeInterval { TimeInterval(primeraBusquedaSegundos) }
        public var seenWindow: TimeInterval { TimeInterval(vistosDias) * EnginePolicy.secondsPerDay }
    }

    public struct FreelanceRadar: Codable, Sendable {
        let primeraBusquedaSegundos: Int
        let vistosDias: Int
        public let proyectosPorLista: Int
        public let limitePropuestas: Int

        public var firstDelay: TimeInterval { TimeInterval(primeraBusquedaSegundos) }
        public var seenWindow: TimeInterval { TimeInterval(vistosDias) * EnginePolicy.secondsPerDay }
    }

    public struct Radars: Codable, Sendable {
        let revisionSegundos: Int
        let toleranciaSegundos: Int
        public let empleo: JobRadar
        public let freelance: FreelanceRadar

        public var tick: TimeInterval { TimeInterval(revisionSegundos) }
        public var tolerance: TimeInterval { TimeInterval(toleranciaSegundos) }
    }

    public struct Scheduler: Codable, Sendable {
        let revisionSegundos: Int
        let toleranciaSegundos: Int
        let primeraRevisionSegundos: Int
        public var horaLimpiezaDomingo: Int
        public var horaPostulaTu: Int
        public var horaResumenDiario: Int
        public var horaSombra: Int
        let carruselDespuesHoras: Int
        public var carruselSilencioDesde: Int
        public var carruselSilencioHasta: Int
        public var carruselHoraAlterna: Int

        public var tick: TimeInterval { TimeInterval(revisionSegundos) }
        public var tolerance: TimeInterval { TimeInterval(toleranciaSegundos) }
        public var firstTick: TimeInterval { TimeInterval(primeraRevisionSegundos) }
        public var carouselDelay: TimeInterval { TimeInterval(carruselDespuesHoras) * EnginePolicy.secondsPerHour }
    }

    public let schemaVersion: Int
    public let corridas: Runs
    public let radares: Radars
    public var programador: Scheduler

    var positiveValues: [Int] {
        [
            corridas.maximoMinutos, corridas.avisoSesionVencidaMinutos, corridas.vigilanciaSegundos, corridas.propuestasVistasDias,
            corridas.reintentosNavegador, corridas.recuperacionNavegadorMinutos, corridas.inactividadMinutos,
            radares.revisionSegundos, radares.empleo.vistosDias, radares.empleo.revisadasPorBusqueda, radares.empleo.fuertesPorLista,
            radares.freelance.vistosDias, radares.freelance.proyectosPorLista, radares.freelance.limitePropuestas,
            programador.revisionSegundos,
            programador.carruselDespuesHoras,
        ]
    }

    var hours: [Int] {
        [
            programador.horaLimpiezaDomingo, programador.horaPostulaTu, programador.horaResumenDiario, programador.horaSombra,
            programador.carruselSilencioDesde, programador.carruselSilencioHasta, programador.carruselHoraAlterna,
        ]
    }

    public static func decode(_ data: Data) throws -> EnginePolicy {
        let policy = try JSONDecoder().decode(EnginePolicy.self, from: data)
        guard policy.schemaVersion == supportedSchemaVersion else { throw ResourceFailure.unsupportedVersion(policy.schemaVersion) }
        guard policy.positiveValues.allSatisfy({ $0 > 0 }), policy.hours.allSatisfy({ (0...23).contains($0) }) else {
            throw ResourceFailure.invalidValues
        }
        return policy
    }

    public static func encoded(_ policy: EnginePolicy) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(policy)
        _ = try decode(data)
        return data
    }
}
