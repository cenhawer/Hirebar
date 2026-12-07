import AppKit
import HirebarApplication
import HirebarDomain

enum AutoPublishConfirmation {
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
}
