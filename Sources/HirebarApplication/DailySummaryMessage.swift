import Foundation
import HirebarDomain

public enum DailySummaryMessage {
    public static func build(
        today: DailySummarySnapshot, week: DailySummarySnapshot, postulaTuPending: Int, pausedAgents: [String], claudeFailedToday: Int
    ) -> String {
        let hadActivity = today.jobsTotal > 0 || today.freelanceTotal > 0
        var lines: [String] = []
        if !hadActivity {
            lines.append(String(localized: "⚠️ Hoy no se envió ninguna postulación ni propuesta."))
            lines.append(probableCause(pausedAgents: pausedAgents, claudeFailedToday: claudeFailedToday))
            lines.append("")
        }
        lines.append(String(localized: "Resumen del día"))
        lines.append(portalLines(today.jobsByPortal, label: String(localized: "Empleo hoy")))
        lines.append(portalLines(week.jobsByPortal, label: String(localized: "Empleo en la semana")))
        lines.append(portalLines(today.freelanceByPortal, label: String(localized: "Freelance hoy")))
        lines.append(String(localized: "Respuestas de clientes hoy: \(today.replies)"))
        lines.append(String(localized: "Pendientes en \"Postula tú\": \(postulaTuPending)"))
        if !pausedAgents.isEmpty {
            lines.append(String(localized: "Agentes en pausa: \(pausedAgents.joined(separator: ", "))"))
        }
        if claudeFailedToday > 0 {
            lines.append(String(localized: "Sesiones de Claude Code fallidas hoy: \(claudeFailedToday)"))
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    static func portalLines(_ byPortal: [String: Int], label: String) -> String {
        guard !byPortal.isEmpty else { return String(localized: "\(label): 0") }
        let detail = byPortal.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        let total = byPortal.values.reduce(0, +)
        return String(localized: "\(label): \(total) (\(detail))")
    }

    static func probableCause(pausedAgents: [String], claudeFailedToday: Int) -> String {
        var causes: [String] = []
        if !pausedAgents.isEmpty {
            causes.append(String(localized: "\(pausedAgents.joined(separator: ", ")) está(n) en pausa"))
        }
        if claudeFailedToday > 0 {
            causes.append(String(localized: "la sesión de Claude Code falló hoy"))
        }
        if causes.isEmpty {
            causes.append(String(localized: "nada pasó los filtros hoy, o los agentes no encontraron nada nuevo"))
        }
        return String(localized: "Causa probable: \(causes.joined(separator: "; ")).")
    }
}
