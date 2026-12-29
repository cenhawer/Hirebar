import Foundation
import HirebarDomain

private let log = Log(.ai)

@MainActor
public final class Controller {
    let targetRules: TargetRules
    public let networks: NetworkCatalog
    public var policy: EnginePolicy
    lazy var executionGuard = ExecutionGuard(
        store: stores.executionState,
        alerts: TelegramExecutionAlerts(notifiers: { [weak self, notifier] in self?.notifier(for: $0) ?? notifier }, agents: stores.agents),
        rules: targetRules)
    var unsavedPauses: [AgentID: AgentPause] = [:]
    var browserRetries: [String: Int] = [:]
    var publishOnly: [String: [ContentNetwork: Set<ContentFormat>]] = [:]
    public let chat: ChatChannel
    public let email: EmailSender
    public let notifier: Notifier
    public internal(set) var channel: ChannelSetup
    public internal(set) var emailChannel: EmailChannelSetup
    public let socialChat: ChatChannel?
    let socialNotifier: Notifier?
    public internal(set) var socialChannel: SocialChannelSetup
    public weak var scheduler: Scheduler?
    public weak var jobRadar: JobRadar?
    public weak var freelanceRadar: FreelanceRadar?

    let clock: Clock
    let aiRunner: AIRunner
    let media: MediaRenderer
    let voice: VoiceSynthesizer?
    public let stores: Repositories
    let release: GitHubReleaseSettings?
    public var availableUpdate: UpdateInfo?

    public init(stores: Repositories, adapters: EngineAdapters) {
        let resources = adapters.resources
        clock = adapters.clock
        aiRunner = adapters.aiRunner
        media = adapters.media
        voice = adapters.voice
        targetRules = resources.targetRules
        networks = resources.networks
        policy = resources.policy
        release = resources.release
        commandParser = resources.commands.map(CommandParser.init)
        chat = adapters.chat
        email = adapters.email
        self.stores = stores
        notifier = Notifier(chat: adapters.chat, desktop: adapters.desktop, config: stores.config, batches: stores.batches)
        channel = ChannelSetup(settings: resources.channel, chat: adapters.chat, configs: stores.config, clock: clock)
        emailChannel = EmailChannelSetup(oauth: adapters.googleOAuth, configs: stores.config)
        socialChat = adapters.socialChat
        socialNotifier = adapters.socialChat.map {
            Notifier(chat: $0, desktop: adapters.desktop, config: stores.config, batches: stores.batches, destination: .social)
        }
        socialChannel = SocialChannelSetup(settings: resources.channel, chat: adapters.socialChat, configs: stores.config, clock: clock)
        channel.onOwnerDropped = { [weak self] in self?.socialChannel.ownerChanged() }
    }

    public func updatePolicy(_ newPolicy: EnginePolicy) {
        policy = newPolicy
    }

    public func notifier(for destination: ChatDestination) -> Notifier {
        guard destination == .social, socialChannel.isConnected, let socialNotifier else { return notifier }
        return socialNotifier
    }

    func chat(for destination: ChatDestination) -> ChatChannel {
        notifier(for: destination).chat
    }

    public func checkForUpdate(current: String, fetcher: WebPageFetcher) {
        guard let release else { return }
        Task { @MainActor in
            self.availableUpdate = await UpdateChecker.check(settings: release, current: current, fetcher: fetcher)
        }
    }

    public var ai: AI { AI(settings: stores.config.load().aiEngine) }
    var prompts: AgentPrompts { AgentPrompts(stores: stores, ai: ai, policy: policy, networks: networks, publishOnly: publishOnly) }
    var commandParser: CommandParser?
    nonisolated static let noNewsMarker = "SIN_NOVEDADES"

    public var onStatusChange: ((String) -> Void)?
    public private(set) var status = String(localized: "en espera")
    var queue: [(Batch, [BatchItem])] = []
    var running: AIRun?
    var runningBatch: String?
    var runningMode: Mode?
    var runningAccount: String?
    var runStarted: Date?
    var watchdog: ScheduledWork?
    var lastAuthAlert: Date?
    var reviewInFlight = false

