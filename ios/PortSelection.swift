// Embedded in the packet tunnel by prepare_tunnel.py. No dependency on Runner.
struct PortSelection {
  static func alternate(_ address: String) -> String? {
    switch address {
    case "150.251.143.107:51820": return "150.251.143.107:28761"
    case "150.251.143.107:28761": return "150.251.143.107:51820"
    default: return nil
    }
  }

  private var initialAttempt: Double?
  private var received: UInt64 = 0
  private var sent: UInt64 = 0
  private var waitingSince: Double?
  private var lastSend: Double?
  private var delay: Double
  private(set) var hasReply = false
  init(retries: Int = 0) { delay = [10.0, 12, 24, 48][min(max(retries,0),3)] }

  // Keep only counters. The runtime response also contains private keys.
  mutating func shouldSwitch(_ runtime: String?, at now: Double) -> Bool {
    hasReply = false
    guard let runtime = runtime else {
      initialAttempt = nil
      waitingSince = nil
      return false
    }
    let lines = runtime.split(separator: "\n")
    func number(_ prefix: String) -> UInt64? {
      guard let line = lines.first(where: { $0.hasPrefix(prefix) }) else { return nil }
      return UInt64(line.dropFirst(prefix.count))
    }
    guard let rx = number("rx_bytes="), let tx = number("tx_bytes=") else { return false }
    // A blocked initiation may not increment transport byte counters.
    if rx == 0 && number("last_handshake_time_sec=") == 0 && (number("persistent_keepalive_interval=") ?? 0) > 0 {
      if initialAttempt == nil { initialAttempt = now }
      if let start = initialAttempt, now - start >= delay {
        initialAttempt = nil
        waitingSince = nil
        delay = min(delay * 2, 120)
        return true
      }
      return false
    }
    initialAttempt = nil
    defer { received = rx; sent = tx }
    if rx != received || tx < sent {
      waitingSince = nil
      hasReply = rx > received
      delay = 10
      return false
    }
    // Never switch solely because a healthy phone has been idle.
    if tx > sent {
      if waitingSince == nil || now - (lastSend ?? now) > 35 { waitingSince = now }
      lastSend = now
    }
    guard let start = waitingSince, let last = lastSend,
          now - start >= delay, now - last <= 8, last > start else { return false }
    waitingSince = nil
    delay = min(delay * 2, 120)
    return true
  }
}
