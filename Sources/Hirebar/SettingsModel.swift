import AppKit
import HirebarAI
import HirebarApplication
import HirebarDomain
import HirebarNotifications
import HirebarPortals
import HirebarStorage
import HirebarTelegram
import SwiftUI

enum SettingsPage: Hashable {
    case agent(AgentKind)
    case profile
    case skills
    case search
    case content
    case engine
    case channel
    case email
    case templates
}

final class SettingsWindowController {
    private let model: SettingsModel
    let channel: ChannelSettingsModel
    let social: SocialChannelSettingsModel
    let email: EmailSettingsModel
    let voice: VoiceSettingsModel

    init(engine: Engine) {
        model = SettingsModel(
            agentRepository: engine.controller.stores.agents, profileRepository: engine.controller.stores.profile,
            contentAccountRepository: engine.controller.stores.contentAccounts, networks: engine.controller.networks)
        channel = ChannelSettingsModel(engine: engine)
        social = SocialChannelSettingsModel(engine: engine)
        email = EmailSettingsModel(engine: engine)
        voice = VoiceSettingsModel(setup: engine.voiceSetup, accounts: engine.controller.stores.contentAccounts)
        voice.onVoiceChange = { [model] in model.refreshVoices() }
    }
    private var window: NSWindow?

    var onSaved: (() -> Void)? {
        get { model.onSaved }
        set { model.onSaved = newValue }
    }

