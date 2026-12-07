import Foundation

public struct ContentNetwork: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

public enum ContentFormat: String, Codable, CaseIterable, Sendable {
    case post
    case video
}

public struct NetworkAccount: Codable, Hashable, Sendable {
    public var network: ContentNetwork
    public var handle: String
    public var enabled: Bool

    public init(network: ContentNetwork, handle: String = "", enabled: Bool = true) {
        self.network = network
        self.handle = handle
        self.enabled = enabled
    }

    public var hasHandle: Bool { !handle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

public struct ContentPalette: Codable, Equatable, Sendable {
    public var background: String
    public var surface: String
    public var accent: String
    public var text: String
    public var muted: String

    public init(background: String, surface: String, accent: String, text: String, muted: String) {
        self.background = background
        self.surface = surface
        self.accent = accent
        self.text = text
        self.muted = muted
    }
}

public struct PalettePreset: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let palette: ContentPalette
    public let style: String
}

extension PalettePreset {
    public static let all: [PalettePreset] = [
        PalettePreset(
            id: "negro-naranja", title: String(localized: "Negro y naranja"),
            palette: ContentPalette(
                background: "#0D0D0D", surface: "#1A1A1A", accent: "#F07C32",
                text: "#F5F1EA", muted: "#9A9A9A"),
            style:
                """
                Titulares grandes en sans serif blanca con la palabra clave en naranja o en serif cursiva \
                naranja (Georgia italic). Etiquetas pequeñas en minúscula con letra monoespaciada, y una \
                pastilla naranja con texto monoespaciado arriba a la izquierda.
                """
        ),
        PalettePreset(
            id: "azul-noche", title: String(localized: "Azul noche"),
            palette: ContentPalette(
                background: "#0B1220", surface: "#16213A", accent: "#4F8CFF",
                text: "#F1F5FF", muted: "#94A3B8"),
            style:
                """
                Titulares grandes en sans serif con la palabra clave en el color de acento. Tarjetas con \
                esquinas redondeadas sobre el fondo.
                """
        ),
        PalettePreset(
            id: "claro-azul", title: String(localized: "Claro con azul"),
            palette: ContentPalette(
                background: "#FFFFFF", surface: "#F1F4F9", accent: "#1F5EFF",
                text: "#0F172A", muted: "#64748B"),
            style: "Fondo claro, titulares negros y gruesos, subrayado o resaltado en el color de acento. Mucho espacio en blanco."),
        PalettePreset(
            id: "verde", title: String(localized: "Verde"),
            palette: ContentPalette(
                background: "#0E1A14", surface: "#18291F", accent: "#3DDC84",
                text: "#F0FFF6", muted: "#8FB3A0"),
            style: "Titulares grandes en sans serif, detalles con líneas y la palabra clave en verde."),
    ]

    public static var standard: PalettePreset { all[1] }
}

public struct ContentAccount: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var enabled: Bool
    public var networks: [NetworkAccount]
    public var name: String
    public var tagline: String
    public var focus: String
    public var style: String
    public var palette: ContentPalette
    public var days: [String]
    public var video: Bool
    public var captions: Bool
    public var voiceId: String?
    public var autoPublish: Bool

    public init(
        id: String, enabled: Bool = true, networks: [NetworkAccount] = [], name: String = "",
        tagline: String = "", focus: String = ContentAccount.defaultFocus,
        style: String = PalettePreset.standard.style, palette: ContentPalette = PalettePreset.standard.palette,
        days: [String] = ["mar", "jue"], video: Bool = false, captions: Bool = true, voiceId: String? = nil,
        autoPublish: Bool = false
    ) {
        self.id = id
        self.enabled = enabled
        self.networks = networks
        self.name = name
        self.tagline = tagline
        self.focus = focus
        self.style = style
        self.palette = palette
        self.days = days
        self.video = video
        self.captions = captions
        self.voiceId = voiceId
        self.autoPublish = autoPublish
    }

    private enum CodingKeys: String, CodingKey {
        case id, enabled, networks, name, tagline, focus, style, palette, days, video, captions, voiceId, autoPublish
        case network, handle
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let base = ContentAccount(id: try c.decode(String.self, forKey: .id))
        id = base.id
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? base.enabled
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? base.name
        tagline = try c.decodeIfPresent(String.self, forKey: .tagline) ?? base.tagline
        focus = try c.decodeIfPresent(String.self, forKey: .focus) ?? base.focus
        style = try c.decodeIfPresent(String.self, forKey: .style) ?? base.style
        palette = try c.decodeIfPresent(ContentPalette.self, forKey: .palette) ?? base.palette
        days = try c.decodeIfPresent([String].self, forKey: .days) ?? base.days
        video = try c.decodeIfPresent(Bool.self, forKey: .video) ?? base.video
        captions = try c.decodeIfPresent(Bool.self, forKey: .captions) ?? base.captions
        voiceId = try c.decodeIfPresent(String.self, forKey: .voiceId).flatMap { $0.isEmpty ? nil : $0 }
        autoPublish = try c.decodeIfPresent(Bool.self, forKey: .autoPublish) ?? base.autoPublish
        if let stored = try c.decodeIfPresent([NetworkAccount].self, forKey: .networks) {
            networks = stored
        } else if let legacy = try c.decodeIfPresent(ContentNetwork.self, forKey: .network) {
            networks = [NetworkAccount(network: legacy, handle: try c.decodeIfPresent(String.self, forKey: .handle) ?? "")]
        } else {
            networks = base.networks
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(enabled, forKey: .enabled)
        try container.encode(networks, forKey: .networks)
        try container.encode(name, forKey: .name)
        try container.encode(tagline, forKey: .tagline)
        try container.encode(focus, forKey: .focus)
        try container.encode(style, forKey: .style)
        try container.encode(palette, forKey: .palette)
        try container.encode(days, forKey: .days)
        try container.encode(video, forKey: .video)
        try container.encode(captions, forKey: .captions)
        try container.encodeIfPresent(voiceId, forKey: .voiceId)
        try container.encode(autoPublish, forKey: .autoPublish)
    }

    public var publishingNetworks: [NetworkAccount] { networks.filter { $0.enabled && $0.hasHandle } }

    public var networksWithoutHandle: [NetworkAccount] { networks.filter { $0.enabled && !$0.hasHandle } }

    public var hasVoice: Bool { voiceId != nil }

    public static let defaultFocus =
        """
        Consejos de tecnología para negocios, mitos del software, noticias de la semana y buenas \
        prácticas para desarrolladores. Para dueños de negocio, emprendedores y otros desarrolladores.
        """

    public var title: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? id : name
    }

    public func runs(on date: Date, calendar: Calendar = .current) -> Bool {
        AgentTask(mode: .linkedInDraft, hours: [], days: days).runs(onWeekday: calendar.component(.weekday, from: date))
    }
}

public enum NetworkSections {
    public static let headingPrefix = "## "

    public static func section(_ heading: String, in text: String) -> String? {
        let wanted = heading.trimmingCharacters(in: .whitespaces).lowercased()
        var collected: [Substring] = []
        var inside = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix(headingPrefix) {
                if inside { break }
                inside = line.dropFirst(headingPrefix.count).trimmingCharacters(in: .whitespaces).lowercased() == wanted
                continue
            }
            if inside { collected.append(line) }
        }
        let body = collected.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return body.isEmpty ? nil : body
    }
}
