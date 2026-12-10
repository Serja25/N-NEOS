import Foundation
import NetworkExtension
import WireGuardKit
import Combine
import os.log

private let logger = OSLog(subsystem: "com.novavpn.NovaVPN.NovaVPNKit", category: "VPNManager")

public enum VPNStatus: String, CaseIterable {
    case disconnected = "disconnected"
    case connecting = "connecting"
    case connected = "connected"
    case disconnecting = "disconnecting"
    case error = "error"

    var displayName: String {
        switch self {
        case .disconnected: return "Отключено"
        case .connecting: return "Подключение..."
        case .connected: return "Подключено"
        case .disconnecting: return "Отключение..."
        case .error: return "Ошибка"
        }
    }
}

public enum VPNError: LocalizedError {
    case notAuthorized
    case configurationInvalid
    case connectionFailed(String)
    case tunnelError(String)
    case noActiveSubscription
    case deviceLimitReached

    public var errorDescription: String? {
        switch self {
        case .notAuthorized: return "VPN не авторизован. Разрешите доступ в настройках."
        case .configurationInvalid: return "Неверная конфигурация VPN"
        case .connectionFailed(let msg): return "Ошибка подключения: \(msg)"
        case .tunnelError(let msg): return "Ошибка туннеля: \(msg)"
        case .noActiveSubscription: return "Нет активной подписки"
        case .deviceLimitReached: return "Превышен лимит устройств"
        }
    }
}

public struct VPNStatistics {
    public let bytesSent: Int64
    public let bytesReceived: Int64
    public let lastHandshake: Date?
    public let duration: TimeInterval

    public var formattedBytesSent: String {
        ByteCountFormatter.string(fromByteCount: bytesSent, countStyle: .file)
    }

    public var formattedBytesReceived: String {
        ByteCountFormatter.string(fromByteCount: bytesReceived, countStyle: .file)
    }

    public var formattedDuration: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? "0s"
    }
}

@MainActor
public final class VPNManager: ObservableObject {
    public static let shared = VPNManager()

    @Published public private(set) var status: VPNStatus = .disconnected
    @Published public private(set) var statistics: VPNStatistics?
    @Published public private(set) var error: VPNError?
    @Published public private(set) var currentServer: Server?
    @Published public private(set) var connectionStartTime: Date?

    private let vpnManager = NEVPNManager.shared()
    private var statisticsTimer: Timer?
    private var connectionStartDate: Date?
    private let statusSubject = PassthroughSubject<VPNStatus, Never>()
    private var cancellables = Set<AnyCancellable>()

    private init() {
        loadVPNConfiguration()
        observeVPNStatus()
    }

    deinit {
        statisticsTimer?.invalidate()
    }

    private func loadVPNConfiguration() {
        vpnManager.loadFromPreferences { [weak self] error in
            if let error = error {
                os_log("Failed to load VPN config: %{public}@", log: logger, type: .error, error.localizedDescription)
            } else {
                os_log("VPN config loaded", log: logger, type: .info)
            }
        }
    }

    private func observeVPNStatus() {
        NotificationCenter.default.publisher(for: .NEVPNStatusDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatus()
            }
            .store(in: &cancellables)

        updateStatus()
    }

    private func updateStatus() {
        let newStatus: VPNStatus
        switch vpnManager.connection.status {
        case .connected: newStatus = .connected
        case .connecting, .reasserting: newStatus = .connecting
        case .disconnecting: newStatus = .disconnecting
        case .disconnected, .invalid: newStatus = .disconnected
        @unknown default: newStatus = .disconnected
        }

        if newStatus != status {
            status = newStatus
            statusSubject.send(newStatus)

            if newStatus == .connected {
                connectionStartDate = Date()
                connectionStartTime = connectionStartDate
                startStatisticsPolling()
            } else {
                stopStatisticsPolling()
                connectionStartDate = nil
                connectionStartTime = nil
            }
        }
    }

    public func connect(server: Server, config: VPNConfiguration) async throws {
        guard status == .disconnected else {
            throw VPNError.connectionFailed("Уже подключено или в процессе")
        }

        status = .connecting
        error = nil
        currentServer = server

        do {
            try await configureVPN(config: config)
            try await vpnManager.connection.startVPNTunnel()

            os_log("VPN connection started", log: logger, type: .info)
        } catch {
            self.error = .connectionFailed(error.localizedDescription)
            status = .error
            throw error
        }
    }

    public func disconnect() async {
        guard status != .disconnected else { return }

        status = .disconnecting
        vpnManager.connection.stopVPNTunnel()
        stopStatisticsPolling()

        os_log("VPN disconnected", log: logger, type: .info)
    }

    private func configureVPN(config: VPNConfiguration) async throws {
        let tunnelProtocol = NETunnelProviderProtocol()
        tunnelProtocol.providerBundleIdentifier = "com.novavpn.NovaVPN.PacketTunnel"
        tunnelProtocol.serverAddress = server?.name ?? "NOVA VPN"

        let configData = try JSONEncoder().encode(config)
        tunnelProtocol.providerConfiguration = ["config": configData]

        vpnManager.protocolConfiguration = tunnelProtocol
        vpnManager.localizedDescription = "NOVA VPN"
        vpnManager.isEnabled = true
        vpnManager.isOnDemandEnabled = true

        try await vpnManager.saveToPreferences()
    }

