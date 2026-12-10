import NetworkExtension
import WireGuardKit
import os.log

private let logger = OSLog(subsystem: "com.novavpn.NovaVPN.PacketTunnel", category: "PacketTunnelProvider")

class PacketTunnelProvider: NEPacketTunnelProvider {

    private var wireGuardAdapter: WireGuardAdapter?
    private var currentConfig: VPNConfiguration?

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        os_log("Starting tunnel", log: logger, type: .info)

        guard let options = options,
              let configData = options["config"] as? Data,
              let config = try? JSONDecoder().decode(VPNConfiguration.self, from: configData) else {
            os_log("Invalid configuration", log: logger, type: .error)
            completionHandler(NEVPNError(.configurationInvalid))
            return
        }

        self.currentConfig = config

        let adapter = WireGuardAdapter(with: config) { [weak self] adapter, error in
            if let error = error {
                os_log("WireGuard adapter error: %{public}@", log: logger, type: .error, error.localizedDescription)
                self?.cancelTunnelWithError(error)
            } else {
                os_log("WireGuard adapter connected", log: logger, type: .info)
                self?.updateNetworkSettings()
            }
            completionHandler(error)
        }

        self.wireGuardAdapter = adapter
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        os_log("Stopping tunnel, reason: %{public}d", log: logger, type: .info, reason.rawValue)

        wireGuardAdapter?.stop { error in
            if let error = error {
                os_log("Error stopping adapter: %{public}@", log: logger, type: .error, error.localizedDescription)
            }
            self.wireGuardAdapter = nil
            self.currentConfig = nil
            completionHandler()
        }
    }

    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        os_log("Received app message", log: logger, type: .debug)

        guard let message = try? JSONDecoder().decode(AppMessage.self, from: messageData) else {
            completionHandler?(nil)
            return
        }

        switch message.type {
        case .getStatistics:
            if let adapter = wireGuardAdapter {
                let stats = adapter.statistics
                let response = StatisticsResponse(
                    bytesSent: stats.bytesSent,
                    bytesReceived: stats.bytesReceived,
                    lastHandshake: stats.lastHandshake?.timeIntervalSince1970
                )
                let data = try? JSONEncoder().encode(response)
                completionHandler?(data)
            } else {
                completionHandler?(nil)
            }
        case .reconnect:
            wireGuardAdapter?.reconnect()
            completionHandler?(nil)
        case .updateConfig:
            if let configData = message.payload,
               let newConfig = try? JSONDecoder().decode(VPNConfiguration.self, from: configData) {
                currentConfig = newConfig
                wireGuardAdapter?.update(with: newConfig)
            }
            completionHandler?(nil)
        }
    }

    override func sleep(completionHandler: @escaping () -> Void) {
        os_log("Sleeping tunnel", log: logger, type: .info)
        wireGuardAdapter?.sleep()
        completionHandler()
    }

    override func wake() {
        os_log("Waking tunnel", log: logger, type: .info)
        wireGuardAdapter?.wake()
    }

    private func updateNetworkSettings() {
        guard let config = currentConfig,
              let adapter = wireGuardAdapter else { return }

        let networkSettings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: config.interface.address)

        networkSettings.ipv4Settings = NEIPv4Settings(addresses: [config.interface.address], subnetMasks: ["255.255.255.0"])
        networkSettings.ipv4Settings?.includedRoutes = [NEIPv4Route.default()]
        networkSettings.ipv4Settings?.excludedRoutes = []

        if let dns = config.interface.dns {
            networkSettings.dnsSettings = NEDNSSettings(servers: [dns])
        }

        networkSettings.mtu = NSNumber(value: config.interface.mtu)

        setTunnelNetworkSettings(networkSettings) { error in
            if let error = error {
                os_log("Failed to set network settings: %{public}@", log: logger, type: .error, error.localizedDescription)
            } else {
                os_log("Network settings updated", log: logger, type: .info)
            }
        }
    }
}

struct VPNConfiguration: Codable {
    let interface: InterfaceConfig
    let peer: PeerConfig
}

struct InterfaceConfig: Codable {
    let privateKey: String
    let address: String
    let dns: String?
    let mtu: Int
}

struct PeerConfig: Codable {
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