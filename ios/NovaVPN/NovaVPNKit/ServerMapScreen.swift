import SwiftUI
import MapKit
import Combine

struct ServerMapScreen: View {
    @StateObject private var viewModel = ServerMapViewModel()
    @State private var selectedServer: VPNManager.Server?
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var showServerDetail = false
    @State private var globeRotation: Double = 0

    var body: some View {
        ZStack {
            // Dark background
            Color(hex: "0A0A12")
                .ignoresSafeArea()

            // 3D Globe View
            GlobeView(
                servers: viewModel.servers,
                selectedServer: $selectedServer,
                rotation: $globeRotation,
                onServerTap: { server in
                    selectedServer = server
                    showServerDetail = true
                }
            )
            .ignoresSafeArea()

            // UI Overlay
            VStack {
                // Top bar
                TopBarView(viewModel: viewModel)

                Spacer()

                // Bottom controls
                BottomControlsView(
                    viewModel: viewModel,
                    selectedServer: selectedServer,
                    onConnect: { server in
                        Task {
                            await viewModel.connect(to: server)
                        }
                    }
                )
            }
        }
        .sheet(isPresented: $showServerDetail) {
            if let server = selectedServer {
                ServerDetailSheet(server: server) {
                    Task {
                        await viewModel.connect(to: server)
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            viewModel.loadServers()
            startGlobeRotation()
        }
    }

    private func startGlobeRotation() {
        Timer.publish(every: 1/60, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                globeRotation += 0.05
            }
            .store(in: &viewModel.cancellables)
    }
}

// MARK: - Globe View

struct GlobeView: View {
    let servers: [VPNManager.Server]
    @Binding var selectedServer: VPNManager.Server?
    @Binding var rotation: Double
    let onServerTap: (VPNManager.Server) -> Void

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Globe sphere
                SphereView(rotation: rotation)

                // Server markers
                ForEach(servers) { server in
                    ServerMarkerView(
                        server: server,
                        rotation: rotation,
                        isSelected: selectedServer?.id == server.id,
                        onTap: { onServerTap(server) }
                    )
                }

                // Connection arcs (for connected server)
                if let connected = servers.first(where: { $0.isActive && VPNManager.shared.currentServer?.id == $0.id }) {
                    ConnectionArcView(from: connected, rotation: rotation)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

struct SphereView: View {
    let rotation: Double

    var body: some View {
        ZStack {
            // Base sphere
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: "1A1A2E"),
                            Color(hex: "0F0F1A"),
                            Color(hex: "0A0A12")
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 200
                    )
                )
                .frame(width: 400, height: 400)
                .shadow(color: Color(hex: "00FFFF").opacity(0.1), radius: 40)

            // Globe wireframe
            WireframeSphere(rotation: rotation)

            // Latitude/longitude lines
            GlobeGrid(rotation: rotation)

            // Atmosphere glow
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [
                            Color(hex: "00FFFF").opacity(0),
                            Color(hex: "00FFFF").opacity(0.3),
                            Color(hex: "0088FF").opacity(0.2),
                            Color(hex: "00FFFF").opacity(0)
                        ],
                        center: .center
                    ),
                    lineWidth: 2
                )
                .frame(width: 420, height: 420)
                .blur(radius: 10)
                .opacity(0.5)
                .rotationEffect(.degrees(rotation))
        }
    }
}

struct WireframeSphere: View {
    let rotation: Double

    var body: some View {
        ZStack {
            // Horizontal rings
            ForEach(-3...3, id: \.self) { i in
                let radius = 200 * cos(Double(i) * .pi / 8)
                let y = 200 * sin(Double(i) * .pi / 8)

                Circle()
                    .stroke(Color(hex: "00FFFF").opacity(0.15), lineWidth: 1)
                    .frame(width: radius * 2, height: radius * 2)
                    .offset(y: y)
            }

            // Vertical rings (rotating)
            ForEach(0..<6) { i in
                let angle = Double(i) * .pi / 6 + rotation * .pi / 180

                Path { path in
                    path.move(to: CGPoint(x: 0, y: -200))
                    path.addQuadCurve(
                        to: CGPoint(x: 0, y: 200),
                        control: CGPoint(x: 200 * sin(angle), y: 0)
                    )
                    path.move(to: CGPoint(x: 0, y: -200))
                    path.addQuadCurve(
                        to: CGPoint(x: 0, y: 200),
                        control: CGPoint(x: -200 * sin(angle), y: 0)
                    )
                }
                .stroke(Color(hex: "00FFFF").opacity(0.1), lineWidth: 1)
                .rotationEffect(.degrees(rotation))
            }
        }
    }
}

struct GlobeGrid: View {
    let rotation: Double

