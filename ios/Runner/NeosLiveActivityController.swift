import ActivityKit
import NetworkExtension
import UIKit

@available(iOS 16.2, *)
@MainActor
final class NeosLiveActivityController {
  static let shared = NeosLiveActivityController()
  private let preference = "neos.liveActivityEnabled"
  private var observers: [NSObjectProtocol] = []
  // Retain our managers so their connection state can be observed.
  private var managers: [NETunnelProviderManager] = []
  private var revision = 0
  private var ending: Set<String> = []
  private var sessionWasActive = false
  private var manualStops = 0
  private var published: (id: String, state: NeosActivityConnectionState)?
  private var updating = false
  private var pendingUpdate: (activity: Activity<NeosActivityAttributes>,
                              content: ActivityContent<NeosActivityConnectionState>)?

  var isEnabled: Bool {
    UserDefaults.standard.object(forKey: preference) as? Bool ?? true
  }

  func setEnabled(_ enabled: Bool) {
    guard enabled != isEnabled else { return }
    UserDefaults.standard.set(enabled, forKey: preference)
    sessionWasActive = false
    refresh()
  }

  func beginManualDisconnect() {
    manualStops += 1
  }

  func finishManualDisconnect(stopped: Bool) async {
    if stopped {
      // Ignore loss transitions for a stop explicitly requested by NEOS.
      published = nil
      sessionWasActive = false
      await endActivities()
    }
    manualStops = max(0, manualStops - 1)
    refresh()
  }

  func start() {
    guard observers.isEmpty else { return }
    let names = [Notification.Name.NEVPNStatusDidChange, .NEVPNConfigurationChange,
                 UIApplication.didBecomeActiveNotification, UIScene.didActivateNotification]
    observers = names.map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        Task { @MainActor in self?.refresh() }
      }
    }
    refresh()
  }

  private func refresh() {
    revision += 1
    let token = revision
    if !isEnabled || !ActivityAuthorizationInfo().areActivitiesEnabled {
      Task { await endActivities() }
      return
    }

    NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
      Task { @MainActor in
        guard let self, self.revision == token, error == nil,
              let bundleID = Bundle.main.bundleIdentifier else { return }
        self.managers = (managers ?? []).filter {
          ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier ==
            bundleID + ".WireGuardTunnel"
        }
        let statuses = self.managers.map { $0.connection.status }
        let status: NeosActivityTunnelStatus
        if statuses.contains(.connected) {
          status = .connected
        } else if statuses.contains(.connecting) || statuses.contains(.reasserting) {
          status = .connecting
        } else {
          status = .lost
        }

        let running = Activity<NeosActivityAttributes>.activities.filter {
          !self.ending.contains($0.id) && $0.activityState != .dismissed && $0.activityState != .ended
        }
        if status == .lost, self.manualStops > 0 {
          self.sessionWasActive = false
          self.published = nil
          await self.endActivities()
          return
        }
        let expiry = Date().addingTimeInterval(30 * 60)
        if let current = running.first {
          // Keep the requested state across overlapping status callbacks; the
          // ActivityKit snapshot may lag while an update is being delivered.
          var state = self.published.flatMap { $0.id == current.id ? $0.state : nil }
            ?? current.content.state
          if state.status == .lost && status != .lost {
            // A new connection after a terminal loss uses the saved mode.
            state = self.connectionState(status)
            self.published = (current.id, state)
            self.sessionWasActive = true
            await self.update(current, state: state, expiry: expiry)
            return
          }
          if status == .lost {
            // Keep the red comet visible, but do not assume the VPN is up.
            // If Runner is suspended, iOS delivers no guaranteed update.
            self.sessionWasActive = false
          } else {
            self.sessionWasActive = true
          }
          let changed = state.observe(status)
          self.published = (current.id, state)
          guard changed || current.activityState == .stale else { return }
          await self.update(current, state: state, expiry: expiry)
        } else if status == .lost {
          self.sessionWasActive = false
          self.published = nil
        } else if self.manualStops == 0, !self.sessionWasActive,
                  UIApplication.shared.applicationState == .active {
          // A new Activity starts only in the foreground. An existing one can
          // update after minimizing if iOS delivers the VPN status event.
          let state = self.connectionState(status)
          do {
            let activity = try Activity.request(
              attributes: NeosActivityAttributes(),
              content: .init(state: state, staleDate: expiry), pushType: nil)
            self.published = (activity.id, state)
            self.sessionWasActive = true
          } catch {
            // Live Activities are presentation only: never affect the tunnel.
            NSLog("[NEOS] Could not start VPN Live Activity")
          }
        }
      }
    }
  }

  private func connectionState(_ status: NeosActivityTunnelStatus) -> NeosActivityConnectionState {
    // Capture the saved Flutter portal style per session.
    let portalMotion = UserDefaults.standard.integer(forKey: "flutter.neos.motion")
    return .init(status: status, style: NeosCometStyle(portalMotion: portalMotion))
  }

  private func update(_ activity: Activity<NeosActivityAttributes>,
                      state: NeosActivityConnectionState, expiry: Date) async {
    // One writer to ActivityKit. During a flap, a newer state supersedes an
    // update that has not been sent yet instead of replaying obsolete colors.
    pendingUpdate = (activity, .init(state: state, staleDate: expiry))
    guard !updating else { return }
    updating = true
    defer { updating = false }
    while let next = pendingUpdate {
      pendingUpdate = nil
      guard !ending.contains(next.activity.id),
            next.activity.activityState != .dismissed,
            next.activity.activityState != .ended else { continue }
      await next.activity.update(next.content)
    }
  }

  private func endActivities() async {
    let activities = Activity<NeosActivityAttributes>.activities.filter { !ending.contains($0.id) }
    ending.formUnion(activities.map { $0.id })
    if let pendingUpdate, ending.contains(pendingUpdate.activity.id) { self.pendingUpdate = nil }
    for activity in activities {
      await activity.end(nil, dismissalPolicy: .immediate)
      ending.remove(activity.id)
    }
  }
}
