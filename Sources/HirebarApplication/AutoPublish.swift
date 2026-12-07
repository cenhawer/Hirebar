import Foundation
import HirebarDomain

public enum AutoPublish {
    public static func explanation(for accounts: [ContentAccount], networks: NetworkCatalog) -> String {
        let lines = accounts.map { account in
            let names = account.networks.filter(\.enabled).map { networks.title(of: $0.network) }.joined(separator: ", ")
            return String(localized: "• \(account.title): \(names.isEmpty ? String(localized: "sin redes marcadas") : names)")
        }
        let intro = String(
            localized: """
                Con "Publicar solo", apenas termine de preparar cada publicación y su video, Hirebar los sube sin \
                esperar tu "publica":

                """)
        return intro
            + lines.joined(separator: "\n")
            + String(localized: "\n\nCada publicación te llega por Telegram con su enlace, y \"borra <red>\" te dice cómo quitarla. ")
            + String(localized: "Si un video no sale bien, no se publica nada de esa vez y te llega para revisarlo.")
    }

    public static func newlyEnabled(saved: [ContentAccount], edited: [ContentAccount]) -> [ContentAccount] {
        edited.filter { account in account.autoPublish && !(saved.first { $0.id == account.id }?.autoPublish ?? false) }
    }

    public static func newlyDisabled(saved: [ContentAccount], edited: [ContentAccount]) -> [ContentAccount] {
        edited.filter { account in !account.autoPublish && (saved.first { $0.id == account.id }?.autoPublish ?? false) }
    }

    public static func record(_ account: ContentAccount, from origin: String) {
        let state = account.autoPublish ? "prendido" : "apagado"
        Log(agent: .content).write("Publicar solo de \(account.id) \(state) desde \(origin)")
    }
}
