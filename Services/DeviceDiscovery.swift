import Foundation
import Network

protocol DeviceDiscoveryDelegate: AnyObject {
    func deviceDiscovery(_ discovery: DeviceDiscovery, didDiscoverDevice device: DiscoveredDevice)
    func deviceDiscovery(_ discovery: DeviceDiscovery, didLoseDevice device: DiscoveredDevice)
    func deviceDiscovery(_ discovery: DeviceDiscovery, didFailWithError error: Error)
}

final class DeviceDiscovery {
    static let shared = DeviceDiscovery()

    weak var delegate: DeviceDiscoveryDelegate?

    private var browser: NWBrowser?
    private var discoveredDevices: [String: DiscoveredDevice] = [:]
    private var savedManualDevices: [DiscoveredDevice] = []
    private let queue = DispatchQueue(label: "com.maciphonlock.discovery")

    private init() {
        loadSavedDevices()
    }

    // MARK: - Public Methods

    func startBrowsing() {
        stopBrowsing()

        let parameters = NWParameters()
        parameters.includePeerToPeer = true

        let descriptor = NWBrowser.Descriptor.bonjour(type: Constants.Network.serviceType, domain: nil)
        browser = NWBrowser(for: descriptor, using: parameters)

        browser?.stateUpdateHandler = { [weak self] state in
            self?.handleBrowserState(state)
        }

        browser?.browseResultsChangedHandler = { [weak self] results, changes in
            self?.handleBrowseResults(results, changes: changes)
        }

        browser?.start(queue: queue)
    }

    func stopBrowsing() {
        browser?.cancel()
        browser = nil
    }

    func getDiscoveredDevices() -> [DiscoveredDevice] {
        var allDevices: [DiscoveredDevice] = []
        allDevices.append(contentsOf: savedManualDevices)
        allDevices.append(contentsOf: discoveredDevices.values)
        return allDevices
    }

    func addRemoteDevice(url: String, name: String) -> DiscoveredDevice? {
        guard let relayURL = URL(string: url) else { return nil }

        let host = relayURL.host ?? ""
        let port = relayURL.port ?? (relayURL.scheme == "wss" ? 443 : 80)

        let device = DiscoveredDevice(
            name: name,
            host: host,
            port: port,
            connectionType: .remote,
            relayURL: url
        )

        discoveredDevices[name] = device

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.deviceDiscovery(self, didDiscoverDevice: device)
        }

        return device
    }

    func addManualDevice(host: String, port: Int, name: String) -> DiscoveredDevice {
        let device = DiscoveredDevice(
            name: name,
            host: host,
            port: port,
            connectionType: .local,
            relayURL: nil
        )

        // Check if device already exists
        if let index = savedManualDevices.firstIndex(where: { $0.host == host && $0.port == port }) {
            savedManualDevices[index] = device
        } else {
            savedManualDevices.append(device)
        }

        saveDevices()

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.deviceDiscovery(self, didDiscoverDevice: device)
        }

        return device
    }

    func updateDevice(_ device: DiscoveredDevice) {
        if let index = savedManualDevices.firstIndex(where: { $0.id == device.id }) {
            savedManualDevices[index] = device
            saveDevices()

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.deviceDiscovery(self, didDiscoverDevice: device)
            }
        }
    }

    func removeDevice(_ device: DiscoveredDevice) {
        savedManualDevices.removeAll { $0.id == device.id }
        discoveredDevices.removeValue(forKey: device.name)
        saveDevices()

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.deviceDiscovery(self, didLoseDevice: device)
        }
    }

    func removeRemoteDevice(_ device: DiscoveredDevice) {
        guard device.connectionType == .remote else { return }
        discoveredDevices.removeValue(forKey: device.name)

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.deviceDiscovery(self, didLoseDevice: device)
        }
    }

    // MARK: - Private Methods

    private func saveDevices() {
        do {
            let data = try JSONEncoder().encode(savedManualDevices)
            UserDefaults.standard.set(data, forKey: Constants.UserDefaultsKeys.savedDevices)
        } catch {
            print("Failed to save devices: \(error)")
        }
    }

    private func loadSavedDevices() {
        guard let data = UserDefaults.standard.data(forKey: Constants.UserDefaultsKeys.savedDevices) else { return }

        do {
            savedManualDevices = try JSONDecoder().decode([DiscoveredDevice].self, from: data)
        } catch {
            print("Failed to load devices: \(error)")
        }
    }

    // MARK: - Private Methods

    private func handleBrowserState(_ state: NWBrowser.State) {
        switch state {
        case .ready:
            print("Browser ready")
        case .failed(let error):
            // Handle defunct connection error gracefully
            let nsError = error as NSError
            if nsError.domain == "Network" && nsError.code == 51 {
                // "defunct connection" - this can happen on simulator
                print("Browser failed with defunct connection - restarting...")
                // Restart browsing after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                    self?.startBrowsing()
                }
            } else {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.delegate?.deviceDiscovery(self, didFailWithError: error)
                }
            }
        case .cancelled:
            print("Browser cancelled")
        default:
            break
        }
    }

    private func handleBrowseResults(_ results: Set<NWBrowser.Result>, changes: Set<NWBrowser.Result.Change>) {
        for change in changes {
            switch change {
            case .added(let result):
                handleDiscoveredResult(result)
            case .removed(let result):
                handleRemovedResult(result)
            default:
                break
            }
        }
    }

    private func handleDiscoveredResult(_ result: NWBrowser.Result) {
        guard case let .service(name, _, _, _) = result.endpoint else { return }

        let connection = NWConnection(to: result.endpoint, using: .tcp)

        connection.stateUpdateHandler = { [weak self] state in
            guard let self = self else { return }

            switch state {
            case .ready:
                if let innerEndpoint = connection.currentPath?.remoteEndpoint,
                   case let .hostPort(host, port) = innerEndpoint {
                    let device = DiscoveredDevice(
                        name: name,
                        host: "\(host)",
                        port: Int(port.rawValue)
                    )

                    self.discoveredDevices[name] = device

                    DispatchQueue.main.async {
                        self.delegate?.deviceDiscovery(self, didDiscoverDevice: device)
                    }
                }
                connection.cancel()
            default:
                break
            }
        }

        connection.start(queue: queue)
    }

    private func handleRemovedResult(_ result: NWBrowser.Result) {
        guard case let .service(name, _, _, _) = result.endpoint else { return }

        if let device = discoveredDevices[name] {
            discoveredDevices.removeValue(forKey: name)

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.delegate?.deviceDiscovery(self, didLoseDevice: device)
            }
        }
    }
}
