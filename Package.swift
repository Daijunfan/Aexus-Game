// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SuperMarioBros",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MarioCore", targets: ["MarioCore"]),
        .library(name: "MarioLevels", targets: ["MarioLevels"]),
        .library(name: "MarioSprites", targets: ["MarioSprites"]),
        .library(name: "MarioAudio", targets: ["MarioAudio"]),
        .library(name: "MarioStorage", targets: ["MarioStorage"]),
        .executable(name: "SuperMarioApp", targets: ["MarioApp"]),
        .executable(name: "super-mario", targets: ["MarioCLI"])
    ],
    targets: [
        .target(
            name: "MarioCore",
            dependencies: []
        ),
        .target(
            name: "MarioLevels",
            dependencies: ["MarioCore"]
        ),
        .target(
            name: "MarioSprites",
            dependencies: ["MarioCore"]
        ),
        .target(
            name: "MarioAudio",
            dependencies: ["MarioCore"]
        ),
        .target(
            name: "MarioStorage",
            dependencies: ["MarioCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "MarioApp",
            dependencies: [
                "MarioCore",
                "MarioLevels",
                "MarioSprites",
                "MarioAudio",
                "MarioStorage"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Metal"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("GameController"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "MarioCLI",
            dependencies: [
                "MarioCore",
                "MarioLevels",
                "MarioSprites",
                "MarioAudio",
                "MarioStorage"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "MarioTests",
            dependencies: [
                "MarioCore",
                "MarioLevels",
                "MarioSprites",
                "MarioAudio",
                "MarioStorage"
            ]
        )
    ]
)
