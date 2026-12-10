import SwiftUI

struct InstructionsEditor: View {
    @Bindable var model: SettingsModel
    @State private var selected: String?

    var body: some View {
        HStack(spacing: 0) {
            List(SettingsModel.instructionFileNames, id: \.self, selection: $selected) { name in
                Text(name).tag(name)
            }
            .listStyle(.sidebar)
            .frame(width: 220)
            Divider()
            if let selected {
                TextEditor(text: model.instructionBinding(selected))
                    .font(.system(.body, design: .monospaced))
                    .padding(8)
                    .id(selected)
            } else {
                Text("Elige un archivo a la izquierda.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { if selected == nil { selected = SettingsModel.instructionFileNames.first } }
    }
}
