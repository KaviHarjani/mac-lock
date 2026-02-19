import Foundation
import Network

enum ConnectionState {
    case disconnected
    case connecting
    case authenticating
    case connected
    case reconnecting
}

protocol ConnectionManagerDelegate: AnyObject {
    func connectionManager(_ manager: ConnectionManager, didChangeState state: ConnectionState)
    func connectionManager(_ manager: ConnectionManager, didReceiveActivityEvent event: ActivityEvent)
    func connectionManager(_ manager: ConnectionManager, didReceiveSnapshot image: Data)
    func connectionManager(_ manager: ConnectionManager, didReceiveStatus status: DeviceStatus)
    func connectionManager(_ manager: ConnectionManager, didFailWithError error: Error)
}

final class ConnectionManager {
    static let shared = ConnectionManager()

    weak var delegate: ConnectionManagerDelegate?

    private(set) var currentDevice: DiscoveredDevice?
    private(set) var state: ConnectionState = .disconnected {
        didSet {
            print("[DEBUG] Connection state changed from \(oldValue) to \(state)")
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.connectionManager(self, didChangeState: self.state)
                NotificationCenter.default.post(name: Constants.Notifications.connectionStatusChanged, object: self.state)
            }
        }
    }

    private var connection: NWConnection?
    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var pingTimer: Timer?
    private var reconnectTimer: Timer?
    private var reconnectAttempts = 0
    private let messageParser = MessageParser()
    
    // Auto-reconnect is enabled by default when connection drops
    private var autoReconnect = true
    
    // Exponential backoff for reconnection (battery efficient)
    private var currentReconnectDelay: TimeInterval = 5.0
    private let maxReconnectDelay: TimeInterval = 60.0
    private let initialReconnectDelay: TimeInterval = 5.0

    private let queue = DispatchQueue(label: "com.maciphonlock.connection")

    private init() {}

    // MARK: - Public Methods

    func connect(to device: DiscoveredDevice) {
        disconnect()
        
        currentDevice = device
        autoReconnect = true
        state = .connecting
        reconnectAttempts = 0

        establishConnection(to: device)
    }

    func disconnect() {
        autoReconnect = false
        stopPingTimer()
        stopReconnectTimer()
        connection?.cancel()
        connection = nil
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        currentDevice = nil
        messageParser.reset()
        state = .disconnected
    }
    
    func reconnect() {
        guard let device = currentDevice else { return }
        autoReconnect = true
        reconnectAttempts = 0
        currentReconnectDelay = initialReconnectDelay
        stopReconnectTimer()
        establishConnection(to: device)
    }
    
    /// Stop auto-reconnecting and stay disconnected (battery saving)
    func stopReconnecting() {
        autoReconnect = false
        stopReconnectTimer()
        connection?.cancel()
        connection = nil
        state = .disconnected
    }

    func sendLockCommand() {
        send(message: Message(type: .lock))
    }

    func sendUnlockCommand() {
        send(message: Message(type: .unlock))
    }

    func requestSnapshot() {
        send(message: Message(type: .snapshot))
    }

    // MARK: - Private Methods

    private func establishConnection(to device: DiscoveredDevice) {
        switch device.connectionType {
        case .local:
            establishLocalConnection(to: device)
        case .remote:
            establishRemoteConnection(to: device)
        }
    }
    
    private func establishLocalConnection(to device: DiscoveredDevice) {
        print("[DEBUG] Establishing local connection to \(device.host):\(device.port)")
        let host = NWEndpoint.Host(device.host)
        guard let port = NWEndpoint.Port(rawValue: UInt16(device.port)) else {
            print("[DEBUG] Invalid port: \(device.port)")
            let error = NSError(domain: "ConnectionManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid port number"])
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.connectionManager(self, didFailWithError: error)
            }
            return
        }

        let parameters = NWParameters.tcp
        parameters.includePeerToPeer = true

        connection = NWConnection(host: host, port: port, using: parameters)

        connection?.stateUpdateHandler = { [weak self] state in
            self?.handleConnectionState(state)
        }

        connection?.start(queue: queue)
    }
    
    private func establishRemoteConnection(to device: DiscoveredDevice) {
        guard let relayURLString = device.relayURL ?? UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.relayServerURL),
              let relayURL = URL(string: relayURLString) else {
            let error = NSError(domain: "ConnectionManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "No relay URL configured"])
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.connectionManager(self, didFailWithError: error)
            }
            return
        }
        
        var request = URLRequest(url: relayURL)
        request.timeoutInterval = Constants.Network.connectionTimeout
        
        // Add device identification headers
        request.setValue(device.name, forHTTPHeaderField: "X-Device-Name")
        request.setValue(device.id.uuidString, forHTTPHeaderField: "X-Device-ID")
        
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = Constants.Network.connectionTimeout
        configuration.timeoutIntervalForResource = Constants.Network.connectionTimeout * 2
        
        urlSession = URLSession(configuration: configuration)
        webSocketTask = urlSession?.webSocketTask(with: request)
        webSocketTask?.resume()
        
        // Start receiving immediately to track connection state
        startReceivingWebSocket()
    }
    
    private func handleWebSocketDisconnection() {
        // If auto-reconnect is enabled, keep trying indefinitely
        if autoReconnect {
            state = .reconnecting
            startReconnectTimer()
        } else {
            state = .disconnected
            let error = NSError(domain: "ConnectionManager", code: -2, userInfo: [NSLocalizedDescriptionKey: "Connection failed"])
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.connectionManager(self, didFailWithError: error)
            }
        }
    }
    
    private func startReceivingWebSocket() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8) {
                        self.handleReceivedData(data)
                    }
                case .data(let data):
                    self.handleReceivedData(data)
                @unknown default:
                    break
                }
                // Continue receiving
                self.startReceivingWebSocket()
                
            case .failure(let error):
                print("WebSocket receive error: \(error)")
                // Check if task was canceled explicitly
                if self.webSocketTask?.state == .canceling {
                    self.state = .disconnected
                } else {
                    self.handleWebSocketDisconnection()
                }
            }
        }
    }

    private func handleConnectionState(_ state: NWConnection.State) {
        switch state {
        case .ready:
            print("[DEBUG] Connection ready")
            reconnectAttempts = 0
            currentReconnectDelay = initialReconnectDelay  // Reset delay on successful connection
            stopReconnectTimer()
            startReceiving()
            startPingTimer()
            authenticate()

        case .failed(let error):
            print("[DEBUG] Connection failed: \(error)")
            handleConnectionFailure(error: error)

        case .cancelled:
            print("[DEBUG] Connection cancelled")
            // Treat cancelled as a failure - could be due to peer reset or sleep/wake
            handleConnectionFailure(error: NSError(domain: "ConnectionManager", code: -3, userInfo: [NSLocalizedDescriptionKey: "Connection cancelled"]))

        case .waiting(let error):
            print("[DEBUG] Connection waiting: \(error)")

        default:
            break
        }
    }

    private func handleConnectionFailure(error: NWError) {
        // If auto-reconnect is enabled, keep trying indefinitely with a periodic timer
        // This handles the case where Mac sleeps and wakes up
        if autoReconnect {
            state = .reconnecting
            startReconnectTimer()
        } else {
            state = .disconnected
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.connectionManager(self, didFailWithError: error)
            }
        }
    }
    
    private func startReconnectTimer() {
        stopReconnectTimer()
        
        // Use exponential backoff for battery efficiency
        // Delay starts at 5s, doubles each attempt up to 60s max
        print("[DEBUG] Scheduling reconnect in \(currentReconnectDelay)s")
        
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: currentReconnectDelay, repeats: false) { [weak self] _ in
            guard let self = self, let device = self.currentDevice, self.autoReconnect else { return }
            
            // Clean up old connection before retrying
            self.connection?.cancel()
            self.connection = nil
            
            self.reconnectAttempts += 1
            print("[DEBUG] Auto-reconnect attempt #\(self.reconnectAttempts)")
            self.establishConnection(to: device)
            
            // Increase delay for next attempt (exponential backoff)
            self.currentReconnectDelay = min(self.currentReconnectDelay * 2, self.maxReconnectDelay)
            
            // Schedule next attempt
            self.startReconnectTimer()
        }
    }
    
    private func stopReconnectTimer() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
    }

    private func authenticate() {
        print("[DEBUG] Starting authentication")
        state = .authenticating

        let pin = UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.pinCode) ?? "0000"
        print("[DEBUG] Using PIN: \(pin)")
        
        let authRequest = AuthRequest(pin: pin)
        print("[DEBUG] Generated pinHash: \(authRequest.pinHash)")
        
        send(message: Message(type: .authRequest, payload: try? JSONEncoder().encode(authRequest)))
    }

    private func send(message: Message) {
        guard let device = currentDevice else {
            print("Cannot send message: no device selected")
            return
        }
        
        switch device.connectionType {
        case .local:
            sendLocal(message: message)
        case .remote:
            sendRemote(message: message)
        }
    }
    
    private func sendLocal(message: Message) {
        guard let connection = connection, state == .connected || state == .authenticating else {
            print("Cannot send message: not connected (state: \(state))")
            return
        }

        let data = message.encode()
        print("[DEBUG] Sending message: \(message.type), data size: \(data.count) bytes")
        connection.send(content: data, completion: .contentProcessed { error in
            if let error = error {
                print("Send error: \(error)")
            } else {
                print("[DEBUG] Message sent successfully")
            }
        })
    }
    
    private func sendRemote(message: Message) {
        guard let webSocketTask = webSocketTask, state == .connected || state == .authenticating else {
            print("Cannot send message: not connected")
            return
        }
        
        let data = message.encode()
        let messageString = String(data: data, encoding: .utf8) ?? ""
        let wsMessage = URLSessionWebSocketTask.Message.string(messageString)
        
        webSocketTask.send(wsMessage) { error in
            if let error = error {
                print("WebSocket send error: \(error)")
            }
        }
    }

    // MARK: - Receiving Messages

    private func startReceiving() {
        receiveNextMessage()
    }

    private func receiveNextMessage() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }

            if let error = error {
                print("Receive error: \(error)")
                return
            }

            if let data = data {
                self.handleReceivedData(data)
            }

            if !isComplete {
                self.receiveNextMessage()
            }
        }
    }

    private func handleReceivedData(_ data: Data) {
        print("[DEBUG] Received data: \(data.count) bytes")
        print("[DEBUG] Data hex: \(data.map { String(format: "%02x", $0) }.joined(separator: " "))")
        
        do {
            let messages = messageParser.parse(data: data)
            
            for message in messages {
                print("[DEBUG] Decoded message type: \(message.type)")
                DispatchQueue.main.async { [weak self] in
                    self?.handleMessage(message)
                }
            }
        } catch {
            print("[DEBUG] Error parsing messages: \(error)")
        }
    }

    private func handleMessage(_ message: Message) {
        switch message.type {
        case .pong:
            // Heartbeat acknowledged
            break

        case .authResponse:
            handleAuthResponse(message.payload)

        case .activityEvent:
            handleActivityEvent(message.payload)

        case .snapshotData:
            handleSnapshotData(message.payload)

        case .statusUpdate:
            handleStatusUpdate(message.payload)

        default:
            print("Unknown message type: \(message.type)")
        }
    }

    private func handleAuthResponse(_ payload: Data?) {
        print("[DEBUG] Handling auth response")
        guard let payload = payload else {
            print("[DEBUG] No payload in auth response")
            return
        }
        
        print("[DEBUG] Auth response payload: \(String(data: payload, encoding: .utf8) ?? "nil")")
        
        guard let response = try? JSONDecoder().decode(AuthResponse.self, from: payload) else {
            print("[DEBUG] Failed to decode auth response")
            return
        }

        print("[DEBUG] Auth response: success=\(response.success), message=\(response.message ?? "nil")")

        if response.success {
            print("[DEBUG] Auth successful, setting state to connected")
            state = .connected
            NotificationCenter.default.post(name: Constants.Notifications.deviceConnected, object: currentDevice)
        } else {
            print("[DEBUG] Auth failed, disconnecting")
            state = .disconnected
            disconnect()
        }
    }

    private func handleActivityEvent(_ payload: Data?) {
        guard let payload = payload,
              let eventData = try? JSONDecoder().decode(ActivityEventData.self, from: payload) else {
            return
        }

        let event = ActivityEvent(type: eventData.type, timestamp: eventData.timestamp)
        delegate?.connectionManager(self, didReceiveActivityEvent: event)
        NotificationCenter.default.post(name: Constants.Notifications.activityDetected, object: event)
    }

    private func handleSnapshotData(_ payload: Data?) {
        guard let payload = payload,
              let snapshotPayload = try? JSONDecoder().decode(SnapshotPayload.self, from: payload),
              let imageData = Data(base64Encoded: snapshotPayload.imageData) else {
            return
        }

        delegate?.connectionManager(self, didReceiveSnapshot: imageData)
    }

    private func handleStatusUpdate(_ payload: Data?) {
        guard let payload = payload,
              let statusPayload = try? JSONDecoder().decode(StatusPayload.self, from: payload) else {
            return
        }

        let status = DeviceStatus(
            isLocked: statusPayload.isLocked,
            lastActivity: statusPayload.lastActivity,
            batteryLevel: statusPayload.batteryLevel,
            isConnected: state == .connected
        )

        delegate?.connectionManager(self, didReceiveStatus: status)
    }

    // MARK: - Ping Timer

    private func startPingTimer() {
        stopPingTimer()

        pingTimer = Timer.scheduledTimer(withTimeInterval: Constants.Network.pingInterval, repeats: true) { [weak self] _ in
            self?.send(message: Message(type: .ping))
        }
    }

    private func stopPingTimer() {
        pingTimer?.invalidate()
        pingTimer = nil
    }
}

// MARK: - Helper Structures

private struct ActivityEventData: Codable {
    let type: ActivityType
    let timestamp: Date
}
