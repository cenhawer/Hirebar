import Foundation
import HirebarDomain

extension Controller {
    nonisolated static let switchWords: Set<String> = ["on", "off", "si", "no"]
    nonisolated static let onWords: Set<String> = ["on", "si"]

    nonisolated static var socialHelp: String {
        String(
            localized: """
                Comandos de redes:
                post: arma ya una publicación con imágenes (o "post <cuenta>")
                publica <cuenta>: sube la publicación que te mandé
                video <cuenta>: vuelve a mandar la vista previa sin voz y el guion
                (nota de voz): leyendo el guion; te devuelvo el video con tu voz
                rearmar <cuenta>: rehace el video con la última nota de voz
                borra <red>: te paso el enlace para borrar a mano lo que se publicó ahí hace poco (ej: borra tiktok)
                estado: qué está haciendo el agente de Contenido
                corre: corre ya las tareas de Contenido
                agente on / off: prende o apaga Contenido
                practica si / no: modo práctica de Contenido
                reanudar: saca a Contenido de la pausa
                """)
    }

    func goTo(_ destination: ChatDestination) -> String {
        switch destination {
        case .social:
            let bot = socialChannel.botUsername
            return bot.isEmpty
                ? String(localized: "Eso es de redes: conecta el bot de redes en Ajustes → Telegram y avisos.")
                : String(localized: "Eso es de redes: escríbelo a @\(bot).")
        case .work:
            let bot = stores.config.load().botUsername
            return bot.isEmpty
                ? String(localized: "Eso va por el bot de trabajo.")
                : String(localized: "Eso va por el bot de trabajo: escríbelo a @\(bot).")
        }
    }

    func performSocial(_ command: ParsedCommand, audio message: ChatMessage) {
        switch command.kind {
        case .voiceNote, .publish, .publishApprove, .publishSkip, .post, .video, .remake, .unpublish:
            performSocialContent(command, audio: message)
        case .status, .runAgent, .agentSwitch, .practice, .resume, .keepPaused: performSocialAgent(command)
        case .help: reply(to: .social, Self.socialHelp)
        default: reply(to: .social, goTo(.work))
        }
    }

    func performSocialContent(_ command: ParsedCommand, audio message: ChatMessage) {
        switch command.kind {
        case .voiceNote:
            guard let fileId = message.audioFileId else { return }
            handleRecording(fileId: fileId, ext: message.audioExtension, size: (message.audioBytes, message.audioSeconds), to: .social)
        default: performContent(command, to: .social)
        }
    }

    func performSocialAgent(_ command: ParsedCommand) {
        switch command.kind {
        case .status: reply(to: .social, contentStatusReport())
        case .runAgent: if isContent(command.rest) { runAgentNow(.content) }
        case .agentSwitch: switchContent(command.words)
        case .practice: practiceContent(command.words)
        case .resume: if isContent(command.argument ?? command.rest) { resumeAgent(named: AgentKind.content.rawValue, to: .social) }
        case .keepPaused: if isContent(command.argument ?? "") { keepPaused(named: AgentKind.content.rawValue, to: .social) }
        default: break
        }
    }

    func isContent(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let kind = stores.agents.parse(trimmed), kind != .content else { return true }
        reply(to: .social, goTo(.work))
        return false
    }

    func switchContent(_ words: [String]) {
        guard let value = words.last, Self.switchWords.contains(value), isContent(words.dropLast().joined(separator: " ")) else {
            if words.last.map(Self.switchWords.contains) != true {
                reply(to: .social, String(localized: "Escribe: agente on / off"))
            }
            return
        }
        let on = Self.onWords.contains(value)
        stores.agents.update(.content) { $0.enabled = on }
        let state = on ? String(localized: "prendido") : String(localized: "apagado")
        reply(to: .social, String(localized: "\(stores.agents.load(.content).name): \(state)."))
    }

    func practiceContent(_ words: [String]) {
        if let value = words.last, Self.switchWords.contains(value) {
            guard isContent(words.dropLast().joined(separator: " ")) else { return }
            Practice.set(.content, on: Self.onWords.contains(value), from: Self.practiceOrigin, agents: stores.agents)
        } else if !words.isEmpty {
            guard isContent(words.joined(separator: " ")) else { return }
        }
        let agent = stores.agents.load(.content)
        let mode = agent.practice ? String(localized: "en práctica") : String(localized: "real")
        reply(to: .social, String(localized: "Modo práctica · \(agent.name): \(mode)\nCambiar: \"practica si\", \"practica no\"."))
    }

    func contentStatusReport() -> String {
        let line = agentsReport().split(separator: "\n").first { $0.hasPrefix(stores.agents.load(.content).name) }
        return String(localized: "\(ai.capitalizedName): \(status)") + "\n\n" + (line.map(String.init) ?? "")
    }
}
