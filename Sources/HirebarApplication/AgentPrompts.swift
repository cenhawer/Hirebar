import Foundation
import HirebarDomain

struct AgentPrompts {
    let stores: Repositories
    let ai: AI
    let policy: EnginePolicy
    let networks: NetworkCatalog
    var publishOnly: [String: [ContentNetwork: Set<ContentFormat>]] = [:]

    func prompt(for batch: Batch, items: [BatchItem], owner: String) -> String {
        let base = basePrompt(for: batch, items: items, owner: owner)
        guard TaskProfiles.profile(for: batch.mode, account: stores.contentAccounts.find(batch.account)).canAct else { return base }
        return base + "\n\n" + actionLogSection(for: batch)
    }

    func actionLogSection(for batch: Batch) -> String {
        let approved = stores.executionState.approvedItems(batch: batch.id).map { item in
            "- itemId: \(item.proposal.id) · action: \(item.proposal.action.rawValue) · target: \(ExecutionApprovals.targetJSON(item.proposal.target))"
        }.joined(separator: "\n")
        let file = ActionLogFile.name(batch: batch.id)
        return """
            Registro obligatorio de acciones. Solo puedes actuar sobre esta lista aprobada; cualquier otra acción es una \
            violación y pone en pausa al agente:
            \(approved)

            Al terminar, escribe ejecuciones/\(file) con exactamente este formato (fechas ISO 8601):
            {"schemaVersion": 1, "batch": "\(batch.id)", "actions": [
              {"itemId": "<itemId de la lista>", "action": "<action de la lista>", "target": <target de la lista, igual>,
               "sentText": "<el texto que enviaste o publicaste, si hubo>", "outcome": "done | pending | discarded",
               "reason": "<motivo si no quedó done>", "at": "<fecha y hora>"\(publishedURLField(for: batch))}
            ]}
            Registra todos los elementos de la lista, también los que no enviaste. Copia itemId, action y target tal como \
            aparecen arriba.
            """
    }

    struct PromptContext {
        let batch: Batch
        let owner: String
        let now: String
        let week: String
        let browser: String
        let list: String
        let limit: String
    }

