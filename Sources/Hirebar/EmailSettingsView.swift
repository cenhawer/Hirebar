import AppKit
import HirebarApplication
import SwiftUI

@Observable
final class EmailSettingsModel {
    var state: EmailChannelState = .notConnected
    var clientId = ""
    var clientSecret = ""
    var connecting = false

    static let googleCloudConsole = URL(string: "https://console.cloud.google.com/")

    let engine: Engine

    init(engine: Engine) {
        self.engine = engine
        engine.controller.emailChannel.onChange = { [weak self] state in
            Task { @MainActor in self?.state = state }
        }
    }

    func reload() {
        state = engine.controller.emailChannel.state
        if clientId.isEmpty { clientId = engine.controller.emailChannel.clientId }
        if clientSecret.isEmpty { clientSecret = engine.controller.emailChannel.clientSecret }
    }

    func connect() {
        guard !connecting else { return }
        let id = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = clientSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !secret.isEmpty else { return }
        connecting = true
        let channel = engine.controller.emailChannel
        Task { @MainActor [weak self] in
            await channel.connect(clientId: id, clientSecret: secret)
            self?.connecting = false
            self?.reload()
        }
    }

    func disconnect() {
        engine.controller.emailChannel.disconnect()
        reload()
    }

    func openGoogleCloudConsole() {
        if let url = Self.googleCloudConsole { NSWorkspace.shared.open(url) }
    }
}

struct EmailSettingsView: View {
    @Bindable var model: EmailSettingsModel

    var body: some View {
        Form {
            Section("Gmail") {
                content
            }
        }
        .formStyle(.grouped)
        .onAppear { model.reload() }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .notConnected, .error:
            setup
        case .connecting:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Abriendo tu navegador para que autorices a Hirebar…")
            }
        case .connected(let address):
            LabeledContent("Conectado como") { Text(address) }
            Button("Desconectar", role: .destructive) { model.disconnect() }
        }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 10) {
            if case .error(let error) = model.state {
                Label(Self.errorText(error), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            Text(Self.stepsText).font(.callout)
            Button("Abrir Google Cloud Console") { model.openGoogleCloudConsole() }
            TextField("Client ID", text: $model.clientId)
                .textFieldStyle(.roundedBorder)
            SecureField("Client secret", text: $model.clientSecret)
                .textFieldStyle(.roundedBorder)
            Button("Conectar Gmail") { model.connect() }
                .disabled(model.clientId.isEmpty || model.clientSecret.isEmpty)
        }
    }

    static let stepsText = String(
        localized:
            """
            1. En Google Cloud Console crea un proyecto y habilita la Gmail API.
            2. En la pantalla de consentimiento OAuth, agrega los permisos gmail.send y \
            gmail.settings.basic (para traer tu firma real a los correos), pon tu propia cuenta \
            como usuario de prueba y deja la app en modo "Testing".
            3. Crea credenciales de tipo OAuth client ID, para una app de escritorio ("Desktop app").
            4. Copia aquí el Client ID y el Client secret y presiona Conectar Gmail.
            """)

    static func errorText(_ error: GoogleAuthError) -> String {
        switch error {
        case .missingCredentials: return String(localized: "Falta el Client ID o el Client secret.")
        case .cancelled: return String(localized: "Cerraste la ventana de Google antes de terminar. Inténtalo de nuevo.")
        case .network: return String(localized: "No pude hablar con Google. Revisa tu conexión e inténtalo de nuevo.")
        case .denied: return String(localized: "Google rechazó la conexión. Revisa el Client ID y el Client secret.")
        case .keychainFailed:
            return String(localized: "No pude guardar las credenciales en el Llavero de macOS. Revisa que esté desbloqueado.")
        }
    }
}
