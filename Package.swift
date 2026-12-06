// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PvZHybrid",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "PvZHybridCore", targets: ["PvZHybridCore"]),
        .library(name: "PvZHybridStorage", targets: ["PvZHybridStorage"]),
        .library(name: "PvZHybridArt", targets: ["PvZHybridArt"]),
        .library(name: "PvZHybridAudio", targets: ["PvZHybridAudio"]),
        .library(name: "PvZHybridUI", targets: ["PvZHybridUI"]),
        .executable(name: "PvZHybrid", targets: ["PvZHybridApp"]),
        .executable(name: "pvz-hybrid", targets: ["PvZHybridCLI"])
    ],
    targets: [
        .target(
            name: "PvZHybridCore",
            dependencies: []
        ),
        .target(
            name: "PvZHybridStorage",
            dependencies: ["PvZHybridCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "PvZHybridArt",
            dependencies: ["PvZHybridCore", "PvZHybridStorage"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO"),
                .linkedFramework("QuartzCore")
            ]
        ),
        .target(
            name: "PvZHybridAudio",
            dependencies: ["PvZHybridCore"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        ),
        .target(
            name: "PvZHybridUI",
            dependencies: [
                "PvZHybridCore",
                "PvZHybridStorage",
                "PvZHybridArt",
                "PvZHybridAudio"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("Metal"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "PvZHybridApp",
            dependencies: [
                "PvZHybridCore",
                "PvZHybridStorage",
                "PvZHybridArt",
                "PvZHybridAudio",
                "PvZHybridUI"
            ]
        ),
        .executableTarget(
            name: "PvZHybridCLI",
            dependencies: [
                "PvZHybridCore",
                "PvZHybridStorage",
                "PvZHybridArt",
                "PvZHybridAudio",
                "PvZHybridUI"
            ]
        ),
        .testTarget(
            name: "PvZHybridTests",
            dependencies: [
                "PvZHybridCore",
                "PvZHybridStorage",
                "PvZHybridArt",
                "PvZHybridAudio",
                "PvZHybridUI"
            ]
        )
    ]
)