    private func startStatisticsPolling() {
        statisticsTimer?.invalidate()
        statisticsTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.fetchStatistics()
        }
        fetchStatistics()
    }

    private func stopStatisticsPolling() {
        statisticsTimer?.invalidate()
        statisticsTimer = nil
        statistics = nil
    }

    private func fetchStatistics() {
        guard let session = vpnManager.connection as? NETunnelProviderSession,
              session.status == .connected else { return }

        let message = AppMessage(type: .getStatistics, payload: nil)
        guard let messageData = try? JSONEncoder().encode(message) else { return }

        session.sendProviderMessage(messageData) { [weak self] responseData in
            guard let data = responseData,
                  let response = try? JSONDecoder().decode(StatisticsResponse.self, from: data) else { return }

            DispatchQueue.main.async {
                let duration = self?.connectionStartDate?.timeIntervalSinceNow.magnitude ?? 0
                self?.statistics = VPNStatistics(
                    bytesSent: response.bytesSent,
                    bytesReceived: response.bytesReceived,
                    lastHandshake: response.lastHandshake.map { Date(timeIntervalSince1970: $0) },
                    duration: duration
                )
            }
        }
    }

    public func reconnect() async {
        guard let server = currentServer,
              let config = try? await fetchConfigForServer(server) else { return }
        try? await connect(server: server, config: config)
    }

    private func fetchConfigForServer(_ server: Server) async throws -> VPNConfiguration {
        // This would call the backend API to get the VPN config
        // Implementation depends on your API client
        throw VPNError.configurationInvalid
    }

    public func setupOnDemandRules(for networks: [String: OnDemandRule]) {
        var rules: [NEOnDemandRule] = []

        for (network, rule) in networks {
            let onDemandRule: NEOnDemandRule
            switch rule.action {
            case .connect:
                onDemandRule = NEOnDemandRuleConnect()
            case .disconnect:
                onDemandRule = NEOnDemandRuleDisconnect()
            case .ignore:
                onDemandRule = NEOnDemandRuleIgnore()
            case .evaluateConnection:
                onDemandRule = NEOnDemandRuleEvaluateConnection()
            }

            onDemandRule.interfaceTypeMatch = rule.interfaceType
            onDemandRule.ssidMatch = rule.ssidMatch
            onDemandRule.dnsSearchDomainMatch = rule.dnsSearchDomainMatch
            onDemandRule.probeURL = rule.probeURL

            rules.append(onDemandRule)
        }

        vpnManager.onDemandRules = rules
        try? vpnManager.saveToPreferences()
    }

    public var statusPublisher: AnyPublisher<VPNStatus, Never> {
        statusSubject.eraseToAnyPublisher()
    }
}

public struct Server: Identifiable, Codable, Hashable {
    public let id: String
    public let name: String
    public let country: String
    public let countryCode: String
    public let region: String
    public let city: String
    public let hostname: String
    public let ipAddress: String
    public let latitude: Double
    public let longitude: Double
    public let load: Int
    public let capacity: Int
    public let isActive: Bool

    public var loadPercentage: Double {
        guard capacity > 0 else { return 0 }
        return Double(load) / Double(capacity)
    }

    public var flagEmoji: String {
        countryCode.unicodeScalars.compactMap { scalar -> String? in
            guard let flagScalar = UnicodeScalar(127397 + scalar.value) else { return nil }
            return String(flagScalar)
        }.joined()
    }
}

public struct OnDemandRule {
    public enum Action {
        case connect, disconnect, ignore, evaluateConnection
    }

    public let action: Action
    public let interfaceType: NEOnDemandRuleInterfaceType
    public let ssidMatch: [String]?
    public let dnsSearchDomainMatch: [String]?
    public let probeURL: URL?

    public init(action: Action, interfaceType: NEOnDemandRuleInterfaceType = .any,
                ssidMatch: [String]? = nil, dnsSearchDomainMatch: [String]? = nil,
                probeURL: URL? = nil) {
        self.action = action
        self.interfaceType = interfaceType
        self.ssidMatch = ssidMatch
        self.dnsSearchDomainMatch = dnsSearchDomainMatch
        self.probeURL = probeURL
    }
}

public struct VPNConfiguration: Codable {
    let interface: InterfaceConfig
    let peer: PeerConfig
}

public struct InterfaceConfig: Codable {
    let privateKey: String
    let address: String
    let dns: String?
    let mtu: Int
}

public struct PeerConfig: Codable {
    let publicKey: String
    let presharedKey: String?
    let allowedIPs: String
    let endpoint: String
    let persistentKeepalive: Int
}

enum AppMessageType: String, Codable {
    case getStatistics = "get_statistics"
    case reconnect = "reconnect"
    case updateConfig = "update_config"
}

struct AppMessage: Codable {
    let type: AppMessageType
    let payload: Data?
}

struct StatisticsResponse: Codable {
    let bytesSent: Int64
    let bytesReceived: Int64
    let lastHandshake: TimeInterval?
}