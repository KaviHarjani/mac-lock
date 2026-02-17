import Foundation
import UIKit

struct Constants {
    // MARK: - Network
    struct Network {
        static let serviceType = "_maciphonlock._tcp"
        static let defaultPort: UInt16 = 52521
        static let pingInterval: TimeInterval = 30
        static let connectionTimeout: TimeInterval = 10
        static let maxReconnectAttempts = 3
        static let defaultRelayURL = "wss://relay.example.com"
    }

    // MARK: - Colors
    struct Colors {
        static let primary = UIColor.systemBlue
        static let secondary = UIColor.systemGreen
        static let accent = UIColor.systemRed
        static let warning = UIColor.systemOrange
    }

    // MARK: - UserDefaults Keys
    struct UserDefaultsKeys {
        static let pinCode = "pin_code"
        static let hasCompletedOnboarding = "has_completed_onboarding"
        static let notificationsEnabled = "notifications_enabled"
        static let activityAlertsEnabled = "activity_alerts_enabled"
        static let connectionMode = "connection_mode"
        static let relayServerURL = "relay_server_url"
        static let savedDevices = "saved_devices"
        static let autoConnectEnabled = "auto_connect_enabled"
    }

    // MARK: - Notifications
    struct Notifications {
        static let deviceConnected = Notification.Name("deviceConnected")
        static let deviceDisconnected = Notification.Name("deviceDisconnected")
        static let activityDetected = Notification.Name("activityDetected")
        static let connectionStatusChanged = Notification.Name("connectionStatusChanged")
    }
    
    // MARK: - Connection Mode
    enum ConnectionMode: Int {
        case localOnly = 0
        case remoteViaCloud = 1
    }
}