    var body: some View {
        ZStack {
            // Equator
            Circle()
                .stroke(Color(hex: "00FFFF").opacity(0.2), lineWidth: 1)
                .frame(width: 400, height: 400)

            // Prime meridian
            Path { path in
                path.move(to: CGPoint(x: 200, y: 0))
                path.addLine(to: CGPoint(x: -200, y: 0))
            }
            .stroke(Color(hex: "00FFFF").opacity(0.15), lineWidth: 1)
            .rotationEffect(.degrees(rotation))
        }
    }
}

struct ServerMarkerView: View {
    let server: VPNManager.Server
    let rotation: Double
    let isSelected: Bool
    let onTap: () -> Void

    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        // Project 3D coordinates to 2D
        let position = projectTo2D(latitude: server.latitude, longitude: server.longitude, rotation: rotation)
        let isVisible = position.z > 0 // Only show front-facing markers

        if isVisible {
            Button(action: onTap) {
                ZStack {
                    // Pulse ring
                    Circle()
                        .stroke(serverColor.opacity(0.5), lineWidth: 2)
                        .frame(width: 40 * pulseScale, height: 40 * pulseScale)
                        .scaleEffect(pulseScale)

                    // Main marker
                    ZStack {
                        Circle()
                            .fill(serverColor)
                            .frame(width: 20, height: 20)
                            .shadow(color: serverColor, radius: 8)

                        if server.loadPercentage > 0.8 {
                            // High load indicator
                            Circle()
                                .stroke(Color(hex: "FF6600"), lineWidth: 2)
                                .frame(width: 26, height: 26)
                        }

                        if isSelected {
                            Circle()
                                .stroke(Color.white, lineWidth: 2)
                                .frame(width: 28, height: 28)
                        }
                    }

                    // Country flag
                    Text(server.flagEmoji)
                        .font(.system(size: 12))
                        .offset(y: -20)
                }
            }
            .position(x: position.x + 200, y: position.y + 200) // Center on globe
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    pulseScale = 1.5
                }
            }
        }
    }

    private var serverColor: Color {
        if server.loadPercentage > 0.8 {
            return Color(hex: "FF6600")
        } else if server.loadPercentage > 0.5 {
            return Color(hex: "FFAA00")
        } else {
            return Color(hex: "00FF88")
        }
    }

    private func projectTo2D(latitude: Double, longitude: Double, rotation: Double) -> (x: Double, y: Double, z: Double) {
        let lat = latitude * .pi / 180
        let lon = (longitude + rotation) * .pi / 180
        let radius = 200.0

        let x = radius * cos(lat) * sin(lon)
        let y = radius * sin(lat)
        let z = radius * cos(lat) * cos(lon)

        return (x, y, z)
    }
}

struct ConnectionArcView: View {
    let from: VPNManager.Server
    let rotation: Double

    var body: some View {
        let fromPos = projectTo2D(latitude: from.latitude, longitude: from.longitude, rotation: rotation)
        let toPos = projectTo2D(latitude: 0, longitude: 0, rotation: rotation) // Device location (simplified)

        if fromPos.z > 0 && toPos.z > 0 {
            Path { path in
                path.move(to: CGPoint(x: fromPos.x + 200, y: fromPos.y + 200))
                let midX = (fromPos.x + toPos.x) / 2
                let midY = (fromPos.y + toPos.y) / 2 - 100 // Arc height
                path.addQuadCurve(
                    to: CGPoint(x: toPos.x + 200, y: toPos.y + 200),
                    control: CGPoint(x: midX + 200, y: midY + 200)
                )
            }
            .stroke(
                LinearGradient(
                    colors: [Color(hex: "00FFFF"), Color(hex: "0088FF")],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [10, 5])
            )
            .shadow(color: Color(hex: "00FFFF"), radius: 5)
        }
    }

    private func projectTo2D(latitude: Double, longitude: Double, rotation: Double) -> (x: Double, y: Double, z: Double) {
        let lat = latitude * .pi / 180
        let lon = (longitude + rotation) * .pi / 180
        let radius = 200.0

        let x = radius * cos(lat) * sin(lon)
        let y = radius * sin(lat)
        let z = radius * cos(lat) * cos(lon)

        return (x, y, z)
    }
}

// MARK: - UI Components

struct TopBarView: View {
    @ObservedObject var viewModel: ServerMapViewModel

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("ВЫБОР СЕРВЕРА")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color(hex: "00FFFF"))
                    .tracking(2)

                Text("\(viewModel.servers.count) серверов в \(viewModel.countries.count) странах")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
            }

            Spacer()

            // Status indicator
            HStack(spacing: 8) {
                Circle()
                    .fill(VPNManager.shared.status == .connected ? Color(hex: "00FF88") : Color(hex: "666666"))
                    .frame(width: 10, height: 10)

                Text(VPNManager.shared.status.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.1))
            .clipShape(Capsule())

            // Best server button
            Button(action: { viewModel.selectBestServer() }) {
                Image(systemName: "wand.and.stars")
                    .font(.title3)
                    .foregroundStyle(Color(hex: "00FFFF"))
                    .padding(12)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
}

