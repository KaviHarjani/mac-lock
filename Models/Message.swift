import Foundation

enum MessageType: UInt8 {
    case ping = 0x01
    case pong = 0x02
    case lock = 0x10
    case unlock = 0x11
    case snapshot = 0x20
    case snapshotData = 0x21
    case activityEvent = 0x30
    case authRequest = 0x40
    case authResponse = 0x41
    case statusUpdate = 0x50
}

struct Message {
    static let magicBytes: [UInt8] = [0x4D, 0x49] // "MI" for Mac-iPhone

    let type: MessageType
    let payload: Data?

    init(type: MessageType, payload: Data? = nil) {
        self.type = type
        self.payload = payload
    }

    func encode() -> Data {
        var data = Data(Message.magicBytes)
        data.append(type.rawValue)

        let payloadData = payload ?? Data()
        var length = UInt32(payloadData.count).bigEndian
        data.append(Data(bytes: &length, count: 4))
        data.append(payloadData)

        return data
    }

    static func decode(from data: Data) -> Message? {
        guard data.count >= 7 else { return nil }
        guard data[0] == magicBytes[0], data[1] == magicBytes[1] else { return nil }

        guard let type = MessageType(rawValue: data[2]) else { return nil }

        // Safe byte-by-byte conversion to avoid unsafe pointer issues
        let lengthBytes = [UInt8](data.subdata(in: 3..<7))
        let length = UInt32(lengthBytes[0]) << 24 |
                     UInt32(lengthBytes[1]) << 16 |
                     UInt32(lengthBytes[2]) << 8 |
                     UInt32(lengthBytes[3])

        if data.count < 7 + Int(length) {
            return nil
        }

        let payload: Data?
        if length > 0 {
            payload = data.subdata(in: 7..<(7 + Int(length)))
        } else {
            payload = nil
        }

        return Message(type: type, payload: payload)
    }
}

// MARK: - Payload Structures

struct AuthRequest: Codable {
    let pinHash: String

    init(pin: String) {
        self.pinHash = pin.sha256Hash()
    }
}

struct AuthResponse: Codable {
    let success: Bool
    let message: String?
}

struct StatusPayload: Codable {
    let isLocked: Bool
    let batteryLevel: Int?
    let lastActivity: Date?
}

struct SnapshotPayload: Codable {
    let imageData: String // Base64 encoded
}
