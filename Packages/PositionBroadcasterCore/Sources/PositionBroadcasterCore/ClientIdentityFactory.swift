import Foundation

public protocol DeviceIdentityStore: AnyObject {
  func string(forKey key: String) -> String?
  func set(_ value: String, forKey key: String)
}

public struct ClientIdentity: Equatable, Sendable {
  public let deviceID: String
  public let clientID: String

  public init(deviceID: String, clientID: String) {
    self.deviceID = deviceID
    self.clientID = clientID
  }
}

public struct ClientIdentityFactory: Sendable {
  private let storeKey: String
  private let clientIDPrefix = "position-broadcaster-"

  public init(storeKey: String = AppConfig.fallbackDeviceIDStoreKey) {
    self.storeKey = storeKey
  }

  public func makeIdentity(vendorIdentifier: String?, store: DeviceIdentityStore) -> ClientIdentity {
    let stableID: String

    if let vendorIdentifier, !vendorIdentifier.isEmpty {
      stableID = vendorIdentifier.lowercased()
    } else if let persisted = store.string(forKey: storeKey), !persisted.isEmpty {
      stableID = persisted
    } else {
      let generated = UUID().uuidString.lowercased()
      store.set(generated, forKey: storeKey)
      stableID = generated
    }

    let sanitizedComponent = sanitizeClientComponent(stableID)
    let maxComponentLength = max(1, 64 - clientIDPrefix.count)
    let clientID = "\(clientIDPrefix)\(sanitizedComponent.prefix(maxComponentLength))"
    return ClientIdentity(deviceID: stableID, clientID: clientID)
  }

  public func sanitizeClientComponent(_ rawValue: String) -> String {
    let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-")
    let normalized = rawValue.lowercased().map { allowed.contains($0) ? $0 : "-" }
    let trimmed = String(normalized).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    let collapsed = trimmed.replacingOccurrences(
      of: "-+",
      with: "-",
      options: .regularExpression
    )
    return collapsed.isEmpty ? "device" : collapsed
  }
}
