// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "MiniWarriors", platforms: [.macOS(.v13)], products: [.executable(name: "MiniWarriorsApp", targets: ["MiniWarriors"])], targets: [.executableTarget(name: "MiniWarriors", linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("CoreGraphics"), .linkedFramework("ImageIO"), .linkedLibrary("sqlite3")]), .testTarget(name: "MiniWarriorsTests", dependencies: ["MiniWarriors"])])
