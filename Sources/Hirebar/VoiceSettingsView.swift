import AppKit
import HirebarApplication
import HirebarDomain
import SwiftUI
import UniformTypeIdentifiers

@Observable
final class VoiceSettingsModel {
    let setup: VoiceSetup
    let accounts: ContentAccountRepository
    var key = ""
    var hasKey = false
    var accountId = ""
    var choices: [ContentAccount] = []
    var busy = false
    var message: String?
    var succeeded = false
    var onVoiceChange: (() -> Void)?

    init(setup: VoiceSetup, accounts: ContentAccountRepository) {
        self.setup = setup
        self.accounts = accounts
    }

    var selected: ContentAccount? { choices.first { $0.id == accountId } }

    func reload() {
        hasKey = setup.hasKey
        choices = accounts.load().filter(\.enabled)
        if selected == nil { accountId = choices.first(where: \.video)?.id ?? choices.first?.id ?? "" }
    }

    func saveKey() {
        let candidate = key
        run { setup in
            switch await setup.saveKey(candidate) {
            case .success: return (true, String(localized: "Clave guardada en el Llavero."))
            case .failure(let failure): return (false, String(localized: "No guardé la clave: \(failure.explanation)."))
            }
        } done: { [weak self] in
            if self?.succeeded == true { self?.key = "" }
        }
    }

    func removeKey() {
        succeeded = setup.removeKey()
        message = succeeded ? String(localized: "Clave borrada del Llavero.") : String(localized: "No pude borrar la clave del Llavero.")
        reload()
    }

    func createFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = true
        panel.message = String(localized: "Elige de 1 a 3 minutos de tu voz, sin ruido ni eco.")
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        createVoice(from: panel.urls)
    }

    func createFromRecordings() {
        let recordings = setup.recordings(for: accountId)
        guard !recordings.isEmpty else {
            succeeded = false
            message = String(localized: "No hay notas de voz guardadas de esta cuenta. Usa un archivo.")
            return
        }
        createVoice(from: recordings)
    }

    func createVoice(from samples: [URL]) {
        let account = accountId
        run { setup in
            switch await setup.createVoice(for: account, samples: samples) {
            case .success: return (true, String(localized: "Voz lista."))
            case .failure(let failure): return (false, String(localized: "No pude crear la voz: \(failure.explanation)."))
            }
        } done: { [weak self] in
            self?.onVoiceChange?()
        }
    }

    func removeVoice() {
        let account = accountId
        run { setup in
            switch await setup.removeVoice(for: account) {
            case .success: return (true, String(localized: "Voz borrada. Los videos vuelven a esperar tu nota de voz."))
            case .failure(let failure): return (false, String(localized: "No pude borrar la voz: \(failure.explanation)."))
            }
        } done: { [weak self] in
            self?.onVoiceChange?()
        }
    }

    private func run(_ work: @escaping @Sendable (VoiceSetup) async -> (Bool, String), done: @escaping () -> Void) {
        guard !busy else { return }
        busy = true
        message = nil
        let setup = setup
        Task { @MainActor [weak self] in
            let (ok, text) = await work(setup)
            self?.busy = false
            self?.succeeded = ok
            self?.message = text
            self?.reload()
            done()
        }
    }
}

struct VoiceSettingsSection: View {
    @Bindable var model: VoiceSettingsModel

    var body: some View {
        Section {
            Text(
                """
                Hirebar narra los videos con tu voz clonada en ElevenLabs (plan Starter). La clave va al Llavero de \
                macOS y tu muestra de voz sale una sola vez hacia ElevenLabs para crear la voz.
                """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            LabeledContent("Clave de ElevenLabs") {
                HStack {
                    SecureField("", text: $model.key, prompt: Text(model.hasKey ? "Guardada" : "sk_…"))
                        .textFieldStyle(.roundedBorder)
                    Button("Comprobar y guardar", action: model.saveKey)
                        .disabled(model.busy || model.key.trimmingCharacters(in: .whitespaces).isEmpty)
                    if model.hasKey {
                        Button("Borrar", role: .destructive, action: model.removeKey).disabled(model.busy)
                    }
                }
            }
            if model.hasKey && !model.choices.isEmpty {
                Picker("Cuenta", selection: $model.accountId) {
                    ForEach(model.choices) { Text($0.title).tag($0.id) }
                }
                if model.selected?.hasVoice == true {
                    LabeledContent("Voz") {
                        HStack {
                            Label("Voz lista", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                            Button("Borrar voz", role: .destructive, action: model.removeVoice).disabled(model.busy)
                        }
                    }
                } else {
                    LabeledContent("Crear voz") {
                        HStack {
                            Button("Elegir archivo…", action: model.createFromFile)
                            Button("Usar mis últimas notas de voz", action: model.createFromRecordings)
                        }
                        .disabled(model.busy)
                    }
                }
            }
            if model.busy { ProgressView().controlSize(.small) }
            if let message = model.message {
                Label(message, systemImage: model.succeeded ? "checkmark.circle" : "exclamationmark.triangle.fill")
                    .foregroundStyle(model.succeeded ? Color.secondary : Color.orange)
            }
        } header: {
            Label("Voz", systemImage: "waveform")
        }
    }
}
