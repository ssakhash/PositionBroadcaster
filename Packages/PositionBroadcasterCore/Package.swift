// swift-tools-version: 5.9

import PackageDescription

let package = Package(
  name: "PositionBroadcasterCore",
  platforms: [
    .iOS(.v17),
    .macOS(.v13),
  ],
  products: [
    .library(
      name: "PositionBroadcasterCore",
      targets: ["PositionBroadcasterCore"]
    )
  ],
  targets: [
    .target(
      name: "PositionBroadcasterCore"
    ),
    .testTarget(
      name: "PositionBroadcasterCoreTests",
      dependencies: ["PositionBroadcasterCore"]
    ),
  ]
)
