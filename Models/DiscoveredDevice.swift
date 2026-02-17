import Foundation

enum ConnectionType: Int, Codable {
    case local = 0
    case remote = 1
}

struct DiscoveredDevice: Identifiable, Equatable, Codable {
    let id: UUID
    var name: String
    var host: String
    var port: Int
    var connectionType: ConnectionType
    var relayURL: String?

    init(id: UUID = UUID(), name: String, host: String, port: Int, connectionType: ConnectionType = .local, relayURL: String? = nil) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.connectionType = connectionType
        self.relayURL = relayURL
    }

    static func == (lhs: DiscoveredDevice, rhs: DiscoveredDevice) -> Bool {
        return lhs.id == rhs.id
    }
}
