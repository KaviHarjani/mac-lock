import UIKit

final class SettingsViewController: UIViewController {

    // MARK: - UI Components

    private lazy var tableView: UITableView = {
        let table = UITableView(frame: .zero, style: .insetGrouped)
        table.translatesAutoresizingMaskIntoConstraints = false
        table.delegate = self
        table.dataSource = self
        return table
    }()

    // MARK: - Properties

    private enum Section: Int, CaseIterable {
        case manualDevice
        case connection
        case security
        case notifications
        case about
    }

    private var notificationsEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.notificationsEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: Constants.UserDefaultsKeys.notificationsEnabled) }
    }

    private var activityAlertsEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.activityAlertsEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: Constants.UserDefaultsKeys.activityAlertsEnabled) }
    }
    
    private var autoConnectEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.autoConnectEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: Constants.UserDefaultsKeys.autoConnectEnabled) }
    }
    
    private var connectionMode: Constants.ConnectionMode {
        get {
            let rawValue = UserDefaults.standard.integer(forKey: Constants.UserDefaultsKeys.connectionMode)
            return Constants.ConnectionMode(rawValue: rawValue) ?? .localOnly
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Constants.UserDefaultsKeys.connectionMode) }
    }
    
    private var relayServerURL: String? {
        get { UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.relayServerURL) }
        set { UserDefaults.standard.set(newValue, forKey: Constants.UserDefaultsKeys.relayServerURL) }
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = .systemGroupedBackground
        title = "Settings"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(dismissSettings)
        )

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    // MARK: - Actions

    @objc private func dismissSettings() {
        dismiss(animated: true)
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func showChangePIN() {
        let alert = UIAlertController(
            title: "Change PIN",
            message: "Enter your current PIN",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "Current PIN"
            textField.keyboardType = .numberPad
            textField.isSecureTextEntry = true
        }

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Next", style: .default) { [weak self] _ in
            guard let currentPIN = alert.textFields?[0].text else { return }

            if currentPIN == UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.pinCode) {
                self?.showNewPINEntry()
            } else {
                self?.showAlert(title: "Error", message: "Incorrect PIN")
            }
        })

        present(alert, animated: true)
    }

    private func showNewPINEntry() {
        let alert = UIAlertController(
            title: "New PIN",
            message: "Enter a new 4-6 digit PIN",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "New PIN"
            textField.keyboardType = .numberPad
            textField.isSecureTextEntry = true
        }

        alert.addTextField { textField in
            textField.placeholder = "Confirm PIN"
            textField.keyboardType = .numberPad
            textField.isSecureTextEntry = true
        }

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let pin = alert.textFields?[0].text,
                  let confirmPin = alert.textFields?[1].text else { return }

            if pin == confirmPin, pin.count >= 4, pin.count <= 6 {
                UserDefaults.standard.set(pin, forKey: Constants.UserDefaultsKeys.pinCode)
                self?.showAlert(title: "Success", message: "PIN updated successfully")
            } else {
                self?.showAlert(title: "Error", message: "PINs must match and be 4-6 digits")
            }
        })

        present(alert, animated: true)
    }

    private func resetPIN() {
        let alert = UIAlertController(
            title: "Reset PIN",
            message: "This will remove your PIN. You'll need to set a new one to connect to your Mac.",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reset", style: .destructive) { _ in
            UserDefaults.standard.removeObject(forKey: Constants.UserDefaultsKeys.pinCode)
        })

        present(alert, animated: true)
    }
    
    private func showConnectionModeSelection() {
        let alert = UIAlertController(
            title: "Connection Mode",
            message: "Select how to connect to your Mac",
            preferredStyle: .actionSheet
        )
        
        alert.addAction(UIAlertAction(title: "Local Network Only (Bonjour)", style: .default) { [weak self] _ in
            self?.connectionMode = .localOnly
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Remote via Cloud (WebSocket)", style: .default) { [weak self] _ in
            self?.connectionMode = .remoteViaCloud
            self?.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        }
        
        present(alert, animated: true)
    }
    
    private func showRelayServerURLInput() {
        let alert = UIAlertController(
            title: "Relay Server URL",
            message: "Enter the WebSocket relay server URL",
            preferredStyle: .alert
        )
        
        alert.addTextField { [weak self] textField in
            textField.placeholder = "wss://relay.example.com"
            textField.text = self?.relayServerURL
            textField.keyboardType = .URL
            textField.autocapitalizationType = .none
            textField.autocorrectionType = .no
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let url = alert.textFields?[0].text, !url.isEmpty else {
                self?.relayServerURL = nil
                self?.tableView.reloadData()
                return
            }
            
            // Validate URL
            if URL(string: url) != nil {
                self?.relayServerURL = url
                self?.tableView.reloadData()
            } else {
                self?.showAlert(title: "Invalid URL", message: "Please enter a valid WebSocket URL")
            }
        })
        
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { [weak self] _ in
            self?.relayServerURL = nil
            self?.tableView.reloadData()
        })
        
        present(alert, animated: true)
    }
    
    private func showAddManualDevice() {
        let alert = UIAlertController(
            title: "Add Device Manually",
            message: "Enter your Mac's IP address and port. On your Mac, find the IP in System Settings → Network.",
            preferredStyle: .alert
        )
        
        alert.addTextField { textField in
            textField.placeholder = "IP Address (e.g., 192.168.1.100)"
            textField.keyboardType = .decimalPad
        }
        
        alert.addTextField { textField in
            textField.placeholder = "Port (default: 52521)"
            textField.keyboardType = .numberPad
            textField.text = "52521"
        }
        
        alert.addTextField { textField in
            textField.placeholder = "Device Name (e.g., My MacBook)"
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Add", style: .default) { [weak self] _ in
            guard let ip = alert.textFields?[0].text, !ip.isEmpty,
                  let portString = alert.textFields?[1].text,
                  let port = Int(portString),
                  let name = alert.textFields?[2].text, !name.isEmpty else {
                self?.showAlert(title: "Error", message: "Please fill in all fields")
                return
            }
            
            // Validate IP address format
            let ipParts = ip.split(separator: ".")
            guard ipParts.count == 4, ipParts.allSatisfy({ Int($0) != nil && Int($0)! >= 0 && Int($0)! <= 255 }) else {
                self?.showAlert(title: "Invalid IP", message: "Please enter a valid IP address (e.g., 192.168.1.100)")
                return
            }
            
            // Add device manually
            _ = DeviceDiscovery.shared.addManualDevice(host: ip, port: port, name: name)
            self?.showAlert(title: "Device Added", message: "\(name) has been added. Go back to the device list to connect.")
        })
        
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource

