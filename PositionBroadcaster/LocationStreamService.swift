@preconcurrency import CoreLocation
import PositionBroadcasterCore
import Foundation

enum LocationStreamEvent {
  case authorizationChanged(String)
  case location(CLLocation)
  case error(String)
}

@MainActor
final class LocationStreamService: NSObject {
  var onEvent: ((LocationStreamEvent) -> Void)?

  private let manager = CLLocationManager()
  private var wantsStreaming = false
  private var requestedAlwaysAuthorization = false
  private var requestedTemporaryPrecision = false

  override init() {
    super.init()
    manager.delegate = self
    manager.activityType = .otherNavigation
    manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    manager.distanceFilter = kCLDistanceFilterNone
    manager.pausesLocationUpdatesAutomatically = false
    manager.allowsBackgroundLocationUpdates = true
    manager.showsBackgroundLocationIndicator = true
  }

  func startStreaming() {
    wantsStreaming = true
    handleAuthorization(manager.authorizationStatus)
  }

  func stopStreaming() {
    wantsStreaming = false
    manager.stopUpdatingLocation()
    requestedTemporaryPrecision = false
  }

  private func handleUpdatedLocations(_ locations: [CLLocation]) {
    for location in locations where location.horizontalAccuracy >= 0 {
      onEvent?(.location(location))
    }
  }
}

extension LocationStreamService: CLLocationManagerDelegate {
  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    Task { @MainActor [weak self] in
      self?.handleAuthorization(manager.authorizationStatus)
    }
  }

  nonisolated func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    Task { @MainActor [weak self] in
      self?.handleUpdatedLocations(locations)
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    Task { @MainActor [weak self] in
      self?.onEvent?(.error(error.localizedDescription))
    }
  }
}

@MainActor
private extension LocationStreamService {
  private func handleAuthorization(_ status: CLAuthorizationStatus) {
    switch status {
    case .notDetermined:
      onEvent?(.authorizationChanged("Waiting for location permission."))
      if wantsStreaming {
        manager.requestWhenInUseAuthorization()
      }

    case .authorizedWhenInUse:
      onEvent?(
        .authorizationChanged(
          "Foreground location granted. Requesting Always access so streaming can continue in the background."
        )
      )

      if wantsStreaming {
        if !requestedAlwaysAuthorization {
          requestedAlwaysAuthorization = true
          manager.requestAlwaysAuthorization()
        }

        requestPreciseLocationIfNeeded()
        manager.startUpdatingLocation()
      }

    case .authorizedAlways:
      onEvent?(.authorizationChanged("Precise location active. Waiting for fresh position fixes."))

      if wantsStreaming {
        requestPreciseLocationIfNeeded()
        manager.startUpdatingLocation()
      }

    case .denied:
      onEvent?(
        .error(
          "Location access denied. Enable Always and Precise Location in Settings to capture ground-truth GPS in the background."
        )
      )

    case .restricted:
      onEvent?(.error("Location access is restricted on this device."))

    @unknown default:
      onEvent?(.error("Unknown location authorization state."))
    }
  }

  private func requestPreciseLocationIfNeeded() {
    guard !requestedTemporaryPrecision else { return }
    guard manager.accuracyAuthorization == .reducedAccuracy else { return }

    requestedTemporaryPrecision = true
    manager.requestTemporaryFullAccuracyAuthorization(
      withPurposeKey: AppConfig.temporaryPrecisionPurposeKey
    ) { [weak self] error in
      Task { @MainActor [weak self] in
        guard let self else { return }
        if let error {
          self.onEvent?(.error("Precise location request failed: \(error.localizedDescription)"))
        } else {
          self.onEvent?(.authorizationChanged("Precise location requested. Waiting for accurate fixes."))
        }
      }
    }
  }
}
