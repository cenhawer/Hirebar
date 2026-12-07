import Foundation
import HirebarApplication
import HirebarDomain

enum PostulaTuStore {
    static var url: URL { Paths.workspaceFile("postula-tu.json") }
    static var logURL: URL { Paths.workspaceFile("postulaciones.md") }

    static func load() -> [PostulaTuEntry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([PostulaTuEntry].self, from: data)) ?? []
    }

    static func save(_ entries: [PostulaTuEntry]) {
        Paths.ensure()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func add(_ new: [PostulaTuEntry]) {
        guard !new.isEmpty else { return }
        let cutoff = Date().addingTimeInterval(-PostulaTu.maxAge)
        var all = load().filter { $0.detectedAt > cutoff }
        for entry in new {
            if let index = all.firstIndex(where: { $0.id == entry.id }) {
                all[index] = entry
            } else {
                all.append(entry)
            }
        }
        save(all)
    }

    @discardableResult
    static func markSent(_ id: String, at date: Date) -> PostulaTuEntry? {
        var all = load()
        guard let index = all.firstIndex(where: { $0.id == id }) else { return nil }
        let entry = all.remove(at: index)
        save(all)
        appendSentLine(for: entry, at: date)
        return entry
    }

    static func appendSentLine(for entry: PostulaTuEntry, at date: Date) {
        Paths.ensure()
        let stamp = DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
        let company = entry.company.isEmpty ? String(localized: "empresa sin identificar") : entry.company
        let line = String(localized: "- \(stamp) · \(company) · \(entry.title) · Postula tú · \(entry.url) · ENVIADA (a mano)\n")
        let existing = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        try? (line + existing).write(to: logURL, atomically: true, encoding: .utf8)
    }
}

public struct FilePostulaTuRepository: PostulaTuRepository {
    public init() {}
    public func load() -> [PostulaTuEntry] { PostulaTuStore.load() }
    public func add(_ entries: [PostulaTuEntry]) { PostulaTuStore.add(entries) }
    public func markSent(_ id: String, at date: Date) -> PostulaTuEntry? { PostulaTuStore.markSent(id, at: date) }
}
