"""Build the iOS WireGuard plugin with a tunnel lifetime independent of Flutter.

Run from the app after flutter pub get. Only a private project copy is edited.
The pub cache and the extension's WireGuard implementation are never modified.
"""
import hashlib
import json
import shutil
import subprocess
from pathlib import Path
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname


ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "flutter_wireguard_tunnel"
LOCAL = Path(".neos-ios") / PACKAGE
OVERRIDE = f"dependency_overrides:\n  {PACKAGE}:\n    path: {LOCAL.as_posix()}\n"
HOST = Path("ios/flutter_wireguard_tunnel/Sources/flutter_wireguard_tunnel/FlutterWireguardTunnelPlugin.swift")
PROVIDER = Path("ios/WireGuardTunnelKit/Sources/WireGuardTunnelKit/WireGuardTunnelProvider.swift")
# SHA-256 of the unmodified Swift sources in flutter_wireguard_tunnel 0.1.3.
ORIGINAL = {
    HOST: "57d19adf3c2acc05fd0a4c23e92bbdeca0c71e6da4a56f6feb762b80bf170cfa",
    PROVIDER: "b7664f6d4d6d5d66db42c6b5fd80fde32fbb53395bd2bfb3b24cb4d65f6ac214",
}


def resolved_plugin(root):
    config = root / ".dart_tool/package_config.json"
    packages = json.loads(config.read_text(encoding="utf-8"))["packages"]
    item = next((p for p in packages if p["name"] == PACKAGE), None)
    if not item:
        raise SystemExit("Run flutter pub get before preparing the iOS tunnel.")
    uri = urlsplit(urljoin(config.as_uri(), item["rootUri"]))
    if uri.scheme != "file" or uri.netloc:
        raise SystemExit("Expected a local Flutter plugin directory.")
    return Path(url2pathname(uri.path)).resolve()


def remove_region(text, start, end):
    first = text.index(start)
    return text[:first] + text[text.index(end, first):]


