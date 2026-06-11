import Foundation

public struct PublishRateLimiter: Sendable {
  private let minimumInterval: TimeInterval
  private let staleFixThreshold: TimeInterval
  private var lastPublishedSampleTimestamp: Date?
  private var lastPublishWallClock: Date?

  public init(
    minimumInterval: TimeInterval = AppConfig.minPublishInterval,
    staleFixThreshold: TimeInterval = AppConfig.staleFixThreshold
  ) {
    self.minimumInterval = minimumInterval
    self.staleFixThreshold = staleFixThreshold
  }

  public mutating func shouldPublish(sampleTimestamp: Date, receivedAt: Date = Date()) -> Bool {
    if receivedAt.timeIntervalSince(sampleTimestamp) > staleFixThreshold {
      return false
    }

    if let lastPublishedSampleTimestamp, sampleTimestamp <= lastPublishedSampleTimestamp {
      return false
    }

    if let lastPublishWallClock, receivedAt.timeIntervalSince(lastPublishWallClock) < minimumInterval {
      return false
    }

    lastPublishedSampleTimestamp = sampleTimestamp
    lastPublishWallClock = receivedAt
    return true
  }

  public mutating func reset() {
    lastPublishedSampleTimestamp = nil
    lastPublishWallClock = nil
  }
}
