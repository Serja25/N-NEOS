import ActivityKit
import NetworkExtension
import UIKit

@available(iOS 16.2, *)
@MainActor
final class NeosLiveActivityController {
  static let shared = NeosLiveActivityController()
  private let preference = "neos.liveActivityEnabled"
  private let worker = NeosActivityWorker()
  private var observers: [NSObjectProtocol] = []
  // Retain our managers so their connection state can be observed.
  private var managers: [NETunnelProviderManager] = []
  private var revision = 0
  private var loadingPreferences = false
  private var manualStops = 0
  private var sessionEpoch = 0
  private var queuedDisable = false
  private var pending: NeosActivitySnapshot?
  private var draining = false

  var isEnabled: Bool {
    UserDefaults.standard.object(forKey: preference) as? Bool ?? true
  }

  func setEnabled(_ enabled: Bool) {
    guard enabled != isEnabled else { return }
    UserDefaults.standard.set(enabled, forKey: preference)
    sessionEpoch += 1
    queuedDisable = false
    refresh()
  }

  func beginManualDisconnect() {
    manualStops += 1
  }

  func finishManualDisconnect(stopped: Bool) {
    manualStops = max(0, manualStops - 1)
    if stopped {
      // Mark the session as ended before refreshing; Flutter never waits
      // for ActivityKit while the VPN is being turned off.
      sessionEpoch += 1
      submit(status: nil)
    }
    refresh()
  }

  func start() {
    guard observers.isEmpty else { return }
    let names = [Notification.Name.NEVPNConfigurationChange,
                 UIApplication.didBecomeActiveNotification, UIScene.didActivateNotification]
    observers = names.map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
        Task { @MainActor in self?.refresh() }
      }
    }
    // A status notification can arrive while NetworkExtension holds its
    // internal locks. Return immediately and use our retained connections.
    observers.append(NotificationCenter.default.addObserver(
      forName: .NEVPNStatusDidChange, object: nil, queue: nil
    ) { [weak self] notification in
      guard let connection = notification.object as? NEVPNConnection else { return }
      Task { @MainActor in
        guard let self, self.isEnabled,
              self.managers.contains(where: { $0.connection === connection }) else { return }
        self.publishCurrentStatus()
      }
    })
    refresh()
  }

  private func refresh() {
    revision += 1
    if !isEnabled {
      // If the user disabled the comet, clean it up once, not on every
      // VPN notification. Even the cleanup stays off the main thread.
      if !queuedDisable {
        queuedDisable = true
        submit(status: nil)
      }
      return
    }
    loadStatus()
  }

  private func loadStatus() {
    guard isEnabled, !loadingPreferences else { return }
    loadingPreferences = true
    let token = revision
    NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
      Task { @MainActor in
        guard let self else { return }
        self.loadingPreferences = false
        guard self.isEnabled else { return }
        guard self.revision == token else {
          self.loadStatus() // Coalesce a burst into one fresh snapshot.
          return
        }
        guard error == nil, let bundleID = Bundle.main.bundleIdentifier else { return }
        self.managers = (managers ?? []).filter {
          ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier ==
            bundleID + ".WireGuardTunnel"
        }
        self.publishCurrentStatus()
      }
    }
  }

  private func publishCurrentStatus() {
    let statuses = managers.map { $0.connection.status }
    if statuses.contains(.connected) {
      submit(status: .connected)
    } else if statuses.contains(.connecting) || statuses.contains(.reasserting) {
      submit(status: .connecting)
    } else {
      submit(status: .lost)
    }
  }

  fileprivate func canStartActivity(for snapshot: NeosActivitySnapshot) -> Bool {
    revision == snapshot.revision && sessionEpoch == snapshot.epoch &&
      manualStops == 0 && isEnabled && UIApplication.shared.applicationState == .active
  }

  private func submit(status: NeosActivityTunnelStatus?) {
    pending = NeosActivitySnapshot(
      enabled: isEnabled,
      mayStart: UIApplication.shared.applicationState == .active,
      revision: revision,
      epoch: sessionEpoch,
      manualStop: manualStops > 0,
      status: status,
      portalMotion: UserDefaults.standard.integer(forKey: "flutter.neos.motion"))
    guard !draining else { return }
    draining = true
    Task { @MainActor in
      // Only one snapshot in flight and one replacement pending. The main
      // actor suspends while waiting; no thread is synchronously joined.
      while let next = pending {
        pending = nil
        await worker.apply(next)
      }
      draining = false
    }
  }
}

fileprivate struct NeosActivitySnapshot: Sendable {
  let enabled: Bool
  let mayStart: Bool
  let revision: Int
  let epoch: Int
  let manualStop: Bool
  let status: NeosActivityTunnelStatus?
  let portalMotion: Int
}

/// ActivityKit performs synchronous IPC. Keep it on this worker actor, never
/// on the main actor. The controller submits at most one call at a time.
@available(iOS 16.2, *)
private actor NeosActivityWorker {
  private var epoch = 0
  private var published: (id: String, state: NeosActivityConnectionState)?
  private var sessionWasActive = false

  func apply(_ snapshot: NeosActivitySnapshot) async {
    if !snapshot.enabled || snapshot.epoch != epoch ||
        (snapshot.status == .lost && snapshot.manualStop) {
      epoch = snapshot.epoch
      sessionWasActive = false
      published = nil
      await endActivities()
    }
    guard snapshot.enabled, let status = snapshot.status,
          !(status == .lost && snapshot.manualStop) else { return }

    let running = Activity<NeosActivityAttributes>.activities.filter {
      $0.activityState != .dismissed && $0.activityState != .ended
    }
    let expiry = Date().addingTimeInterval(30 * 60)
    if let current = running.first {
      var state = published.flatMap { $0.id == current.id ? $0.state : nil }
        ?? current.content.state
      if state.status == .lost && status != .lost {
        // A new connection after a terminal loss uses the saved mode.
        state = connectionState(status, portalMotion: snapshot.portalMotion)
        published = (current.id, state)
        sessionWasActive = true
        await current.update(.init(state: state, staleDate: expiry))
        return
      }
      sessionWasActive = status != .lost
      let changed = state.observe(status)
      published = (current.id, state)
      guard changed || current.activityState == .stale else { return }
      await current.update(.init(state: state, staleDate: expiry))
    } else if status == .lost {
      sessionWasActive = false
      published = nil
    } else if !snapshot.manualStop, !sessionWasActive, snapshot.mayStart {
      // The authorization initializer is synchronous. Only call it when
      // starting a new activity, on this worker, never on the main actor.
      guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
      let stillForeground = await MainActor.run {
        NeosLiveActivityController.shared.canStartActivity(for: snapshot)
      }
      guard stillForeground else { return }
      let state = connectionState(status, portalMotion: snapshot.portalMotion)
      do {
        let activity = try Activity.request(
          attributes: NeosActivityAttributes(),
          content: .init(state: state, staleDate: expiry), pushType: nil)
        published = (activity.id, state)
        sessionWasActive = true
      } catch {
        // ActivityKit errors must never affect the tunnel.
        NSLog("[NEOS] Could not start VPN Live Activity")
      }
    }
  }

  private func connectionState(_ status: NeosActivityTunnelStatus,
                               portalMotion: Int) -> NeosActivityConnectionState {
    .init(status: status, style: NeosCometStyle(portalMotion: portalMotion))
  }

  private func endActivities() async {
    for activity in Activity<NeosActivityAttributes>.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }
}
