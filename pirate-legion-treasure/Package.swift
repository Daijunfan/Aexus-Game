// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PirateLegionTreasure",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PirateLegionTreasureApp", targets: ["MutinyApp"]),
        .executable(name: "pirate-legion-treasure", targets: ["MutinyCLI"])
    ],
    targets: [
        .executableTarget(
            name: "MutinyApp",
            dependencies: [],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("WebKit"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "MutinyCLI",
            dependencies: [],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "MutinyTests",
            dependencies: [],
            linkerSettings: [
                .linkedFramework("AVFoundation")
            ]
        )
    ]
)
