// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FireboyWatergirl",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "TempleCore", targets: ["TempleCore"]),
        .library(name: "TempleLevels", targets: ["TempleLevels"]),
        .library(name: "TempleRenderer", targets: ["TempleRenderer"]),
        .library(name: "TempleAudio", targets: ["TempleAudio"]),
        .library(name: "TempleStorage", targets: ["TempleStorage"]),
        .executable(name: "FireboyWatergirlApp", targets: ["TempleApp"]),
        .executable(name: "fireboy-watergirl", targets: ["TempleCLI"])
    ],
    targets: [
        .target(
            name: "TempleCore",
            dependencies: []
        ),
        .target(
            name: "TempleLevels",
            dependencies: ["TempleCore"]
        ),
        .target(
            name: "TempleRenderer",
            dependencies: ["TempleCore", "TempleLevels"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO")
            ]
        ),
        .target(
            name: "TempleAudio",
            dependencies: ["TempleCore"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        ),
        .target(
            name: "TempleStorage",
            dependencies: ["TempleCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "TempleApp",
            dependencies: [
                "TempleCore",
                "TempleLevels",
                "TempleRenderer",
                "TempleAudio",
                "TempleStorage"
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
            name: "TempleCLI",
            dependencies: [
                "TempleCore",
                "TempleLevels",
                "TempleRenderer",
                "TempleAudio",
                "TempleStorage"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "TempleTests",
            dependencies: [
                "TempleCore",
                "TempleLevels",
                "TempleRenderer",
                "TempleAudio",
                "TempleStorage"
            ]
        )
    ]
)
