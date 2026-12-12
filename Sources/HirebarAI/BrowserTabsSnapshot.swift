import Foundation
import HirebarApplication

enum BrowserTabsSnapshot {
    struct Snapshot: Codable {
        let tabIds: [Int]
        let allowedHosts: [String]?
    }

    static func save(runId: String, allowedHosts: [String]?) {
        let snapshot = Snapshot(tabIds: ChromeTabs.list().map(\.id), allowedHosts: allowedHosts)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: file(for: runId))
    }

    static func cleanup(runId: String) {
        let path = file(for: runId)
        guard let data = try? Data(contentsOf: path), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data)
        else { return }
        let matching = matchingTabIds(current: ChromeTabs.list(), snapshot: snapshot)
        ChromeTabs.close(ids: matching)
        delete(runId: runId)
    }

    static func matchingTabIds(current: [ChromeTabs.Tab], snapshot: Snapshot) -> Set<Int> {
        let previousIds = Set(snapshot.tabIds)
        let newTabs = current.filter { !previousIds.contains($0.id) }
        return Set(
            newTabs.filter { tab in
                guard let allowedHosts = snapshot.allowedHosts else { return true }
                guard let host = URL(string: tab.url)?.host else { return false }
                return allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
            }
            .map(\.id))
    }

    static func delete(runId: String) {
        try? FileManager.default.removeItem(at: file(for: runId))
    }

    private static func file(for runId: String) -> URL {
        Paths.runs.appendingPathComponent("\(runId).pestanas-previas.json")
    }
}