    public var isIdle: Bool { running == nil && queue.isEmpty && !reviewInFlight }
    public var runningAgent: AgentKind? { runningMode.map(AgentKind.owner) }

    public func start() {
        if watchdog == nil {
            watchdog = clock.every(policy.corridas.watchdog, tolerance: 0) { [weak self] in self?.stopIfStuck() }
        }
        stores.workspace.prepare()
        chat.onMessage = { [weak self] message in self?.handle(message, from: .work) }
        chat.onTokenStateChange = { [weak self] in self?.channel.tokenStateChanged() }
        chat.start()
        socialChat?.onMessage = { [weak self] message in self?.handle(message, from: .social) }
        socialChat?.onTokenStateChange = { [weak self] in self?.socialChannel.tokenStateChanged() }
        socialChat?.start()
        Task { @MainActor [weak self] in
            await self?.channel.completeMissingDetails()
            await self?.socialChannel.completeMissingDetails()
        }
        clock.after(policy.corridas.recoveryDelay) { [weak self] in self?.recoverInterrupted() }
    }

    func setStatus(_ text: String) {
        status = text
        onStatusChange?(text)
    }

    var replies: ((String) -> Void)?
    var questions: ((String, [[(String, String)]]) -> Void)?

    func reply(_ text: String) {
        reply(to: .work, text)
    }

    func reply(to destination: ChatDestination, _ text: String) {
        if let replies { replies(text) } else { notifier(for: destination).tell(text) }
    }

    func askPerson(_ text: String, buttons: [[(String, String)]], to destination: ChatDestination = .work) {
        if let questions {
            questions(text, buttons)
            return
        }
        let target = notifier(for: destination)
        guard target.canUseTelegram else {
            target.tell(text)
            return
        }
        target.chat.send(text, chatId: target.chatId, buttons: buttons)
    }

    public func autoApprove(_ batch: Batch) {
        approve(batch, picks: [], approvedBy: .autoSend)
    }

    func approve(_ found: Batch?, picks: [Int], approvedBy: Approver = .person) {
        guard var batch = found else {
            reply(String(localized: "No tengo listas pendientes de las últimas 24 horas."))
            return
        }
        guard batch.status == .pending else {
            let reasonSuffix = batch.statusReason.map { " (\($0))" } ?? ""
            reply(String(localized: "Esa lista ya está \(batch.status.rawValue)\(reasonSuffix)."))
            return
        }
        let chosen =
            picks.isEmpty
            ? batch.items
            : picks.filter { $0 >= 1 && $0 <= batch.items.count }.map { batch.items[$0 - 1] }
        guard !chosen.isEmpty else {
            reply(String(localized: "Esos números no están en la lista (van del 1 al \(batch.items.count))."))
            return
        }
        guard let ready = approvedWithinQuota(chosen, from: batch, approvedBy: approvedBy) else { return }
        batch.status = .running
        batch.items = ready
        stores.batches.upsert(batch)
        stores.metrics.bump(batch.mode, "aprobados", ready.count)
        if let id = batch.messageId { chat.removeButtons(chatId: stores.config.load().chatId, messageId: id) }
        queue.append((batch, ready))
        if running == nil {
            runNext()
        } else {
            reply(String(localized: "Anotado: \(ai.capitalizedName) está terminando otra lista y sigue con esta."))
        }
    }

