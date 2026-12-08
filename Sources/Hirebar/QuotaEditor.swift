import SwiftUI

struct QuotaEditor: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            platformSection("Freelancer.com", platform: .freelancer)
            platformSection("Workana", platform: .workana)
        }
        .formStyle(.grouped)
    }

    private func platformSection(_ title: String, platform: SettingsModelQuotaPlatform) -> some View {
        Section {
            TextField("Restantes", text: model.intBinding(\.restantes, platform: platform))
            TextField("Total del ciclo", text: model.intBinding(\.total, platform: platform))
            TextField("Renueva (yyyy-MM-dd)", text: model.dateBinding(\.renueva, platform: platform))
            TextField("Última revisión (yyyy-MM-dd)", text: model.dateBinding(\.revisado, platform: platform))
        } header: {
            Text(title)
        } footer: {
            if platform == .freelancer {
                Text("Datos manuales: se actualizan a mano cuando la plataforma avisa el cupo o la renovación.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
