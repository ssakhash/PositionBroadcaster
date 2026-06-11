# Position Broadcaster

Position Broadcaster is an iPhone app for collecting ground-truth position from the device GPS and publishing it to your own broker-backed pipeline for later processing.

The public repo is intentionally vendor-neutral. The app UI talks about a configured broker, while the v1 setup guide below shows one practical path using AWS IoT Core.

## What It Does

- Captures precise latitude, longitude, altitude, and timestamps from Core Location
- Supports foreground and background location streaming while a session is active
- Publishes position updates with MQTT QoS 1 acknowledgements
- Generates a stable device identity for per-device telemetry streams
- Keeps broker settings and certificate material out of git by design

## Screenshots

Telemetry values in the screenshots below are intentionally redacted.

<p align="center">
  <img src="docs/images/position-broadcaster-idle-redacted.png" alt="Position Broadcaster idle state" width="280" />
  <img src="docs/images/position-broadcaster-active-redacted.png" alt="Position Broadcaster active state" width="280" />
</p>

## Project Layout

- `PositionBroadcaster/`: iOS app target, SwiftUI screens, location service, and MQTT connection wiring
- `Packages/PositionBroadcasterCore/`: shared models, connection state logic, config loading, identity generation, and tests
- `Config/`: tracked defaults and example local configuration
- `Scripts/stage-local-secrets.sh`: build-time secret staging into the app bundle
- `Scripts/audit-public-release.sh`: release audit for secret leakage, vendor references, and ignored-path coverage

## Security Posture

- Live broker settings are not tracked.
- Client certificates, private keys, and root CA files are not tracked.
- `Config/LocalSecrets.xcconfig` is ignored by git.
- `Config/LocalSecrets/` is ignored by git.
- `Config/*.local.xcconfig` is ignored for developer-specific local overrides or notes.
- `Vendor.noindex/` is ignored so local dependency experiments do not become part of the public repo.
- The app build fails fast if the required local broker settings or certificate files are missing.

## After Cloning

The public repo contains the full app code path, but it does not include the private files that point the app at a real broker. After cloning, you can recreate those ignored local files in your own checkout and run the same app behavior with your own infrastructure and credentials.

To match the same runtime behavior as this private working copy, you need your own equivalents of the ignored files below:

- `Config/LocalSecrets.xcconfig`: local broker endpoint, topic, and certificate filenames
- `Config/LocalSecrets/`: local certificate, private key, and root CA files copied into the app bundle at build time
- `Config/*.local.xcconfig`: optional personal overrides or notes; not required by the app today

These paths are intentionally ignored by `.gitignore` and must never be committed, even to a fork.

## Local Private Setup

1. Copy `Config/LocalSecrets.example.xcconfig` to `Config/LocalSecrets.xcconfig`.
2. Update these required values:
   - `PB_MQTT_ENDPOINT`
   - `PB_MQTT_TOPIC`
   - `PB_CLIENT_CERT_FILE`
   - `PB_PRIVATE_KEY_FILE`
   - `PB_ROOT_CA_FILE`
3. Create `Config/LocalSecrets/` locally if it does not already exist in your checkout.
4. Place your own certificate, private key, and root CA files in `Config/LocalSecrets/`.
5. Make sure the filenames in `Config/LocalSecrets.xcconfig` exactly match the files you placed in `Config/LocalSecrets/`.
6. Open `PositionBroadcaster.xcodeproj` in Xcode.
7. Let Xcode resolve the pinned Swift packages from GitHub the first time you open or build the project.
8. Build and run on an iPhone with location permissions enabled.

The build script copies the local certificate material into the built app bundle at compile time. Nothing under `Config/LocalSecrets/` should ever be committed.

"Same app performance" here means the same app code path, publish cadence, QoS 1 acknowledgements, and background location behavior. It does not mean public clones get access to this repo's private AWS endpoint, MQTT topic, or certificate set. Each contributor must provide their own broker-backed infrastructure and credentials.

## Ignored Local Files

- `Config/LocalSecrets.xcconfig`
  This file supplies the local `PB_*` values that the app reads at build time. It is excluded from Git because it contains private endpoint and topic information.
- `Config/LocalSecrets/`
  This directory holds the client certificate, private key, and root CA used for mutual TLS. It is excluded from Git because it contains private credential material.
- `Config/*.local.xcconfig`
  These files are reserved for personal machine-specific overrides or scratch config. They are ignored so contributors can keep private local settings without affecting the public repo.
- `Vendor.noindex/`
  This directory is ignored so any local dependency checkouts or experiments stay private. The public project resolves its AWS dependencies from pinned GitHub package references instead.

## AWS IoT Core Example

If you want to use AWS IoT Core for the first release:

1. Provision an IoT thing and client certificate in your AWS account.
2. Attach a policy that allows connect and publish to the topic you choose.
3. Download the client certificate, private key, and root CA.
4. Put those files in `Config/LocalSecrets/`.
5. Set `PB_MQTT_ENDPOINT` to your AWS IoT data endpoint.
6. Set `PB_MQTT_TOPIC` to the topic your downstream processing expects.

The app does not ship with a default endpoint, default topic, or shared certificate set.

## Dependency Resolution

The public project resolves these pinned Swift packages from GitHub:

- `aws-iot-device-sdk-swift` at `v1.0.0`
- `aws-crt-swift` at `v0.62.0`

Xcode fetches them automatically during the first package resolution or build.

## Build And Test

Run the package tests:

```bash
swift test --package-path Packages/PositionBroadcasterCore
```

Build the iOS app without signing:

```bash
xcodebuild -project PositionBroadcaster.xcodeproj \
  -scheme PositionBroadcaster \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /private/tmp/PositionBroadcasterDerived \
  CODE_SIGNING_ALLOWED=NO build
```

Run the public release audit:

```bash
sh Scripts/audit-public-release.sh
```

## Notes

- The app currently targets iOS 17 and uses SwiftUI plus Core Location.
- The repository is prepared for open-source publication under Apache-2.0.