    func show(_ page: SettingsPage? = nil) {
        model.reload()
        voice.reload()
        if let page { model.selection = page }
        if window == nil {
            let controller = NSHostingController(
                rootView: SettingsView(model: model, channel: channel, social: social, email: email, voice: voice))
            let window = NSWindow(contentViewController: controller)
            window.title = String(localized: "Ajustes de Hirebar")
            window.setContentSize(NSSize(width: 820, height: 560))
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

@Observable
final class SettingsModel {
    let agentRepository: AgentRepository
    let profileRepository: ProfileRepository
    let contentAccountRepository: ContentAccountRepository
    let networks: NetworkCatalog

    init(
        agentRepository: AgentRepository, profileRepository: ProfileRepository,
        contentAccountRepository: ContentAccountRepository, networks: NetworkCatalog
    ) {
        self.agentRepository = agentRepository
        self.profileRepository = profileRepository
        self.contentAccountRepository = contentAccountRepository
        self.networks = networks
    }

    var agents: [AgentSettings] = []
    var sources: [String: Bool] = [:]
    var skills: [EditableSkill] = []
    var profileDocument = ProfileDocument()
    var searchProfileText = ""
    var portals: [CustomPortal] = []
    var contentAccounts: [EditableAccount] = []
    var contentTemplates: [EditableTemplate] = []
    var engine = AIEngineSettings()
    var engineCheck: String?
    var engineCheckOK = false
    var checkingEngine = false
    var selection: SettingsPage? = .agent(.jobs)
    var message: String?

    var onSaved: (() -> Void)?

    func reload() {
        agents = AgentStore.all()
        let config = Config.load()
        sources = Dictionary(uniqueKeysWithValues: (Config.jobSources + Config.freelanceSources).map { ($0, config.isEnabled($0)) })
        skills = Profile.load().skills.map { EditableSkill(skill: $0) }
        profileDocument = profileRepository.document()
        searchProfileText = String(data: profileRepository.effectiveSearch().encoded() ?? Data(), encoding: .utf8) ?? ""
        portals = PortalStore.load()
        contentAccounts = contentAccountRepository.load().map { EditableAccount(account: $0) }
        contentTemplates = ContentTemplateStore.load().map { EditableTemplate(template: $0) }
        engine = Config.load().aiEngine
        engineCheck = nil
        message = nil
    }

    func save() {
        let invalid = portals.filter { !$0.isValid }
        guard invalid.isEmpty else {
            message = String(localized: "Revisa los portales: cada uno necesita nombre y un enlace que empiece por https://")
            return
        }
        if let problem = profileDocument.problems.first {
            message = problem.message
            selection = .profile
            return
        }
        let searchData = Data(searchProfileText.utf8)
        guard (try? SearchProfile.decode(searchData, over: profileRepository.defaultSearchProfile())) != nil else {
            message = String(localized: "Revisa el perfil de búsqueda: no quedó como JSON válido.")
            selection = .search
            return
        }
        guard let editedAccounts = validatedAccounts() else { return }
        let accounts = confirmedAutoPublish(editedAccounts)
        guard let templates = validatedTemplates() else { return }
        saveAgents()
        var config = Config.load()
        for (source, on) in sources { config.setEnabled(source, on) }
        config.aiEngine = engine
        config.save()
        let result: String
        do {
            try PortalStore.save(portals)
            try contentAccountRepository.save(accounts)
            try ContentTemplateStore.save(templates)
            try profileRepository.saveDocument(profileDocument)
            try profileRepository.saveSearchProfile(searchData)
            try ProfileEditor.saveSkills(skills.map(\.skill))
            result = String(localized: "Guardado. Aplica desde la próxima búsqueda.")
        } catch {
            result = String(
                localized: "Los agentes se guardaron, pero no pude guardar el perfil ni las habilidades: \(error.localizedDescription)")
        }
        reload()
        message = result
        onSaved?()
    }

    func validatedAccounts() -> [ContentAccount]? {
        var accounts: [ContentAccount] = []
        for (index, item) in contentAccounts.enumerated() {
            var account = item.account
            account.id = ContentAccountStore.slug(account.id)
            if account.id.isEmpty { account.id = ContentAccountStore.slug(account.name) }
            if account.id.isEmpty { account.id = "cuenta-\(index + 1)" }
            guard !accounts.contains(where: { $0.id == account.id }) else {
                message = String(localized: "Dos cuentas de contenido tienen el identificador \"\(account.id)\"; cambia uno.")
                return nil
            }
            let colors = [
                account.palette.background, account.palette.surface, account.palette.accent,
                account.palette.text, account.palette.muted,
            ]
            guard colors.allSatisfy(Color.isHex) else {
                message = String(localized: "Revisa los colores de \(account.title): deben ser como #F07C32.")
                return nil
            }
            accounts.append(account)
        }
        return accounts
    }

    func validatedTemplates() -> [ContentTemplate]? {
        var templates: [ContentTemplate] = []
        for item in contentTemplates {
            let template = item.template
            guard !template.name.trimmingCharacters(in: .whitespaces).isEmpty else {
                message = String(localized: "Revisa las plantillas: cada una necesita un nombre.")
                selection = .templates
                return nil
            }
            templates.append(template)
        }
        return templates
    }

    func saveAgents() {
        let turnedOn = AutoSend.newlyEnabled(saved: AgentKind.allCases.map(AgentStore.load), edited: agents)
        let confirmed = turnedOn.isEmpty || AutoSendConfirmation.ask(turnedOn, agents: agentRepository)
        for edited in agents {
            var agent = Self.normalized(edited, portals: portals)
            if !confirmed && turnedOn.contains(agent.id) { agent.autoApprove = false }
            AgentStore.save(agent)
        }
        if confirmed {
            for kind in turnedOn { AutoSend.turnOn(kind, from: AutoSendConfirmation.settingsOrigin, agents: agentRepository) }
        }
    }

    static func normalized(_ edited: AgentSettings, portals: [CustomPortal]) -> AgentSettings {
        var agent = edited
        if !portals.filter({ $0.agent == agent.id && $0.enabled }).isEmpty { agent.ensurePortalScanTask() }
        if agent.name.trimmingCharacters(in: .whitespaces).isEmpty { agent.name = AgentSettings.defaults(for: agent.id).name }
        if let minutes = agent.searchEveryMinutes { agent.searchEveryMinutes = max(15, minutes) }
        if let limit = agent.dailyLimit { agent.dailyLimit = max(0, limit) }
        agent.tasks = agent.tasks.map { task in
            var task = task
            task.hours = Array(Set(task.hours.filter { (0...23).contains($0) })).sorted()
            task.windowHours = max(1, task.windowHours)
            return task
        }
        return agent
    }

    func agentBinding(_ kind: AgentKind) -> Binding<AgentSettings>? {
        guard let current = agents.first(where: { $0.id == kind }) else { return nil }
        return Binding(
            get: { [weak self] in self?.agents.first(where: { $0.id == kind }) ?? current },
            set: { [weak self] value in
                guard let self, let index = self.agents.firstIndex(where: { $0.id == kind }) else { return }
                self.agents[index] = value
            })
    }

    func portalsBinding(_ kind: AgentKind) -> Binding<[CustomPortal]> {
        Binding(
            get: { [weak self] in self?.portals.filter { $0.agent == kind } ?? [] },
            set: { [weak self] value in
                guard let self else { return }
                self.portals = self.portals.filter { $0.agent != kind } + value
            })
    }

    static func markVerified(_ kind: AIEngineKind) {
        var config = Config.load()
        config.verifiedEngine = kind
        config.save()
    }

    func checkEngine() {
        checkingEngine = true
        engineCheck = String(localized: "Probando… puede tardar hasta un minuto.")
        let kind = engine.kind
        EngineCheck.run(engine) { [weak self] ok, text in
            if ok { Self.markVerified(kind) }
            self?.checkingEngine = false
            self?.engineCheckOK = ok
            self?.engineCheck = text
        }
    }

    func addPortal(_ kind: AgentKind) {
        portals.append(CustomPortal(name: "", agent: kind, url: "https://"))
    }

    func sourceBinding(_ source: String) -> Binding<Bool> {
        Binding(
            get: { [weak self] in self?.sources[source] ?? true },
            set: { [weak self] value in self?.sources[source] = value })
    }

    func revealFile() {
        Paths.ensure()
        AgentStore.writeMissingDefaults()
        switch selection {
        case .profile, .skills:
            NSWorkspace.shared.activateFileViewerSelecting([Profile.url])
        case .engine, .channel, .email:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.config])
        case .templates:
            if !FileManager.default.fileExists(atPath: ContentTemplateStore.url.path) {
                try? ContentTemplateStore.save(ContentTemplateStore.load())
            }
            NSWorkspace.shared.activateFileViewerSelecting([ContentTemplateStore.url])
        case .content:
            if !FileManager.default.fileExists(atPath: ContentAccountStore.url.path) {
                try? contentAccountRepository.save(contentAccountRepository.load())
            }
            NSWorkspace.shared.activateFileViewerSelecting([ContentAccountStore.url])
        case .agent(let kind):
            NSWorkspace.shared.activateFileViewerSelecting([AgentStore.url(for: kind)])
        case .search:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.searchProfile])
        case nil:
            NSWorkspace.shared.open(Paths.workspace)
        }
    }
}
