// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "MiniWarriors",
  platforms: [.macOS(.v13)],
  products: [.executable(name: "MiniWarriorsApp", targets: ["MiniWarriors"])],
  targets: [
    .executableTarget(name: "MiniWarriors", resources: [.copy("Art")]),
    .testTarget(name: "MiniWarriorsTests", dependencies: ["MiniWarriors"]),
  ]
)
