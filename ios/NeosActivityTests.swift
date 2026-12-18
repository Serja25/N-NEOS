precondition(NeosCometStyle.allCases.map(\.rawValue) == [0, 1, 2, 3], "Flutter portal mode order")
let styles: [NeosCometStyle] = [.classic, .spiral, .waves, .orbits]
for (storedValue, style) in styles.enumerated() {
  let resolved = NeosCometStyle(portalMotion: storedValue)
  precondition(resolved == style, "selected portal mode must reach the island")
  var state = NeosActivityConnectionState(style: resolved)
  precondition(state.status == .connecting && !state.observe(.connecting), "connecting is yellow")
  precondition(state.observe(.connected) && state.status == .connected, "green after native connection")
  precondition(!state.observe(.connected), "status refresh must not replay animation")
  precondition(state.observe(.lost) && state.status == .lost, "loss replaces green with red")
  precondition(!state.observe(.lost), "same loss must not replay animation")
  precondition(state.observe(.connecting) && state.status == .connecting, "reconnecting shows yellow")
  precondition(state.observe(.connected) && state.style == style, "reconnection animates to green")
  let decoded = try JSONDecoder().decode(NeosActivityConnectionState.self,
                                         from: JSONEncoder().encode(state))
  precondition(decoded == state, "mode and VPN state survive an ActivityKit content round trip")
}
precondition(NeosCometStyle(portalMotion: -1) == .classic)
precondition(NeosCometStyle(portalMotion: 4) == .orbits)
var existing = NeosActivityConnectionState(status: .connected)
precondition(!existing.observe(.connected), "an existing tunnel starts with a steady comet")
print("Dynamic Island connection transition checks passed.")
