import Foundation

public enum ConnectionBadgeState: String, Equatable, Sendable {
  case disconnected
  case connecting
  case connected
  case streamingHealthy
  case streamingDegraded
}

public struct ConnectionStatusSnapshot: Equatable, Sendable {
  public let badgeState: ConnectionBadgeState
  public let detail: String
  public let isStreaming: Bool

  public init(badgeState: ConnectionBadgeState, detail: String, isStreaming: Bool) {
    self.badgeState = badgeState
    self.detail = detail
    self.isStreaming = isStreaming
  }
}

public enum ConnectionStatusEvent: Equatable, Sendable {
  case mqttConnecting
  case mqttConnected
  case mqttDisconnected(String?)
  case startStreaming
  case publishAcknowledged
  case publishFailed(String)
  case stopStreaming
}

public struct ConnectionStatusMachine: Sendable {
  private var isBrokerConnected = false
  private var isStreaming = false

  public init() {}

  public mutating func apply(_ event: ConnectionStatusEvent) -> ConnectionStatusSnapshot {
    switch event {
    case .mqttConnecting:
      return snapshot(
        badgeState: .connecting,
        detail: "Connecting to the configured broker…"
      )

    case .mqttConnected:
      isBrokerConnected = true
      if isStreaming {
        return snapshot(
          badgeState: .streamingDegraded,
          detail: "Broker connected. Waiting for the next position publish acknowledgement…"
        )
      }

      return snapshot(
        badgeState: .connected,
        detail: "Broker connected."
      )

    case .mqttDisconnected(let reason):
      isBrokerConnected = false
      let detail = reason.map { "Broker unavailable: \($0)" } ?? "Broker unavailable."
      if isStreaming {
        return snapshot(
          badgeState: .streamingDegraded,
          detail: detail
        )
      }

      return snapshot(
        badgeState: .disconnected,
        detail: detail
      )

    case .startStreaming:
      isStreaming = true
      if isBrokerConnected {
        return snapshot(
          badgeState: .streamingDegraded,
          detail: "Streaming started. Waiting for the first QoS 1 acknowledgement…"
        )
      }

      return snapshot(
        badgeState: .connecting,
        detail: "Streaming requested. Waiting for broker connectivity…"
      )

    case .publishAcknowledged:
      return snapshot(
        badgeState: .streamingHealthy,
        detail: "Publishing live position updates with QoS 1 acknowledgements."
      )

    case .publishFailed(let reason):
      return snapshot(
        badgeState: .streamingDegraded,
        detail: "Publish failed: \(reason)"
      )

    case .stopStreaming:
      isStreaming = false
      if isBrokerConnected {
        return snapshot(
          badgeState: .connected,
          detail: "Streaming stopped. Broker still connected."
        )
      }

      return snapshot(
        badgeState: .disconnected,
        detail: "Streaming stopped. Broker disconnected."
      )
    }
  }

  private func snapshot(
    badgeState: ConnectionBadgeState,
    detail: String
  ) -> ConnectionStatusSnapshot {
    ConnectionStatusSnapshot(
      badgeState: badgeState,
      detail: detail,
      isStreaming: isStreaming
    )
  }
}
