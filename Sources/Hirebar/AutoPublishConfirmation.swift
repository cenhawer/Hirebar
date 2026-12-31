import AppKit
import HirebarApplication
import HirebarDomain

enum AutoPublishConfirmation {
    static let origin = String(localized: "la Mac")
    static let settingsOrigin = "Ajustes"

    static func ask(_ accounts: [ContentAccount], networks: NetworkCatalog) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = String(localized: "¿Publicar sin pedirte aprobación?")
        alert.informativeText = AutoPublish.explanation(for: accounts, networks: networks)
        alert.addButton(withTitle: String(localized: "Publicar solo"))
        alert.addButton(withTitle: String(localized: "Cancelar"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func toggleAll(_ repository: ContentAccountRepository, networks: NetworkCatalog) {
        let targeted = repository.enabled()
        guard !targeted.isEmpty else { return }
        let turningOn = !targeted.allSatisfy(\.autoPublish)
        if turningOn {
            guard ask(targeted, networks: networks) else { return }
        }
        let targetedIds = Set(targeted.map(\.id))
        var edited = repository.load()
        for index in edited.indices where targetedIds.contains(edited[index].id) {
            edited[index].autoPublish = turningOn
        }
        try? repository.save(edited)
        for account in edited where targetedIds.contains(account.id) {
            AutoPublish.record(account, from: origin)
        }
    }
}
