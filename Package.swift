// swift-tools-version: 6.0
import PackageDescription

let packNames = (1...20).map { "Pack" + ($0 < 10 ? "0" : "") + String($0) }
let arcadeTargets: [Target] = [.target(name: "OldGamesArcadeCore")] +
    packNames.map { .target(name: $0, dependencies: ["OldGamesArcadeCore"]) } +
    [.target(name: "OldGamesArcade", dependencies: [.target(name: "OldGamesArcadeCore")] + packNames.map { .target(name: $0) })]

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
    targets: arcadeTargets + [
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
            dependencies: ["OldGamesCore", "OldGamesStorage", "OldGamesArcade"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreServices")
            ]
        ),
        .target(
            name: "OldGamesArt",
            dependencies: ["OldGamesCore", "OldGamesArcade"],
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
                "OldGamesArcade",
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
                "OldGamesArcade",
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
                "OldGamesArcade",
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
                "OldGamesCore",
                "OldGamesArcade",
                "OldGamesStorage",
                "OldGamesDiscovery",
                "OldGamesArt",
                "OldGamesUI"
            ]
        )
    ]
)
