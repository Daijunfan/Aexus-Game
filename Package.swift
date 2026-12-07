// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DoubleEdged",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "DoubleEdgedCore", targets: ["DoubleEdgedCore"]),
        .library(name: "DoubleEdgedArt", targets: ["DoubleEdgedArt"]),
        .executable(name: "DoubleEdgedApp", targets: ["DoubleEdgedApp"]),
        .executable(name: "double-edged", targets: ["DoubleEdgedCLI"])
    ],
    targets: [
        .target(
            name: "DoubleEdgedCore",
            path: "Sources/DoubleEdgedCore"
        ),
        .target(
            name: "DoubleEdgedArt",
            dependencies: ["DoubleEdgedCore"],
            path: "Sources/DoubleEdgedArt"
        ),
        .executableTarget(
            name: "DoubleEdgedApp",
            dependencies: [
                "DoubleEdgedCore",
                "DoubleEdgedArt"
            ],
            path: "Sources/DoubleEdgedApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("WebKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "DoubleEdgedCLI",
            dependencies: [
                "DoubleEdgedCore",
                "DoubleEdgedArt"
            ],
            path: "Sources/DoubleEdgedCLI",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation")
            ]
        ),
        .testTarget(
            name: "DoubleEdgedTests",
            dependencies: [
                "DoubleEdgedCore",
                "DoubleEdgedArt"
            ],
            path: "Tests/DoubleEdgedTests"
        )
    ]
)
