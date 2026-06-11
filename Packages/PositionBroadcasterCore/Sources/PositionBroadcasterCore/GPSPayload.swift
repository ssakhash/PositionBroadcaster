import Foundation

public struct GPSPayload: Codable, Equatable, Sendable {
  public let deviceID: String
  public let timestamp: String
  public let lat: Double
  public let lon: Double
  public let alt: Double

  public init(deviceID: String, timestamp: String, lat: Double, lon: Double, alt: Double) {
    self.deviceID = deviceID
    self.timestamp = timestamp
    self.lat = lat
    self.lon = lon
    self.alt = alt
  }

  enum CodingKeys: String, CodingKey {
    case deviceID = "device-id"
    case timestamp
    case lat
    case lon
    case alt
  }
}