struct BottomControlsView: View {
    @ObservedObject var viewModel: ServerMapViewModel
    let selectedServer: VPNManager.Server?
    let onConnect: (VPNManager.Server) -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Server list
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.filteredServers) { server in
                        ServerCardView(
                            server: server,
                            isSelected: selectedServer?.id == server.id,
                            onTap: { onConnect(server) }
                        )
                    }
                }
                .padding(.horizontal, 20)
            }

            // Connect button for selected server
            if let server = selectedServer {
                ConnectButtonView(server: server, onConnect: { onConnect(server) })
                    .padding(.horizontal, 20)
            }
        }
        .padding(.bottom, 20)
    }
}

struct ServerCardView: View {
    let server: VPNManager.Server
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                // Flag and country
                HStack(spacing: 8) {
                    Text(server.flagEmoji)
                        .font(.title2)
                    Text(server.country)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                }

                // Server name
                Text(server.name)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))

                // Load indicator
                LoadBarView(load: server.loadPercentage)
                    .frame(width: 100, height: 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(isSelected ? 0.15 : 0.05))
                    .stroke(isSelected ? Color(hex: "00FFFF") : Color.clear, lineWidth: 2)
            )
            .scaleEffect(isSelected ? 1.05 : 1.0)
            .animation(.spring(response: 0.3), value: isSelected)
        }
        .buttonStyle(.plain)
    }
}

struct LoadBarView: View {
    let load: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(0.1))

                RoundedRectangle(cornerRadius: 2)
                    .fill(loadColor)
                    .frame(width: geometry.size.width * load)
                    .animation(.spring(response: 0.5), value: load)
            }
        }
    }

    private var loadColor: Color {
        if load > 0.8 { return Color(hex: "FF6600") }
        if load > 0.5 { return Color(hex: "FFAA00") }
        return Color(hex: "00FF88")
    }
}

struct ConnectButtonView: View {
    let server: VPNManager.Server
    let onConnect: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: onConnect) {
            HStack(spacing: 12) {
                Image(systemName: VPNManager.shared.status == .connected ? "shield.lefthalf.filled" : "power")
                    .font(.title2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(VPNManager.shared.status == .connected ? "ОТКЛЮЧИТЬ" : "ПОДКЛЮЧИТЬСЯ")
                        .font(.headline)
                        .fontWeight(.bold)

                    Text("\(server.flagEmoji) \(server.name) • \(server.city)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }

                Spacer()

                if VPNManager.shared.status == .connecting {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(.white)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: VPNManager.shared.status == .connected ? [
                                Color(hex: "FF0066"),
                                Color(hex: "AA0044")
                            ] : [
                                Color(hex: "00FFFF"),
                                Color(hex: "0088FF")
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .shadow(
                        color: VPNManager.shared.status == .connected ?
                            Color(hex: "FF0066").opacity(0.5) : Color(hex: "00FFFF").opacity(0.5),
                        radius: 15
                    )
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(VPNManager.shared.status == .connecting || VPNManager.shared.status == .disconnecting)
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.2), value: configuration.isPressed)
    }
}

struct ServerDetailSheet: View {
    let server: VPNManager.Server
    let onConnect: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "0A0A12").ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        // Server header
                        VStack(spacing: 16) {
                            HStack {
                                Text(server.flagEmoji)
                                    .font(.system(size: 60))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(server.name)
                                        .font(.title2)
                                        .fontWeight(.bold)
                                        .foregroundStyle(.white)
                                    Text("\(server.country), \(server.city)")
                                        .font(.subheadline)
                                        .foregroundStyle(.white.opacity(0.7))
                                }
                                Spacer()
                            }

                            // Load meter
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("НАГРУЗКА")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundStyle(Color(hex: "00FFFF"))
                                    Spacer()
                                    Text("\(Int(server.loadPercentage * 100))%")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundStyle(.white)
                                }

                                LoadBarView(load: server.loadPercentage)
                                    .frame(height: 8)
                            }
                        }
                        .padding(.horizontal, 24)

                        // Details grid
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            DetailItem(title: "IP АДРЕС", value: server.ipAddress)
                            DetailItem(title: "ХОСТНЕЙМ", value: server.hostname)
                            DetailItem(title: "РЕГИОН", value: server.region)
                            DetailItem(title: "ЕМКОСТЬ", value: "\(server.capacity) устройств")
                            DetailItem(title: "ТЕКУЩАЯ НАГРУЗКА", value: "\(server.load) устройств")
                            DetailItem(title: "КООРДИНАТЫ", value: String(format: "%.4f, %.4f", server.latitude, server.longitude))
                        }
                        .padding(.horizontal, 24)

                        // Action button
                        Button(action: {
                            onConnect()
                            dismiss()
                        }) {
                            Text(VPNManager.shared.currentServer?.id == server.id ? "ОТКЛЮЧИТЬСЯ" : "ПОДКЛЮЧИТЬСЯ")
                                .font(.headline)
                                .fontWeight(.bold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(
                                            LinearGradient(
                                                colors: VPNManager.shared.currentServer?.id == server.id ? [
                                                    Color(hex: "FF0066"), Color(hex: "AA0044")
                                                ] : [
                                                    Color(hex: "00FFFF"), Color(hex: "0088FF")
                                                ],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                )
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                    }
                }
            }
            .navigationTitle("Детали сервера")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") { dismiss() }
                        .foregroundStyle(Color(hex: "00FFFF"))
                }
            }
        }
    }
}

