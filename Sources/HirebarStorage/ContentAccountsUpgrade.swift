import Foundation
import HirebarApplication
import HirebarDomain

enum ContentAccountsUpgrade {
    static let retiredAccount = "personal"

    static func networks(_ root: [String: Any], catalog: NetworkCatalog?) -> [String: Any] {
        guard let accounts = root[ContentAccountStore.listKey] as? [[String: Any]] else { return root }
        var upgraded = root
        upgraded[ContentAccountStore.listKey] = accounts.map { account(from: $0, catalog: catalog) }
        return upgraded
    }

    static func account(from stored: [String: Any], catalog: NetworkCatalog?) -> [String: Any] {
        var account = stored
        var networks = (stored["networks"] as? [[String: Any]]) ?? []
        if networks.isEmpty, let legacy = stored["network"] as? String {
            networks = [["network": legacy, "handle": (stored["handle"] as? String) ?? "", "enabled": true]]
        }
        account.removeValue(forKey: "network")
        account.removeValue(forKey: "handle")
        let isRetired = (stored["id"] as? String) == retiredAccount
        if isRetired {
            account["enabled"] = false
        } else if (stored["enabled"] as? Bool) ?? true, let catalog {
            let present = Set(networks.compactMap { $0["network"] as? String })
            for network in catalog.networks where !present.contains(network.rawValue) {
                networks.append(["network": network.rawValue, "handle": "", "enabled": true])
            }
        }
        account["networks"] = networks
        account["autoPublish"] = false
        account.removeValue(forKey: "voiceId")
        return account
    }
}
