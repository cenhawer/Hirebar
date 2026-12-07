import HirebarApplication
import HirebarDomain

extension SettingsModel {
    func refreshVoices() {
        let saved = contentAccountRepository.load()
        for index in contentAccounts.indices {
            contentAccounts[index].account.voiceId = saved.first { $0.id == contentAccounts[index].account.id }?.voiceId
        }
    }

    func confirmedAutoPublish(_ edited: [ContentAccount]) -> [ContentAccount] {
        let saved = contentAccountRepository.load()
        let turnedOn = AutoPublish.newlyEnabled(saved: saved, edited: edited)
        let confirmed = turnedOn.isEmpty || AutoPublishConfirmation.ask(turnedOn, networks: networks)
        let accounts = edited.map { account in
            var account = account
            if let stored = saved.first(where: { $0.id == account.id }) { account.voiceId = stored.voiceId }
            if !confirmed && turnedOn.contains(where: { $0.id == account.id }) { account.autoPublish = false }
            return account
        }
        let changed = AutoPublish.newlyEnabled(saved: saved, edited: accounts) + AutoPublish.newlyDisabled(saved: saved, edited: accounts)
        for account in changed { AutoPublish.record(account, from: AutoPublishConfirmation.settingsOrigin) }
        return accounts
    }
}
