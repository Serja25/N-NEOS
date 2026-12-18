import Flutter
import UIKit
import NetworkExtension
import Security

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let didLaunch = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if #available(iOS 16.2, *) {
      Task { @MainActor in NeosLiveActivityController.shared.start() }
    }
    return didLaunch
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if #available(iOS 16.2, *),
       let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NeosLiveActivity") {
      FlutterMethodChannel(name: "neos/live_activity", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          Task { @MainActor in
            let controller = NeosLiveActivityController.shared
            switch call.method {
            case "getEnabled":
              result(controller.isEnabled)
            case "setEnabled":
              guard let enabled = call.arguments as? Bool else {
                result(FlutterError(code: "invalid_argument", message: nil, details: nil))
                return
              }
              controller.setEnabled(enabled)
              result(controller.isEnabled)
            case "beginManualDisconnect":
              controller.beginManualDisconnect()
              result(true)
            case "finishManualDisconnect":
              await controller.finishManualDisconnect(stopped: call.arguments as? Bool ?? false)
              result(true)
            default:
              result(FlutterMethodNotImplemented)
            }
          }
        }
    }
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NeosReset") else { return }
    FlutterMethodChannel(name: "neos/reset", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "clear" else { result(FlutterMethodNotImplemented); return }
        guard let folder = Bundle.main.builtInPlugInsURL,
              let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { result(FlutterError(code: "extension", message: nil, details: nil)); return }
        let ids = urls.compactMap { url -> String? in
          guard let bundle = Bundle(url: url),
                let info = bundle.infoDictionary?["NSExtension"] as? [String: Any],
                info["NSExtensionPointIdentifier"] as? String == "com.apple.networkextension.packet-tunnel"
          else { return nil }
          return bundle.bundleIdentifier
        }
        guard !ids.isEmpty else { result(FlutterError(code: "extension", message: nil, details: nil)); return }
        NETunnelProviderManager.loadAllFromPreferences { managers, error in
          var remaining = (managers ?? []).filter {
            guard let proto = $0.protocolConfiguration as? NETunnelProviderProtocol,
                  let id = proto.providerBundleIdentifier else { return false }
            return ids.contains(id)
          }
          func removeNext(_ failure: Error?) {
            if let failure = failure {
              result(FlutterError(code: "remove", message: failure.localizedDescription, details: nil))
              return
            }
            if let manager = remaining.popLast() {
              manager.connection.stopVPNTunnel()
              manager.removeFromPreferences(completionHandler: removeNext)
              return
            }
            let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                        kSecAttrService as String: "flutter_wireguard_tunnel"]
            let status = SecItemDelete(query as CFDictionary)
            if status == errSecSuccess || status == errSecItemNotFound { result(true) }
            else { result(FlutterError(code: "keychain", message: nil, details: nil)) }
          }
          removeNext(error)
        }
      }
  }
}
