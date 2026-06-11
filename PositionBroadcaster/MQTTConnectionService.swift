import AwsIotDeviceSdkSwift
import PositionBroadcasterCore
import Foundation

enum MQTTConnectionEvent {
  case connecting
  case connected
  case disconnected(String)
}

final class MQTTConnectionService {
  var onEvent: ((MQTTConnectionEvent) -> Void)?

  private let bundle: Bundle
  private var client: Mqtt5Client?
  private var currentClientID: String?
  private var hasStarted = false

  init(bundle: Bundle = .main) {
    self.bundle = bundle
  }

  func connectIfNeeded(clientIdentity: ClientIdentity) async {
    if currentClientID == clientIdentity.clientID, hasStarted {
      return
    }

    do {
      if client == nil || currentClientID != clientIdentity.clientID {
        client = try buildClient(clientIdentity: clientIdentity)
        currentClientID = clientIdentity.clientID
      }

      guard let client else { return }

      emit(.connecting)
      try client.start()
      hasStarted = true
    } catch {
      emit(.disconnected(String(describing: error)))
    }
  }

  func publish(_ payload: GPSPayload) async throws {
    guard let client else {
      throw MQTTConnectionError.clientNotReady
    }

    let configuration = try AppConfig.loadBrokerConfiguration(from: bundle)
    let payloadData = try JSONEncoder().encode(payload)
    _ = try await client.publish(
      publishPacket: PublishPacket(
        qos: .atLeastOnce,
        topic: configuration.publishTopic,
        payload: payloadData
      )
    )
  }

  private func buildClient(clientIdentity: ClientIdentity) throws -> Mqtt5Client {
    CommonRuntimeKit.initialize()
    let configuration = try AppConfig.loadBrokerConfiguration(from: bundle)
    let secretsDirectoryURL = try secretsDirectoryURL()

    let certificateData = try loadSecret(
      named: configuration.clientCertificateFile,
      from: secretsDirectoryURL
    )
    let privateKeyData = try loadSecret(
      named: configuration.privateKeyFile,
      from: secretsDirectoryURL
    )
    let rootCAData = try loadSecret(
      named: configuration.rootCAFile,
      from: secretsDirectoryURL
    )

    let builder = try Mqtt5ClientBuilder.mtlsFromData(
      endpoint: configuration.endpoint,
      certData: certificateData,
      keyData: privateKeyData
    )
    builder.withCaData(rootCAData)
    builder.withClientId(clientIdentity.clientID)
    builder.withSecitemLabels(
      certLabel: AppConfig.certificateLabel,
      keyLabel: AppConfig.privateKeyLabel
    )
    builder.withKeepAliveInterval(AppConfig.keepAliveInterval)
    builder.withAckTimeout(AppConfig.mqttAckTimeout)
    builder.withMinReconnectDelay(AppConfig.minReconnectDelay)
    builder.withMaxReconnectDelay(AppConfig.maxReconnectDelay)
    builder.withCallbacks(
      onLifecycleEventAttemptingConnect: { [weak self] _ in
        self?.emit(.connecting)
      },
      onLifecycleEventConnectionSuccess: { [weak self] _ in
        self?.emit(.connected)
      },
      onLifecycleEventConnectionFailure: { [weak self] failureData in
        self?.emit(.disconnected(failureData.crtError.message))
      },
      onLifecycleEventDisconnection: { [weak self] disconnectionData in
        self?.emit(.disconnected(disconnectionData.crtError.message))
      },
      onLifecycleEventStopped: { [weak self] _ in
        self?.emit(.disconnected("Connection stopped."))
      }
    )

    return try builder.build()
  }

  private func secretsDirectoryURL() throws -> URL {
    guard let resourceURL = bundle.resourceURL else {
      throw MQTTConnectionError.missingSecretsDirectory("Secrets")
    }

    let secretsDirectoryURL = resourceURL.appendingPathComponent("Secrets", isDirectory: true)
    guard FileManager.default.fileExists(atPath: secretsDirectoryURL.path) else {
      throw MQTTConnectionError.missingSecretsDirectory("Secrets")
    }

    return secretsDirectoryURL
  }

  private func loadSecret(named fileName: String, from directoryURL: URL) throws -> Data {
    let url = directoryURL.appendingPathComponent(fileName)
    guard FileManager.default.fileExists(atPath: url.path) else {
      throw MQTTConnectionError.missingResource(fileName)
    }

    return try Data(contentsOf: url)
  }

  private func emit(_ event: MQTTConnectionEvent) {
    onEvent?(event)
  }
}

enum MQTTConnectionError: Error, CustomStringConvertible {
  case clientNotReady
  case missingSecretsDirectory(String)
  case missingResource(String)

  var description: String {
    switch self {
    case .clientNotReady:
      return "MQTT client is not ready yet."
    case .missingSecretsDirectory(let directory):
      return "Missing bundled secrets directory: \(directory)"
    case .missingResource(let resource):
      return "Missing bundled secret resource: \(resource)"
    }
  }
}
