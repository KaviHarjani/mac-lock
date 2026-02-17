import Foundation

struct DeviceStatus {
    var isLocked: Bool
    var lastActivity: Date?
    var batteryLevel: Int?
    var isConnected: Bool

    init(isLocked: Bool = false, lastActivity: Date? = nil, batteryLevel: Int? = nil, isConnected: Bool = false) {
        self.isLocked = isLocked
        self.lastActivity = lastActivity
        self.batteryLevel = batteryLevel
        self.isConnected = isConnected
    }
}
