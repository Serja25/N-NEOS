
func sample(_ rx: Int, _ tx: Int) -> String {
  "rx_bytes=\(rx)\ntx_bytes=\(tx)\n"
}
precondition(PortSelection.alternate("150.251.143.107:51820") == "150.251.143.107:28761")
precondition(PortSelection.alternate("150.251.143.107:28761") == "150.251.143.107:51820")
precondition(PortSelection.alternate("150.251.143.107:5858") == nil)
precondition(PortSelection.alternate("example.com:51820") == nil)
var selection = PortSelection()
precondition(!selection.shouldSwitch(sample(0, 148), at: 2))
precondition(!selection.shouldSwitch(sample(0, 296), at: 8))
precondition(selection.shouldSwitch(sample(0, 444), at: 12))
precondition(!selection.shouldSwitch(sample(92, 148), at: 14))
precondition(!selection.shouldSwitch(sample(92, 148), at: 90))
precondition(!selection.shouldSwitch(nil, at: 92))
precondition(!selection.shouldSwitch(sample(92, 300), at: 94))
precondition(!selection.shouldSwitch(sample(112, 400), at: 104))
precondition(!selection.shouldSwitch(sample(112, 500), at: 106))
precondition(!selection.shouldSwitch(sample(112, 600), at: 112))
precondition(selection.shouldSwitch(sample(112, 700), at: 116))
var blocked = PortSelection()
let pending = sample(0, 0) + "last_handshake_time_sec=0\npersistent_keepalive_interval=25\n"
precondition(!blocked.shouldSwitch(pending, at: 2))
precondition(blocked.shouldSwitch(pending, at: 12))
precondition(!blocked.shouldSwitch(pending, at: 14))
precondition(!blocked.shouldSwitch(pending, at: 24))
precondition(blocked.shouldSwitch(pending, at: 34))
print("NEOS port selection OK")

