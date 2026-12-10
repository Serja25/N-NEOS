import SwiftUI
import Combine

struct ReactorView: View {
    @ObservedObject var viewModel: ReactorViewModel
    @State private var animationPhase: CGFloat = 0
    @State private var pulseScale: CGFloat = 1.0
    @State private var rotationAngle: Double = 0
    @State private var particleOffsets: [ParticleState] = []

    let timer = Timer.publish(every: 1/60, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background glow
                BackgroundGlowView(
                    isConnected: viewModel.isConnected,
                    animationPhase: animationPhase
                )

                // Core reactor
                ReactorCoreView(
                    isConnected: viewModel.isConnected,
                    pulseScale: pulseScale,
                    rotationAngle: rotationAngle,
                    animationPhase: animationPhase
                )

                // Energy rings
                ForEach(0..<3) { index in
                    EnergyRingView(
                        index: index,
                        isConnected: viewModel.isConnected,
                        rotationAngle: rotationAngle,
                        animationPhase: animationPhase
                    )
                }

                // Particle system
                ParticleSystemView(
                    isConnected: viewModel.isConnected,
                    particles: particleOffsets,
                    animationPhase: animationPhase
                )

                // Connection status indicator
                StatusIndicatorView(
                    status: viewModel.status,
                    isConnecting: viewModel.isConnecting
                )

                // Data flow visualization
                if viewModel.isConnected {
                    DataFlowView(
                        animationPhase: animationPhase,
                        uploadSpeed: viewModel.uploadSpeed,
                        downloadSpeed: viewModel.downloadSpeed
                    )
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .onReceive(timer) { _ in
            updateAnimations()
        }
        .onAppear {
            initializeParticles()
        }
    }

    private func updateAnimations() {
        animationPhase += 0.016
        rotationAngle += viewModel.isConnected ? 0.5 : 0.1

        // Pulse animation
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            pulseScale = viewModel.isConnected ? 1.15 : 1.0
        }

        // Update particles
        updateParticles()
    }

    private func initializeParticles() {
        particleOffsets = (0..<20).map { _ in
            ParticleState(
                angle: Double.random(in: 0...2 * .pi),
                radius: Double.random(in: 50...150),
                speed: Double.random(in: 0.5...2.0),
                size: CGFloat.random(in: 2...6),
                opacity: Double.random(in: 0.3...1.0),
                hue: Double.random(in: 0.5...0.7)
            )
        }
    }

    private func updateParticles() {
        for i in particleOffsets.indices {
            particleOffsets[i].angle += particleOffsets[i].speed * 0.01
            particleOffsets[i].radius += sin(animationPhase * particleOffsets[i].speed) * 0.5
            particleOffsets[i].radius = max(40, min(180, particleOffsets[i].radius))
            particleOffsets[i].opacity = 0.3 + 0.7 * sin(animationPhase * 2 + particleOffsets[i].angle)
        }
    }
}

// MARK: - Supporting Views

struct BackgroundGlowView: View {
    let isConnected: Bool
    let animationPhase: CGFloat

    var body: some View {
        ZStack {
            // Base dark background
            Color(hex: "0A0A12")
                .ignoresSafeArea()

            // Ambient glow
            RadialGradient(
                colors: isConnected ? [
                    Color(hex: "00FFFF").opacity(0.15),
                    Color(hex: "0088FF").opacity(0.1),
                    Color.clear
                ] : [
                    Color(hex: "FF0066").opacity(0.1),
                    Color(hex: "880044").opacity(0.08),
                    Color.clear
                ],
                center: .center,
                startRadius: 0,
                endRadius: 300
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 3).repeatForever(autoreverses: true), value: animationPhase)

            // Scanlines
            ScanlinesView()
        }
    }
}

struct ScanlinesView: View {
    var body: some View {
        GeometryReader { geometry in
            Path { path in
                let spacing: CGFloat = 4
                let count = Int(geometry.size.height / spacing)
                for i in 0..<count {
                    let y = CGFloat(i) * spacing
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: y))
                }
            }
            .stroke(Color.white.opacity(0.02), lineWidth: 1)
        }
        .ignoresSafeArea()
    }
}