def patch_host(text):
    # Keep explicit down, profile replacement and failed-start cleanup. Do not
    # retain private start options in Runner or restart after a Settings stop.
    text = remove_region(text, "  /// Once per process", "  /// The app's packet tunnel")
    text = remove_region(text, "  private var terminateObserver:", "  public static func register(")
    text = remove_region(text, "  override init()", "  public func handle(")
    text = remove_region(text, "  /// Pings the extension", "  private func stop(")
    text = text.replace("    Self.upRequested = true\n", "")
    text = text.replace("    Self.upRequested = false\n", "")
    text = text.replace("              self.tunnelWanted(manager, options)\n", "")
    text = text.replace("    tunnelWanted(nil, nil)\n", "")
    text = text.replace('    if let preshared = args["presharedKey"]', """    if let awg = args["neosAwg"] as? [String: Any], let mode = args["neosMode"] as? String {
      options["neosAwg"] = awg as NSDictionary
      options["neosMode"] = mode as NSString
    }
    if let preshared = args["presharedKey"]""")
    text = text.replace('    case "state":', """    case "neosActiveProtocol":
      loadManager { manager, _ in
        guard let session = manager?.connection as? NETunnelProviderSession,
              session.status == .connected else { result(nil); return }
        do {
          try session.sendProviderMessage(Data("neos.active-protocol".utf8)) { response in
            let active = response.flatMap { String(data: $0, encoding: .utf8) }
            DispatchQueue.main.async { result(active) }
          }
        } catch { result(nil) }
      }
    case "state":""", 1)
    # Only an explicit up may enable our profile. A late start must never
    # reclaim the VPN after down or a switch in iOS Settings.
    text = text.replace("  private func up(", "  private var requestID = 0\n\n  private func up(")
    text = text.replace("    loadManager { [weak self] manager, error in", """    requestID += 1
    let token = requestID
    loadManager { [weak self] manager, error in
      guard self?.requestID == token else { result(false); return }""")
    text = text.replace("    manager.isEnabled = true", """    manager.onDemandRules = nil
    manager.isOnDemandEnabled = false
    manager.isEnabled = true""")
    text = text.replace("        self.stop(manager.connection) {", """        guard self.requestID == token else { result(false); return }
        self.stop(manager.connection) {
          guard self.requestID == token, manager.isEnabled,
                manager.connection.status == .disconnected else {
            result(false)
            return
          }""")
    text = text.replace("            if reached {", """            guard self.requestID == token else { result(false); return }
            if reached {""")
    text = remove_region(text, "  private func down(", "  private func stop(")
    text = text.replace("  private func stop(", """  private let startQueue = DispatchQueue(label: "neos.vpn.start", qos: .userInitiated)

  private func down(_ result: @escaping FlutterResult) {
    requestID += 1
    let token = requestID
    // Order cancellation after a start already queued for this profile.
    startQueue.async {
      DispatchQueue.main.async {
        guard self.requestID == token else { result(true); return }
        self.finishDown(token, result)
      }
    }
  }

  private func finishDown(_ token: Int, _ result: @escaping FlutterResult) {
    loadManager { [weak self] manager, error in
      if let error = error { result(FlutterError(code: "load", message: error.localizedDescription, details: nil)); return }
      guard let self = self, let manager = manager, self.requestID == token else {
        result(true)
        return
      }
      self.stop(manager.connection) {
        guard self.requestID == token else { result(true); return }
        guard manager.connection.status == .disconnected || manager.connection.status == .invalid else {
          result(FlutterError(code: "stop_timeout", message: "VPN stop timed out", details: nil))
          return
        }
        let proto = manager.protocolConfiguration as? NETunnelProviderProtocol
        let hasResumeID = proto?.providerConfiguration?["neosResumeID"] != nil
        guard manager.isEnabled || manager.isOnDemandEnabled || hasResumeID else { result(true); return }
        if let proto = proto, hasResumeID {
          proto.providerConfiguration = nil
          manager.protocolConfiguration = proto
        }
        manager.isOnDemandEnabled = false
        manager.onDemandRules = nil
        manager.isEnabled = false
        manager.saveToPreferences { error in
          if let error = error { self.fail(result, error); return }
          result(true)
        }
      }
    }
  }

  private func stop(""")
    # Local diagnostic only: timestamps/durations, never tunnel arguments.
    text = text.replace("  private var requestID = 0", """  private var startTiming = [String: Int]()
  private var requestID = 0""")
    text = text.replace('    case "neosActiveProtocol":', """    case "neosStartTiming":
      result(startTiming)
    case "neosActiveProtocol":""")
    text = text.replace("    let token = requestID", """    let nativeUp = DispatchTime.now().uptimeNanoseconds
    startTiming = ["received": Int(Date().timeIntervalSince1970 * 1000)]
    let token = requestID""", 1)
    text = text.replace("            try manager.connection.startVPNTunnel(options: options)", """            let begin = DispatchTime.now().uptimeNanoseconds
            defer {
              let elapsed = DispatchTime.now().uptimeNanoseconds - begin
              DispatchQueue.main.async {
                guard self.requestID == token else { return }
                self.startTiming["before"] = Int((begin - nativeUp) / 1_000_000)
                self.startTiming["call"] = Int(elapsed / 1_000_000)
              }
            }
            try manager.connection.startVPNTunnel(options: options)""")
    # Polling should not create fresh NEVPNConnection objects every two seconds.
    # Leave explicit prepare/up/down on their existing fresh-manager path.
    text = text.replace("  private var requestID = 0", """  private var requestID = 0
  private var readManager: NETunnelProviderManager?
  private var readManagerLoaded = false
  private var readManagerLoading = false
  private var readGeneration = 0
  private var readConfigObserver: NSObjectProtocol?

  deinit {
    if let observer = readConfigObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  private func invalidateStatusManager() {
    readGeneration += 1
    readManagerLoaded = false
    readManager = nil
  }

  private func withStatusManager(
    _ result: @escaping FlutterResult,
    _ body: @escaping (NETunnelProviderManager?) -> Void
  ) {
    // Method calls arrive on Flutter's platform thread. The observer and
    // loadManager completion also run on main.
    if readConfigObserver == nil {
      readConfigObserver = NotificationCenter.default.addObserver(
        forName: .NEVPNConfigurationChange, object: nil, queue: nil
      ) { [weak self] _ in
        DispatchQueue.main.async { [weak self] in self?.invalidateStatusManager() }
      }
    }
    if readManagerLoaded {
      body(readManager)
      return
    }
    guard !readManagerLoading else {
      result(FlutterError(code: "vpn_status_busy", message: nil, details: nil))
      return
    }
    readManagerLoading = true
    let generation = readGeneration
    loadManager { [weak self] manager, error in
      guard let self = self else { return }
      self.readManagerLoading = false
      guard generation == self.readGeneration, error == nil else {
        result(FlutterError(code: "vpn_status_unavailable", message: nil, details: nil))
        return
      }
      self.readManager = manager
      self.readManagerLoaded = true
      body(manager)
    }
  }""")
    # Explicit profile operations also clear the cache before returning;
    # do not rely on notification delivery order across callbacks.
    for method in ("prepare", "up", "down"):
        call = "up(call, result)" if method == "up" else f"{method}(result)"
        updated = call.replace("result)", """{ value in
        self.invalidateStatusManager()
        result(value)
      })""")
        marker = f'    case "{method}":\n      {call}'
        assert text.count(marker) == 1
        text = text.replace(marker, f'    case "{method}":\n      {updated}')
    text = text.replace('    case "neosActiveProtocol":\n      loadManager { manager, _ in',
                        '    case "neosActiveProtocol":\n      withStatusManager(result) { manager in')
    text = text.replace('    case "state":\n      loadManager { manager, _ in',
                        '    case "state":\n      withStatusManager(result) { manager in')
    # Keep transitional states visible to Flutter during system reconnects.
    text = text.replace('        result(manager?.connection.status == .connected ? "up" : "down")', '''        guard let connection = manager?.connection else { result("down"); return }
        switch connection.status {
        case .connected: result("up")
        case .connecting, .reasserting: result("connecting")
        default: result("down")
        }''')
    # Observe the same connection before asking iOS to start it.
    start_begin = "          do {\n            let begin = DispatchTime.now()"
    start_end = """          } catch {
            self.fail(result, error)
            return
          }
          self.wait(
            for: manager.connection, status: .connected, timeout: Self.startTimeout
          ) { reached in"""
    assert text.count(start_begin) == text.count(start_end) == 1
    text = text.replace(start_begin, """          self.observeStart(manager.connection, start: {
            let begin = DispatchTime.now()""")
    text = text.replace(start_end, """          }) { issue in""")
    text = text.replace("            if reached {", "            if issue == nil {", 1)
    text = text.replace("""              manager.connection.stopVPNTunnel()
              self.fail(result, TunnelError.didNotConnect)""", """              if manager.connection.status != .disconnected && manager.connection.status != .invalid {
                manager.connection.stopVPNTunnel()
              }
              result(issue)""", 1)
    text = text.replace("  private func stop(", """  private func observeStart(
    _ connection: NEVPNConnection,
    start: @escaping () throws -> Void,
    done: @escaping (FlutterError?) -> Void
  ) {
    var observer: NSObjectProtocol?
    var timer: DispatchWorkItem?
    var finished = false
    var startedTransition = false
    func finish(_ issue: FlutterError?) {
      guard !finished else { return }
      finished = true
      timer?.cancel()
      timer = nil
      if let token = observer { NotificationCenter.default.removeObserver(token) }
      observer = nil
      done(issue)
    }
    func inspect(_ status: NEVPNStatus) {
      guard !finished else { return }
      switch status {
      case .connected:
        finish(nil)
      case .connecting, .reasserting, .disconnecting:
        startedTransition = true
      case .invalid:
        finish(FlutterError(code: "vpn_start_invalid", message: "iOS marked the VPN configuration invalid.", details: nil))
      case .disconnected:
        if startedTransition {
          finish(FlutterError(code: "vpn_start_disconnected", message: "iOS stopped the VPN while it was connecting.", details: nil))
        }
      @unknown default:
        break
      }
    }
    observer = NotificationCenter.default.addObserver(
      forName: .NEVPNStatusDidChange, object: connection, queue: nil
    ) { _ in
      DispatchQueue.main.async { inspect(connection.status) }
    }
    let deadline = DispatchWorkItem {
      if connection.status == .connected || connection.status == .invalid {
        inspect(connection.status)
      } else {
        finish(FlutterError(code: "vpn_start_timeout", message: "VPN did not connect within 20 seconds.", details: nil))
      }
    }
    timer = deadline
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.startTimeout, execute: deadline)
    // startVPNTunnel performs synchronous IPC. Keep Flutter's platform
    // thread available for rendering and cancellation during the call.
    startQueue.async {
      do {
        try start()
        DispatchQueue.main.async { inspect(connection.status) }
      } catch {
        let code = (error as NSError).code
        DispatchQueue.main.async {
          finish(FlutterError(code: "vpn_start_rejected", message: "iOS rejected the VPN start request (code \\(code)).", details: nil))
        }
      }
    }
  }

  private func stop(""", 1)
    text = text.replace("object: connection, queue: .main\n    ) { _ in check() }",
                        "object: connection, queue: nil\n    ) { _ in DispatchQueue.main.async { check() } }")
    return text.replace("    proto.serverAddress = name",
                        '    proto.serverAddress = name\n    proto.disconnectOnSleep = false\n    proto.providerConfiguration = ["neosResumeID": UUID().uuidString]')


