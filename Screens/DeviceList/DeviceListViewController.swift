import UIKit

final class DeviceListViewController: UIViewController {

    // MARK: - UI Components

    private lazy var tableView: UITableView = {
        let table = UITableView(frame: .zero, style: .insetGrouped)
        table.translatesAutoresizingMaskIntoConstraints = false
        table.delegate = self
        table.dataSource = self
        table.register(DeviceCell.self, forCellReuseIdentifier: DeviceCell.reuseIdentifier)
        table.refreshControl = refreshControl
        return table
    }()

    private lazy var refreshControl: UIRefreshControl = {
        let control = UIRefreshControl()
        control.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        return control
    }()

    private lazy var emptyStateView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        
        let imageView = UIImageView(image: UIImage(systemName: "desktopcomputer"))
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.tintColor = .systemGray
        imageView.contentMode = .scaleAspectFit
        
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "No MacBooks Found"
        label.font = .systemFont(ofSize: 20, weight: .semibold)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        
        let sublabel = UILabel()
        sublabel.translatesAutoresizingMaskIntoConstraints = false
        sublabel.text = "Make sure the Mac-iPhone Lock server is running on your Mac"
        sublabel.font = .systemFont(ofSize: 14)
        sublabel.textColor = .tertiaryLabel
        sublabel.textAlignment = .center
        sublabel.numberOfLines = 0
        
