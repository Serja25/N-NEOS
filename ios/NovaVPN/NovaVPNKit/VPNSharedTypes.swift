import Foundation

/// VPN Server model
public struct VPNServer: Codable, Hashable {
    public let id: String
    public let name: String
    public let country: String
    public let countryName: String
    public let city: String?
    public let latitude: Double
    public let longitude: Double
    public let load: Int
    public let capacity: Int
    public let endpoint: String
    public let publicKey: String

    public init(id: String, name: String, country: String, countryName: String, city: String? = nil,
                latitude: Double, longitude: Double, load: Int, capacity: Int, endpoint: String, publicKey: String) {
        self.id = id
        self.name = name
        self.country = country
        self.countryName = countryName
        self.city = city
        self.latitude = latitude
        self.longitude = longitude
        self.load = load
        self.capacity = capacity
        self.endpoint = endpoint
        self.publicKey = publicKey
    }

    public var loadPercent: Double {
        guard capacity > 0 else { return 0 }
        return Double(load) / Double(capacity) * 100
    }

    public var flagEmoji: String {
        let base: UInt32 = 127397
        var result = ""
        for scalar in country.uppercased().unicodeScalars {
            if let scalar = UnicodeScalar(base + scalar.value) {
                result.append(String(scalar))
            }
        }
        return result
    }
}

/// WireGuard configuration
public struct WireGuardConfig: Codable, Hashable {
    public let interfacePrivateKey: String
    public let interfaceAddress: String
    public let interfaceDNS: String
    public let interfaceMTU: Int
    public let peerPublicKey: String
    public let peerPresharedKey: String?
    public let peerAllowedIPs: String
    public let peerEndpoint: String
    public let peerPersistentKeepalive: Int

    public init(interfacePrivateKey: String, interfaceAddress: String, interfaceDNS: String,
                interfaceMTU: Int, peerPublicKey: String, peerPresharedKey: String? = nil,
                peerAllowedIPs: String, peerEndpoint: String, peerPersistentKeepalive: Int) {
        self.interfacePrivateKey = interfacePrivateKey
        self.interfaceAddress = interfaceAddress
        self.interfaceDNS = interfaceDNS
        self.interfaceMTU = interfaceMTU
        self.peerPublicKey = peerPublicKey
        self.peerPresharedKey = peerPresharedKey
        self.peerAllowedIPs = peerAllowedIPs
        self.peerEndpoint = peerEndpoint
        self.peerPersistentKeepalive = peerPersistentKeepalive
    }
}

/// VPN connection status
public enum VPNConnectionStatus: String, Codable, CaseIterable {
    case disconnected = "disconnected"
    case connecting = "connecting"
    case connected = "connected"
    case failed = "failed"
}

/// VPN statistics
public struct VPNStatistics: Codable, Hashable {
    public let bytesSent: UInt64
    public let bytesReceived: UInt64
    public let packetsSent: UInt64
    public let packetsReceived: UInt64
    public let lastHandshake: Date

    public init(bytesSent: UInt64 = 0, bytesReceived: UInt64 = 0,
                packetsSent: UInt64 = 0, packetsReceived: UInt64 = 0,
                lastHandshake: Date = Date.distantPast) {
        self.bytesSent = bytesSent
        self.bytesReceived = bytesReceived
        self.packetsSent = packetsSent
        self.packetsReceived = packetsReceived
        self.lastHandshake = lastHandshake
    }

    public var totalBytes: UInt64 {
        return bytesSent + bytesReceived
    }

    public var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: Int64(totalBytes), countStyle: .file)
    }
}

/// VPN configuration result
public struct VPNConfigResult: Codable {
    public let success: Bool
    public let config: WireGuardConfig?
    public let server: VPNServer?
    public let error: String?

    public static func success(config: WireGuardConfig, server: VPNServer) -> VPNConfigResult {
        return VPNConfigResult(success: true, config: config, server: server, error: nil)
    }

    public static func failure(error: String) -> VPNConfigResult {
        return VPNConfigResult(success: false, config: nil, server: nil, error: error)
    }
}

/// VPN permission status
public enum VPNPermissionStatus: String, Codable {
    case notDetermined = "not_determined"
    case granted = "granted"
    case denied = "denied"
}

/// Network interface details
public struct NetworkInterfaceDetails: Codable {
    public let name: String
    public let addresses: [String]
    public let mtu: Int
    public let isUp: Bool
    public let isRunning: Bool
}