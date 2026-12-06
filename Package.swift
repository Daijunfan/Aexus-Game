// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "TempleCollection", platforms: [.macOS(.v14)], products: [.executable(name:"FireboyWatergirlApp", targets:["TempleCollection"])], targets:[.executableTarget(name:"TempleCollection")])
