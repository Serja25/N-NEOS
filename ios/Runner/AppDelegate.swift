import Flutter
import UIKit
import NetworkExtension
import Security
import CryptoKit
import UserNotifications

private func shareIPA(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
  guard call.method == "shareIPA",
        let args = call.arguments as? [String: String],
        let path = args["path"], let expected = args["sha256"],
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
  else { result(FlutterMethodNotImplemented); return }
  let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
  let allowed = cache.resolvingSymlinksInPath().appendingPathComponent("neos-update/NEOS.ipa")
  guard file.path == allowed.path else {
    result(FlutterError(code: "path", message: nil, details: nil)); return
  }
  DispatchQueue.global(qos: .userInitiated).async {
    let digest = (try? Data(contentsOf: file, options: .mappedIfSafe)).map { data in
      SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    DispatchQueue.main.async {
      guard digest == expected, UIApplication.shared.applicationState == .active,
            let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .first(where: { $0.activationState == .foregroundActive }),
            var presenter = scene.keyWindow?.rootViewController else {
        result(FlutterError(code: "verify", message: nil, details: nil)); return
      }
      while let next = presenter.presentedViewController { presenter = next }
      let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
      sheet.popoverPresentationController?.sourceView = presenter.view
      sheet.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY, width: 1, height: 1)
      sheet.completionWithItemsHandler = { _, done, _, _ in result(done) }
      presenter.present(sheet, animated: true)
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NeosReset") else { return }
    FlutterMethodChannel(name: "neos/updates", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in shareIPA(call, result: result) }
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
