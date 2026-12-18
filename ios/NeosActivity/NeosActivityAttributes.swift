import Foundation

// Same order as motions in lib/core/appearance.dart.
enum NeosCometStyle: Int, Codable, Hashable, CaseIterable {
  case classic = 0
  case spiral = 1
  case waves = 2
  case orbits = 3

  init(portalMotion: Int) {
    self = Self(rawValue: min(Self.orbits.rawValue, max(Self.classic.rawValue, portalMotion)))
      ?? .classic
  }
}

enum NeosActivityTunnelStatus: String, Codable, Hashable, Sendable {
  case connecting
  case connected
  case lost
}

struct NeosActivityConnectionState: Codable, Hashable {
  private(set) var status: NeosActivityTunnelStatus
  let style: NeosCometStyle

  init(status: NeosActivityTunnelStatus = .connecting, style: NeosCometStyle = .classic) {
    self.status = status
    self.style = style
  }

  /// Repeated notifications and view refreshes must not replay a transition.
  mutating func observe(_ status: NeosActivityTunnelStatus) -> Bool {
    guard self.status != status else { return false }
    self.status = status
    return true
  }
}

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
struct NeosActivityAttributes: ActivityAttributes {
  typealias ContentState = NeosActivityConnectionState
}
#endif
