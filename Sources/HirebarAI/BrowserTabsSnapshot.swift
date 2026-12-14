import Foundation
import HirebarApplication

enum BrowserTabsSnapshot {
    struct Snapshot: Codable {
        let tabIds: [Int]
        let allowedHosts: [String]?
        var chromeSession: String? = nil
    }

    static func save(runId: String, allowedHosts: [String]?) {
        let snapshot = Snapshot(
            tabIds: ChromeTabs.list().map(\.id), allowedHosts: allowedHosts, chromeSession: ChromeTabs.sessionMarker())
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: file(for: runId))
    }

    static func cleanup(runId: String) {
        let path = file(for: runId)
        guard let data = try? Data(contentsOf: path), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data)
        else { return }
        guard !chromeRestartedSince(snapshot, currentSession: ChromeTabs.sessionMarker()) else {
            delete(runId: runId)
            return
        }
        guard !overlapsAnotherActiveBatch(runId: runId, allowedHosts: snapshot.allowedHosts) else { return }
        let matching = matchingTabIds(current: ChromeTabs.list(), snapshot: snapshot)
        ChromeTabs.close(ids: matching)
        delete(runId: runId)
    }

    static func chromeRestartedSince(_ snapshot: Snapshot, currentSession: String?) -> Bool {
        guard let recorded = snapshot.chromeSession else { return false }
        return recorded != currentSession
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

    static func overlapsAnotherActiveBatch(runId: String, allowedHosts: [String]?) -> Bool {
        let others = otherLiveSnapshots(excluding: runId)
        return others.contains { shareHosts($0.allowedHosts, allowedHosts) }
    }

    static func shareHosts(_ first: [String]?, _ second: [String]?) -> Bool {
        guard let first, let second else { return true }
        return !Set(first).isDisjoint(with: second)
    }

    static func delete(runId: String) {
        try? FileManager.default.removeItem(at: file(for: runId))
    }

    private static func otherLiveSnapshots(excluding runId: String) -> [Snapshot] {
        let own = file(for: runId).lastPathComponent
        let files = (try? FileManager.default.contentsOfDirectory(at: Paths.runs, includingPropertiesForKeys: nil)) ?? []
        return
            files
            .filter { $0.lastPathComponent.hasSuffix(".pestanas-previas.json") && $0.lastPathComponent != own }
            .compactMap { try? Data(contentsOf: $0) }
            .compactMap { try? JSONDecoder().decode(Snapshot.self, from: $0) }
    }

    private static func file(for runId: String) -> URL {
        Paths.runs.appendingPathComponent("\(runId).pestanas-previas.json")
    }
}
