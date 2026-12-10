import AppKit
import HirebarApplication
import HirebarDomain
import HirebarStorage

extension SettingsModel {
    private func templatesFile() -> URL {
        if !FileManager.default.fileExists(atPath: ContentTemplateStore.url.path) {
            try? ContentTemplateStore.save(ContentTemplateStore.load())
        }
        return ContentTemplateStore.url
    }

    private func contentAccountsFile() -> URL {
        if !FileManager.default.fileExists(atPath: ContentAccountStore.url.path) {
            try? contentAccountRepository.save(contentAccountRepository.load())
        }
        return ContentAccountStore.url
    }

    private func fileToReveal() -> URL {
        switch selection {
        case .profile, .skills: return Profile.url
        case .engine, .channel, .email: return Paths.config
        case .templates: return templatesFile()
        case .content: return contentAccountsFile()
        case .agent(let kind): return AgentStore.url(for: kind)
        case .search: return Paths.searchProfile
        case .instructions: return Paths.workspace.appendingPathComponent(SettingsModel.instructionFileNames[0])
        case .scheduleRetention: return Paths.motorOverride
        case .quotas: return Quotas.url
        case nil: return Paths.workspace
        }
    }

    func revealFile() {
        Paths.ensure()
        AgentStore.writeMissingDefaults()
        if selection == nil {
            NSWorkspace.shared.open(Paths.workspace)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([fileToReveal()])
        }
    }
}
