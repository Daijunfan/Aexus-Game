// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "HammerOfThor", platforms: [.macOS(.v14)], products: [.executable(name: "HammerOfThor", targets: ["HammerOfThor"])], targets: [.executableTarget(name: "HammerOfThor", dependencies: ["GameCore"]), .target(name: "GameCore", linkerSettings: [.linkedLibrary("sqlite3")]), .testTarget(name: "GameCoreTests", dependencies: ["GameCore"])])