def patch_provider(text):
    resume = (ROOT / "ios/ControlCenter.swift.inc").read_text(encoding="utf-8")
    text = remove_region(text, "/// Everything comes in", "open class WireGuardTunnelProvider")
    text = text.replace("import Foundation", "import Foundation\nimport Security", 1)
    text = text.replace("  open override func startTunnel(", resume + "\n  open override func startTunnel(")
    text = text.replace("    guard let config = Self.configuration(from: options) else {", """    let fromApp = options?["privateKey"] != nil
    let options = fromApp ? options : restoredTunnel()
    guard let config = Self.configuration(from: options) else {""")
    # iOS suspends Runner normally. Only NetworkExtension owns the tunnel.
    text = remove_region(text, "  /// The app pings", "  private let log")
    text = remove_region(text, "  private let watchdogQueue", "  private lazy var adapter")
    monitor = (ROOT / "ios/PortMonitor.swift.inc").read_text(encoding="utf-8")
    selector = (ROOT / "ios/PortSelection.swift").read_text(encoding="utf-8")
    text = text.replace("        self?.startWatchdog()", """        self?.recordActiveProtocol(mode == "awg" ? "awg" : "wg")
        if fromApp, let saved = options { self?.rememberTunnel(saved) }
        if mode != "awg" {
          self?.monitorPorts(config, address: address, awg: alternate)
        }""")
    text = text.replace("    adapter.start(tunnelConfiguration: config)", """    let address = options?["endpoint"] as? String ?? ""
    let mode = options?["neosMode"] as? String ?? "wg"
    var candidate: TunnelConfiguration?
    if mode == "auto" || mode == "awg" {
      guard let raw = options?["neosAwg"] as? [String: NSObject],
            let parsed = Self.configuration(from: raw),
            let fields = raw["parameters"] as? [String: String],
            fields["header_protection_key"] != nil else {
        completionHandler(TunnelError.badConfiguration)
        return
      }
      var iface = parsed.interface
      iface.neosParameters = fields
      candidate = TunnelConfiguration(name: "AmneziaWG", interface: iface, peers: parsed.peers)
    }
    let alternate = candidate
    let initial = mode == "awg" ? (alternate ?? config) : config
    adapter.start(tunnelConfiguration: initial)""")
    text = remove_region(text, "    watchdogQueue.sync {", "    adapter.stop {")
    text = text.replace("    adapter.stop {", "    stopPortSelection()\n    adapter.stop {")
    text = remove_region(text, "  open override func handleAppMessage(", "  private static func configuration(")
    text = text.replace("  private static func configuration(", """  open override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)? = nil) {
    guard messageData == Data("neos.active-protocol".utf8) else { completionHandler?(nil); return }
    portQueue.async {
      completionHandler?(self.activeProtocol.map { Data($0.utf8) })
    }
  }

  private static func configuration(""", 1)
    text = text.replace("  private lazy var adapter", monitor + "\n  private lazy var adapter")
    return text + "\n" + selector


