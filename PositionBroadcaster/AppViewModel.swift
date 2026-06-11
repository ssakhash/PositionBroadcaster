import CoreLocation
import PositionBroadcasterCore
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class AppViewModel {
  var badgeState: ConnectionBadgeState = .connecting
  var statusDetail = "Preparing broker session…"
  var locationDetail = "Start streaming to request precise position updates."
  var lastFix: GPSPayload?
  var isStreaming = false

  var deviceID: String { identity.deviceID }

  var badgeTitle: String {
    switch badgeState {
    case .disconnected:
      return "Offline"
    case .connecting:
      return "Connecting"
    case .connected:
      return "Connected"
    case .streamingHealthy:
      return "Streaming Healthy"
    case .streamingDegraded:
      return "Streaming Degraded"
    }
  }

  var badgeTint: Color {
    switch badgeState {
    case .disconnected:
      return Color(red: 0.97, green: 0.53, blue: 0.44)
    case .connecting:
      return Color(red: 0.98, green: 0.78, blue: 0.34)
    case .connected:
      return Color(red: 0.46, green: 0.94, blue: 0.88)
    case .streamingHealthy:
      return Color(red: 0.46, green: 0.94, blue: 0.88)
    case .streamingDegraded:
      return Color(red: 0.98, green: 0.78, blue: 0.34)
    }
  }

  private let mqttService = MQTTConnectionService()
  private let locationService = LocationStreamService()
  private let identity: ClientIdentity
  private let identityStore = UserDefaultsDeviceIdentityStore()

  private var hasAppeared = false
  private var connectionMachine = ConnectionStatusMachine()
  private var publishRateLimiter = PublishRateLimiter()

  init() {
    let vendorIdentifier = UIDevice.current.identifierForVendor?.uuidString
    self.identity = ClientIdentityFactory().makeIdentity(
      vendorIdentifier: vendorIdentifier,
      store: identityStore
    )

    configureCallbacks()
  }

  func handleAppear() async {
    guard !hasAppeared else { return }
    hasAppeared = true
    apply(connectionMachine.apply(.mqttConnecting))
    await mqttService.connectIfNeeded(clientIdentity: identity)
  }

  func toggleStreaming() async {
    if isStreaming {
      stopStreaming()
      return
    }

    isStreaming = true
    publishRateLimiter.reset()
    apply(connectionMachine.apply(.startStreaming))
    locationService.startStreaming()
    await mqttService.connectIfNeeded(clientIdentity: identity)
  }

  private func stopStreaming() {
    locationService.stopStreaming()
    isStreaming = false
    publishRateLimiter.reset()
    apply(connectionMachine.apply(.stopStreaming))
    locationDetail = "Streaming stopped."
  }

  private func configureCallbacks() {
    mqttService.onEvent = { [weak self] event in
      Task { @MainActor [weak self] in
        self?.handleMQTTEvent(event)
      }
    }

    locationService.onEvent = { [weak self] event in
      Task { @MainActor [weak self] in
        await self?.handleLocationEvent(event)
      }
    }
  }

  private func handleMQTTEvent(_ event: MQTTConnectionEvent) {
    switch event {
    case .connecting:
      apply(connectionMachine.apply(.mqttConnecting))
    case .connected:
      apply(connectionMachine.apply(.mqttConnected))
    case .disconnected(let reason):
      apply(connectionMachine.apply(.mqttDisconnected(reason)))
    }
  }

  private func handleLocationEvent(_ event: LocationStreamEvent) async {
    switch event {
    case .authorizationChanged(let message):
      locationDetail = message
    case .error(let message):
      locationDetail = message
    case .location(let location):
      await handleLocation(location)
    }
  }

  private func handleLocation(_ location: CLLocation) async {
    let accuracySummary = Self.locationAccuracySummary(for: location)
    locationDetail = accuracySummary

    guard isStreaming else { return }

    if !publishRateLimiter.shouldPublish(sampleTimestamp: location.timestamp, receivedAt: Date()) {
      return
    }

    let payload = GPSPayload(
      deviceID: identity.deviceID,
      timestamp: TimestampFormatter.string(from: location.timestamp),
      lat: location.coordinate.latitude,
      lon: location.coordinate.longitude,
      alt: location.altitude
    )

    lastFix = payload

    do {
      try await mqttService.publish(payload)
      apply(connectionMachine.apply(.publishAcknowledged))
      locationDetail = "\(accuracySummary) Last QoS 1 ack: \(payload.timestamp)"
    } catch {
      let message = String(describing: error)
      apply(connectionMachine.apply(.publishFailed(message)))
      locationDetail = "\(accuracySummary) Publish failed: \(message)"
    }
  }

  private func apply(_ snapshot: ConnectionStatusSnapshot) {
    badgeState = snapshot.badgeState
    statusDetail = snapshot.detail
    isStreaming = snapshot.isStreaming
  }

  private static func locationAccuracySummary(for location: CLLocation) -> String {
    let horizontal = max(location.horizontalAccuracy, 0)
    let vertical = max(location.verticalAccuracy, 0)
    return "Horizontal ±\(String(format: "%.1f", horizontal)) m, vertical ±\(String(format: "%.1f", vertical)) m."
  }
}

private final class UserDefaultsDeviceIdentityStore: DeviceIdentityStore {
  private let defaults = UserDefaults.standard

  func string(forKey key: String) -> String? {
    defaults.string(forKey: key)
  }

  func set(_ value: String, forKey key: String) {
    defaults.set(value, forKey: key)
  }
}
