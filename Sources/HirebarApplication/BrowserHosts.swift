import Foundation
import HirebarDomain

enum BrowserHosts {
    static func allowed(
        for mode: Mode, account: ContentAccount?, networks: NetworkCatalog, portals: PortalRepository, items: [BatchItem] = []
    ) -> [String]? {
        let catalog = catalogHosts(for: mode, account: account, networks: networks, portals: portals)
        let itemHosts = items.compactMap { host(of: $0.url) }
        let combined = Set((catalog ?? []) + itemHosts)
        return combined.isEmpty ? nil : Array(combined)
    }

    private static func catalogHosts(
        for mode: Mode, account: ContentAccount?, networks: NetworkCatalog, portals: PortalRepository
    ) -> [String]? {
        switch mode {
        case .linkedInDraft, .linkedInPublish:
            let activeNetworks = account?.networks.map(\.network) ?? networks.networks
            return activeNetworks.compactMap { networks.entry($0) }.compactMap(host(of:))
        case .jobs, .portalScanJobs:
            return portals.active(for: .jobs).compactMap { host(of: $0.url) }
        case .freelance, .portalScanFreelance:
            return portals.active(for: .freelance).compactMap { host(of: $0.url) }
        case .social, .followUp, .followUpSend, .prospecting, .prospectingSend, .profileUpdate, .weeklyReport,
            .interviewPrep:
            return nil
        }
    }

    private static func host(of entry: NetworkCatalog.Entry) -> String? { host(of: entry.perfil) }

    private static func host(of urlString: String) -> String? { URL(string: urlString)?.host }
}