    func basePrompt(for batch: Batch, items: [BatchItem], owner: String) -> String {
        let list = items.enumerated().map { index, item in
            "\(index + 1). [\(item.kind)] \(item.platform): \(item.title)\n   \(item.url)\n   \(item.detail)"
        }.joined(separator: "\n")
        let limit =
            (stores.agents.load(AgentKind.owner(of: batch.mode)).dailyLimit.map { " Cupo diario de este agente: \($0)." } ?? "")
            + (batch.mode == .freelance
                ? " Límite de propuestas por proyecto: más de \(policy.radares.freelance.limitePropuestas) propuestas, "
                    + "descártalo (salvo encaje perfecto y menos de 1 hora de publicado)."
                : "")
        let context = PromptContext(
            batch: batch, owner: owner, now: DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short),
            week: WeekKey.of(), browser: ai.settings.kind.browserHint, list: list, limit: limit)
        switch batch.mode {
        case .followUp, .social, .portalScanJobs, .portalScanFreelance, .prospecting: return readingPrompt(context)
        case .linkedInDraft, .linkedInPublish: return contentPrompt(context)
        case .followUpSend, .jobs, .freelance: return executionPrompt(context)
        case .prospectingSend: return ""
        case .weeklyReport, .profileUpdate: return profilePrompt(context)
        case .interviewPrep: return interviewPrepPrompt(context)
        }
    }

    func readingPrompt(_ context: PromptContext) -> String {
        let batch = context.batch
        let owner = context.owner
        let now = context.now
        let week = context.week
        let browser = context.browser
        switch batch.mode {
        case .followUp:
            let fiverrLine =
                stores.config.load().isEnabled(Config.fiverr)
                ? "Revisa también Fiverr solo para leer y avisar (punto 5 de tus instrucciones)."
                : "Fiverr está apagado en Hirebar: salta el punto 5 de tus instrucciones."
            return """
                Revisión de seguimientos \(batch.id) (\(now), semana \(week)). Revisa seguimiento.json según tus \
                instrucciones. NO envíes nada: propone cada seguimiento y cada respuesta a clientes con su texto en la lista \
                entre \(ProposalParser.beginMarker) y \(ProposalParser.endMarker) al final de tu respuesta; \(owner) los \
                aprueba desde Telegram. Si no hay nada que proponer ni novedades, responde solo \(Controller.noNewsMarker). \(browser) \
                \(fiverrLine)
                \(templateCatalog(kind: .email))
                """
        case .prospecting:
            return """
                Prospección \(batch.id) (\(now), semana \(week)). Busca empresas y negocios según tus instrucciones, revisa \
                respuestas y seguimientos pendientes, y deja la lista del día en prospeccion/pendientes.json. NO envíes \
                ningún correo: \(owner) aprueba la lista desde Telegram. \(browser)

                Empresas donde \(owner) ya trabajó (no las incluyas): \(stores.profile.pastEmployers().joined(separator: ", "))

                Resultados reales de \(owner) para los correos (usa solo estos, sin inventar cifras):
                \(stores.profile.achievements().joined(separator: "\n"))

                \(clientSignaturePresentation(owner: owner))

                No escribas firma ni datos de contacto al final del correo: Gmail la agrega sola al enviarlo.
                \(templateCatalog(kind: .email))
                """
        case .social:
            return """
                Búsqueda en redes \(batch.id) (\(now), semana \(week)). Busca publicaciones de las últimas horas que ofrezcan \
                vacantes o proyectos que encajen con las habilidades de \(owner), según tus instrucciones. NO postules ni \
                escribas a nadie: propone cada hallazgo en la lista entre \(ProposalParser.beginMarker) y \
                \(ProposalParser.endMarker) al final de tu respuesta; \(owner) la aprueba desde Telegram. \(browser) Si no \
                hay nada nuevo, responde solo \(Controller.noNewsMarker).

                Habilidades de \(owner):
                \(stores.profile.load().summary)
                """
        case .portalScanJobs, .portalScanFreelance:
            return portalScanPrompt(context)
        default: return ""
        }
    }

    func portalScanPrompt(_ context: PromptContext) -> String {
        let batch = context.batch
        let owner = context.owner
        let now = context.now
        let browser = context.browser
        let agent: AgentKind = batch.mode == .portalScanJobs ? .jobs : .freelance
        let portals = stores.portals.active(for: agent).enumerated().map { index, portal in
            "\(index + 1). \(portal.name): \(portal.url)" + (portal.notes.isEmpty ? "" : "\n   Indicaciones: \(portal.notes)")
        }.joined(separator: "\n")
        let what = agent == .jobs ? "vacantes" : "proyectos freelance"
        return """
            Revisión de portales \(batch.id) (\(now)). Revisa estos portales que agregó \(owner) y busca \(what) recientes \
            que encajen con sus habilidades, según tus instrucciones. NO postules ni envíes nada: devuelve lo encontrado en \
            la lista entre \(ProposalParser.beginMarker) y \(ProposalParser.endMarker) al final de tu respuesta. Si no hay nada \
            nuevo, responde solo \(Controller.noNewsMarker). \(browser)

            Habilidades de \(owner):
            \(stores.profile.load().summary)

            \(portals)
            """
    }

    func contentPrompt(_ context: PromptContext) -> String {
        let batch = context.batch
        let owner = context.owner
        let now = context.now
        let browser = context.browser
        switch batch.mode {
        case .linkedInDraft:
            let account = stores.contentAccounts.find(batch.account) ?? stores.contentAccounts.defaultAccount()
            let note = stores.contentAccounts.takeChangeRequest(account)
            let change = note.isEmpty ? "" : "\n\nCambio que pidió \(owner) sobre el borrador anterior: \(note)"
            let performance = """
                \n\nEsta vez toca revisar el rendimiento de la cuenta (sección 0 de tus instrucciones) en cada red \
                de la ficha, con una sola tabla en \(account.relativeFolder)/rendimiento.md. \(browser)
                """
            let review = stores.contentAccounts.needsPerformanceCheck(account) ? performance : ""
            return """
                Contenido \(batch.id) (\(now)). Prepara UNA publicación para esta cuenta según tus instrucciones. \
                NO publiques nada: Hirebar la publica después, cuando \(approval(account, owner: owner)).\(review)

                \(accountSheet(account))\(change)
                \(templateCatalog(kind: .post))
                """
        case .linkedInPublish:
            let found = stores.contentAccounts.find(batch.account) ?? stores.contentAccounts.defaultAccount()
            let account = RetryPublish.limited(found, to: publishOnly[found.id])
            let approved = batch.isManual ? "\(owner) respondió \"publica\" en Telegram" : "la cuenta tiene \"Publicar solo\" prendido"
            return """
                Publicar \(batch.id) (\(now)). La publicación está aprobada: \(approved). Publica en cada red de la lista \
                aprobada de abajo, según tus instrucciones, con la carpeta \(account.relativeFolder): los elementos "post" con \
                EXACTAMENTE la sección de esa red en borrador.md y las imágenes de laminas/ (los .png, en orden); los \
                elementos "video" con video/reel.mp4 y la sección de esa red en video/texto.md. Antes de publicar en cada red, \
                revisa que la sesión \
                abierta sea la de esa cuenta:
                \(networkLines(account))
                \(browser)
                """
        default: return ""
        }
    }

    func publishedURLField(for batch: Batch) -> String {
        batch.mode == .linkedInPublish ? #", "publishedURL": "<enlace de la publicación, si quedó done>""# : ""
    }

    func executionPrompt(_ context: PromptContext) -> String {
        let batch = context.batch
        let owner = context.owner
        let now = context.now
        let browser = context.browser
        let list = context.list
        let limit = context.limit
        switch batch.mode {
        case .followUpSend:
            return """
                Envío de seguimientos \(batch.id) (\(now)). \(owner) aprobó desde Telegram estos seguimientos: envíalos YA, \
                cada uno con exactamente el texto aprobado, según tus instrucciones. \(browser)

                \(list)
                """
        case .jobs:
            return """
                Lote \(batch.id) (\(now)). \(owner) respondió SÍ desde Telegram: postúlalo YA a estas vacantes, \
                sin pedirle más confirmación, siguiendo tus instrucciones (perfil.md y las reglas de empleo). \(browser)\(limit)

                \(list)
                \(resumeAttachmentsSection())
                """
        case .freelance:
            return """
                Lote \(batch.id) (\(now)). \(owner) respondió SÍ desde Telegram: analiza la competencia, redacta y ENVÍA YA \
                la propuesta de cada uno de estos proyectos, sin pedirle más confirmación, siguiendo tus instrucciones \
                (perfil.md y las reglas de propuestas). \(browser)\(limit)

                \(list)
                """
        default: return ""
        }
    }

    func profilePrompt(_ context: PromptContext) -> String {
        let batch = context.batch
        let owner = context.owner
        let now = context.now
        let week = context.week
        switch batch.mode {
        case .weeklyReport:
            return """
                Informe semanal \(batch.id) (\(now)). Cierra la semana \(week): analiza las métricas y los registros \
                de cada agente según tus instrucciones y escribe el informe. Solo analizas: no cambies playbooks, \
                perfiles ni configuración, y no propongas cambios automáticos; \(owner) decide qué ajustar.
                """
        case .profileUpdate:
            let request = stores.profile.changeRequests()
            let what =
                request.isEmpty ? "No hay cambios nuevos: solo regenera las hojas de vida." : "Cambios que pidió \(owner):\n\(request)"
            return """
                Actualizar perfil \(batch.id) (\(now)). Actualiza perfil.json y perfil.md y regenera las hojas de vida en HTML \
                según tus instrucciones. No necesitas el navegador.

                \(what)
                """
        default: return ""
        }
    }

    func resumeAttachmentsSection() -> String {
        let attachments = stores.profile.resumeAttachments()
        guard !attachments.isEmpty else { return "" }
        let list = attachments.map { "- \($0.variant.title): \($0.fileReference)" }.joined(separator: "\n")
        return """

            Hojas de vida disponibles para adjuntar (si una vacante pide `draftEmail`, usa el `fileReference` de la que \
            mejor se parezca a la vacante tal cual, como `content` del adjunto; no calcules ningún hash):
            \(list)
            """
    }

    func templateCatalog(kind: TemplateKind) -> String {
        let templates = stores.contentTemplates.of(kind: kind)
        guard !templates.isEmpty else { return "" }
        let list = templates.map { template in
            "- \(template.title) · cuándo usarla: \(template.whenToUse)\n  Esqueleto: \(template.skeleton)"
        }.joined(separator: "\n")
        return """

            Plantillas guardadas (usa la que mejor encaje como estructura, adaptando el texto al caso; si ninguna encaja, \
            redacta libre con la receta de siempre; anota en tu respuesta cuál usaste o "ninguna"):
            \(list)
            """
    }

    static func statusText(for mode: Mode, count: Int, since hour: String) -> String {
        switch mode {
        case .followUp: return "revisando seguimientos (desde \(hour))"
        case .followUpSend: return "enviando \(count) seguimientos aprobados (desde \(hour))"
        case .weeklyReport: return "armando el informe semanal (desde \(hour))"
        case .prospecting: return "buscando empresas y negocios (desde \(hour))"
        case .prospectingSend: return "enviando correos aprobados (desde \(hour))"
        case .social: return "buscando en redes (desde \(hour))"
        case .linkedInDraft: return "preparando una publicación con imágenes (desde \(hour))"
        case .linkedInPublish: return "publicando en redes (desde \(hour))"
        case .jobs: return "haciendo \(count) postulaciones (desde \(hour))"
        case .freelance: return "haciendo \(count) propuestas (desde \(hour))"
        case .profileUpdate: return "actualizando tu perfil y hojas de vida (desde \(hour))"
        case .portalScanJobs: return "revisando tus portales de empleo (desde \(hour))"
        case .portalScanFreelance: return "revisando tus portales freelance (desde \(hour))"
        case .interviewPrep: return "preparando una entrevista (desde \(hour))"
        }
    }
}
