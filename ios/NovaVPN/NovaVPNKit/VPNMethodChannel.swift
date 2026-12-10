import Foundation
import Flutter
import NetworkExtension
import os.log

private let logger = OSLog(subsystem: "com.novavpn.NovaVPN.NovaVPNKit", category: "VPNMethodChannel")

public class VPNMethodChannel: NSObject {
    private let channel: FlutterMethodChannel
    private let vpnManager = VPNManager.shared
    private var eventSink: FlutterEventSink?

    public init(messenger: FlutterBinaryMessenger) {
        self.channel = FlutterMethodChannel(name: "com.novavpn/vpn", binaryMessenger: messenger)
        super.init()

        channel.setMethodCallHandler { [weak self] call, result in
            self?.handleMethodCall(call, result: result)
        }

        setupEventChannel(messenger: messenger)
    }

    private func setupEventChannel(messenger: FlutterBinaryMessenger) {
        let eventChannel = FlutterEventChannel(name: "com.novavpn/vpn/events", binaryMessenger: messenger)
        eventChannel.setStreamHandler(self)
    }

    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        os_log("Method call: %{public}@", log: logger, type: .debug, call.method)

        switch call.method {
        case "getStatus":
            result(vpnManager.status.rawValue)

        case "connect":
            guard let args = call.arguments as? [String: Any],
                  let serverId = args["serverId"] as? String,
                  let configData = args["config"] as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGS", message: "Invalid arguments", details: nil))
                return
            }

            Task {
                do {
                    let server = await fetchServer(id: serverId)
                    let config = try decodeConfig(configData)
                    try await vpnManager.connect(server: server, config: config)
                    result(true)
                } catch {
                    result(FlutterError(code: "CONNECTION_FAILED", message: error.localizedDescription, details: nil))
                }
            }

        case "disconnect":
            Task {
                await vpnManager.disconnect()
                result(true)
            }

        case "reconnect":
            Task {
                await vpnManager.reconnect()
                result(true)
            }

        case "getStatistics":
            if let stats = vpnManager.statistics {
                let dict: [String: Any] = [
                    "bytesSent": stats.bytesSent,
                    "bytesReceived": stats.bytesReceived,
                    "lastHandshake": stats.lastHandshake?.timeIntervalSince1970 ?? 0,
                    "duration": stats.duration,
                    "formattedBytesSent": stats.formattedBytesSent,
                    "formattedBytesReceived": stats.formattedBytesReceived,
                    "formattedDuration": stats.formattedDuration
                ]
                result(dict)
            } else {
                result(nil)
            }

        case "getServers":
            Task {
                let servers = await fetchServers()
                let data = servers.map { server in
                    [
                        "id": server.id,
                        "name": server.name,
                        "country": server.country,
                        "countryCode": server.countryCode,
                        "region": server.region,
                        "city": server.city,
                        "hostname": server.hostname,
                        "ipAddress": server.ipAddress,
                        "latitude": server.latitude,
                        "longitude": server.longitude,
                        "load": server.load,
                        "capacity": server.capacity,
                        "isActive": server.isActive,
                        "loadPercentage": server.loadPercentage,
                        "flagEmoji": server.flagEmoji
                    ]
                }
                result(data)
            }

        case "getBestServer":
            Task {
                if let server = await fetchBestServer() {
                    let data: [String: Any] = [
                        "id": server.id,
                        "name": server.name,
                        "country": server.country,
                        "countryCode": server.countryCode,
                        "region": server.region,
                        "city": server.city,
                        "hostname": server.hostname,
                        "ipAddress": server.ipAddress,
                        "latitude": server.latitude,
                        "longitude": server.longitude,
                        "load": server.load,
                        "capacity": server.capacity,
                        "isActive": server.isActive,
                        "loadPercentage": server.loadPercentage,
                        "flagEmoji": server.flagEmoji
                    ]
                    result(data)
                } else {
                    result(nil)
                }
            }

        case "registerDevice":
            guard let args = call.arguments as? [String: Any],
                  let name = args["name"] as? String,
                  let platform = args["platform"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "Invalid arguments", details: nil))
                return
            }

            Task {
                do {
                    let device = try await registerDevice(name: name, platform: platform, args: args)
                    result(device)
                } catch {
                    result(FlutterError(code: "REGISTRATION_FAILED", message: error.localizedDescription, details: nil))
                }
            }

        case "getProfile":
            Task {
                if let profile = await fetchUserProfile() {
                    result(profile)
                } else {
                    result(nil)
                }
            }

        case "getSubscription":
            Task {
                if let subscription = await fetchSubscription() {
                    result(subscription)
                } else {
                    result(nil)
                }
            }

        case "getPlans":
            Task {
                let plans = await fetchPlans()
                result(plans)
            }

        case "authorizeVPN":
            Task {
                let authorized = await authorizeVPN()
                result(authorized)
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func fetchServer(id: String) async -> VPNManager.Server {
        // In a real app, this would fetch from cache or API
        return VPNManager.Server(
            id: id,
            name: "US-East-1",
            country: "United States",
            countryCode: "US",
            region: "Virginia",
            city: "Ashburn",
            hostname: "us-east-1.nova.example.com",
            ipAddress: "192.0.2.1",
            latitude: 39.0438,
            longitude: -77.4874,
            load: 0,
            capacity: 100,
            isActive: true
        )
    }

    private func fetchServers() async -> [VPNManager.Server] {
        // Fetch from API
        return []
    }

    private func fetchBestServer() async -> VPNManager.Server? {
        // Fetch from API
        return nil
    }

    private func registerDevice(name: String, platform: String, args: [String: Any]) async throws -> [String: Any] {
        // Call backend API to register device
        return [:]
    }

    private func fetchUserProfile() async -> [String: Any]? {
        return nil
    }

    private func fetchSubscription() async -> [String: Any]? {
        return nil
    }

    private func fetchPlans() async -> [[String: Any]] {
        return []
    }

    private func authorizeVPN() async -> Bool {
        do {
            try await vpnManager.vpnManager.connection.startVPNTunnel()
            return true
        } catch {
            os_log("VPN authorization failed: %{public}@", log: logger, type: .error, error.localizedDescription)
            return false
        }
    }

    private func decodeConfig(_ dict: [String: Any]) throws -> VPNManager.VPNConfiguration {
        let data = try JSONSerialization.data(withJSONObject: dict)
        return try JSONDecoder().decode(VPNManager.VPNConfiguration.self, from: data)
    }
}

extension VPNMethodChannel: FlutterStreamHandler {
    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events

        vpnManager.statusPublisher
            .sink { [weak self] status in
                self?.eventSink?(["type": "status", "value": status.rawValue])
            }
            .store(in: &vpnManager.cancellables)

        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }
}