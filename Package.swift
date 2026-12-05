// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HoboBrawl",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "HoboCore", targets: ["HoboCore"]),
        .library(name: "HoboWorld", targets: ["HoboWorld"]),
        .library(name: "HoboRenderer", targets: ["HoboRenderer"]),
        .library(name: "HoboAudio", targets: ["HoboAudio"]),
        .library(name: "HoboStorage", targets: ["HoboStorage"]),
        .executable(name: "HoboBrawlApp", targets: ["HoboApp"]),
        .executable(name: "hobo-brawl", targets: ["HoboCLI"])
    ],
    targets: [
        .target(
            name: "HoboCore",
            dependencies: []
        ),
        .target(
            name: "HoboWorld",
            dependencies: ["HoboCore"]
        ),
        .target(
            name: "HoboRenderer",
            dependencies: ["HoboCore", "HoboWorld"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO")
            ]
        ),
        .target(
            name: "HoboAudio",
            dependencies: ["HoboCore"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        ),
        .target(
            name: "HoboStorage",
            dependencies: ["HoboCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "HoboApp",
            dependencies: [
                "HoboCore",
                "HoboWorld",
                "HoboRenderer",
                "HoboAudio",
                "HoboStorage"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "HoboCLI",
            dependencies: [
                "HoboCore",
                "HoboWorld",
                "HoboRenderer",
                "HoboAudio",
                "HoboStorage"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "HoboTests",
            dependencies: [
                "HoboCore",
                "HoboWorld",
                "HoboRenderer",
                "HoboAudio",
                "HoboStorage"
            ]
        )
    ]
)
