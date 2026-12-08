import Foundation
import HirebarApplication
import SwiftUI

extension SettingsModel {
    func scheduleBinding(_ keyPath: WritableKeyPath<EnginePolicy.Scheduler, Int>) -> Binding<Int> {
        Binding(
            get: { [weak self] in self?.schedule?[keyPath: keyPath] ?? 0 },
            set: { [weak self] value in self?.schedule?[keyPath: keyPath] = value })
    }

    func retentionBinding(_ keyPath: WritableKeyPath<RetentionPolicy, Int>) -> Binding<Int> {
        Binding(
            get: { [weak self] in self?.retention?[keyPath: keyPath] ?? 0 },
            set: { [weak self] value in self?.retention?[keyPath: keyPath] = value })
    }

    func saveScheduleAndRetention() throws {
        if let schedule, let defaults = try? EnginePolicy.bundled() {
            var policy = EnginePolicy.effective(defaults: defaults)
            policy.programador = schedule
            try EnginePolicy.save(policy)
        }
        if let retention {
            try RetentionPolicy.save(retention)
        }
    }
}
