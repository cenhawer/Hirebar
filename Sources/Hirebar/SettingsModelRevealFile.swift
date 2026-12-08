import AppKit
import HirebarApplication
import HirebarDomain
import HirebarStorage

extension SettingsModel {
    func revealFile() {
        Paths.ensure()
        AgentStore.writeMissingDefaults()
        switch selection {
        case .profile, .skills:
            NSWorkspace.shared.activateFileViewerSelecting([Profile.url])
        case .engine, .channel, .email:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.config])
        case .templates:
            if !FileManager.default.fileExists(atPath: ContentTemplateStore.url.path) {
                try? ContentTemplateStore.save(ContentTemplateStore.load())
            }
            NSWorkspace.shared.activateFileViewerSelecting([ContentTemplateStore.url])
        case .content:
            if !FileManager.default.fileExists(atPath: ContentAccountStore.url.path) {
                try? contentAccountRepository.save(contentAccountRepository.load())
            }
            NSWorkspace.shared.activateFileViewerSelecting([ContentAccountStore.url])
        case .agent(let kind):
            NSWorkspace.shared.activateFileViewerSelecting([AgentStore.url(for: kind)])
        case .search:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.searchProfile])
        case .instructions:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.workspace.appendingPathComponent(SettingsModel.instructionFileNames[0])])
        case .scheduleRetention:
            NSWorkspace.shared.activateFileViewerSelecting([Paths.motorOverride])
        case nil:
            NSWorkspace.shared.open(Paths.workspace)
        }
    }
}
