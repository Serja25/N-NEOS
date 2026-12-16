  private let portQueue = DispatchQueue(label: "neos.port-selection")
  private var portTimer: DispatchSourceTimer?
  private var portGeneration = 0
  private var selection = PortSelection()
  private var usingAlternate = false
  private var checkingPort = false

  private func stopPortSelection() {
    portQueue.sync {
      portGeneration += 1
      portTimer?.cancel()
      portTimer = nil
      checkingPort = false
    }
  }

  private func monitorPorts(_ config: TunnelConfiguration, address: String) {
    guard let target = PortSelection.alternate(address),
          let endpoint = Endpoint(from: target),
          var peer = config.peers.first, config.peers.count == 1 else { return }
    peer.endpoint = endpoint
    let alternate = TunnelConfiguration(name: config.name, interface: config.interface, peers: [peer])
    portQueue.sync {
      portTimer?.cancel()
      portGeneration += 1
      let generation = portGeneration
      selection = PortSelection()
      usingAlternate = false
      checkingPort = false
      let timer = DispatchSource.makeTimerSource(queue: portQueue)
      timer.schedule(deadline: .now() + 2, repeating: 2, leeway: .milliseconds(350))
      timer.setEventHandler { [weak self] in
        guard let self = self, self.portGeneration == generation, !self.checkingPort else { return }
        self.checkingPort = true
        self.adapter.getRuntimeConfiguration { [weak self] runtime in
          self?.portQueue.async { [weak self] in
            guard let self = self, self.portGeneration == generation else { return }
            guard self.selection.shouldSwitch(runtime, at: ProcessInfo.processInfo.systemUptime) else {
              self.checkingPort = false
              return
            }
            let candidate = self.usingAlternate ? config : alternate
            self.adapter.update(tunnelConfiguration: candidate) { [weak self] error in
              self?.portQueue.async { [weak self] in
                guard let self = self, self.portGeneration == generation else { return }
                if error == nil { self.usingAlternate.toggle() }
                self.checkingPort = false
              }
            }
          }
        }
      }
      portTimer = timer
      timer.resume()
    }
  }
