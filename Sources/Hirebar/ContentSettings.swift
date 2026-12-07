import AppKit
import HirebarApplication
import HirebarDomain
import HirebarMedia
import HirebarNotifications
import HirebarPortals
import HirebarStorage
import HirebarTelegram
import SwiftUI

struct ContentAccountsEditor: View {
    @Binding var accounts: [EditableAccount]
    let networks: NetworkCatalog
    let voice: VoiceSettingsModel

    var body: some View {
        Form {
            VoiceSettingsSection(model: voice)
            Section {
                Text(
                    """
                    Cada cuenta recibe sus propias publicaciones con imágenes, con su nombre y sus colores, y se \
                    publica en las redes que marques. En Telegram: \"post <identificador>\" y \"publica \
                    <identificador>\".
                    """
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                Button {
                    let newNetworks = networks.networks.map { NetworkAccount(network: $0) }
                    accounts.append(
                        EditableAccount(account: ContentAccount(id: "cuenta-\(accounts.count + 1)", networks: newNetworks)))
                } label: {
                    Label("Agregar cuenta", systemImage: "plus")
                }
            }
            ForEach($accounts) { $item in
                ContentAccountSection(account: $item.account, networks: networks, canRemove: accounts.count > 1) {
                    accounts.removeAll { $0.id == item.id }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct ContentAccountSection: View {
    @Binding var account: ContentAccount
    let networks: NetworkCatalog
    let canRemove: Bool
    let onRemove: () -> Void

    var body: some View {
        Section {
            Toggle("Prendida", isOn: $account.enabled)
            TextField("Identificador (para Telegram)", text: $account.id, prompt: Text("empresa"))
            TextField("Nombre en las imágenes", text: $account.name, prompt: Text("Mi Empresa"))
            TextField("Línea bajo el nombre", text: $account.tagline, prompt: Text("Software a medida · Backend y nube"))
            ForEach(networks.redes, id: \.id) { entry in
                NetworkAccountRow(title: entry.titulo, entry: networkBinding(entry.network))
            }
            Toggle("Publicar solo, sin esperar \"publica\"", isOn: $account.autoPublish)
            if account.autoPublish && !account.networksWithoutHandle.isEmpty {
                Label("Las redes marcadas sin usuario no se publican.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            TextField("De qué habla y para quién", text: $account.focus, axis: .vertical)
                .lineLimit(2...5)
            LabeledContent("Días") { DaysPicker(days: $account.days) }
            Toggle("También un video corto (Reel o Short) narrado con tu voz", isOn: $account.video)
            if account.video {
                FfmpegRequirement()
                Toggle("Subtítulos palabra por palabra", isOn: $account.captions)
                Text(
                    account.hasVoice
                        ? """
                        Hirebar narra el guion con tu voz clonada (Ajustes → Contenido → Voz) y cuadra el video escena \
                        por escena. Si la voz falla, te llega el guion para que lo grabes. Música de fondo (opcional): \
                        pon un archivo musica.mp3 en la carpeta de la cuenta (workspace/contenido/\(account.id)/).
                        """
                        : """
                        Te llega una vista previa sin voz y el guion. Respondes en Telegram con una nota de voz \
                        leyéndolo y Hirebar te devuelve el video con tu voz, cuadrado escena por escena. Música de \
                        fondo (opcional): pon un archivo musica.mp3 en la carpeta de la cuenta \
                        (workspace/contenido/\(account.id)/).
                        """
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Picker("Paleta", selection: preset) {
                Text("Personalizada").tag("")
                ForEach(PalettePreset.all) { Text($0.title).tag($0.id) }
            }
            ColorField(title: String(localized: "Fondo"), hex: $account.palette.background)
            ColorField(title: String(localized: "Tarjetas y bloques"), hex: $account.palette.surface)
            ColorField(title: String(localized: "Acento"), hex: $account.palette.accent)
            ColorField(title: String(localized: "Texto"), hex: $account.palette.text)
            ColorField(title: String(localized: "Texto secundario"), hex: $account.palette.muted)
            TextField("Estilo de las imágenes", text: $account.style, axis: .vertical)
                .lineLimit(2...5)
            PalettePreview(account: account)

            if canRemove {
                Button("Quitar esta cuenta", role: .destructive, action: onRemove)
            }
        } header: {
            Label(account.title, systemImage: "megaphone")
        } footer: {
            Text(
                """
                La IA usa estos colores y este estilo en cada imagen. Al escoger una paleta se llenan los \
                colores y el estilo; después puedes cambiarlos. Con el video prendido llega también un video \
                vertical de 15 a 30 segundos.
                """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func networkBinding(_ network: ContentNetwork) -> Binding<NetworkAccount> {
        Binding(
            get: { account.networks.first { $0.network == network } ?? NetworkAccount(network: network, enabled: false) },
            set: { value in
                if let index = account.networks.firstIndex(where: { $0.network == network }) {
                    account.networks[index] = value
                } else {
                    account.networks.append(value)
                }
            })
    }

    private var preset: Binding<String> {
        Binding(
            get: { PalettePreset.all.first { $0.palette == account.palette }?.id ?? "" },
            set: { id in
                guard let chosen = PalettePreset.all.first(where: { $0.id == id }) else { return }
                account.palette = chosen.palette
                account.style = chosen.style
            })
    }
}

struct ColorField: View {
    let title: String
    @Binding var hex: String

    private var isValid: Bool { Color.isHex(hex) }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                TextField("", text: $hex, prompt: Text("#000000"))
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 90)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4).stroke(isValid ? Color.clear : Color.orange, lineWidth: 1.5))
                if !isValid {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help(String(localized: "No es un color válido: usa el formato #RRGGBB."))
                }
                ColorPicker("", selection: color, supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private var color: Binding<Color> {
        Binding(get: { Color(hex: hex) }, set: { hex = $0.hexString })
    }
}

struct PalettePreview: View {
    let account: ContentAccount

    var body: some View {
        let p = account.palette
        VStack(alignment: .leading, spacing: 8) {
            Text("ASÍ SE VEN")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(hex: p.accent))
                .foregroundColor(Color(hex: p.background))
            let lead = Text("Tus imágenes, ").foregroundColor(Color(hex: p.text))
            let accent = Text("con tus colores").foregroundColor(Color(hex: p.accent)).italic()
            Text("\(lead)\(accent)")
                .font(.system(size: 22, weight: .bold))
            HStack {
                Text(account.name.isEmpty ? String(localized: "Tu nombre") : account.name)
                Spacer()
                Text("1/5")
            }
            .font(.caption)
            .foregroundColor(Color(hex: p.muted))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: p.background))
                .overlay(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 6).fill(Color(hex: p.surface))
                        .frame(width: 70, height: 40)
                        .padding(12)
                }
        )
    }
}

extension Color {
    static func isHex(_ text: String) -> Bool {
        text.range(of: "^#[0-9A-Fa-f]{6}$", options: .regularExpression) != nil
    }

    init(hex: String) {
        let clean = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        let value = UInt32(clean, radix: 16) ?? 0
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1)
    }

    var hexString: String {
        guard let rgb = NSColor(self).usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int((rgb.redComponent * 255).rounded())
        let g = Int((rgb.greenComponent * 255).rounded())
        let b = Int((rgb.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    }
}

struct FfmpegRequirement: View {
    @State private var status = ToolCheck.status()

    var body: some View {
        if let status, !status.ffmpegFound {
            VStack(alignment: .leading, spacing: 6) {
                Label("Para el video con tu voz falta ffmpeg en el Mac.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                HStack {
                    Text(status.installCommand).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                    Button("Copiar") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(status.installCommand, forType: .string)
                    }
                    Button("Comprobar de nuevo") { self.status = ToolCheck.status() }
                }
            }
        } else if status == nil {
            Label("Falta un archivo interno de Hirebar. Vuelve a instalar la app.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }
}
