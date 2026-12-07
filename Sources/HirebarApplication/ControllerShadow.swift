import Foundation
import HirebarDomain

private let log = Log(agent: .jobs)

public enum ShadowChoice: String, Sendable {
    case activate = "activar"
    case keep = "seguir"
}

extension Controller {
    public func sendShadowSummaryIfDue(hour: Int) {
        let now = clock.now()
        let rules = stores.profile.effectiveSearch().jobs.rules
        guard var state = stores.shadow.load(), state.summaryDue(at: now, days: rules.shadowDays, hour: hour) else { return }
        askPerson(Self.shadowSummary(state, now: now, sample: rules.shadowSample), buttons: Self.shadowButtons(verb: shadowVerb))
        state.summarySentAt = now
        saveShadow(state)
    }

    var shadowVerb: String {
        commandParser?.vocabulary.verbs[CommandKind.shadowRules.rawValue]?.first ?? CommandKind.shadowRules.rawValue
    }

    nonisolated static func shadowButtons(verb: String) -> ChatButtons {
        [
            [(String(localized: "Activar"), "\(verb):\(ShadowChoice.activate.rawValue)")],
            [(String(localized: "Seguir en sombra"), "\(verb):\(ShadowChoice.keep.rawValue)")],
        ]
    }

    nonisolated static func shadowSummary(_ state: ShadowState, now: Date, sample size: Int) -> String {
        func lines(_ entries: [ShadowEntry]) -> String {
            guard !entries.isEmpty else { return String(localized: "(ninguna)") }
            return entries.enumerated().map { index, entry in
                let why = entry.rule.isEmpty ? entry.reason : "\(entry.rule): \(entry.reason)"
                return "\(index + 1). \(entry.portal) · \(entry.title) · \(why)\n\(entry.url)"
            }.joined(separator: "\n")
        }
        let entering = state.sample(.newOnly, size: size)
        let leaving = state.sample(.currentOnly, size: size)
        return [
            String(localized: "Modo sombra: \(state.evaluated) vacantes evaluadas con los dos juegos de reglas."),
            String(localized: "Pasan con las reglas actuales: \(state.passCurrent). Con las nuevas: \(state.passNew)."),
            String(
                localized: """
                    Postulaciones estimadas por semana: \(state.perWeek(state.passCurrent, until: now)) con las actuales, \
                    \(state.perWeek(state.passNew, until: now)) con las nuevas.
                    """),
            String(localized: "Entran con las nuevas (\(entering.count)):") + "\n" + lines(entering),
            String(localized: "Salen con las nuevas (\(leaving.count)):") + "\n" + lines(leaving),
            String(localized: "\"Activar\" usa solo las reglas nuevas; \"Seguir en sombra\" mide otro periodo."),
        ].joined(separator: "\n\n")
    }

    func chooseShadow(_ argument: String) {
        let now = clock.now()
        var state = stores.shadow.load() ?? ShadowState(startedAt: now)
        switch ShadowChoice(rawValue: argument.trimmingCharacters(in: .whitespaces)) {
        case .activate:
            state.activate()
            saveShadow(state)
            log.write("Empleo: reglas nuevas activadas")
            reply(String(localized: "Listo: el radar usa solo las reglas nuevas y la vista de sombra quedó apagada."))
        case .keep:
            state.restart(at: now)
            saveShadow(state)
            let days = stores.profile.effectiveSearch().jobs.rules.shadowDays
            reply(String(localized: "Sigue en sombra: mido otros \(days) días y te vuelvo a mandar el resumen."))
        case nil:
            reply(
                state.isShadow
                    ? String(localized: "El radar está en modo sombra: compara las reglas actuales con las nuevas.")
                    : String(localized: "El radar usa las reglas nuevas."))
        }
    }

    func saveShadow(_ state: ShadowState) {
        do {
            try stores.shadow.save(state)
        } catch {
            log.write("No pude guardar sombra.json: \(error.localizedDescription)")
        }
    }

    func recordAgentDiscards(batch batchId: String, verification: ExecutionVerification?) {
        guard let verification, let batch = stores.batches.find(id: batchId) else { return }
        var misses: [ScannerMiss] = []
        for verdict in verification.verdicts where verdict.status == .authorized {
            guard let record = verdict.record else { continue }
            guard record.outcome == .discarded else { continue }
            switch AgentDiscard.classify(reason: record.reason) {
            case .agentRule(let rule):
                stores.metrics.bump(.jobs, rule.metricKey)
            case .scannerMiss(let rule):
                let item = batch.items.first { $0.id == record.itemId }
                misses.append(
                    ScannerMiss(
                        title: item?.title ?? record.itemId, url: item?.url ?? record.target.displayText, rule: rule,
                        reason: record.reason ?? ""))
            }
        }
        guard !misses.isEmpty else { return }
        stores.metrics.bump(.jobs, Self.scannerMissKey, misses.count)
        stores.metrics.recordScannerMisses(misses, week: WeekKey.of(clock.now()))
        log.write("Empleo: \(misses.count) descarte(s) del agente que el escáner debió hacer (lote \(batchId))")
    }

    nonisolated static let scannerMissKey = "fallos_escaner"
}
