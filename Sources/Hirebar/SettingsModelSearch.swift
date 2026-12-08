import Foundation
import HirebarApplication

extension SettingsModel {
    func restoreSearchDefaults() {
        searchProfileText = String(data: profileRepository.defaultSearchProfile().encoded() ?? Data(), encoding: .utf8) ?? ""
    }
}
