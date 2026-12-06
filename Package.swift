// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "FlashBrawlers", platforms: [.macOS(.v14)], products: [.executable(name: "flash-brawlers", targets: ["FlashBrawlers"])], targets: [.executableTarget(name: "FlashBrawlers")])
