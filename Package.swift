// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "DadNMe", platforms: [.macOS(.v14)], products: [
 .executable(name: "DadNMe", targets: ["DadNMeApp"])
], targets: [.executableTarget(name: "DadNMeApp", linkerSettings: [
 .linkedFramework("AppKit"), .linkedFramework("WebKit"),
 .linkedFramework("AVFoundation"), .linkedFramework("GameController"),
 .linkedFramework("CryptoKit")
])])
