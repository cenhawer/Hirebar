import Foundation
import HirebarDomain

extension Controller {
    func announcePublications(_ batchId: String) {
        guard case .found(let log) = stores.executionState.actionLog(batch: batchId) else { return }
        let lines = PublicationReport.lines(for: log.actions, catalog: networks)
        guard !lines.isEmpty else { return }
        reply(to: .social, lines.joined(separator: "\n"))
    }

    func unpublishHelp(_ word: String?) -> String {
        guard let word, let network = networks.network(named: word), let entry = networks.entry(network) else {
            let names = networks.redes.map(\.id).joined(separator: ", ")
            return String(localized: "Dime de qué red: borra <red> (\(names)).")
        }
        let since = clock.now().addingTimeInterval(-networks.unpublishWindow)
        let published = recentPublications(on: network)
        guard let latest = published.first else {
            return String(localized: "No tengo una publicación reciente en \(entry.titulo).")
        }
        guard latest.at >= since else {
            return String(
                localized: """
                    Ya pasaron más de \(networks.ventanaBorrarHoras) horas desde la publicación en \(entry.titulo). Si igual \
                    quieres quitarla: \(latest.publishedURL ?? "")
                    """)
        }
        let links = published.filter { $0.at >= since }.compactMap(\.publishedURL).joined(separator: "\n")
        return String(localized: "Para borrar lo que publiqué en \(entry.titulo):\n\(links)\n\(entry.ayudaBorrar) Hirebar no borra por ti.")
    }

    func recentPublications(on network: ContentNetwork) -> [ActionRecord] {
        let batches = stores.batches.load().filter { $0.mode == .linkedInPublish }
        let records = batches.flatMap { batch -> [ActionRecord] in
            guard case .found(let log) = stores.executionState.actionLog(batch: batch.id) else { return [] }
            return log.actions
        }
        return records.filter { record in
            guard record.action == .publish, record.outcome == .done, record.publishedURL != nil,
                case .account(let name, _) = record.target
            else { return false }
            return ContentNetwork(rawValue: name) == network
        }.sorted { $0.at > $1.at }
    }
}

enum PublicationReport {
    static func lines(for records: [ActionRecord], catalog: NetworkCatalog) -> [String] {
        var urgent: [String] = []
        var lines: [String] = []
        for record in records where record.action == .publish {
            guard case .account(let name, _) = record.target else { continue }
            let network = catalog.title(of: ContentNetwork(rawValue: name))
            switch record.outcome {
            case .done:
                lines.append(String(localized: "Publicado en \(network): \(record.publishedURL ?? String(localized: "sin enlace"))"))
            case .pending:
                if catalog.isSessionProblem(record.reason), !urgent.contains(network) { urgent.append(network) }
                lines.append(String(localized: "No se publicó en \(network): \(record.reason ?? String(localized: "sin motivo"))"))
            case .discarded:
                continue
            }
        }
        let header = urgent.map { String(localized: "URGENTE: sesión cerrada en \($0)") }
        return header + lines
    }
}
