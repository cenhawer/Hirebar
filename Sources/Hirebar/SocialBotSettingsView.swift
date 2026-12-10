import AppKit
import HirebarApplication
import HirebarDomain
import HirebarTelegram
import SwiftUI

@Observable
final class SocialChannelSettingsModel {
    var state: SocialChannelState = .workUnlinked
    var token = ""
    var checking = false
    var problem: String?

    let engine: Engine

    init(engine: Engine) {
        self.engine = engine
        engine.controller.socialChannel.onChange = { [weak self] state in
            Task { @MainActor in self?.state = state }
        }
    }

    func reload() { state = engine.controller.socialChannel.state }

    func checkToken() {
        guard !checking else { return }
        let candidate = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Telegram.looksLikeToken(candidate) else {
            problem = String(localized: "Ese token no tiene el formato de @BotFather (123456789:AA…). Cópialo completo.")
            return
        }
        checking = true
        problem = nil
        let channel = engine.controller.socialChannel
        Task { @MainActor [weak self] in
            let result = await channel.useToken(candidate)
            self?.finishCheck(result)
        }
    }

    func finishCheck(_ result: BotCheck) {
        checking = false
        switch result {
        case .valid: token = ""
        case .rejected: problem = String(localized: "Telegram no reconoce ese token. Revísalo en @BotFather.")
        case .unreachable: problem = String(localized: "No pude hablar con Telegram. Revisa la conexión a internet.")
        case .notSaved: problem = String(localized: "No pude guardar el token en el Llavero de macOS.")
        case .sameBot: problem = String(localized: "Ese es el mismo bot que ya usas para trabajo. Usa un token distinto.")
        }
        reload()
    }

    func sendTest() { engine.controller.sendSocialTestMessage() }

    func startPairing() { engine.controller.socialChannel.startPairing() }
    func cancelPairing() { engine.controller.socialChannel.cancelPairing() }

    func removeBot() {
        if engine.controller.socialChannel.removeBot() == .keychainFailed {
            problem = String(localized: "No pude borrar el token del Llavero de macOS.")
        }
        reload()
    }

    func openBotFather() {
        if let url = ChannelSettingsModel.botFather { NSWorkspace.shared.open(url) }
    }
}

enum SocialChannelStatusText {
    static func describe(_ state: SocialChannelState) -> String {
        switch state {
        case .misconfigured: return String(localized: "Falta reinstalar la app")
        case .workUnlinked: return String(localized: "Ancla primero el bot de trabajo")
        case .notConfigured: return String(localized: "Sin conectar")
        case .tokenRejected: return String(localized: "El token ya no sirve")
        case .unlinked, .expired: return String(localized: "Falta vincular")
        case .waitingForHello: return String(localized: "Esperando tu mensaje")
        case .connected(let owner, _): return String(localized: "Conectado como \(ChannelSettingsView.describe(owner))")
        }
    }
}

struct SocialChannelSettingsView: View {
    @Bindable var model: SocialChannelSettingsModel
    @State private var confirmingRemoveBot = false

    var body: some View {
        Section("Bot de redes") {
            content
            if let problem = model.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
        .onAppear { model.reload() }
        .confirmationDialog("¿Quitar el bot de redes?", isPresented: $confirmingRemoveBot, titleVisibility: .visible) {
            Button("Quitar bot", role: .destructive) { model.removeBot() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Lo de Contenido vuelve a llegar por el bot de trabajo.")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .misconfigured:
            Label("Falta un archivo interno de Hirebar. Vuelve a instalar la app.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case .workUnlinked:
            Text("Ancla primero el bot de trabajo arriba para poder conectar el bot de redes.").foregroundStyle(.secondary)
        case .notConfigured(let dropped):
            if dropped { Text("Se desconectó porque cambiaste la cuenta del bot de trabajo.").foregroundStyle(.orange) }
            tokenEntry
        case .tokenRejected:
            tokenEntry
        case .unlinked(let bot, let dropped):
            if dropped { Text("Se desconectó porque cambiaste la cuenta del bot de trabajo.").foregroundStyle(.orange) }
            unlinked(bot: bot)
        case .expired(let bot):
            Text("No llegó ningún mensaje a tiempo.").foregroundStyle(.secondary)
            unlinked(bot: bot)
        case .waitingForHello(let bot):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Escríbele desde tu cuenta a @\(bot).")
            }
            HStack {
                Button("Cancelar") { model.cancelPairing() }
                Spacer()
                Button("Usar otro token", role: .destructive) { confirmingRemoveBot = true }
            }
        case .connected(let owner, let bot):
            LabeledContent("Conectado como") { Text(ChannelSettingsView.describe(owner)) }
            LabeledContent("Bot") { Text("@\(bot)") }
            HStack {
                Button("Enviar aviso de prueba") { model.sendTest() }
                Spacer()
                Button("Quitar bot", role: .destructive) { confirmingRemoveBot = true }
            }
        }
    }

    @ViewBuilder
    private func unlinked(bot: String) -> some View {
        Text("Bot @\(bot) listo. Escríbele desde tu cuenta de Telegram para conectarlo.")
        HStack {
            Button("Empezar") { model.startPairing() }.buttonStyle(.borderedProminent)
            Spacer()
            Button("Usar otro token", role: .destructive) { confirmingRemoveBot = true }
        }
    }

    private var tokenEntry: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Crea otro bot en @BotFather, copia su token y pégalo aquí.").font(.callout)
            Button("Abrir @BotFather") { model.openBotFather() }
            HStack {
                SecureField("123456789:AA…", text: $model.token)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { model.checkToken() }
                Button("Comprobar") { model.checkToken() }
                    .disabled(model.checking || model.token.isEmpty)
                if model.checking { ProgressView().controlSize(.small) }
            }
        }
    }
}
