import Foundation
import HirebarApplication
import SwiftUI

extension SettingsModel {
    static let instructionFileNames = [
        "instrucciones-empleo.md",
        "instrucciones-portales-empleo.md",
        "instrucciones-entrevista.md",
        "instrucciones-freelance.md",
        "instrucciones-portales-freelance.md",
        "instrucciones-prospeccion.md",
        "instrucciones-prospeccion-envio.md",
        "instrucciones-seguimiento.md",
        "instrucciones-seguimiento-envio.md",
        "instrucciones-perfil.md",
        "instrucciones-contenido.md",
        "instrucciones-contenido-publicar.md",
        "instrucciones-redes.md",
        "instrucciones-linkedin-borrador.md",
        "instrucciones-linkedin-publicar.md",
        "instrucciones-semanal.md",
    ]

    func loadInstructionFiles() -> [InstructionFile] {
        Self.instructionFileNames.map { name in
            let url = Paths.workspace.appendingPathComponent(name)
            let text = try? String(contentsOf: url, encoding: .utf8)
            return InstructionFile(name: name, text: text ?? "", existedOnDisk: text != nil)
        }
    }

    func saveInstructionFiles() throws {
        for file in instructionFiles where file.existedOnDisk || !file.text.isEmpty {
            let url = Paths.workspace.appendingPathComponent(file.name)
            try file.text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    func instructionBinding(_ name: String) -> Binding<String> {
        Binding(
            get: { [weak self] in self?.instructionFiles.first { $0.name == name }?.text ?? "" },
            set: { [weak self] value in
                guard let self, let index = self.instructionFiles.firstIndex(where: { $0.name == name }) else { return }
                self.instructionFiles[index].text = value
            })
    }
}
