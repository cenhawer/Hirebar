import Foundation

public enum TemplateKind: String, Codable, CaseIterable, Sendable {
    case email
    case post

    public var title: String { self == .email ? String(localized: "Correo") : String(localized: "Post") }
}

public struct ContentTemplate: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var kind: TemplateKind
    public var name: String
    public var whenToUse: String
    public var skeleton: String

    public init(id: String = UUID().uuidString, kind: TemplateKind, name: String = "", whenToUse: String = "", skeleton: String = "") {
        self.id = id
        self.kind = kind
        self.name = name
        self.whenToUse = whenToUse
        self.skeleton = skeleton
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let base = ContentTemplate(
            id: try container.decode(String.self, forKey: .id), kind: try container.decode(TemplateKind.self, forKey: .kind))
        id = base.id
        kind = base.kind
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? base.name
        whenToUse = try container.decodeIfPresent(String.self, forKey: .whenToUse) ?? base.whenToUse
        skeleton = try container.decodeIfPresent(String.self, forKey: .skeleton) ?? base.skeleton
    }

    public var title: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? id : name
    }
}
