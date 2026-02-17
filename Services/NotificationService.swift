import Foundation
import UserNotifications

final class NotificationService: NSObject {
    static let shared = NotificationService()

    private let notificationCenter = UNUserNotificationCenter.current()

    private override init() {
        super.init()
        notificationCenter.delegate = self
    }

    // MARK: - Authorization

    func requestAuthorization() {
        notificationCenter.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification authorization error: \(error)")
            }

            if granted {
                print("Notification authorization granted")
            }
        }
    }

    // MARK: - Local Notifications

    func sendActivityNotification(deviceName: String, activityType: ActivityType) {
        let content = UNMutableNotificationContent()
        content.title = "Activity Detected"
        content.body = "\(deviceName): \(activityType.displayName)"
        content.sound = .default
        content.categoryIdentifier = "ACTIVITY_ALERT"

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        notificationCenter.add(request) { error in
            if let error = error {
                print("Failed to send notification: \(error)")
            }
        }
    }

    func sendConnectionLostNotification(deviceName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Connection Lost"
        content.body = "Lost connection to \(deviceName)"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        notificationCenter.add(request)
    }

    // MARK: - Notification Categories

    func registerNotificationCategories() {
        let lockAction = UNNotificationAction(
            identifier: "LOCK_ACTION",
            title: "Lock Now",
            options: [.destructive]
        )

        let keepUnlockedAction = UNNotificationAction(
            identifier: "KEEP_UNLOCKED_ACTION",
            title: "Keep Unlocked",
            options: []
        )

        let activityCategory = UNNotificationCategory(
            identifier: "ACTIVITY_ALERT",
            actions: [lockAction, keepUnlockedAction],
            intentIdentifiers: [],
            options: []
        )

        notificationCenter.setNotificationCategories([activityCategory])
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationService: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        switch response.actionIdentifier {
        case "LOCK_ACTION":
            ConnectionManager.shared.sendLockCommand()

        case "KEEP_UNLOCKED_ACTION":
            // Do nothing, just dismiss
            break

        default:
            break
        }

        completionHandler()
    }
}
