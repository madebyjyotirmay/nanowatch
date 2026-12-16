import Foundation
import UserNotifications

/// Tells the user a timer is done while the app isn't in front.
public protocol TimerAlerts: Sendable {
    func schedule(id: String, title: String, at date: Date)
    func cancel(id: String)
    func cancelAll()
}

/// Uses local notifications. Asks for permission the first time a timer starts.
public struct NotificationAlerts: TimerAlerts {
    private static let prefix = "openui-watch."
    public init() {}

    public func schedule(id: String, title: String, at date: Date) {
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let delay = date.timeIntervalSinceNow
            guard delay > 0 else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = "Time's up"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.prefix + id, content: content, trigger: trigger))
        }
    }

    public func cancel(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.prefix + id])
    }

    public func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}
