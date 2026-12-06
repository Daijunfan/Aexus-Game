// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarioCombat",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MarioCombatApp", targets: ["MarioCombatApp"]),
        .executable(name: "mario-combat", targets: ["MarioCombatCLI"])
    ],
    targets: [
        .target(
            name: "MarioCombatCore",
            path: "Sources/MarioCombatCore"
        ),
        .executableTarget(
            name: "MarioCombatApp",
            dependencies: ["MarioCombatCore"],
            path: "Sources/MarioCombatApp"
        ),
        .executableTarget(
            name: "MarioCombatCLI",
            dependencies: ["MarioCombatCore"],
            path: "Sources/MarioCombatCLI"
        ),
        .testTarget(
            name: "MarioCombatCoreTests",
            dependencies: ["MarioCombatCore"]
        )
    ],
    swiftLanguageModes: [.v6]
)