def check_sources(host, provider):
    forbidden = ("watchdog", "appSilenceLimit", "cancelTunnelWithError", "heartbeat",
                 "tunnelWanted", "upRequested", "cleanedUpAtLaunch", "restartIfDropped",
                 "willTerminateNotification", "didBecomeActiveNotification")
    if any(value in host + provider.replace("self.cancelTunnelWithError(reason)", "") for value in forbidden):
        raise SystemExit("VPN is still coupled to the application lifecycle.")
    if not all(value in host for value in (
        'options["neosAwg"]', "manager.isEnabled = false", "manager.isOnDemandEnabled = false",
        "neosResumeID", "let token = requestID", "guard self.requestID == token, manager.isEnabled",
        'case "neosActiveProtocol":', "sendProviderMessage(",
        'case .connecting, .reasserting: result("connecting")',
        "proto.disconnectOnSleep = false", 'case "down":', "self.stop(manager.connection)",
        "connection.stopVPNTunnel()", "connection.startVPNTunnel(options: options)",
    )) or not all(value in provider for value in (
        "fromApp ? options : restoredTunnel()", "self?.rememberTunnel(saved)",
        "self?.monitorPorts(config,", "stopPortSelection()\n    adapter.stop", "struct PortSelection", "iface.neosParameters = fields",
        "adapter.start(", "adapter.stop {", "completionHandler(error)", "completionHandler()",
    )):
        raise SystemExit("Incomplete iOS tunnel implementation.")


