import Foundation

final class MessageParser {

    private var buffer = Data()
    private static let magicBytes: [UInt8] = [0x4D, 0x49]
    private let lock = NSLock()

    func parse(data: Data) -> [Message] {
        lock.lock()
        defer { lock.unlock() }
        
        buffer.append(data)
        print("[DEBUG] MessageParser: buffer now has \(buffer.count) bytes")
        print("[DEBUG] MessageParser: buffer hex: \(buffer.prefix(20).map { String(format: "%02x", $0) }.joined(separator: " "))")

        var messages: [Message] = []

        while buffer.count >= 7 {
            print("[DEBUG] MessageParser: checking magic bytes...")
            print("[DEBUG] MessageParser: buffer count before access: \(buffer.count)")
            
            // Convert to array for safer access
            let bufferArray = [UInt8](buffer)
            print("[DEBUG] MessageParser: bufferArray count: \(bufferArray.count)")
            
            guard bufferArray.count >= 2 else {
                print("[DEBUG] MessageParser: buffer too small for magic bytes")
                break
            }
            
            let byte0 = bufferArray[0]
            let byte1 = bufferArray[1]
            print("[DEBUG] MessageParser: byte0=\(String(format: "%02x", byte0)), byte1=\(String(format: "%02x", byte1))")
            
            guard byte0 == Self.magicBytes[0], byte1 == Self.magicBytes[1] else {
                // Skip invalid byte
                print("[DEBUG] MessageParser: invalid magic bytes (\(byte0), \(byte1)), skipping")
                buffer.removeFirst(1)
                continue
            }

            print("[DEBUG] MessageParser: magic bytes OK")
            
            guard bufferArray.count >= 3 else {
                print("[DEBUG] MessageParser: buffer too small for type byte")
                break
            }
            
            // Get message type
            let typeByte = bufferArray[2]
            guard let type = MessageType(rawValue: typeByte) else {
                print("[DEBUG] MessageParser: invalid message type: \(typeByte)")
                buffer.removeFirst(1)
                continue
            }

            print("[DEBUG] MessageParser: type=\(type), rawValue=\(typeByte)")

            guard bufferArray.count >= 7 else {
                print("[DEBUG] MessageParser: buffer too small for length bytes")
                break
            }
            
            // Get payload length safely (4 bytes, big endian)
            let b0 = UInt32(bufferArray[3])
            let b1 = UInt32(bufferArray[4])
            let b2 = UInt32(bufferArray[5])
            let b3 = UInt32(bufferArray[6])
            let length = (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
            
            print("[DEBUG] MessageParser: length=\(length), bytes: \(b0) \(b1) \(b2) \(b3)")

            // Check if we have the full message
            let totalLength = 7 + Int(length)
            print("[DEBUG] MessageParser: totalLength=\(totalLength), buffer.count=\(buffer.count)")
            
            guard bufferArray.count >= totalLength else {
                print("[DEBUG] MessageParser: incomplete message, have \(bufferArray.count), need \(totalLength)")
                break // Wait for more data
            }

            print("[DEBUG] MessageParser: extracting payload...")
            
            // Extract payload from array instead of Data to avoid potential issues
            let payload: Data?
            if length > 0 {
                print("[DEBUG] MessageParser: extracting \(length) bytes from array starting at index 7")
                var payloadBytes = [UInt8]()
                for i in 7..<totalLength {
                    payloadBytes.append(bufferArray[i])
                }
                payload = Data(payloadBytes)
                print("[DEBUG] MessageParser: payload size=\(payload!.count)")
                if let payload = payload {
                    print("[DEBUG] MessageParser: payload content: \(String(data: payload, encoding: .utf8) ?? "nil")")
                }
            } else {
                payload = nil
            }

            print("[DEBUG] MessageParser: creating message...")
            
            // Create message
            let message = Message(type: type, payload: payload)
            print("[DEBUG] MessageParser: message created, appending to array")
            messages.append(message)
            print("[DEBUG] MessageParser: parsed message \(type)")

            // Remove processed data
            print("[DEBUG] MessageParser: removing \(totalLength) bytes from buffer")
            buffer.removeFirst(totalLength)
            print("[DEBUG] MessageParser: buffer now has \(buffer.count) bytes after processing")
        }

        print("[DEBUG] MessageParser: returning \(messages.count) messages")
        return messages
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        buffer.removeAll()
    }
}