        view.addSubview(imageView)
        view.addSubview(label)
        view.addSubview(sublabel)
        
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            imageView.widthAnchor.constraint(equalToConstant: 60),
            imageView.heightAnchor.constraint(equalToConstant: 60),
            
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 16),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32),
            
            sublabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            sublabel.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 8),
            sublabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            sublabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32)
        ])
        
        return view
    }()

    // MARK: - Properties

    private var devices: [DiscoveredDevice] = []
    private var autoConnectEnabled: Bool {
        return UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.autoConnectEnabled)
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        print("[DEBUG] DeviceListViewController: viewDidLoad")
        super.viewDidLoad()
        setupUI()
        setupNavigationBar()
        setupDelegates()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadSavedDevices()
        DeviceDiscovery.shared.startBrowsing()
        
        // Auto-connect if enabled and we have saved devices
        if autoConnectEnabled && !devices.isEmpty {
            // Check if already connected
            if ConnectionManager.shared.state != .connected {
                // Try to connect to the first saved device after a short delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    self?.tryAutoConnect()
                }
            }
        }
    }
    
    private func tryAutoConnect() {
        // Get the most recently used device or first device
        guard !devices.isEmpty else { return }
        
        // Check if PIN is set
        if UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.pinCode) == nil {
            showPINSetup { [weak self] in
                self?.performAutoConnect()
            }
        } else {
            performAutoConnect()
        }
    }
    
    private func performAutoConnect() {
        guard let device = devices.first else { return }
        
        print("[DEBUG] Auto-connecting to \(device.name)")
        ConnectionManager.shared.connect(to: device)
        
        // Navigate to device detail after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            let detailVC = DeviceDetailViewController(device: device)
            self?.navigationController?.pushViewController(detailVC, animated: true)
        }
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = .systemGroupedBackground
        title = "Mac-iPhone Lock"

        view.addSubview(tableView)
        view.addSubview(emptyStateView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyStateView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStateView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyStateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        updateEmptyState()
    }

    private func setupNavigationBar() {
        title = "Mac-iPhone Lock"

        let refreshButton = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(handleRefresh)
        )
        navigationItem.leftBarButtonItem = refreshButton

        let addButton = UIBarButtonItem(
            image: UIImage(systemName: "plus"),
            style: .plain,
            target: self,
            action: #selector(showAddDeviceOptions)
        )

        let settingsButton = UIBarButtonItem(
            image: UIImage(systemName: "gearshape"),
            style: .plain,
            target: self,
            action: #selector(showSettings)
        )
        navigationItem.rightBarButtonItems = [settingsButton, addButton]
    }

    private func setupDelegates() {
        DeviceDiscovery.shared.delegate = self
    }

    private func loadSavedDevices() {
        let savedDevices = DeviceDiscovery.shared.getDiscoveredDevices()
        devices = savedDevices
        tableView.reloadData()
        updateEmptyState()
    }

    // MARK: - Actions

    @objc private func handleRefresh() {
        DeviceDiscovery.shared.stopBrowsing()
        DeviceDiscovery.shared.startBrowsing()

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.refreshControl.endRefreshing()
        }
    }

    @objc private func showSettings() {
        let settingsVC = SettingsViewController()
        let navController = UINavigationController(rootViewController: settingsVC)
        present(navController, animated: true)
    }

    @objc private func showAddDeviceOptions() {
        let alert = UIAlertController(
            title: "Add Device Manually",
            message: "Enter your Mac's IP address",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "192.168.1.100"
            textField.keyboardType = .decimalPad
            textField.autocorrectionType = .no
            textField.autocapitalizationType = .none
        }

        alert.addTextField { textField in
            textField.placeholder = "Port (default: 52521)"
            textField.keyboardType = .numberPad
            textField.text = "52521"
        }

        let addAction = UIAlertAction(title: "Add", style: .default) { [weak self] _ in
            guard let ipAddress = alert.textFields?[0].text, !ipAddress.isEmpty else {
                self?.showAlert(title: "Error", message: "Please enter an IP address")
                return
            }

            let portString = alert.textFields?[1].text ?? "52521"
            let port = Int(portString) ?? 52521

            self?.addManualDevice(ipAddress: ipAddress, port: port)
        }

        alert.addAction(addAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        present(alert, animated: true)
    }

    private func addManualDevice(ipAddress: String, port: Int) {
        let name = "Mac \(ipAddress)"
        let device = DeviceDiscovery.shared.addManualDevice(host: ipAddress, port: port, name: name)

        // Show connecting indicator
        let loadingAlert = UIAlertController(title: nil, message: "Connecting to \(ipAddress)...", preferredStyle: .alert)
        let indicator = UIActivityIndicatorView(style: .medium)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.startAnimating()
        loadingAlert.view.addSubview(indicator)
        NSLayoutConstraint.activate([
            indicator.centerXAnchor.constraint(equalTo: loadingAlert.view.centerXAnchor),
            indicator.bottomAnchor.constraint(equalTo: loadingAlert.view.bottomAnchor, constant: -20)
        ])

        present(loadingAlert, animated: true)

        // Try to connect
        ConnectionManager.shared.connect(to: device)

        // Wait for connection result
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            loadingAlert.dismiss(animated: true) {
                if ConnectionManager.shared.state == .connected {
                    let detailVC = DeviceDetailViewController(device: device)
                    self?.navigationController?.pushViewController(detailVC, animated: true)
                } else {
                    self?.showAlert(
                        title: "Connection Failed",
                        message: "Could not connect to \(ipAddress):52521. Make sure:\n1. The Mac server is running\n2. Your iPhone and Mac are on the same WiFi\n3. The firewall allows connections on port 52521"
                    )
                }
            }
        }
    }

    private func showEditDeviceAlert(for device: DiscoveredDevice) {
        let alert = UIAlertController(
            title: "Edit Device",
            message: "Update device settings",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "Device Name"
            textField.text = device.name
            textField.autocorrectionType = .no
        }

        alert.addTextField { textField in
            textField.placeholder = "IP Address"
            textField.text = device.host
            textField.keyboardType = .decimalPad
            textField.autocorrectionType = .no
            textField.autocapitalizationType = .none
        }

        alert.addTextField { textField in
            textField.placeholder = "Port"
            textField.text = "\(device.port)"
            textField.keyboardType = .numberPad
        }

        let saveAction = UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let name = alert.textFields?[0].text, !name.isEmpty,
                  let ipAddress = alert.textFields?[1].text, !ipAddress.isEmpty,
                  let portString = alert.textFields?[2].text,
                  let port = Int(portString) else {
                self?.showAlert(title: "Error", message: "Please fill all fields correctly")
                return
            }

            var updatedDevice = device
            updatedDevice.name = name
            updatedDevice.host = ipAddress
            updatedDevice.port = port

            DeviceDiscovery.shared.updateDevice(updatedDevice)

            if let index = self?.devices.firstIndex(where: { $0.id == device.id }) {
                self?.devices[index] = updatedDevice
                self?.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .automatic)
            }
        }

        alert.addAction(saveAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        present(alert, animated: true)
    }

    private func updateEmptyState() {
        emptyStateView.isHidden = !devices.isEmpty
        tableView.isHidden = devices.isEmpty
    }

    private func connectToDevice(_ device: DiscoveredDevice) {
        // Show PIN entry if not set
        if UserDefaults.standard.string(forKey: Constants.UserDefaultsKeys.pinCode) == nil {
            showPINSetup { [weak self] in
                self?.performConnection(to: device)
            }
        } else {
            performConnection(to: device)
        }
    }

    private func performConnection(to device: DiscoveredDevice) {
        ConnectionManager.shared.connect(to: device)

        let detailVC = DeviceDetailViewController(device: device)
        navigationController?.pushViewController(detailVC, animated: true)
    }

    private func showPINSetup(completion: @escaping () -> Void) {
        let alert = UIAlertController(
            title: "Set PIN",
            message: "Enter a 4-6 digit PIN to secure your connection",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "Enter PIN"
            textField.keyboardType = .numberPad
            textField.isSecureTextEntry = true
        }

        alert.addTextField { textField in
            textField.placeholder = "Confirm PIN"
            textField.keyboardType = .numberPad
            textField.isSecureTextEntry = true
        }

        let saveAction = UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let pin = alert.textFields?[0].text,
                  let confirmPin = alert.textFields?[1].text else { return }

            if pin == confirmPin, pin.count >= 4, pin.count <= 6 {
                UserDefaults.standard.set(pin, forKey: Constants.UserDefaultsKeys.pinCode)
                completion()
            } else {
                self?.showAlert(title: "Error", message: "PINs must match and be 4-6 digits")
            }
        }

        alert.addAction(saveAction)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource

extension DeviceListViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return devices.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: DeviceCell.reuseIdentifier, for: indexPath) as? DeviceCell else {
            return UITableViewCell()
        }

        let device = devices[indexPath.row]
        cell.configure(with: device)
        return cell
    }
}

// MARK: - UITableViewDelegate

extension DeviceListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        let device = devices[indexPath.row]
        connectToDevice(device)
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 72
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let deleteAction = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            guard let self = self else { return }
            let device = self.devices[indexPath.row]
            DeviceDiscovery.shared.removeDevice(device)
            self.devices.remove(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
            self.updateEmptyState()
            completion(true)
        }
        deleteAction.image = UIImage(systemName: "trash")

        let editAction = UIContextualAction(style: .normal, title: "Edit") { [weak self] _, _, completion in
            guard let self = self else { return }
            let device = self.devices[indexPath.row]
            self.showEditDeviceAlert(for: device)
            completion(true)
        }
        editAction.backgroundColor = .systemBlue
        editAction.image = UIImage(systemName: "pencil")

        return UISwipeActionsConfiguration(actions: [deleteAction, editAction])
    }
}

// MARK: - DeviceDiscoveryDelegate

extension DeviceListViewController: DeviceDiscoveryDelegate {
    func deviceDiscovery(_ discovery: DeviceDiscovery, didDiscoverDevice device: DiscoveredDevice) {
        if !devices.contains(where: { $0.name == device.name }) {
            devices.append(device)
            tableView.reloadData()
            updateEmptyState()
        }
    }

    func deviceDiscovery(_ discovery: DeviceDiscovery, didLoseDevice device: DiscoveredDevice) {
        devices.removeAll { $0.name == device.name }
        tableView.reloadData()
        updateEmptyState()
    }

    func deviceDiscovery(_ discovery: DeviceDiscovery, didFailWithError error: Error) {
        showAlert(title: "Discovery Error", message: error.localizedDescription)
    }
}