struct DetailItem: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(Color(hex: "00FFFF"))
            Text(value)
                .font(.caption)
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

class ServerMapViewModel: ObservableObject {
    @Published var servers: [VPNManager.Server] = []
    @Published var countries: [String] = []
    @Published var selectedCountry: String?
    @Published var searchText = ""

    var filteredServers: [VPNManager.Server] {
        var result = servers

        if let country = selectedCountry {
            result = result.filter { $0.country == country }
        }

        if !searchText.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(searchText) || $0.country.localizedCaseInsensitiveContains(searchText) }
        }

        return result.sorted { $0.loadPercentage < $1.loadPercentage }
    }

    var cancellables = Set<AnyCancellable>()

    func loadServers() {
        // In a real app, fetch from API
        servers = [
            VPNManager.Server(
                id: "us-east-1",
                name: "US-East-1",
                country: "United States",
                countryCode: "US",
                region: "Virginia",
                city: "Ashburn",
                hostname: "us-east-1.nova.example.com",
                ipAddress: "192.0.2.1",
                latitude: 39.0438,
                longitude: -77.4874,
                load: 12,
                capacity: 100,
                isActive: true
            ),
            VPNManager.Server(
                id: "de-frankfurt-1",
                name: "DE-Frankfurt-1",
                country: "Germany",
                countryCode: "DE",
                region: "Hesse",
                city: "Frankfurt",
                hostname: "de-fra-1.nova.example.com",
                ipAddress: "192.0.2.2",
                latitude: 50.1109,
                longitude: 8.6821,
                load: 45,
                capacity: 100,
                isActive: true
            ),
            VPNManager.Server(
                id: "sg-singapore-1",
                name: "SG-Singapore-1",
                country: "Singapore",
                countryCode: "SG",
                region: "Singapore",
                city: "Singapore",
                hostname: "sg-sin-1.nova.example.com",
                ipAddress: "192.0.2.3",
                latitude: 1.3521,
                longitude: 103.8198,
                load: 78,
                capacity: 100,
                isActive: true
            ),
            VPNManager.Server(
                id: "jp-tokyo-1",
                name: "JP-Tokyo-1",
                country: "Japan",
                countryCode: "JP",
                region: "Tokyo",
                city: "Tokyo",
                hostname: "jp-tyo-1.nova.example.com",
                ipAddress: "192.0.2.4",
                latitude: 35.6762,
                longitude: 139.6503,
                load: 23,
                capacity: 100,
                isActive: true
            ),
            VPNManager.Server(
                id: "au-sydney-1",
                name: "AU-Sydney-1",
                country: "Australia",
                countryCode: "AU",
                region: "NSW",
                city: "Sydney",
                hostname: "au-syd-1.nova.example.com",
                ipAddress: "192.0.2.5",
                latitude: -33.8688,
                longitude: 151.2093,
                load: 34,
                capacity: 100,
                isActive: true
            ),
            VPNManager.Server(
                id: "br-saopaulo-1",
                name: "BR-SaoPaulo-1",
                country: "Brazil",
                countryCode: "BR",
                region: "Sao Paulo",
                city: "Sao Paulo",
                hostname: "br-spo-1.nova.example.com",
                ipAddress: "192.0.2.6",
                latitude: -23.5505,
                longitude: -46.6333,
                load: 56,
                capacity: 100,
                isActive: true
            )
        ]

        countries = Array(Set(servers.map { $0.country })).sorted()
    }

    func selectBestServer() {
        if let best = servers.min(by: { $0.loadPercentage < $1.loadPercentage }) {
            // Trigger connection
        }
    }

    func connect(to server: VPNManager.Server) async {
        // Connection logic handled by VPNManager
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}