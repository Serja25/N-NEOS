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
    text = text.replace('    if let preshared = args["presharedKey"]', """    if args["directRU"] as? Bool == true { options["directRU"] = NSNumber(value: true) }
    if let awg = args["neosAwg"] as? [String: Any], let mode = args["neosMode"] as? String {
      options["neosAwg"] = awg as NSDictionary
      options["neosMode"] = mode as NSString
    }
    if let preshared = args["presharedKey"]""")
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
    text = text.replace("  private func stop(", """  private func down(_ result: @escaping FlutterResult, preserve: Bool = false) {
    requestID += 1
    let token = requestID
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
        if preserve { result(true); return }
        let proto = manager.protocolConfiguration as? NETunnelProviderProtocol
        let hasID = proto?.providerConfiguration?["neosResumeID"] != nil
        guard manager.isEnabled || manager.isOnDemandEnabled || hasID else { result(true); return }
        if let proto = proto, hasID {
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
    # Keep startup timing passive.
    text = text.replace("  private var requestID = 0", """  private var startTiming = [String: Int]()
  private var requestID = 0""")
    text = text.replace('    case "state":', """    case "neosStartTiming":
      result(startTiming)
    case "state":""", 1)
    text = text.replace("    let token = requestID", """    let nativeUp = DispatchTime.now().uptimeNanoseconds
    startTiming = ["received": Int(Date().timeIntervalSince1970 * 1000)]
    let token = requestID""", 1)
    text = text.replace("            try manager.connection.startVPNTunnel(options: options)", """            let begin = DispatchTime.now().uptimeNanoseconds
            self.startTiming["before"] = Int((begin - nativeUp) / 1_000_000)
            defer {
              self.startTiming["call"] = Int((DispatchTime.now().uptimeNanoseconds - begin) / 1_000_000)
            }
            try manager.connection.startVPNTunnel(options: options)""")
    # Reuse the status manager. No messages during VPN startup or shutdown.
    text = text.replace('    case "state":', """    case "neosPause":
      down(result, preserve: true)
    case "neosState":
      loadManager { manager, _ in
        guard let session = manager?.connection as? NETunnelProviderSession else {
          result("down")
          return
        }
        switch session.status {
        case .connected:
          if let fixed = self.fixedMode, self.startedSession === session {
            result("up:" + fixed)
            return
          }
          var completed = false
          let finish: (String) -> Void = { state in
            guard !completed else { return }
            completed = true
            result(state)
          }
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { finish("up") }
          self.readQueue.async {
            do {
              try session.sendProviderMessage(Data([20])) { response in
                let state = response == Data([1]) ? "up:wg" : response == Data([2]) ? "up:awg" : "up"
                DispatchQueue.main.async { finish(state) }
              }
            } catch {
              DispatchQueue.main.async { finish("up") }
            }
          }
        case .connecting, .reasserting: result("connecting")
        default: result("down")
        }
      }
    case "state":""", 1)
    text = text.replace("  private var requestID = 0", """  private let readQueue = DispatchQueue(label: "neos.read-protocol")
  private weak var startedSession: NEVPNConnection?
  private var fixedMode: String?
  private var requestID = 0""", 1)
    text = text.replace("            try manager.connection.startVPNTunnel(options: options)", """            try manager.connection.startVPNTunnel(options: options)
            self.startedSession = manager.connection
            let requested = options["neosMode"] as? String ?? "wg"
            self.fixedMode = requested == "auto" ? nil : requested""", 1)
    return text.replace("    proto.serverAddress = name",
                        '    proto.serverAddress = name\n    proto.disconnectOnSleep = false\n    proto.providerConfiguration = ["neosResumeID": UUID().uuidString]')


def patch_provider(text):
    # iOS suspends Runner normally. Only NetworkExtension owns the tunnel.
    text = remove_region(text, "  /// The app pings", "  private let log")
    text = remove_region(text, "  private let watchdogQueue", "  private lazy var adapter")
    resume = (ROOT / "ios/ControlCenter.swift.inc").read_text(encoding="utf-8")
    text = text.replace("import Foundation", "import Foundation\nimport Security", 1)
    text = text.replace("  open override func startTunnel(", resume + "\n  open override func startTunnel(", 1)
    text = text.replace("    guard let config = Self.configuration(from: options) else {", """    let fromApp = options?["privateKey"] != nil
    let options = fromApp ? options : restoredTunnel()
    guard let config = Self.configuration(from: options) else {""", 1)
    monitor = (ROOT / "ios/PortMonitor.swift.inc").read_text(encoding="utf-8")
    selector = (ROOT / "ios/PortSelection.swift").read_text(encoding="utf-8")
    text = text.replace("        self?.startWatchdog()", """        if fromApp, let saved = options { self?.rememberTunnel(saved) }
        self?.portQueue.async { [weak self] in self?.activeKind = mode == "awg" ? 2 : 1 }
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
      iface.neosDirectRU = config.interface.neosDirectRU
      candidate = TunnelConfiguration(name: "AmneziaWG", interface: iface, peers: parsed.peers)
    }
    let alternate = candidate
    let initial = mode == "awg" ? (alternate ?? config) : config
    adapter.start(tunnelConfiguration: initial)""")
    text = remove_region(text, "    watchdogQueue.sync {", "    adapter.stop {")
    text = text.replace("    adapter.stop {", "    stopPortSelection()\n    adapter.stop {")
    text = remove_region(text, "  open override func handleAppMessage(", "  private static func configuration(")
    text = text.replace("  private lazy var adapter", monitor + "\n  private lazy var adapter")
    text = text.replace("  private static func configuration(", """  open override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)? = nil) {
    guard messageData == Data([20]) else { completionHandler?(nil); return }
    portQueue.async {
      completionHandler?(Data([self.activeKind]))
    }
  }

  private static func configuration(""", 1)
    text = text.replace("    interface.addresses = addresses",
                        '    interface.neosDirectRU = options["directRU"] as? Bool == true\n    interface.addresses = addresses')
    return text + "\n" + selector


def check_sources(host, provider):
    forbidden = ("watchdog", "appSilenceLimit", "cancelTunnelWithError", "heartbeat",
                 "tunnelWanted", "upRequested", "cleanedUpAtLaunch", "restartIfDropped",
                 "willTerminateNotification", "didBecomeActiveNotification")
    if any(value in host + provider.replace("self.cancelTunnelWithError(reason)", "") for value in forbidden):
        raise SystemExit("VPN is still coupled to the application lifecycle.")
    if 'options["directRU"]' not in host or 'interface.neosDirectRU = options' not in provider:
        raise SystemExit("Missing direct routing preference")
    if not all(value in host for value in (
        'options["neosAwg"]', "manager.isEnabled = false", "manager.isOnDemandEnabled = false",
        "let token = requestID", "guard self.requestID == token, manager.isEnabled",
        'case "neosPause":', 'if preserve { result(true); return }', 'proto.providerConfiguration = nil',
        'proto.providerConfiguration = ["neosResumeID": UUID().uuidString]',
        "proto.disconnectOnSleep = false", 'case "down":', "self.stop(manager.connection)",
        "connection.stopVPNTunnel()", "connection.startVPNTunnel(options: options)",
    )) or not all(value in provider for value in (
        "import Security", "fromApp ? options : restoredTunnel()", "self?.rememberTunnel(saved)",
        "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly", "self?.monitorPorts(config,", "stopPortSelection()\n    adapter.stop", "struct PortSelection", "iface.neosParameters = fields",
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
    import ipaddress
    nets = (root / "assets/routing/ru-routes.txt").read_text(encoding="ascii").splitlines()
    if not 8500 < len(nets) < 16000 or not all(ipaddress.ip_network(n).is_global for n in nets):
        raise SystemExit("Invalid RU route snapshot")
    literal = "\\n".join(nets)
    routes = r"""
        if tunnelConfiguration.interface.neosDirectRU {
            var direct4 = [NEIPv4Route]()
            var direct6 = [NEIPv6Route]()
            for token in "__RULES__".split(separator: "\n") {
                guard let range = IPAddressRange(from: String(token)) else { continue }
                if range.address is IPv4Address {
                    direct4.append(NEIPv4Route(destinationAddress: "\(range.address)", subnetMask: "\(range.subnetMask())"))
                } else {
                    direct6.append(NEIPv6Route(destinationAddress: "\(range.address)", networkPrefixLength: NSNumber(value: range.networkPrefixLength)))
                }
            }
            ipv4Settings.excludedRoutes = direct4
            ipv6Settings.excludedRoutes = direct6
            networkSettings.ipv4Settings = ipv4Settings
        }
        networkSettings.ipv6Settings = ipv6Settings""".replace("__RULES__", literal)
    replacements = [
        ("PacketTunnelSettingsGenerator.swift", "        networkSettings.ipv6Settings = ipv6Settings", routes),
        ("InterfaceConfiguration.swift", "    public var privateKey: PrivateKey",
         "    public var neosDirectRU = false\n    public var neosParameters: [String: String] = [:]\n    public var privateKey: PrivateKey"),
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
