import Foundation
import HirebarApplication
import HirebarDomain

private let log = Log(.storage)

public enum ContentTemplateStore {
    public static var url: URL { Paths.templates.appendingPathComponent("plantillas.json") }
    static let listKey = "plantillas"

    public static func load() -> [ContentTemplate] {
        guard let stored = try? Data(contentsOf: url) else { return [] }
        do {
            let data = VersionedJSON.list(from: stored, key: listKey) ?? stored
            return try JSONDecoder().decode([ContentTemplate].self, from: data)
        } catch {
            log.write("plantillas/plantillas.json tiene un error (\(error.localizedDescription)); se usa una lista vacía")
            return []
        }
    }

    public static func save(_ templates: [ContentTemplate]) throws {
        try FileManager.default.createDirectory(at: Paths.templates, withIntermediateDirectories: true)
        try VersionedJSON.write(templates, to: url, listKey: listKey)
    }

    public static func of(kind: TemplateKind) -> [ContentTemplate] {
        load().filter { $0.kind == kind }
    }

    public static func find(_ id: String) -> ContentTemplate? {
        load().first { $0.id == id }
    }
}