extension SettingsViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .manualDevice: return 1
        case .connection: return 3  // Added auto-connect toggle
        case .security: return 2
        case .notifications: return 2
        case .about: return 2
        case .none: return 0
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)

        switch Section(rawValue: indexPath.section) {
        case .manualDevice:
            cell.textLabel?.text = "Add Device by IP"
            cell.textLabel?.textColor = Constants.Colors.primary
            cell.accessoryType = .disclosureIndicator

        case .connection:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Auto-Connect"
                let toggle = UISwitch()
                toggle.isOn = autoConnectEnabled
                toggle.addTarget(self, action: #selector(autoConnectToggled(_:)), for: .valueChanged)
                cell.accessoryView = toggle
                cell.selectionStyle = .none
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "Connection Mode"
                cell.detailTextLabel?.text = connectionMode == .localOnly ? "Local Only" : "Remote via Cloud"
                cell.accessoryType = .disclosureIndicator
                cell.selectionStyle = .default
            } else {
                cell.textLabel?.text = "Relay Server URL"
                cell.detailTextLabel?.text = relayServerURL ?? "Not Set"
                cell.detailTextLabel?.textColor = .secondaryLabel
                cell.accessoryType = .disclosureIndicator
                cell.selectionStyle = .default
            }

        case .security:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Change PIN"
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "Reset PIN"
                cell.textLabel?.textColor = Constants.Colors.accent
            }

        case .notifications:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Enable Notifications"
                let toggle = UISwitch()
                toggle.isOn = notificationsEnabled
                toggle.addTarget(self, action: #selector(notificationsToggled(_:)), for: .valueChanged)
                cell.accessoryView = toggle
                cell.selectionStyle = .none
            } else {
                cell.textLabel?.text = "Activity Alerts"
                let toggle = UISwitch()
                toggle.isOn = activityAlertsEnabled
                toggle.addTarget(self, action: #selector(activityAlertsToggled(_:)), for: .valueChanged)
                cell.accessoryView = toggle
                cell.selectionStyle = .none
            }

        case .about:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Version"
                cell.detailTextLabel?.text = "1.0.0"
                cell.selectionStyle = .none
            } else {
                cell.textLabel?.text = "Build"
                cell.detailTextLabel?.text = "1"
                cell.selectionStyle = .none
            }

        case .none:
            break
        }

        return cell
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .manualDevice: return "Manual Device"
        case .connection: return "Connection"
        case .security: return "Security"
        case .notifications: return "Notifications"
        case .about: return "About"
        case .none: return nil
        }
    }
    
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .manualDevice:
            return "Use this if the iOS Simulator cannot discover your Mac automatically. Find your Mac's IP in System Settings → Network."
        case .connection:
            return "Auto-Connect will automatically connect to your Mac when the app opens. Local Only uses Bonjour to discover devices on your local network."
        default:
            return nil
        }
    }
}

// MARK: - UITableViewDelegate

extension SettingsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section(rawValue: indexPath.section) {
        case .manualDevice:
            showAddManualDevice()
        case .connection:
            if indexPath.row == 1 {
                showConnectionModeSelection()
            } else if indexPath.row == 2 {
                showRelayServerURLInput()
            }
        case .security:
            if indexPath.row == 0 {
                showChangePIN()
            } else {
                resetPIN()
            }
        default:
            break
        }
    }

    @objc private func notificationsToggled(_ sender: UISwitch) {
        notificationsEnabled = sender.isOn
    }

    @objc private func activityAlertsToggled(_ sender: UISwitch) {
        activityAlertsEnabled = sender.isOn
    }
    
    @objc private func autoConnectToggled(_ sender: UISwitch) {
        autoConnectEnabled = sender.isOn
    }
}
