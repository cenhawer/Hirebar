import Foundation
import HirebarDomain

enum RetryPublish {
    static func limited(_ account: ContentAccount, to only: [ContentNetwork: Set<ContentFormat>]?) -> ContentAccount {
        guard let only else { return account }
        var account = account
        for index in account.networks.indices where only[account.networks[index].network] == nil {
            account.networks[index].enabled = false
        }
        return account
    }

    static func allows(_ format: ContentFormat, on network: ContentNetwork, only: [ContentNetwork: Set<ContentFormat>]?) -> Bool {
        guard let only else { return true }
        guard let formats = only[network] else { return false }
        return formats.isEmpty || formats.contains(format)
    }

    static func requested(_ words: [String], catalog: NetworkCatalog) -> [ContentNetwork: Set<ContentFormat>] {
        var picked: [ContentNetwork: Set<ContentFormat>] = [:]
        var last: ContentNetwork?
        for word in words {
            if let network = catalog.network(named: word) {
                picked[network] = picked[network] ?? []
                last = network
            } else if let format = ContentFormat(rawValue: word.lowercased()), let network = last {
                picked[network, default: []].insert(format)
            }
        }
        return picked
    }

    static func isRequestWord(_ word: String, catalog: NetworkCatalog) -> Bool {
        catalog.network(named: word) != nil || ContentFormat(rawValue: word.lowercased()) != nil
    }
}

extension Controller {
    func retryPublish(_ words: [String], to destination: ChatDestination) {
        let picked = RetryPublish.requested(words, catalog: networks)
        let named = words.filter { !RetryPublish.isRequestWord($0, catalog: networks) }.lazy
            .compactMap { self.stores.contentAccounts.match($0) }.first
        let enabled = stores.contentAccounts.enabled()
        let account = named ?? (enabled.count == 1 ? enabled[0] : stores.contentAccounts.defaultAccount())
        let titles = picked.keys.map { networks.title(of: $0) }
        guard stores.contentAccounts.hasDraft(account) || stores.contentAccounts.restoreLastPublished(account, adding: titles) else {
            reply(to: destination, String(localized: "No encontré la última publicación de \(account.title) para volver a subirla."))
            return
        }
        publishOnly[account.id] = picked
        let names = titles.sorted().joined(separator: ", ")
        reply(to: destination, String(localized: "Vuelvo a subir la publicación de \(account.title) solo en: \(names)."))
        runScheduled(.linkedInPublish, manual: true, account: account.id)
    }
}
