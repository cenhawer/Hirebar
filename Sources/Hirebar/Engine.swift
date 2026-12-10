import Foundation
import HirebarAI
import HirebarApplication
import HirebarDomain
import HirebarGmail
import HirebarMedia
import HirebarNotifications
import HirebarPortals
import HirebarStorage
import HirebarTelegram
import HirebarVoice

public final class Engine {
    public let telegram: Telegram
    public let socialTelegram: Telegram
    public let controller: Controller
    public let voiceSetup: VoiceSetup
    public let jobRadar: JobRadar
    public let freelanceRadar: FreelanceRadar
    public let scheduler: Scheduler
    public let activity: ActivityRepository
    let runState: FileRunStateRepository
    let upgrades: WorkspaceUpgrades?
    let clock: Clock
    let updateFetcher = NetPageFetcher()
    let currentVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"

    public init(resources: EngineResources) {
        let stores = Repositories.files(
            searchDefaults: resources.searchDefaults, retention: resources.retention, networks: resources.networks)
        activity = FileExecutionStateStore.standard
        upgrades = resources.upgrades
        let clock = SystemClock()
        self.clock = clock
        runState = FileRunStateRepository(claimRetention: resources.retention.claims)
        telegram = Telegram(secrets: KeychainSecretStore(), offsets: runState)
        socialTelegram = Telegram(
            secrets: KeychainSecretStore(), offsets: runState.socialOffsets, keychainAccount: Telegram.socialKeychainAccount)
        let googleOAuth = GoogleOAuth(secrets: KeychainSecretStore())
        let gmail = GmailSender(secrets: KeychainSecretStore())
        let voice = ElevenLabsVoice(secrets: KeychainSecretStore(), settings: resources.voice)
        let adapters = EngineAdapters(
            chat: telegram, socialChat: socialTelegram, desktop: MacDesktopNotifications(), clock: clock, aiRunner: ProcessAIRunner(),
            media: SystemMediaRenderer(), voice: voice, email: gmail, googleOAuth: googleOAuth, resources: resources)
        controller = Controller(stores: stores, adapters: adapters)
        voiceSetup = VoiceSetup(voice: voice, secrets: KeychainSecretStore(), settings: resources.voice, accounts: stores.contentAccounts)
        let portals = PortalAccess.bundled
        jobRadar = JobRadar(stores: stores, clock: clock, portals: portals, policy: resources.policy)
        freelanceRadar = FreelanceRadar(stores: stores, clock: clock, portals: portals, policy: resources.policy)
        scheduler = Scheduler(stores: stores, clock: clock, policy: resources.policy)
        jobRadar.controller = controller
        freelanceRadar.controller = controller
        scheduler.controller = controller
        scheduler.jobRadar = jobRadar
        scheduler.freelanceRadar = freelanceRadar
        controller.scheduler = scheduler
        controller.jobRadar = jobRadar
        controller.freelanceRadar = freelanceRadar
    }

    public func start(resources: URL?) {
        WorkspaceMigration.run(runState: runState, upgrades: upgrades, networks: controller.networks)
        Paths.installTemplates(from: resources)
        AudioTools.removeLegacyCopy()
        controller.stores.agents.writeMissingDefaults()
        controller.start()
        freelanceRadar.start()
        jobRadar.start()
        scheduler.start()
        scheduleUpdateCheck()
        Log.write("Hirebar iniciado")
    }

    public func reloadSchedulerPolicy() {
        guard let defaults = try? EnginePolicy.bundled() else { return }
        let effective = EnginePolicy.effective(defaults: defaults)
        scheduler.updatePolicy(effective)
        controller.updatePolicy(effective)
    }

    private static let updateCheckInterval: TimeInterval = 86_400

    private func scheduleUpdateCheck() {
        let check: @MainActor () -> Void = { [weak controller, updateFetcher, currentVersion] in
            controller?.checkForUpdate(current: currentVersion, fetcher: updateFetcher)
        }
        check()
        _ = clock.every(Self.updateCheckInterval, tolerance: 3_600, check)
    }
}
