// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "TeXUtilities",
  platforms: [.macOS(.v14)],
  products: [.library(name: "TeXUtilities", targets: ["TeXUtilities"])],
  targets: [
    .target(
      name: "TeXUtilities",
      swiftSettings: [
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("StrictConcurrency"),
        .enableExperimentalFeature("Embedded", .when(platforms: [.wasi])),
        .define("CLIENT", .when(platforms: [.wasi])),
        .define(
          "SERVER",
          .when(platforms: [.macOS, .linux, .windows, .iOS, .tvOS, .watchOS, .visionOS])),
      ]
    ),
    .testTarget(name: "TeXUtilitiesTests", dependencies: ["TeXUtilities"]),
  ]
)
