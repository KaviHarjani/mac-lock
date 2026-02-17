import UIKit

final class DeviceDetailViewController: UIViewController {

    // MARK: - UI Components

    private lazy var scrollView: UIScrollView = {
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        return scrollView
    }()

    private lazy var contentView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private lazy var statusCard: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .secondarySystemGroupedBackground
        view.layer.cornerRadius = 12
        return view
    }()

    private lazy var statusIconView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = Constants.Colors.secondary
        return imageView
    }()

    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 20, weight: .bold)
        label.textAlignment = .center
        return label
    }()

    private lazy var connectionStatusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        return label
    }()

    private lazy var snapshotImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.backgroundColor = .tertiarySystemGroupedBackground
        imageView.layer.cornerRadius = 12
        imageView.clipsToBounds = true
        imageView.image = UIImage(systemName: "camera.fill")
        imageView.tintColor = .tertiaryLabel
        return imageView
    }()

    private lazy var snapshotButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "Take Snapshot"
        config.image = UIImage(systemName: "camera")
        config.imagePadding = 8
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(takeSnapshot), for: .touchUpInside)
        return button
    }()

    private lazy var lockButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "Lock Now"
        config.image = UIImage(systemName: "lock.fill")
        config.imagePadding = 8
        config.baseBackgroundColor = Constants.Colors.accent
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(lockDevice), for: .touchUpInside)
        return button
    }()
    
    private lazy var reconnectButton: UIButton = {
        var config = UIButton.Configuration.bordered()
        config.title = "Reconnect"
        config.image = UIImage(systemName: "arrow.triangle.2.circlepath")
        config.imagePadding = 8
        let button = UIButton(configuration: config)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(reconnectToDevice), for: .touchUpInside)
        button.isHidden = true
        return button
    }()

    private lazy var activityHeaderLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "ACTIVITY LOG"
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }()

    private lazy var activityTableView: UITableView = {
        let table = UITableView(frame: .zero, style: .plain)
        table.translatesAutoresizingMaskIntoConstraints = false
        table.delegate = self
        table.dataSource = self
        table.register(ActivityLogCell.self, forCellReuseIdentifier: ActivityLogCell.reuseIdentifier)
        table.isScrollEnabled = false
        table.layer.cornerRadius = 12
        return table
    }()

    // MARK: - Properties

    private let device: DiscoveredDevice
    private var activityEvents: [ActivityEvent] = []
    private var deviceStatus = DeviceStatus()

    // MARK: - Initialization

    init(device: DiscoveredDevice) {
        self.device = device
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupConnectionManager()
        updateConnectionStatus(ConnectionManager.shared.state)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent {
            ConnectionManager.shared.disconnect()
        }
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = .systemGroupedBackground
        title = device.name
        navigationItem.largeTitleDisplayMode = .never

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        contentView.addSubview(statusCard)
        statusCard.addSubview(statusIconView)
        statusCard.addSubview(statusLabel)
        statusCard.addSubview(connectionStatusLabel)

        contentView.addSubview(snapshotImageView)
        contentView.addSubview(snapshotButton)
        contentView.addSubview(lockButton)
        contentView.addSubview(reconnectButton)
        contentView.addSubview(activityHeaderLabel)
        contentView.addSubview(activityTableView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            statusCard.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            statusCard.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            statusCard.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            statusIconView.topAnchor.constraint(equalTo: statusCard.topAnchor, constant: 20),
            statusIconView.centerXAnchor.constraint(equalTo: statusCard.centerXAnchor),
            statusIconView.widthAnchor.constraint(equalToConstant: 48),
            statusIconView.heightAnchor.constraint(equalToConstant: 48),

            statusLabel.topAnchor.constraint(equalTo: statusIconView.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: statusCard.trailingAnchor, constant: -16),

            connectionStatusLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 4),
            connectionStatusLabel.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            connectionStatusLabel.trailingAnchor.constraint(equalTo: statusCard.trailingAnchor, constant: -16),
            connectionStatusLabel.bottomAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: -20),

            snapshotImageView.topAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: 16),
            snapshotImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            snapshotImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            snapshotImageView.heightAnchor.constraint(equalToConstant: 180),

            snapshotButton.topAnchor.constraint(equalTo: snapshotImageView.bottomAnchor, constant: 12),
            snapshotButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            snapshotButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            snapshotButton.heightAnchor.constraint(equalToConstant: 50),

            lockButton.topAnchor.constraint(equalTo: snapshotButton.bottomAnchor, constant: 12),
            lockButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            lockButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            lockButton.heightAnchor.constraint(equalToConstant: 50),
            
            reconnectButton.topAnchor.constraint(equalTo: lockButton.bottomAnchor, constant: 12),
            reconnectButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            reconnectButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            reconnectButton.heightAnchor.constraint(equalToConstant: 50),

            activityHeaderLabel.topAnchor.constraint(equalTo: reconnectButton.bottomAnchor, constant: 24),
            activityHeaderLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),

            activityTableView.topAnchor.constraint(equalTo: activityHeaderLabel.bottomAnchor, constant: 8),
            activityTableView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            activityTableView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            activityTableView.heightAnchor.constraint(equalToConstant: 200),
            activityTableView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ])
    }

    private func setupConnectionManager() {
        ConnectionManager.shared.delegate = self
    }

    private func updateConnectionStatus(_ state: ConnectionState) {
        switch state {
        case .disconnected:
            statusIconView.image = UIImage(systemName: "xmark.circle.fill")
            statusIconView.tintColor = .systemGray
            statusLabel.text = "Disconnected"
            connectionStatusLabel.text = "Not connected to \(device.name)"
            reconnectButton.isHidden = false
            reconnectButton.configuration?.title = "Reconnect"
            lockButton.isEnabled = false
            snapshotButton.isEnabled = false

        case .connecting:
            statusIconView.image = UIImage(systemName: "arrow.triangle.2.circlepath")
            statusIconView.tintColor = Constants.Colors.primary
            statusLabel.text = "Connecting"
            connectionStatusLabel.text = "Establishing connection..."
            reconnectButton.isHidden = true
            lockButton.isEnabled = false
            snapshotButton.isEnabled = false

        case .authenticating:
            statusIconView.image = UIImage(systemName: "lock.fill")
            statusIconView.tintColor = Constants.Colors.warning
            statusLabel.text = "Authenticating"
            connectionStatusLabel.text = "Verifying PIN..."
            reconnectButton.isHidden = true
            lockButton.isEnabled = false
            snapshotButton.isEnabled = false

        case .connected:
            statusIconView.image = UIImage(systemName: "checkmark.circle.fill")
            statusIconView.tintColor = Constants.Colors.secondary
            statusLabel.text = deviceStatus.isLocked ? "Locked" : "Unlocked"
            connectionStatusLabel.text = "Connected to \(device.name)"
            reconnectButton.isHidden = true
            lockButton.isEnabled = true
            snapshotButton.isEnabled = true

        case .reconnecting:
            statusIconView.image = UIImage(systemName: "arrow.triangle.2.circlepath")
            statusIconView.tintColor = Constants.Colors.warning
            statusLabel.text = "Reconnecting"
            connectionStatusLabel.text = "Attempting to reconnect..."
            // Show "Stop" button when reconnecting to save battery
            reconnectButton.isHidden = false
            reconnectButton.configuration?.title = "Stop Reconnecting"
            lockButton.isEnabled = false
            snapshotButton.isEnabled = false
        }
    }

    // MARK: - Actions

    @objc private func takeSnapshot() {
        ConnectionManager.shared.requestSnapshot()

        // Show loading state
        snapshotImageView.image = UIImage(systemName: "camera.fill")
        snapshotImageView.tintColor = .tertiaryLabel

        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    @objc private func lockDevice() {
        let alert = UIAlertController(
            title: "Lock MacBook?",
            message: "Are you sure you want to lock \(device.name)?",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Lock", style: .destructive) { [weak self] _ in
            ConnectionManager.shared.sendLockCommand()
            self?.deviceStatus.isLocked = true
            self?.updateConnectionStatus(.connected)

            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        })

        present(alert, animated: true)
    }
    
    @objc private func reconnectToDevice() {
        // If currently reconnecting, stop it. Otherwise, start reconnecting.
        if ConnectionManager.shared.state == .reconnecting {
            ConnectionManager.shared.stopReconnecting()
        } else {
            ConnectionManager.shared.reconnect()
        }
        
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }
}

