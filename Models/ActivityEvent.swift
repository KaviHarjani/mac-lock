import Foundation

enum ActivityType: String, Codable {
    case keyPress = "keyPress"
    case mouseMove = "mouseMove"
    case mouseClick = "mouseClick"
    case scroll = "scroll"

    var displayName: String {
        switch self {
        case .keyPress: return "Keyboard Activity"
        case .mouseMove: return "Mouse Movement"
        case .mouseClick: return "Mouse Click"
        case .scroll: return "Scrolling"
        }
    }

    var iconName: String {
        switch self {
        case .keyPress: return "keyboard"
        case .mouseMove: return "cursorarrow.motionlines"
        case .mouseClick: return "cursorarrow.click"
        case .scroll: return "scroll"
        }
    }
}

struct ActivityEvent: Codable, Identifiable {
    let id: UUID
    let type: ActivityType
    let timestamp: Date

    init(id: UUID = UUID(), type: ActivityType, timestamp: Date = Date()) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
    }
}
