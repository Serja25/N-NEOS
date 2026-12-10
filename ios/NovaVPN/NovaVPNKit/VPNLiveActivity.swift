import Foundation
import ActivityKit
import SwiftUI
import os.log

private let logger = OSLog(subsystem: "com.novavpn.NovaVPN.NovaVPNKit", category: "LiveActivity")

@available(iOS 16.1, *)
public struct VPNLiveActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var status: String
        public var serverName: String
        public var country: String
        public var countryCode: String
        public var bytesSent: Int64
        public var bytesReceived: Int64
        public var duration: TimeInterval
        public var connectedAt: Date

        public init(status: String = "connecting",
                    serverName: String = "",
                    country: String = "",
                    countryCode: String = "",
                    bytesSent: Int64 = 0,
                    bytesReceived: Int64 = 0,
                    duration: TimeInterval = 0,
                    connectedAt: Date = Date()) {
            self.status = status
            self.serverName = serverName
            self.country = country
            self.countryCode = countryCode
            self.bytesSent = bytesSent
            self.bytesReceived = bytesReceived
            self.duration = duration
            self.connectedAt = connectedAt
        }
    }

    public let vpnId: String

    public init(vpnId: String = "nova-vpn") {
        self.vpnId = vpnId
    }
}

@available(iOS 16.1, *)
@MainActor
public final class VPNLiveActivityManager: ObservableObject {
    public static let shared = VPNLiveActivityManager()

    private var activity: Activity<VPNLiveActivityAttributes>?
    private var updateTimer: Timer?
    private let vpnManager = VPNManager.shared
    private var cancellables = Set<AnyCancellable>()

    private init() {
        observeVPNStatus()
    }

    private func observeVPNStatus() {
        vpnManager.statusPublisher
            .sink { [weak self] status in
                Task { @MainActor in
                    switch status {
                    case .connecting:
                        await self?.startActivity()
                    case .connected:
                        await self?.updateActivity()
                    case .disconnecting, .disconnected, .error:
                        await self?.endActivity()
                    }
                }
            }
            .store(in: &cancellables)
    }

    public func startActivity() async {
        guard activity == nil else { return }

        let attributes = VPNLiveActivityAttributes()
        let initialState = VPNLiveActivityAttributes.ContentState(
            status: "connecting",
            serverName: vpnManager.currentServer?.name ?? "",
            country: vpnManager.currentServer?.country ?? "",
            countryCode: vpnManager.currentServer?.countryCode ?? "",
            connectedAt: Date()
        )

        do {
            activity = try Activity.request(
                attributes: attributes,
                content: .init(state: initialState, staleDate: nil),
                pushType: nil
            )
            os_log("Live Activity started: %{public}@", log: logger, type: .info, activity?.id ?? "unknown")

            startUpdateTimer()
        } catch {
            os_log("Failed to start Live Activity: %{public}@", log: logger, type: .error, error.localizedDescription)
        }
    }

    public func updateActivity() async {
        guard let activity = activity else { return }

        let stats = vpnManager.statistics
        let server = vpnManager.currentServer
        let duration = vpnManager.connectionStartDate?.timeIntervalSinceNow.magnitude ?? 0

        let newState = VPNLiveActivityAttributes.ContentState(
            status: vpnManager.status.rawValue,
            serverName: server?.name ?? "",
            country: server?.country ?? "",
            countryCode: server?.countryCode ?? "",
            bytesSent: stats?.bytesSent ?? 0,
            bytesReceived: stats?.bytesReceived ?? 0,
            duration: duration,
            connectedAt: vpnManager.connectionStartDate ?? Date()
        )

        await activity.update(.init(state: newState, staleDate: Date().addingTimeInterval(30)))
    }

    public func endActivity() async {
        guard let activity = activity else { return }

        stopUpdateTimer()

        let finalState = VPNLiveActivityAttributes.ContentState(
            status: "disconnected",
            serverName: "",
            country: "",
            countryCode: "",
            bytesSent: 0,
            bytesReceived: 0,
            duration: 0,
            connectedAt: Date()
        )

        await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
        self.activity = nil

        os_log("Live Activity ended", log: logger, type: .info)
    }

