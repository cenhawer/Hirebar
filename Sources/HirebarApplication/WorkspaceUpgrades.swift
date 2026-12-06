import Foundation

public struct WorkspaceUpgrades: Decodable, Sendable {
    public static let fileName = "migraciones"
    static let supportedSchemaVersion = 1

    public struct FollowUpSchedule: Decodable, Sendable {
        public let horas: [Int]
        public let ventanaHoras: Int

        public init(horas: [Int], ventanaHoras: Int) {
            self.horas = horas
            self.ventanaHoras = ventanaHoras
        }
    }

    public struct FreelanceLoosening: Decodable, Sendable {
        public let quitarDeTitleNever: [String]
        public let quitarDeOffProfile: [String]
        public let agregarAStretch: [String]
        public let cupoDiarioMinimo: Int

        public init(quitarDeTitleNever: [String], quitarDeOffProfile: [String], agregarAStretch: [String], cupoDiarioMinimo: Int) {
            self.quitarDeTitleNever = quitarDeTitleNever
            self.quitarDeOffProfile = quitarDeOffProfile
            self.agregarAStretch = agregarAStretch
            self.cupoDiarioMinimo = cupoDiarioMinimo
        }
    }

    public let schemaVersion: Int
    public let freelanceMasAbierto: FreelanceLoosening
    public let seguimientoCada2Horas: FollowUpSchedule

    public init(freelanceMasAbierto: FreelanceLoosening, seguimientoCada2Horas: FollowUpSchedule) {
        schemaVersion = Self.supportedSchemaVersion
        self.freelanceMasAbierto = freelanceMasAbierto
        self.seguimientoCada2Horas = seguimientoCada2Horas
    }

    public static func decode(_ data: Data) throws -> WorkspaceUpgrades {
        let upgrades = try JSONDecoder().decode(WorkspaceUpgrades.self, from: data)
        guard upgrades.schemaVersion == supportedSchemaVersion else { throw ResourceFailure.unsupportedVersion(upgrades.schemaVersion) }
        guard upgrades.freelanceMasAbierto.cupoDiarioMinimo > 0, !upgrades.seguimientoCada2Horas.horas.isEmpty,
            upgrades.seguimientoCada2Horas.ventanaHoras > 0
        else { throw ResourceFailure.invalidValues }
        return upgrades
    }
}
