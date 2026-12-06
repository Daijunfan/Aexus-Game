// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PvZFusion",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "FusionCore", targets: ["FusionCore"]),
        .library(name: "FusionStorage", targets: ["FusionStorage"]),
        .library(name: "FusionAssets", targets: ["FusionAssets"]),
        .library(name: "FusionAudio", targets: ["FusionAudio"]),
        .library(name: "FusionUI", targets: ["FusionUI"]),
        .executable(name: "PvZFusionApp", targets: ["PvZFusionApp"]),
        .executable(name: "pvz-fusion", targets: ["PvZFusionCLI"])
    ],
    targets: [
        .target(
            name: "FusionCore",
            dependencies: []
        ),
        .target(
            name: "FusionStorage",
            dependencies: ["FusionCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "FusionAssets",
            dependencies: ["FusionCore"],
            exclude: ["Resources"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .target(
            name: "FusionAudio",
            dependencies: ["FusionCore", "FusionAssets"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        ),
        .target(
            name: "FusionUI",
            dependencies: [
                "FusionCore",
                "FusionStorage",
                "FusionAssets",
                "FusionAudio"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("Metal"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "PvZFusionApp",
            dependencies: [
                "FusionCore",
                "FusionStorage",
                "FusionAssets",
                "FusionAudio",
                "FusionUI"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("AVFoundation"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "PvZFusionCLI",
            dependencies: [
                "FusionCore",
                "FusionStorage",
                "FusionAssets",
                "FusionAudio",
                "FusionUI"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO"),
                .linkedFramework("AVFoundation"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "PvZFusionTests",
            dependencies: [
                "FusionCore",
                "FusionStorage",
                "FusionAssets",
                "FusionAudio",
                "FusionUI"
            ]
        )
    ]
)
