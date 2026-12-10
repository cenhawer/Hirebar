import Foundation
import HirebarDomain

private let log = Log(.telegram)

extension Controller {
    public func sendTestMessage() {
        notifier.tell(String(localized: "Aviso de prueba: tu celular ya recibe Hirebar.\n\n") + statusReport())
    }

    public func sendSocialTestMessage() {
        notifier(for: .social).tell(String(localized: "Aviso de prueba: tu celular ya recibe el bot de redes."))
    }

    public static var welcome: String {
        String(
            localized: """
                Listo, este chat quedó vinculado a Hirebar y solo atiende tu cuenta. Te avisaré aquí cada vez \
                que aparezcan\u{20}
                """)
            + String(localized: "proyectos o vacantes para ti.\n\n") + help
    }

    nonisolated static let pairingReply = String(localized: "Recibido. Confirma tu nombre en la Mac, en Ajustes → Telegram y avisos.")

    nonisolated static var socialWelcome: String {
        String(localized: "Listo, este chat queda solo para contenido. Te mando aquí borradores, videos y avisos de esa cuenta.")
            + "\n\n" + socialHelp
    }

    func admits(_ message: ChatMessage, from destination: ChatDestination = .work) -> Bool {
        guard let sender = message.sender else {
            log.write("Telegram: ignorado un mensaje sin remitente")
            return false
        }
        switch destination {
        case .work: return admitsWork(sender, text: message.text)
        case .social: return admitsSocial(sender)
        }
    }

    func admitsWork(_ sender: ChannelSender, text: String) -> Bool {
        guard stores.config.load().channelOwner != nil else {
            if channel.offer(sender, text: text) {
                chat.send(Self.pairingReply, chatId: sender.chatId)
            } else {
                log.write("Telegram: ignorado un mensaje fuera de la vinculación")
            }
            return false
        }
        switch channel.admit(sender) {
        case .allowed:
            return true
        case .notOwner:
            log.write("Telegram: ignorado un mensaje de otra cuenta")
            return false
        case .tooMany:
            log.write("Telegram: ignorado un mensaje por superar el límite por minuto")
            return false
        }
    }

    func admitsSocial(_ sender: ChannelSender) -> Bool {
        if socialChannel.isConnected {
            switch socialChannel.admit(sender) {
            case .allowed: return true
            case .notOwner:
                log.write("Telegram: ignorado un mensaje de otra cuenta en el bot de redes")
                return false
            case .tooMany:
                log.write("Telegram: ignorado un mensaje por superar el límite por minuto en el bot de redes")
                return false
            }
        }
        if socialChannel.connect(sender, welcome: Self.socialWelcome) { return false }
        log.write("Telegram: ignorado un mensaje fuera de la vinculación en el bot de redes")
        return false
    }

    public func statusReport() -> String {
        String(
            localized: """
                \(ai.capitalizedName): \(status)
                Cupos: \(stores.quotas.summary())
                Búsqueda freelance: \(freelanceRadar?.status ?? "")
                Búsqueda de empleo: \(jobRadar?.status ?? "")

                \(agentsReport())
                """)
    }

    public func pauseReason(of kind: AgentKind) -> String? {
        pauseReason(of: kind, among: executionGuard.pauses())
    }

    public func pauseReasons() -> [AgentKind: String] {
        let pauses = executionGuard.pauses()
        let reasons = AgentKind.allCases.compactMap { kind in pauseReason(of: kind, among: pauses).map { (kind, $0) } }
        return Dictionary(uniqueKeysWithValues: reasons)
    }

    func pauseReason(of kind: AgentKind, among pauses: [AgentPause]) -> String? {
        let agent = AgentID(rawValue: kind.rawValue)
        return (pauses.first { $0.agent == agent } ?? unsavedPauses[agent]).map { String(localized: "lista \($0.batch) (\($0.reason))") }
    }

    @discardableResult
    public func resumeAgent(_ kind: AgentKind) -> Bool {
        let agent = AgentID(rawValue: kind.rawValue)
        guard activePause(of: agent) != nil else { return false }
        unsavedPauses[agent] = nil
        do {
            try executionGuard.resume(agent)
            log.write("Verificación: \(stores.agents.load(kind).name) reanudado por la persona")
            return true
        } catch {
            log.write("Verificación: no pude reanudar \(kind.rawValue): \(error.localizedDescription)")
            return false
        }
    }

    func resumeAgent(named name: String, to destination: ChatDestination = .work) {
        guard let kind = stores.agents.parse(name) else {
            reply(to: destination, String(localized: "Escribe: reanudar <empleo | freelance | clientes | contenido | perfil | analista>"))
            return
        }
        let agentName = stores.agents.load(kind).name
        if resumeAgent(kind) {
            let since = Date().addingTimeInterval(-24 * 3600)
            let waiting = stores.batches.load().filter {
                $0.status == .pending && $0.created > since && AgentKind.owner(of: $0.mode) == kind && $0.mode.hasItems
            }
            let lists = waiting.map(\.id).joined(separator: ", ")
            let pending = String(
                localized: "Estas listas siguen pendientes y no se ejecutan solas: \(lists). Responde \"si\" a cada una para ejecutarla.")
            reply(
                to: destination,
                waiting.isEmpty ? String(localized: "\(agentName) reanudado.") : String(localized: "\(agentName) reanudado. \(pending)"))
        } else {
            reply(to: destination, String(localized: "\(agentName) no estaba en pausa."))
        }
    }

    func keepPaused(named name: String, to destination: ChatDestination = .work) {
        guard let kind = stores.agents.parse(name) else {
            reply(to: destination, String(localized: "El agente sigue en pausa."))
            return
        }
        reply(
            to: destination,
            String(
                localized: """
                    \(stores.agents.load(kind).name) sigue en pausa. Escribe \"reanudar \(kind.rawValue)\" cuando \
                    quieras.
                    """))
    }
}
