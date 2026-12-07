import HirebarDomain
import SwiftUI

struct NetworkAccountRow: View {
    let title: String
    @Binding var entry: NetworkAccount

    var body: some View {
        LabeledContent {
            HStack {
                TextField("", text: $entry.handle, prompt: Text("@mi_empresa"))
                    .textFieldStyle(.roundedBorder)
                    .disabled(!entry.enabled)
                Toggle("", isOn: $entry.enabled).labelsHidden()
            }
        } label: {
            Text(title)
        }
    }
}

struct DaysPicker: View {
    @Binding var days: [String]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TaskEditor.days) { day in
                Toggle(day.title, isOn: binding(day.id))
                    .toggleStyle(.button)
                    .controlSize(.small)
            }
        }
    }

    private var selected: Set<String> {
        let names = Set(days.map { TextTools.normalize($0).trimmingCharacters(in: .whitespaces) })
        if names.contains("todos") { return Set(TaskEditor.days.map(\.id)) }
        if names.contains("habiles") { return TaskEditor.workdays.union(names.subtracting(["habiles"])) }
        return names
    }

    private func binding(_ key: String) -> Binding<Bool> {
        Binding(
            get: { selected.contains(key) },
            set: { on in
                var chosen = selected
                if on { chosen.insert(key) } else { chosen.remove(key) }
                days = chosen.count == 7 ? ["todos"] : TaskEditor.days.map(\.id).filter { chosen.contains($0) }
            })
    }
}
