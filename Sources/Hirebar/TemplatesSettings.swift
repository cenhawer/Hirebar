import HirebarDomain
import SwiftUI

extension TemplateKind {
    var title: String { self == .email ? String(localized: "Correo") : String(localized: "Post") }
}

struct TemplatesEditor: View {
    @Binding var templates: [EditableTemplate]

    var body: some View {
        Form {
            Section {
                Text(
                    """
                    Guarda plantillas de correo y de post con un nombre y "cuándo usarla": la IA elige sola la \
                    que mejor encaje con cada caso, o redacta libre si ninguna aplica.
                    """
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                HStack {
                    Button {
                        templates.append(EditableTemplate(template: ContentTemplate(kind: .email)))
                    } label: {
                        Label("Agregar plantilla de correo", systemImage: "plus")
                    }
                    Button {
                        templates.append(EditableTemplate(template: ContentTemplate(kind: .post)))
                    } label: {
                        Label("Agregar plantilla de post", systemImage: "plus")
                    }
                }
            }
            ForEach($templates) { $item in
                TemplateSection(template: $item.template) {
                    templates.removeAll { $0.id == item.id }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct TemplateSection: View {
    @Binding var template: ContentTemplate
    let onRemove: () -> Void

    var body: some View {
        Section {
            Picker("Tipo", selection: $template.kind) {
                ForEach(TemplateKind.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Nombre", text: $template.name, prompt: Text("Empresa tech sin contacto previo"))
            TextField(
                "Cuándo usarla", text: $template.whenToUse,
                prompt: Text("Primer contacto con una empresa de software que no conoce a la persona"), axis: .vertical
            )
            .lineLimit(2...4)
            TextField(
                "Esqueleto", text: $template.skeleton, prompt: Text("Estructura o ejemplo que la IA adapta a cada caso"),
                axis: .vertical
            )
            .lineLimit(4...10)
            Button("Quitar esta plantilla", role: .destructive, action: onRemove)
        } header: {
            Label(template.title, systemImage: template.kind == .email ? "envelope" : "text.bubble")
        }
    }
}
