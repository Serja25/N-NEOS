import UIKit
import SwiftUI
import Flutter

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    var flutterViewController: FlutterViewController?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        window = UIWindow(windowScene: windowScene)

        // Create Flutter view controller
        let flutterViewController = FlutterViewController(
            project: FlutterDartProject(),
            nibName: nil,
            bundle: nil
        )
        self.flutterViewController = flutterViewController

        // Create SwiftUI hosting controller for overlay views
        let hostingController = UIHostingController(rootView: NovaVPNOverlayView())
        hostingController.view.backgroundColor = .clear

        // Add Flutter as root, SwiftUI as overlay
        window?.rootViewController = flutterViewController
        window?.makeKeyAndVisible()

        // Add SwiftUI overlay after window is visible
        DispatchQueue.main.async {
            self.addSwiftUIOverlay(hostingController: hostingController)
        }
    }

    private func addSwiftUIOverlay(hostingController: UIHostingController<NovaVPNOverlayView>) {
        guard let window = window else { return }

        // Add as child view controller for overlay
        window.rootViewController?.addChild(hostingController)
        window.addSubview(hostingController.view)
        hostingController.view.frame = window.bounds
        hostingController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hostingController.didMove(toParent: window.rootViewController)
    }

    func sceneDidDisconnect(_ scene: UIScene) {}

    func sceneDidBecomeActive(_ scene: UIScene) {
        VPNManager.shared.loadVPNConfiguration()
    }

    func sceneWillResignActive(_ scene: UIScene) {}

    func sceneWillEnterForeground(_ scene: UIScene) {}

    func sceneDidEnterBackground(_ scene: UIScene) {}
}

struct NovaVPNOverlayView: View {
    @StateObject private var vpnManager = VPNManager.shared
    @State private var showReactor = true
    @State private var showServerMap = false

    var body: some View {
        ZStack {
            // This view is rendered as an overlay on top of Flutter
            // The actual UI is handled by Flutter, but we can show
            // native iOS components like Live Activity permission prompts

            if vpnManager.status == .connected && !vpnManager.isLiveActivityAuthorized {
                LiveActivityPermissionPrompt()
            }
        }
        .allowsHitTesting(false) // Let touches pass through to Flutter
    }
}

struct LiveActivityPermissionPrompt: View {
    @State private var showPrompt = false

    var body: some View {
        VStack {
            Spacer()

            if showPrompt {
                VStack(spacing: 16) {
                    Image(systemName: "iphone.dynamic.island")
                        .font(.system(size: 50))
                        .foregroundStyle(Color(hex: "00FFFF"))

                    Text("Dynamic Island")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)

                    Text("Показывать статус VPN в Dynamic Island и на экране блокировки?")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    HStack(spacing: 16) {
                        Button("Не сейчас") {
                            withAnimation { showPrompt = false }
                        }
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.1))
                        .clipShape(Capsule())

                        Button("Включить") {
                            Task {
                                await VPNLiveActivityManager.shared.startActivity()
                                withAnimation { showPrompt = false }
                            }
                        }
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "00FFFF"), Color(hex: "0088FF")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(Capsule())
                    }
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(hex: "0A0A12"))
                        .stroke(Color(hex: "00FFFF").opacity(0.3), lineWidth: 1)
                        .shadow(color: Color(hex: "00FFFF").opacity(0.2), radius: 20)
                )
                .padding(.horizontal, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation(.spring()) { showPrompt = true }
            }
        }
    }
}

extension VPNManager {
    var isLiveActivityAuthorized: Bool {
        // Check if user has authorized Live Activities
        if #available(iOS 16.1, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
        }
        return false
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