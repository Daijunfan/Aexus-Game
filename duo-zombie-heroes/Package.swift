// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "DuoZombieHeroes", platforms: [.macOS(.v14)], products: [.executable(name:"duo-zombie-heroes",targets:["DuoApp"])], targets:[.executableTarget(name:"DuoApp",path:"Sources/DuoApp")])
