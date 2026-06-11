import Foundation

public struct BrokerConfiguration: Equatable, Sendable {
  public let endpoint: String
  public let publishTopic: String
  public let clientCertificateFile: String
  public let privateKeyFile: String
  public let rootCAFile: String

  public init(
    endpoint: String,
    publishTopic: String,
    clientCertificateFile: String,
    privateKeyFile: String,
    rootCAFile: String
  ) {
    self.endpoint = endpoint
    self.publishTopic = publishTopic
    self.clientCertificateFile = clientCertificateFile
    self.privateKeyFile = privateKeyFile
    self.rootCAFile = rootCAFile
  }
}

public enum AppConfig {
  public static let reverseDNSPrefix = "org.positionbroadcaster.ios"
  public static let certificateLabel = "\(reverseDNSPrefix).client-certificate"
  public static let privateKeyLabel = "\(reverseDNSPrefix).private-key"
  public static let fallbackDeviceIDStoreKey = "\(reverseDNSPrefix).fallback-device-id"
  public static let temporaryPrecisionPurposeKey = "GroundTruthPositionStreaming"

  public static let minPublishInterval: TimeInterval = 0.25
  public static let staleFixThreshold: TimeInterval = 5
  public static let mqttAckTimeout: TimeInterval = 5
  public static let keepAliveInterval: TimeInterval = 30
  public static let minReconnectDelay: TimeInterval = 1
  public static let maxReconnectDelay: TimeInterval = 15

  private static let endpointInfoKey = "PositionBroadcasterMQTTEndpoint"
  private static let topicInfoKey = "PositionBroadcasterMQTTTopic"
  private static let clientCertificateFileInfoKey = "PositionBroadcasterClientCertificateFile"
  private static let privateKeyFileInfoKey = "PositionBroadcasterPrivateKeyFile"
  private static let rootCAFileInfoKey = "PositionBroadcasterRootCAFile"

  public static func loadBrokerConfiguration(from bundle: Bundle = .main) throws -> BrokerConfiguration {
    BrokerConfiguration(
      endpoint: try requiredString(for: endpointInfoKey, from: bundle),
      publishTopic: try requiredString(for: topicInfoKey, from: bundle),
      clientCertificateFile: try requiredString(for: clientCertificateFileInfoKey, from: bundle),
      privateKeyFile: try requiredString(for: privateKeyFileInfoKey, from: bundle),
      rootCAFile: try requiredString(for: rootCAFileInfoKey, from: bundle)
    )
  }

  private static func requiredString(for key: String, from bundle: Bundle) throws -> String {
    guard let rawValue = bundle.object(forInfoDictionaryKey: key) as? String else {
      throw AppConfigError.missingInfoPlistValue(key)
    }

    let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else {
      throw AppConfigError.missingInfoPlistValue(key)
    }

    return value
  }
}

public enum AppConfigError: Error, CustomStringConvertible, Sendable {
  case missingInfoPlistValue(String)

  public var description: String {
    switch self {
    case .missingInfoPlistValue(let key):
      return "Missing required app configuration value for Info.plist key '\(key)'."
    }
  }
}