    public func runScheduled(_ mode: Mode, manual: Bool = false, account: String? = nil) {
        if mode == .linkedInDraft && account == nil {
            let today = Date()
            let accounts = stores.contentAccounts.enabled().filter { manual || $0.runs(on: today) }
            if accounts.isEmpty && manual {
                reply(
                    to: .of(mode),
                    String(localized: "No tienes cuentas de contenido prendidas. Agrégalas en Ajustes → Cuentas de contenido."))
            }
            for item in accounts { runScheduled(mode, manual: manual, account: item.id) }
            return
        }
        if Scheduler.isIdlePortalScan(mode, portals: stores.portals) {
            let agentName = stores.agents.load(AgentKind.owner(of: mode)).name
            if manual {
                reply(to: .of(mode), String(localized: "No tienes portales propios activos. Agrégalos en Ajustes → \(agentName)."))
            }
            return
        }
        let alreadyRunning = runningMode == mode && runningAccount == account
        if alreadyRunning || queue.contains(where: { $0.0.mode == mode && $0.0.account == account }) {
            if manual { reply(to: .of(mode), String(localized: "Eso ya está en curso.")) }
            return
        }
        let batch = Batch(mode: mode, status: .running, manual: manual, account: account)
        if TaskProfiles.profile(for: mode, account: stores.contentAccounts.find(account)).canAct {
            guard prepareScheduledExecution(batch, manual: manual) else { return }
        }
        stores.batches.upsert(batch)
        if manual && mode == .linkedInDraft {
            let ahead = queue.prefix { $0.0.mode == .linkedInDraft && $0.0.isManual }.count
            queue.insert((batch, []), at: ahead)
        } else {
            queue.append((batch, []))
        }
        let accountTitle = stores.contentAccounts.find(account)?.title ?? String(localized: "tu cuenta")
        if manual {
            switch mode {
            case .weeklyReport: reply(to: .of(mode), String(localized: "Preparando el informe semanal; te lo mando al terminar."))
            case .linkedInDraft:
                reply(
                    to: .of(mode),
                    String(
                        localized: """
                            Armando la publicación para \(accountTitle) con sus imágenes; te la mando antes de publicar \
                            nada.
                            """)
                        + (running == nil ? "" : String(localized: " Empieza apenas termine lo que está corriendo ahora.")))
            case .linkedInPublish:
                reply(
                    to: .of(mode),
                    String(localized: "Publicando en \(accountTitle) la publicación que aprobaste; te confirmo al terminar."))
            case .followUp:
                reply(to: .of(mode), String(localized: "Revisando seguimientos ahora; te aviso si escribo a algún cliente."))
            case .prospectingSend: reply(to: .of(mode), String(localized: "Enviando los correos aprobados; te confirmo al terminar."))
            case .social: reply(to: .of(mode), String(localized: "Buscando vacantes publicadas en redes; te aviso si encuentro algo."))
            case .prospecting:
                reply(to: .of(mode), String(localized: "Buscando empresas y negocios para escribirles; te mando la lista al terminar."))
            case .profileUpdate:
                reply(to: .of(mode), String(localized: "Actualizando tu perfil y tus hojas de vida; te mando los PDF al terminar."))
            default: break
            }
        }
        if running == nil { runNext() }
    }

    func stopIfStuck() {
        guard let run = running, run.isRunning, let started = runStarted else { return }
        if run.secondsSinceProgress > policy.corridas.inactivityLimit {
            let hint = run.lastOutputLine().map { line in ": \(line)" } ?? ""
            log.write("IA: lote \(runningBatch ?? "?") sin avance\(hint)")
            run.stop()
            if let batchId = runningBatch { aiRunner.cleanupBrowserTabs(runId: batchId) }
            return
        }
        guard Date().timeIntervalSince(started) > policy.corridas.maximum else { return }
        log.write("IA: lote \(runningBatch ?? "?") lleva más de 1 hora, se detiene")
        run.stop()
        if let batchId = runningBatch { aiRunner.cleanupBrowserTabs(runId: batchId) }
    }

    func recoverInterrupted() {
        let since = Date().addingTimeInterval(-24 * 3600)
        for var batch in stores.batches.load() where batch.status == .running {
            aiRunner.cleanupBrowserTabs(runId: batch.id)
            if !batch.items.isEmpty && batch.created > since && batch.mode.hasItems {
                batch.status = .pending
                stores.batches.upsert(batch)
                let title = String(
                    localized: "Quedaron sin terminar estas \(Self.noun(for: batch.mode)) (la Mac se durmió o se cerró la app)")
                let footer = String(localized: "Responde \"si\" para reintentar, \"si 1 3\" para elegir o \"no\" para descartar.")
                notifier.announce(batch, title: title, footer: footer)
            } else {
                batch.status = .interrupted
                stores.batches.upsert(batch)
            }
        }
    }
}