struct ReactorCoreView: View {
    let isConnected: Bool
    let pulseScale: CGFloat
    let rotationAngle: Double
    let animationPhase: CGFloat

    var body: some View {
        ZStack {
            // Outer glow ring
            Circle()
                .stroke(
                    AngularGradient(
                        colors: isConnected ? connectedColors : disconnectedColors,
                        center: .center,
                        startAngle: .degrees(rotationAngle),
                        endAngle: .degrees(rotationAngle + 360)
                    ),
                    lineWidth: 3
                )
                .frame(width: 120 * pulseScale, height: 120 * pulseScale)
                .blur(radius: 8)
                .opacity(0.6)

            // Core body
            Circle()
                .fill(
                    RadialGradient(
                        colors: isConnected ? [
                            Color(hex: "FFFFFF"),
                            Color(hex: "00FFFF"),
                            Color(hex: "0088FF"),
                            Color(hex: "0044AA")
                        ] : [
                            Color(hex: "FF66AA"),
                            Color(hex: "FF0066"),
                            Color(hex: "AA0044"),
                            Color(hex: "660022")
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 60
                    )
                )
                .frame(width: 100 * pulseScale, height: 100 * pulseScale)
                .shadow(
                    color: isConnected ? Color(hex: "00FFFF") : Color(hex: "FF0066"),
                    radius: 20 * pulseScale
                )
                .overlay(
                    // Inner pattern
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.3), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                        .frame(width: 80 * pulseScale, height: 80 * pulseScale)
                        .rotationEffect(.degrees(rotationAngle * 2))
                )

            // Central pulse
            Circle()
                .fill(Color.white.opacity(0.8))
                .frame(width: 30 * pulseScale, height: 30 * pulseScale)
                .blur(radius: 10)
                .scaleEffect(pulseScale)
        }
    }

    private var connectedColors: [Color] {
        [Color(hex: "00FFFF"), Color(hex: "0088FF"), Color(hex: "00FFFF"), Color(hex: "00FFFF")]
    }

    private var disconnectedColors: [Color] {
        [Color(hex: "FF0066"), Color(hex: "880044"), Color(hex: "FF0066"), Color(hex: "FF0066")]
    }
}

struct EnergyRingView: View {
    let index: Int
    let isConnected: Bool
    let rotationAngle: Double
    let animationPhase: CGFloat

    private var radius: CGFloat { 100 + CGFloat(index) * 40 }
    private var speed: Double { isConnected ? 0.3 : 0.05 }
    private var direction: Double { index % 2 == 0 ? 1 : -1 }

    var body: some View {
        ZStack {
            // Ring trace
            Circle()
                .trim(from: 0, to: isConnected ? 0.7 : 0.3)
                .stroke(
                    LinearGradient(
                        colors: isConnected ? [
                            Color(hex: "00FFFF").opacity(0),
                            Color(hex: "00FFFF").opacity(0.8),
                            Color(hex: "00FFFF").opacity(0)
                        ] : [
                            Color(hex: "FF0066").opacity(0),
                            Color(hex: "FF0066").opacity(0.5),
                            Color(hex: "FF0066").opacity(0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                )
                .frame(width: radius * 2, height: radius * 2)
                .rotationEffect(.degrees(rotationAngle * direction * speed * 100 + Double(index) * 120))
                .animation(.linear(duration: isConnected ? 4 : 20).repeatForever(autoreverses: false), value: rotationAngle)

            // Ring nodes
            ForEach(0..<8) { nodeIndex in
                let angle = Double(nodeIndex) * .pi / 4 + rotationAngle * direction * speed
                let x = cos(angle) * radius
                let y = sin(angle) * radius

                Circle()
                    .fill(isConnected ? Color(hex: "00FFFF") : Color(hex: "FF0066"))
                    .frame(width: 8, height: 8)
                    .offset(x: x, y: y)
                    .shadow(color: isConnected ? Color(hex: "00FFFF") : Color(hex: "FF0066"), radius: 5)
                    .opacity(0.7 + 0.3 * sin(animationPhase * 5 + angle))
            }
        }
    }
}

struct ParticleSystemView: View {
    let isConnected: Bool
    let particles: [ParticleState]
    let animationPhase: CGFloat

    var body: some View {
        ForEach(particles.indices, id: \.self) { index in
            let particle = particles[index]
            let x = cos(particle.angle) * particle.radius
            let y = sin(particle.angle) * particle.radius

            Circle()
                .fill(
                    Color(hue: particle.hue, saturation: 0.8, brightness: 1.0)
                )
                .frame(width: particle.size, height: particle.size)
                .offset(x: x, y: y)
                .opacity(particle.opacity * (isConnected ? 1.0 : 0.3))
                .blur(radius: particle.size / 2)
                .scaleEffect(isConnected ? 1.0 : 0.5)
        }
    }
}

struct ParticleState {
    var angle: Double
    var radius: Double
    let speed: Double
    let size: CGFloat
    var opacity: Double
    let hue: Double
}

struct StatusIndicatorView: View {
    let status: VPNManager.VPNStatus
    let isConnecting: Bool

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 16, height: 16)
                            .shadow(color: statusColor, radius: 8)
                            .scaleEffect(isConnecting ? 1.2 : 1.0)
                            .animation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true), value: isConnecting)

