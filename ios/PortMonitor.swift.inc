  private let portQueue = DispatchQueue(label: "neos.port-selection")
  private var portTimer: DispatchSourceTimer?
  private var portGeneration = 0
  private var selection = PortSelection()
  private var currentRoute = 0
  private var activeProtocol: String?
  private var checkingPort = false
  private var retries = 0

  private func recordActiveProtocol(_ value: String) {
    portQueue.sync { activeProtocol = value }
  }

  private func stopPortSelection() {
    portQueue.sync {
      portGeneration += 1
      activeProtocol = nil
      portTimer?.cancel()
      portTimer = nil
      checkingPort = false
    }
  }

  private func monitorPorts(_ config: TunnelConfiguration, address: String, awg: TunnelConfiguration?) {
    var candidates = [config]
    if let second = awg {
      candidates.append(second)
    }
    if let target = PortSelection.alternate(address), let endpoint = Endpoint(from: target),
       var peer = config.peers.first, config.peers.count == 1 {
      peer.endpoint = endpoint
      candidates.append(TunnelConfiguration(name: config.name, interface: config.interface, peers: [peer]))
    }
    let routes = candidates
    guard routes.count > 1 else { return }
    portQueue.sync {
      portTimer?.cancel()
      portGeneration += 1
      let generation = portGeneration
      selection = PortSelection()
      currentRoute = 0
      retries = 0
      checkingPort = false
      let timer = DispatchSource.makeTimerSource(queue: portQueue)
      timer.schedule(deadline: .now() + 2, repeating: 2, leeway: .milliseconds(350))
      timer.setEventHandler { [weak self] in
        guard let self = self, self.portGeneration == generation, !self.checkingPort else { return }
        self.checkingPort = true
        self.adapter.getRuntimeConfiguration { [weak self] runtime in
          self?.portQueue.async { [weak self] in
            guard let self = self, self.portGeneration == generation else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let change = self.selection.shouldSwitch(runtime, at: now)
            if self.selection.hasReply { self.retries = 0 }
            guard change else { self.checkingPort = false; return }
            let next = (self.currentRoute + 1) % routes.count
            let previous = routes[self.currentRoute]
            let target = routes[next]
            self.retries = min(3, self.retries + 1)
            // Fresh engine on protocol changes: AWG parameters must never leak to WG.
            self.adapter.stop { [weak self] error in
              self?.portQueue.async { [weak self] in
                guard let self = self, self.portGeneration == generation else { return }
                if error != nil { self.checkingPort = false; return }
                self.activeProtocol = nil
                self.adapter.start(tunnelConfiguration: target) { [weak self] failure in
                  self?.portQueue.async { [weak self] in
                    guard let self = self, self.portGeneration == generation else { return }
                    self.selection = PortSelection(retries: self.retries)
                    if failure == nil {
                      self.currentRoute = next
                      self.activeProtocol = target.interface.neosParameters.isEmpty ? "wg" : "awg"
                      self.checkingPort = false
                      return
                    }
                    self.adapter.start(tunnelConfiguration: previous) { [weak self] restoreError in
                      self?.portQueue.async { [weak self] in
                        guard let self = self, self.portGeneration == generation else { return }
                        self.checkingPort = false
                        if let reason = restoreError {
                          self.cancelTunnelWithError(reason)
                        } else {
                          self.activeProtocol = previous.interface.neosParameters.isEmpty ? "wg" : "awg"
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
      portTimer = timer
      timer.resume()
    }
  }
