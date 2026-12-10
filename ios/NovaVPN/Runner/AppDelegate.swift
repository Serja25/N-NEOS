import UIKit
import Flutter
import NetworkExtension
import os.log

private let logger = OSLog(subsystem: "com.novavpn.NovaVPN.Runner", category: "AppDelegate")

@main
@objc class AppDelegate: FlutterAppDelegate {
    private var vpnMethodChannel: VPNMethodChannel?
    private var liveActivityManager: VPNLiveActivityManager?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        os_log("Application launching", log: logger, type: .info)

        // Initialize VPN Live Activity manager (iOS 16.1+)
        if #available(iOS 16.1, *) {
            liveActivityManager = VPNLiveActivityManager.shared
        }

        // Setup VPN manager
        _ = VPNManager.shared

        // Register Flutter plugins
        GeneratedPluginRegistrant.register(with: self)

        // Setup Method Channel for Flutter communication
        if let controller = window?.rootViewController as? FlutterViewController {
            vpnMethodChannel = VPNMethodChannel(messenger: controller.binaryMessenger)
        }

        // Request VPN permission on first launch
        requestVPNAuthorizationIfNeeded()

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    override func applicationDidBecomeActive(_ application: UIApplication) {
        super.applicationDidBecomeActive(application)

        // Refresh VPN status when app becomes active
        VPNManager.shared.loadVPNConfiguration()
    }

    override func applicationWillResignActive(_ application: UIApplication) {
        super.applicationWillResignActive(application)

        // Save any pending state
    }

    override func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        os_log("Background URL session: %{public}@", log: logger, type: .info, identifier)
        completionHandler()
    }

    override func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        os_log("Registered for remote notifications: %{public}@", log: logger, type: .info, tokenString)

        // Send token to Flutter
        vpnMethodChannel?.channel.invokeMethod("pushTokenRegistered", arguments: tokenString)
    }

    override func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        os_log("Failed to register for remote notifications: %{public}@", log: logger, type: .error, error.localizedDescription)
    }

    private func requestVPNAuthorizationIfNeeded() {
        let vpnManager = NEVPNManager.shared()
        vpnManager.loadFromPreferences { error in
            if let error = error {
                os_log("Failed to load VPN preferences: %{public}@", log: logger, type: .error, error.localizedDescription)
            }
        }
    }

    // Handle URL schemes (for deep links, OAuth callbacks, etc.)
    override func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        os_log("Open URL: %{public}@", log: logger, type: .info, url.absoluteString)

        // Handle SBP payment callbacks, OAuth, etc.
        if url.scheme == "novavpn" {
            vpnMethodChannel?.channel.invokeMethod("handleDeepLink", arguments: url.absoluteString)
            return true
        }

        return super.application(app, open: url, options: options)
    }

    // Handle Universal Links
    override func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
           let url = userActivity.webpageURL {
            os_log("Continue user activity: %{public}@", log: logger, type: .info, url.absoluteString)
            vpnMethodChannel?.channel.invokeMethod("handleUniversalLink", arguments: url.absoluteString)
            return true
        }
        return false
    }
}