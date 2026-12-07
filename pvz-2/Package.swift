// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlantsVsZombies2",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "PvZ2Core", targets: ["PvZ2Core"]),
        .library(name: "PvZ2Storage", targets: ["PvZ2Storage"]),
        .library(name: "PvZ2Audio", targets: ["PvZ2Audio"]),
        .library(name: "PvZ2Renderer", targets: ["PvZ2Renderer"]),
        .executable(name: "PlantsVsZombies2App", targets: ["PvZ2App"]),
        .executable(name: "pvz2", targets: ["PvZ2CLI"])
    ],
    targets: [
        .target(
            name: "PvZ2Core",
            dependencies: []
        ),
        .target(
            name: "PvZ2Storage",
            dependencies: ["PvZ2Core"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "PvZ2Audio",
            dependencies: ["PvZ2Core"],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox")
            ]
        ),
        .target(
            name: "PvZ2Renderer",
            dependencies: ["PvZ2Core"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "PvZ2App",
            dependencies: [
                "PvZ2Core",
                "PvZ2Storage",
                "PvZ2Audio",
                "PvZ2Renderer"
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
            name: "PvZ2CLI",
            dependencies: [
                "PvZ2Core",
                "PvZ2Storage",
                "PvZ2Audio",
                "PvZ2Renderer"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "PvZ2Tests",
            dependencies: [
                "PvZ2Core",
                "PvZ2Storage",
                "PvZ2Audio",
                "PvZ2Renderer"
            ]
        )
    ]
)
