import Foundation
import HirebarDomain
import HirebarStorage
import SwiftUI

extension SettingsModel {
    func loadQuotas() -> (freelancer: PlatformQuota, workana: PlatformQuota) {
        let quotas = Quotas.load()
        return (quotas["freelancer"] ?? PlatformQuota(), quotas["workana"] ?? PlatformQuota())
    }

    func saveQuotas() throws {
        try Quotas.save(["freelancer": freelancerQuota, "workana": workanaQuota])
    }

    func intBinding(_ keyPath: WritableKeyPath<PlatformQuota, Int?>, platform: SettingsModelQuotaPlatform) -> Binding<String> {
        Binding(
            get: { [weak self] in self?.quota(platform)[keyPath: keyPath].map(String.init) ?? "" },
            set: { [weak self] text in self?.setQuota(platform) { $0[keyPath: keyPath] = Int(text) } })
    }

    func dateBinding(_ keyPath: WritableKeyPath<PlatformQuota, String?>, platform: SettingsModelQuotaPlatform) -> Binding<String> {
        Binding(
            get: { [weak self] in self?.quota(platform)[keyPath: keyPath] ?? "" },
            set: { [weak self] text in self?.setQuota(platform) { $0[keyPath: keyPath] = text.isEmpty ? nil : text } })
    }

    private func quota(_ platform: SettingsModelQuotaPlatform) -> PlatformQuota {
        platform == .freelancer ? freelancerQuota : workanaQuota
    }

    private func setQuota(_ platform: SettingsModelQuotaPlatform, _ change: (inout PlatformQuota) -> Void) {
        if platform == .freelancer {
            change(&freelancerQuota)
        } else {
            change(&workanaQuota)
        }
    }
}

enum SettingsModelQuotaPlatform {
    case freelancer
    case workana
}
