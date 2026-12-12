import Foundation
import HirebarApplication
import HirebarDomain
import UserNotifications

private let log = Log(.notifications)

public actor DeniedWarningThrottle {
    static let interval: TimeInterval = 3600
    var last: Date?

    public init() {}

    func shouldWarn(now: Date) -> Bool {
        guard last.map({ now.timeIntervalSince($0) > Self.interval }) ?? true else { return false }
        last = now
        return true
    }
}

public enum MacNotifications {
    static let bodyLimit = 900
    static let appExtension = "app"

    public static var isAvailable: Bool { Bundle.main.bundleURL.pathExtension == appExtension }

    public static func show(title: String, body: String, deniedWarnings: DeniedWarningThrottle) {
        guard isAvailable else {
            log.write("Aviso sin canal: \(title)")
            return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = String(body.prefix(bodyLimit))
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        Task {
            guard await isAllowed() else {
                if await deniedWarnings.shouldWarn(now: Date()) {
                    log.write("Aviso no mostrado: macOS no tiene permiso de notificaciones para Hirebar")
                }
                return
            }
            do {
                try await UNUserNotificationCenter.current().add(request)
            } catch {
                log.write("Notificación de macOS no mostrada: \(error.localizedDescription)")
            }
        }
    }

    public static func requestPermission() async -> Bool {
        guard isAvailable else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    public static func requestPermissionIfUndecided() async {
        guard isAvailable else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = await requestPermission()
    }

    public static func permissionState() async -> PermissionState {
        guard isAvailable else { return .denied }
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .denied
        default: return .undecided
        }
    }

    public static func isAllowed() async -> Bool {
        guard isAvailable else { return false }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }
}

public struct MacDesktopNotifications: DesktopNotifications {
    let deniedWarnings = DeniedWarningThrottle()

    public init() {}

    public func show(title: String, body: String) {
        MacNotifications.show(title: title, body: body, deniedWarnings: deniedWarnings)
    }
}