    private func startUpdateTimer() {
        updateTimer?.invalidate()
        updateTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.updateActivity()
            }
        }
    }

    private func stopUpdateTimer() {
        updateTimer?.invalidate()
        updateTimer = nil
    }
}

@available(iOS 16.2, *)
struct VPNLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VPNLiveActivityAttributes.self) { context in
            VPNLiveActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VPNLiveActivityLeadingView(context: context)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VPNLiveActivityTrailingView(context: context)
                }
                DynamicIslandExpandedRegion(.center) {
                    VPNLiveActivityCenterView(context: context)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VPNLiveActivityBottomView(context: context)
                }
            } compactLeading: {
                VPNCompactLeadingView(context: context)
            } compactTrailing: {
                VPNCompactTrailingView(context: context)
            } minimal: {
                VPNMinimalView(context: context)
            }
        }
    }
}

struct VPNLiveActivityView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(context.attributes.vpnId.uppercased())
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.secondary)
                Spacer()
                statusBadge
            }

            if !context.state.serverName.isEmpty {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.state.serverName)
                            .font(.headline)
                        Text("\(context.state.countryCode) \(context.state.country)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if context.state.status == "connected" {
                        VPNConnectionTimerView(connectedAt: context.state.connectedAt)
                    }
                }
            }

            if context.state.status == "connected" {
                HStack(spacing: 20) {
                    StatView(label: "↑", value: formatBytes(context.state.bytesSent))
                    StatView(label: "↓", value: formatBytes(context.state.bytesReceived))
                    Spacer()
                }
            }
        }
        .padding()
        .activityBackgroundTint(Color(hex: "0A0A12"))
        .activitySystemActionForegroundColor(Color(hex: "00FFFF"))
    }

    var statusBadge: some View {
        let color: Color = context.state.status == "connected" ? .green : .orange
        return HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(context.state.status.capitalized)
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundStyle(color)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

struct VPNConnectionTimerView: View {
    let connectedAt: Date
    @State private var duration: TimeInterval = 0
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Text(formatDuration(duration))
            .font(.system(.title3, design: .monospaced))
            .fontWeight(.bold)
            .foregroundStyle(Color(hex: "00FFFF"))
            .onReceive(timer) { _ in
                duration = Date().timeIntervalSince(connectedAt)
            }
            .onAppear { duration = Date().timeIntervalSince(connectedAt) }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        let seconds = Int(duration) % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

struct StatView: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(Color(hex: "00FFFF"))
        }
    }
}

struct VPNLiveActivityLeadingView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("NOVA VPN")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)
            Text(context.state.serverName)
                .font(.caption)
                .lineLimit(1)
        }
    }
}

struct VPNLiveActivityTrailingView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            if context.state.status == "connected" {
                VPNConnectionTimerView(connectedAt: context.state.connectedAt)
            } else {
                Text(context.state.status.capitalized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !context.state.countryCode.isEmpty {
                Text(context.state.countryCode)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct VPNLiveActivityCenterView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        if context.state.status == "connected" {
            HStack(spacing: 16) {
                StatView(label: "↑", value: formatBytes(context.state.bytesSent))
                StatView(label: "↓", value: formatBytes(context.state.bytesReceived))
            }
        } else {
            ProgressView()
                .scaleEffect(0.8)
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

struct VPNLiveActivityBottomView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        if context.state.status == "connected" {
            HStack {
                Text("Защищено")
                    .font(.caption2)
                    .foregroundStyle(.green)
                Spacer()
                Text("Свайп для отключения")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct VPNCompactLeadingView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        Image(systemName: context.state.status == "connected" ? "shield.lefthalf.filled" : "shield")
            .foregroundStyle(context.state.status == "connected" ? .green : .secondary)
    }
}

struct VPNCompactTrailingView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        Text(context.state.status == "connected" ? "VPN" : "...")
            .font(.caption2)
            .fontWeight(.bold)
            .foregroundStyle(context.state.status == "connected" ? .green : .secondary)
    }
}

struct VPNMinimalView: View {
    let context: ActivityViewContext<VPNLiveActivityAttributes>

    var body: some View {
        Image(systemName: context.state.status == "connected" ? "shield.lefthalf.filled" : "shield")
            .foregroundStyle(context.state.status == "connected" ? .green : .secondary)
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}