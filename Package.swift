// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "HammerOfThor",
  platforms: [.macOS(.v14)],
  products: [.executable(name: "HammerOfThor", targets: ["HammerOfThor"])],
  targets: [
    .target(name: "GameCore", linkerSettings: [.linkedLibrary("sqlite3")]),
    .executableTarget(name: "HammerOfThor", dependencies: ["GameCore"], resources: [.copy("Art")]),
    .testTarget(name: "GameCoreTests", dependencies: ["GameCore"], path: "tests/GameCoreTests"),
  ]
)
