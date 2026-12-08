import HirebarDomain
import SwiftUI

struct SearchProfileEditor: View {
    @Binding var text: String
    let restoreDefaults: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                """
                perfil-busqueda.json: ciudad, salario mínimo, stack propio, listas de palabras bloqueadas y \
                queries de cada portal. Es JSON; si lo dejas mal formado, "Guardar" avisa y no lo aplica.
                """
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding([.horizontal, .top], 12)
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .padding(.horizontal, 8)
            HStack {
                Spacer()
                Button("Restaurar valores por defecto", action: restoreDefaults)
            }
            .padding([.horizontal, .bottom], 12)
        }
    }
}
