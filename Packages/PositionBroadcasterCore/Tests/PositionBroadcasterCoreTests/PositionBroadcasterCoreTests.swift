import Foundation
import Testing
@testable import PositionBroadcasterCore

@Suite("PositionBroadcasterCore")
struct PositionBroadcasterCoreTests {
  @Test("GPS payload encodes the expected schema")
  func payloadEncoding() throws {
    let payload = GPSPayload(
      deviceID: "abc-123",
      timestamp: "1970-01-01T00:00:01.234Z",
      lat: 47.123,
      lon: -122.987,
      alt: 132.5
    )

    let data = try JSONEncoder().encode(payload)
    let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(json["device-id"] as? String == "abc-123")
    #expect(json["timestamp"] as? String == "1970-01-01T00:00:01.234Z")
    #expect(json["lat"] as? Double == 47.123)
    #expect(json["lon"] as? Double == -122.987)
    #expect(json["alt"] as? Double == 132.5)
  }

  @Test("Timestamp formatter uses UTC with milliseconds")
  func timestampFormatting() {
    let date = Date(timeIntervalSince1970: 1.234)
    #expect(TimestampFormatter.string(from: date) == "1970-01-01T00:00:01.234Z")
  }

  @Test("Vendor identifier produces a stable broker client ID")
  func vendorIdentityGeneration() {
    let store = MemoryStore()
    let identity = ClientIdentityFactory().makeIdentity(
      vendorIdentifier: "A0B1C2D3-E4F5-6789-ABCD-EF0123456789",
      store: store
    )

    #expect(identity.deviceID == "a0b1c2d3-e4f5-6789-abcd-ef0123456789")
    #expect(identity.clientID == "position-broadcaster-a0b1c2d3-e4f5-6789-abcd-ef0123456789")
  }

  @Test("Fallback UUID persists when vendor identifier is unavailable")
  func fallbackIdentityPersists() {
    let store = MemoryStore()
    let factory = ClientIdentityFactory()

    let firstIdentity = factory.makeIdentity(vendorIdentifier: nil, store: store)
    let secondIdentity = factory.makeIdentity(vendorIdentifier: nil, store: store)

    #expect(firstIdentity.deviceID == secondIdentity.deviceID)
    #expect(firstIdentity.clientID == secondIdentity.clientID)
    #expect(store.values[AppConfig.fallbackDeviceIDStoreKey] == firstIdentity.deviceID)
  }

  @Test("Connection state moves through connected and streaming health states")
  func connectionStateTransitions() {
    var machine = ConnectionStatusMachine()

    let connecting = machine.apply(.mqttConnecting)
    #expect(connecting.badgeState == .connecting)

    let connected = machine.apply(.mqttConnected)
    #expect(connected.badgeState == .connected)

    let waitingForAck = machine.apply(.startStreaming)
    #expect(waitingForAck.badgeState == .streamingDegraded)
    #expect(waitingForAck.isStreaming)

    let healthy = machine.apply(.publishAcknowledged)
    #expect(healthy.badgeState == .streamingHealthy)

    let disconnected = machine.apply(.mqttDisconnected("offline"))
    #expect(disconnected.badgeState == .streamingDegraded)

    let stopped = machine.apply(.stopStreaming)
    #expect(stopped.badgeState == .disconnected)
    #expect(!stopped.isStreaming)
  }

  @Test("Publish rate limiter rejects stale, duplicate, and overly-frequent samples")
  func publishRateLimiting() {
    var limiter = PublishRateLimiter(minimumInterval: 0.25, staleFixThreshold: 5)
    let sample = Date(timeIntervalSince1970: 10)

    let firstPublish = limiter.shouldPublish(sampleTimestamp: sample, receivedAt: sample)
    let duplicatePublish = limiter.shouldPublish(
      sampleTimestamp: sample,
      receivedAt: sample.addingTimeInterval(0.5)
    )
    let tooFastPublish = limiter.shouldPublish(
      sampleTimestamp: sample.addingTimeInterval(0.1),
      receivedAt: sample.addingTimeInterval(0.1)
    )
    let nextValidPublish = limiter.shouldPublish(
      sampleTimestamp: sample.addingTimeInterval(0.3),
      receivedAt: sample.addingTimeInterval(0.3)
    )
    let stalePublish = limiter.shouldPublish(
      sampleTimestamp: sample.addingTimeInterval(6),
      receivedAt: sample.addingTimeInterval(12)
    )

    #expect(firstPublish)
    #expect(!duplicatePublish)
    #expect(!tooFastPublish)
    #expect(nextValidPublish)
    #expect(!stalePublish)
  }
}

private final class MemoryStore: DeviceIdentityStore {
  var values: [String: String] = [:]

  func string(forKey key: String) -> String? {
    values[key]
  }

  func set(_ value: String, forKey key: String) {
    values[key] = value
  }
}