                        if isConnecting {
                            Circle()
                                .stroke(statusColor, lineWidth: 2)
                                .frame(width: 24, height: 24)
                                .opacity(0.5)
                        }
                    }

                    Text(status.displayName)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Capsule())
                }
                .padding(.bottom, 40)
            }
        }
    }

    private var statusColor: Color {
        switch status {
        case .connected: return Color(hex: "00FF88")
        case .connecting: return Color(hex: "00FFFF")
        case .disconnecting: return Color(hex: "FFAA00")
        case .error: return Color(hex: "FF0066")
        case .disconnected: return Color(hex: "666666")
        }
    }
}

struct DataFlowView: View {
    let animationPhase: CGFloat
    let uploadSpeed: Int64
    let downloadSpeed: Int64

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 40) {
                // Upload flow
                DataFlowColumn(
                    label: "UP",
                    speed: uploadSpeed,
                    color: Color(hex: "00FFFF"),
                    direction: .up,
                    animationPhase: animationPhase
                )

                // Download flow
                DataFlowColumn(
                    label: "DOWN",
                    speed: downloadSpeed,
                    color: Color(hex: "FF00FF"),
                    direction: .down,
                    animationPhase: animationPhase
                )
            }
            .padding(.bottom, 100)
        }
    }
}

enum FlowDirection {
    case up, down
}

struct DataFlowColumn: View {
    let label: String
    let speed: Int64
    let color: Color
    let direction: FlowDirection
    let animationPhase: CGFloat

    var body: some View {
        VStack(spacing: 8) {
            Text(label)
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(color)

            ZStack {
                // Track
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 8, height: 80)

                // Flow particles
                ForEach(0..<5) { index in
                    let offset = (animationPhase * 100 + CGFloat(index) * 20).truncatingRemainder(dividingBy: 100) - 50
                    let y = direction == .up ? -offset : offset

                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                        .offset(y: y)
                        .opacity(1.0 - abs(offset) / 50)
                }
            }
            .frame(height: 80)

            Text(formatSpeed(speed))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private func formatSpeed(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB]
        return "\(formatter.string(fromByteCount: bytes))/s"
    }
}

struct ReactorViewModel: ObservableObject {
    @Published var status: VPNManager.VPNStatus = .disconnected
    @Published var isConnected: Bool = false
    @Published var isConnecting: Bool = false
    @Published var uploadSpeed: Int64 = 0
    @Published var downloadSpeed: Int64 = 0

    init() {
        // Observe VPNManager
        VPNManager.shared.statusPublisher
            .sink { [weak self] status in
                self?.status = status
                self?.isConnected = status == .connected
                self?.isConnecting = status == .connecting
            }
            .store(in: &cancellables)

        // Observe statistics
        Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                if let stats = VPNManager.shared.statistics {
                    self?.uploadSpeed = stats.bytesSent > 0 ? stats.bytesSent / max(1, Int64(stats.duration)) : 0
                    self?.downloadSpeed = stats.bytesReceived > 0 ? stats.bytesReceived / max(1, Int64(stats.duration)) : 0
                }
            }
            .store(in: &cancellables)
    }

    private var cancellables = Set<AnyCancellable>()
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