def prepare(root):
    override = root / "pubspec_overrides.yaml"
    if override.is_symlink() or (override.exists() and override.read_text(encoding="utf-8") != OVERRIDE):
        raise SystemExit("Existing pubspec_overrides.yaml left unchanged. Resolve local overrides first.")
    source = resolved_plugin(root)
    target = root / LOCAL
    if target.resolve() != target or override.resolve() != override:
        raise SystemExit("Refusing to edit a linked build directory.")
    if source != target:
        edits = {}
        for file, transform in ((HOST, patch_host), (PROVIDER, patch_provider)):
            original = (source / file).read_text(encoding="utf-8")
            if hashlib.sha256(original.encode()).hexdigest() != ORIGINAL[file]:
                raise SystemExit(f"Unexpected {file.name}. Review plugin changes before building.")
            edits[file] = transform(original)
        check_sources(edits[HOST], edits[PROVIDER])
        # Copy only the platform and package files used by Flutter. Keep the
        # original MIT notices and the upstream setup_ios tool in this copy.
        target.mkdir(parents=True, exist_ok=True)
        for folder in ("lib", "ios", "android", "bin"):
            shutil.copytree(source / folder, target / folder, dirs_exist_ok=True)
        for name in ("pubspec.yaml", "LICENSE"):
            shutil.copyfile(source / name, target / name)
        for file, patched in edits.items():
            (target / file).write_text(patched, encoding="utf-8")
        override.write_text(OVERRIDE, encoding="utf-8")
    check_sources((target / HOST).read_text(encoding="utf-8"),
                  (target / PROVIDER).read_text(encoding="utf-8"))
    return target


def configure_engine(root):
    kit = root / "ios/WireGuardTunnelKit/Sources/WireGuardKit"
    replacements = [
        ("InterfaceConfiguration.swift", "    public var privateKey: PrivateKey",
         "    public var neosParameters: [String: String] = [:]\n    public var privateKey: PrivateKey"),
        ("PacketTunnelSettingsGenerator.swift", "        if let listenPort = tunnelConfiguration.interface.listenPort {",
         r"""        let parameters = tunnelConfiguration.interface.neosParameters
        for key in parameters.keys.sorted() {
            if let value = parameters[key] {
                wgSettings.append("\(key)=\(value)\n")
            }
        }
        if let listenPort = tunnelConfiguration.interface.listenPort {"""),
    ]
    for file, old, new in replacements:
        path = kit / file
        source = path.read_text(encoding="utf-8")
        if new not in source:
            if source.count(old) != 1:
                raise SystemExit("Unexpected WireGuardKit layout: " + file)
            path.write_text(source.replace(old, new), encoding="utf-8")


def main():
    target = prepare(ROOT)
    subprocess.run(["flutter", "pub", "get", "--offline"], cwd=ROOT, check=True)
    if resolved_plugin(ROOT) != target:
        raise SystemExit("Flutter did not select the local iOS plugin.")
    subprocess.run(["dart", "run", f"{PACKAGE}:setup_ios"], cwd=ROOT, check=True)
    if (ROOT / PROVIDER).read_bytes() != (target / PROVIDER).read_bytes():
        raise SystemExit("Xcode did not receive the prepared packet tunnel.")
    configure_engine(ROOT)
    subprocess.run(["bash", "ios/awg/build.sh"], cwd=ROOT, check=True)
    print("WireGuard is independent of Runner. Manual disconnect is enabled.")


if __name__ == "__main__":
    main()
