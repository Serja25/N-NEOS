  // Only the extension can read this item. A fresh identifier on every
  // app start prevents reusing credentials from another saved configuration.
  private var resumeQuery: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "neos.tunnel.resume.v1",
      kSecAttrAccount as String: "active"
    ]
  }

  private var resumeID: String? {
    (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration?["neosResumeID"] as? String
  }

  private func rememberTunnel(_ options: [String: NSObject]) {
    guard let id = resumeID else { return }
    let record: [String: Any] = ["id": id, "options": options]
    guard let data = try? PropertyListSerialization.data(fromPropertyList: record, format: .binary, options: 0) else { return }
    let query = resumeQuery
    let values: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    ]
    var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(query.merging(values) { _, value in value } as CFDictionary, nil)
    }
    if status != errSecSuccess {
      NSLog("[NEOS] Could not store Control Center configuration (%d)", status)
    }
  }

  private func restoredTunnel() -> [String: NSObject]? {
    guard let id = resumeID else { return nil }
    var query = resumeQuery
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data,
          let raw = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
          let record = raw as? [String: Any],
          (record["id"] as? String) == id else { return nil }
    return record["options"] as? [String: NSObject]
  }