// MARK: - UITableViewDataSource

extension DeviceDetailViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return activityEvents.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: ActivityLogCell.reuseIdentifier, for: indexPath) as? ActivityLogCell else {
            return UITableViewCell()
        }

        let event = activityEvents[indexPath.row]
        cell.configure(with: event)
        return cell
    }
}

// MARK: - UITableViewDelegate

extension DeviceDetailViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 50
    }
}

// MARK: - ConnectionManagerDelegate

extension DeviceDetailViewController: ConnectionManagerDelegate {
    func connectionManager(_ manager: ConnectionManager, didChangeState state: ConnectionState) {
        print("[DEBUG] DeviceDetail: didChangeState to \(state)")
        DispatchQueue.main.async { [weak self] in
            self?.updateConnectionStatus(state)
        }
    }

    func connectionManager(_ manager: ConnectionManager, didReceiveActivityEvent event: ActivityEvent) {
        DispatchQueue.main.async { [weak self] in
            self?.activityEvents.insert(event, at: 0)

            if let events = self?.activityEvents, events.count > 10 {
                self?.activityEvents.removeLast()
            }

            self?.activityTableView.reloadData()

            // Send notification
            if let deviceName = self?.device.name {
                NotificationService.shared.sendActivityNotification(deviceName: deviceName, activityType: event.type)
            }
        }
    }

    func connectionManager(_ manager: ConnectionManager, didReceiveSnapshot imageData: Data) {
        DispatchQueue.main.async { [weak self] in
            if let image = UIImage(data: imageData) {
                self?.snapshotImageView.image = image
                self?.snapshotImageView.contentMode = .scaleAspectFill

                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            }
        }
    }

    func connectionManager(_ manager: ConnectionManager, didReceiveStatus status: DeviceStatus) {
        print("[DEBUG] DeviceDetail: didReceiveStatus")
        DispatchQueue.main.async { [weak self] in
            self?.deviceStatus = status
            self?.updateConnectionStatus(.connected)
        }
    }

    func connectionManager(_ manager: ConnectionManager, didFailWithError error: Error) {
        print("[DEBUG] DeviceDetail: didFailWithError: \(error.localizedDescription)")
        DispatchQueue.main.async { [weak self] in
            self?.showAlert(title: "Connection Error", message: error.localizedDescription)
        }
    }
}
