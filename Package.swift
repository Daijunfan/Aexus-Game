// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TankClassics",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "TankCore", targets: ["TankCore"]),
        .library(name: "TankRenderer", targets: ["TankRenderer"]),
        .executable(name: "TankClassicsApp", targets: ["TankApp"]),
        .executable(name: "tank-classics", targets: ["TankCLI"])
    ],
    targets: [
        .target(
            name: "TankCore",
            dependencies: []
        ),
        .target(
            name: "TankRenderer",
            dependencies: ["TankCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "TankApp",
            dependencies: ["TankCore", "TankRenderer"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("WebKit"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "TankCLI",
            dependencies: ["TankCore", "TankRenderer"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "TankTests",
            dependencies: ["TankCore", "TankRenderer"]
        )
    ]
)
