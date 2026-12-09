// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OldGamesHub",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "OldGamesCore", targets: ["OldGamesCore"]),
        .library(name: "OldGamesStorage", targets: ["OldGamesStorage"]),
        .library(name: "OldGamesDiscovery", targets: ["OldGamesDiscovery"]),
        .library(name: "OldGamesArt", targets: ["OldGamesArt"]),
        .library(name: "OldGamesUI", targets: ["OldGamesUI"]),
        .executable(name: "OldGamesApp", targets: ["OldGamesApp"]),
        .executable(name: "old-games", targets: ["OldGamesCLI"])
    ],
    targets: [
        .target(
            name: "OldGamesCore",
            dependencies: []
        ),
        .target(
            name: "OldGamesStorage",
            dependencies: ["OldGamesCore"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "OldGamesDiscovery",
            dependencies: ["OldGamesCore", "OldGamesStorage"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreServices")
            ]
        ),
        .target(
            name: "OldGamesArt",
            dependencies: ["OldGamesCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO")
            ]
        ),
        .target(
            name: "OldGamesUI",
            dependencies: [
                "OldGamesCore",
                "OldGamesStorage",
                "OldGamesDiscovery",
                "OldGamesArt"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("GameController"),
                .linkedFramework("QuartzCore")
            ]
        ),
        .executableTarget(
            name: "OldGamesApp",
            dependencies: [
                "OldGamesCore",
                "OldGamesStorage",
                "OldGamesDiscovery",
                "OldGamesArt",
                "OldGamesUI"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("GameController")
            ]
        ),
        .executableTarget(
            name: "OldGamesCLI",
            dependencies: [
                "OldGamesCore",
                "OldGamesStorage",
                "OldGamesDiscovery",
                "OldGamesArt",
                "OldGamesUI"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ImageIO")
            ]
        ),
        .testTarget(
            name: "OldGamesTests",
            dependencies: [
                "OldGamesApp",
                "OldGamesCore",
                "OldGamesStorage",
                "OldGamesDiscovery",
                "OldGamesArt",
                "OldGamesUI"
            ]
        )
    ]
)
