import Testing
import Foundation
import AppKit
import CoreGraphics
import ImageIO
import OldGamesCore
import OldGamesStorage
import OldGamesDiscovery
import OldGamesArt
import OldGamesUI

// MARK: - Thread-Safe Progress Collector for Swift 6 Strict Concurrency

private final class LockedBuildProgressCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var collected: [GameBuildUpdate] = []

    func append(_ update: GameBuildUpdate) {
        lock.lock()
        collected.append(update)
        lock.unlock()
    }

    func snapshot() -> [GameBuildUpdate] {
        lock.lock()
        defer { lock.unlock() }
        return collected
    }
}

// MARK: - T11 End-to-End Plug-and-Play, Build Pipeline & 2x Retina Snapshot Integration Suite

@Suite("PlugAndPlayIntegrationTestSuite", .serialized)
struct PlugAndPlayIntegrationTestSuite {

    // MARK: 1. Tier-A Zero-Config & Tier-B Manifest Discovery + Directory Exclusions

    @Test("Tier-A zero-config and Tier-B manifest discovery with strict exclusions")
    func plugAndPlayTierAAndTierBDiscoveryAndExclusions() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory
            .appendingPathComponent("old-games-t11-discovery-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let gamesRoot = tempRoot.appendingPathComponent("old-games", isDirectory: true)
        let appsRoot = tempRoot.appendingPathComponent("Applications", isDirectory: true)
        let cliBinRoot = tempRoot.appendingPathComponent("bin", isDirectory: true)
        try fm.createDirectory(at: gamesRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: appsRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: cliBinRoot, withIntermediateDirectories: true)

        // Non-game directories that MUST be ignored by GameDirectoryInspector & GameLibraryScanner
        let excludedDirs = [
            gamesRoot.appendingPathComponent("old-games-hub", isDirectory: true),
            gamesRoot.appendingPathComponent("Discussion", isDirectory: true),
            gamesRoot.appendingPathComponent("Discussion_V2", isDirectory: true),
            gamesRoot.appendingPathComponent(".hidden-prototype", isDirectory: true),
            gamesRoot.appendingPathComponent("random-notes", isDirectory: true)
        ]
        for dir in excludedDirs {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            if dir.lastPathComponent == "old-games-hub" || dir.lastPathComponent == ".hidden-prototype" {
                try "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"Ignored\")\n"
                    .write(to: dir.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
            }
        }

        // Tier-A Zero-Config Game Directory (installed in temp Applications + CLI in temp bin)
        let tierADir = gamesRoot.appendingPathComponent("galaga-1981", isDirectory: true)
        let tierAScriptsDir = tierADir.appendingPathComponent("scripts", isDirectory: true)
        try fm.createDirectory(at: tierAScriptsDir, withIntermediateDirectories: true)

        let tierAPackageSwift = """
        // swift-tools-version: 6.0
        import PackageDescription
        let package = Package(
            name: "GalagaArcade",
            platforms: [.macOS(.v14)],
            products: [
                .executable(name: "GalagaApp", targets: ["GalagaApp"]),
                .executable(name: "galaga", targets: ["GalagaCLI"])
            ],
            targets: [
                .executableTarget(
                    name: "GalagaApp",
                    linkerSettings: [
                        .linkedFramework("Metal"),
                        .linkedFramework("GameController")
                    ]
                ),
                .executableTarget(name: "GalagaCLI")
            ]
        )
        """
        try tierAPackageSwift.write(to: tierADir.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)

        let tierAPackageScript = """
        #!/bin/zsh
        set -euo pipefail
        APP_BUNDLE_NAME="Galaga Arcade.app"
        DEST_APP="\(appsRoot.path)/$APP_BUNDLE_NAME"
        CLI_DEST="\(cliBinRoot.path)/galaga"
        # CFBundleIdentifier: com.oldgames.galaga
        # LSApplicationCategoryType: public.app-category.action-games
        echo "[1/2] Building Galaga..."
        echo "[2/2] Done."
        """
        let tierAScriptURL = tierAScriptsDir.appendingPathComponent("package_app.sh")
        try tierAPackageScript.write(to: tierAScriptURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tierAScriptURL.path)

        let tierAReadme = """
        # Galaga 1981 (Native macOS Remake)

        Crisp 120Hz Metal starfield shooter with dual-fighter capture mechanics and arcade Z80 timing.

        ## Architecture
        - **GalagaCore**: Deterministic 60.61Hz formation dive trajectories.
        - **GalagaAudio**: Namco 3-channel waveform sound generator.

        ## Controls
        | Action | Keyboard | Controller |
        | --- | --- | --- |
        | Move Fighter | Left / Right | D-Pad |
        | Fire Dual Blaster | Space | A Button |
        """
        try tierAReadme.write(to: tierADir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)

        // Pre-install Galaga Arcade.app in temp Applications & CLI binary in temp bin
        let galagaAppMacOS = appsRoot
            .appendingPathComponent("Galaga Arcade.app/Contents/MacOS", isDirectory: true)
        try fm.createDirectory(at: galagaAppMacOS, withIntermediateDirectories: true)
        let galagaExecURL = galagaAppMacOS.appendingPathComponent("GalagaApp")
        try "#!/bin/zsh\nexit 0\n".write(to: galagaExecURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: galagaExecURL.path)

        let galagaPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleDisplayName</key>
            <string>Galaga 1981</string>
            <key>CFBundleExecutable</key>
            <string>GalagaApp</string>
            <key>CFBundleIdentifier</key>
            <string>com.oldgames.galaga</string>
            <key>CFBundleShortVersionString</key>
            <string>1.2.0</string>
        </dict>
        </plist>
        """
        try galagaPlist.write(
            to: appsRoot.appendingPathComponent("Galaga Arcade.app/Contents/Info.plist"),
            atomically: true,
            encoding: .utf8
        )

        let galagaCLIURL = cliBinRoot.appendingPathComponent("galaga")
        try "#!/bin/zsh\nexit 0\n".write(to: galagaCLIURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: galagaCLIURL.path)

        // Tier-B Manifest Game Directory (source-only, not yet installed in Applications)
        let tierBDir = gamesRoot.appendingPathComponent("tetris-dx", isDirectory: true)
        let tierBScriptsDir = tierBDir.appendingPathComponent("scripts", isDirectory: true)
        try fm.createDirectory(at: tierBScriptsDir, withIntermediateDirectories: true)

        let tierBManifest = """
        {
          "id": "tetris-dx",
          "title": "Tetris DX",
          "subtitle": "1989 Falling-Block Marathon",
          "tagline": "Super Rotation System, 120Hz lock-delay precision, and chiptune korobeiniki synth.",
          "releaseYear": 1989,
          "version": "2.0.0",
          "developer": "Old Games Studio",
          "category": "cooperativePuzzle",
          "playersBadge": "1–2 Players Versus",
          "frameRateBadge": "120 Hz",
          "engineBadge": "Swift 6 · Metal",
          "controllerSupport": true,
          "accentHex": "#FF9F0A",
          "secondaryAccentHex": "#30D158",
          "appBundleName": "Tetris DX.app",
          "bundleIdentifier": "com.oldgames.tetrisdx",
          "cliExecutableName": "tetris-dx",
          "packageScript": "scripts/package_app.sh"
        }
        """
        try tierBManifest.write(to: tierBDir.appendingPathComponent("old-game.json"), atomically: true, encoding: .utf8)

        let tierBScriptURL = tierBScriptsDir.appendingPathComponent("package_app.sh")
        try "#!/bin/zsh\necho \"[1/1] Ready\"\n".write(to: tierBScriptURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tierBScriptURL.path)

        // Validate individual directories against OLD_GAMES_SPEC.md
        let tierAReport = GameDirectoryInspector.validateDirectory(at: tierADir)
        #expect(tierAReport.isValidGameDirectory)
        #expect(tierAReport.tier == "zero-config-convention")

        let tierBReport = GameDirectoryInspector.validateDirectory(at: tierBDir)
        #expect(tierBReport.isValidGameDirectory)
        #expect(tierBReport.tier == "manifest+convention")

        #expect(GameDirectoryInspector.inspectGameDirectory(at: gamesRoot.appendingPathComponent("old-games-hub")) == nil)
        #expect(GameDirectoryInspector.inspectGameDirectory(at: gamesRoot.appendingPathComponent("Discussion")) == nil)
        #expect(GameDirectoryInspector.inspectGameDirectory(at: gamesRoot.appendingPathComponent("Discussion_V2")) == nil)

        // Scan complete library with isolated SQLite WAL database
        let dbPath = tempRoot.appendingPathComponent("hub-test.sqlite3").path
        let db = try HubDatabase(databasePath: dbPath)
        db.setFavorite(true, for: "tetris-dx")

        let scanner = GameLibraryScanner(
            gamesRootURL: gamesRoot,
            applicationsDirectories: [appsRoot],
            cliBinDirectory: cliBinRoot
        )
        let scanResult = scanner.scan(database: db)

        #expect(scanResult.games.count == 2)

        let galaga = try #require(scanResult.games.first(where: { $0.id == "galaga-1981" }))
        #expect(galaga.installState.isInstalled)
        #expect(galaga.controllerSupport)
        #expect(galaga.installedCLIBinaryPath != nil)

        let tetris = try #require(scanResult.games.first(where: { $0.id == "tetris-dx" }))
        #expect(!tetris.installState.isInstalled)
        #expect(tetris.installState.badgeText == "SOURCE READY")
        #expect(tetris.releaseYear == 1989)
        #expect(tetris.category == .cooperativePuzzle)
        #expect(tetris.isFavorite)
    }

    // MARK: 2. Live GameBuildCoordinator + Self-Test Launch + HubDatabase Build Log Verification

    @Test("Live GameBuildCoordinator [1/4]..[4/4] progress streaming, repo cleanup, and build log persistence")
    func liveBackgroundBuildCoordinatorAndSelfTestVerification() async throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory
            .appendingPathComponent("old-games-t11-build-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let gamesRoot = tempRoot.appendingPathComponent("games", isDirectory: true)
        let appsRoot = tempRoot.appendingPathComponent("Applications", isDirectory: true)
        let cliBinRoot = tempRoot.appendingPathComponent("bin", isDirectory: true)
        let mockGameDir = gamesRoot.appendingPathComponent("mock-contra", isDirectory: true)
        let scriptsDir = mockGameDir.appendingPathComponent("scripts", isDirectory: true)
        try fm.createDirectory(at: scriptsDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: appsRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: cliBinRoot, withIntermediateDirectories: true)

        let mockManifest = """
        {
          "id": "mock-contra",
          "title": "Mock Contra",
          "subtitle": "1987 Run-and-Gun Test Fixture",
          "tagline": "Fast isolated build pipeline verification fixture.",
          "releaseYear": 1987,
          "category": "arcadeAction",
          "appBundleName": "Mock Contra.app",
          "bundleIdentifier": "com.oldgames.mockcontra",
          "packageScript": "scripts/package_app.sh"
        }
        """
        try mockManifest.write(to: mockGameDir.appendingPathComponent("old-game.json"), atomically: true, encoding: .utf8)

        let targetAppDir = appsRoot.appendingPathComponent("Mock Contra.app", isDirectory: true)
        let mockScript = """
        #!/bin/zsh
        set -euo pipefail
        DEST_APP="\(targetAppDir.path)"
        echo "[1/4] Preparing clean staging directory..."
        mkdir -p "\(mockGameDir.path)/.build"
        echo "temp-artifact" > "\(mockGameDir.path)/.build/transient.txt"
        echo "[2/4] Compiling mock release executable..."
        mkdir -p "$DEST_APP/Contents/MacOS" "$DEST_APP/Contents/Resources"
        cat > "$DEST_APP/Contents/MacOS/MockContraApp" << 'EXEC'
        #!/bin/zsh
        if [[ "${1:-}" == "--self-test" ]]; then
            echo "MOCK_SELF_TEST_OK"
            exit 0
        fi
        exit 0
        EXEC
        chmod +x "$DEST_APP/Contents/MacOS/MockContraApp"
        echo "[3/4] Writing Info.plist metadata..."
        cat > "$DEST_APP/Contents/Info.plist" << 'PLIST'
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleDisplayName</key>
            <string>Mock Contra</string>
            <key>CFBundleExecutable</key>
            <string>MockContraApp</string>
            <key>CFBundleIdentifier</key>
            <string>com.oldgames.mockcontra</string>
            <key>CFBundleShortVersionString</key>
            <string>1.0.0</string>
        </dict>
        </plist>
        PLIST
        echo "[4/4] Verifying packaged bundle..."
        "$DEST_APP/Contents/MacOS/MockContraApp" --self-test
        """
        let scriptURL = scriptsDir.appendingPathComponent("package_app.sh")
        try mockScript.write(to: scriptURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let initialGame = try #require(
            GameDirectoryInspector.inspectGameDirectory(
                at: mockGameDir,
                applicationsDirectories: [appsRoot],
                cliBinDirectory: cliBinRoot
            )
        )
        #expect(!initialGame.installState.isInstalled)

        let db = try HubDatabase(databasePath: tempRoot.appendingPathComponent("build-test.sqlite3").path)
        let buildCoordinator = GameBuildCoordinator()
        let collector = LockedBuildProgressCollector()

        let outcome = await buildCoordinator.buildAndInstall(
            game: initialGame,
            database: db
        ) { [collector] update in
            collector.append(update)
        }

        #expect(outcome.succeeded)
        #expect(outcome.exitCode == 0)
        #expect(outcome.installedAppPath == targetAppDir.standardizedFileURL.path)
        #expect(outcome.logOutput.contains("[1/4]"))
        #expect(outcome.logOutput.contains("[4/4]"))
        #expect(outcome.logOutput.contains("MOCK_SELF_TEST_OK"))

        // Verify transient .build inside the sibling game repository was automatically removed after install
        #expect(!fm.fileExists(atPath: mockGameDir.appendingPathComponent(".build").path))

        // Verify monotonic progress updates reaching 1.0
        let updates = collector.snapshot()
        #expect(updates.count >= 4)
        var previousProgress = 0.0
        for item in updates {
            #expect(item.progress >= previousProgress)
            previousProgress = item.progress
        }
        #expect(updates.last?.progress == 1.0)

        // Verify HubDatabase persisted the build log record
        let savedLog = try #require(db.latestBuildLog(for: "mock-contra"))
        #expect(savedLog.succeeded)
        #expect(savedLog.logTail.contains("[4/4]"))

        // Re-inspect after build -> now marked Installed, and verify silent --self-test launch
        let postBuildGame = try #require(
            GameDirectoryInspector.inspectGameDirectory(
                at: mockGameDir,
                applicationsDirectories: [appsRoot],
                cliBinDirectory: cliBinRoot
            )
        )
        #expect(postBuildGame.installState.isInstalled)

        await MainActor.run {
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
        }
        let launchCoordinator = await GameLaunchCoordinator()
        let selfTestPassed = try await launchCoordinator.launch(
            game: postBuildGame,
            database: db,
            selfTestOnly: true
        )
        #expect(selfTestPassed)
    }

    // MARK: 3. Silent 2x Retina Offscreen Snapshot Rendering (.aqua & .darkAqua)

    @MainActor
    @Test("OffscreenSnapshotRenderer 2x Retina Light (.aqua) and Dark (.darkAqua) PNG verification")
    func offscreenRetinaSnapshotsLightAndDarkVerification() throws {
        _ = NSApplication.shared.setActivationPolicy(.prohibited)

        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory
            .appendingPathComponent("old-games-t11-snapshots-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let db = try HubDatabase(databasePath: tempRoot.appendingPathComponent("snapshots.sqlite3").path)
        let scanner = GameLibraryScanner()
        let store = HubStoreViewModel(
            database: db,
            scanner: scanner,
            enableLiveWatchers: false
        )

        let logicalSize = CGSize(width: 1200, height: 800)
        let scale: CGFloat = 2.0
        let lightPNG = tempRoot.appendingPathComponent("discover_light_2x.png")
        let darkPNG = tempRoot.appendingPathComponent("discover_dark_2x.png")

        try OffscreenSnapshotRenderer.renderSnapshot(
            scene: .discover,
            store: store,
            isDark: false,
            outputURL: lightPNG,
            logicalSize: logicalSize,
            scale: scale
        )

        try OffscreenSnapshotRenderer.renderSnapshot(
            scene: .discover,
            store: store,
            isDark: true,
            outputURL: darkPNG,
            logicalSize: logicalSize,
            scale: scale
        )

        let lightStats = try Self.inspectPNGPixelMetrics(at: lightPNG)
        let darkStats = try Self.inspectPNGPixelMetrics(at: darkPNG)

        // Exact 2x Retina pixel dimensions (1200x800 @2x -> 2400x1600)
        #expect(lightStats.width == 2400)
        #expect(lightStats.height == 1600)
        #expect(darkStats.width == 2400)
        #expect(darkStats.height == 1600)

        // Non-trivial file size and rich visual pixel variance (non-flat render)
        #expect(lightStats.byteSize > 12_000)
        #expect(darkStats.byteSize > 12_000)
        #expect(lightStats.lumaStdDev > 0.04)
        #expect(darkStats.lumaStdDev > 0.04)
        #expect(lightStats.distinctQuantizedBuckets >= 24)
        #expect(darkStats.distinctQuantizedBuckets >= 24)

        // Light (.aqua) overall canvas should be measurably brighter than Dark (.darkAqua)
        #expect(lightStats.meanLuma > darkStats.meanLuma + 0.08)
    }

    // MARK: - Private Pixel Inspection Helper

    private struct PNGPixelMetrics: Sendable {
        let byteSize: Int
        let width: Int
        let height: Int
        let meanLuma: Double
        let lumaStdDev: Double
        let distinctQuantizedBuckets: Int
    }

    private static func inspectPNGPixelMetrics(at fileURL: URL) throws -> PNGPixelMetrics {
        let data = try Data(contentsOf: fileURL)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let cgImage = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))

        let sampleW = 120
        let sampleH = 80
        var rgba = [UInt8](repeating: 0, count: sampleW * sampleH * 4)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        let drew = rgba.withUnsafeMutableBytes { rawBuffer -> Bool in
            guard let baseAddress = rawBuffer.baseAddress,
                  let ctx = CGContext(
                      data: baseAddress,
                      width: sampleW,
                      height: sampleH,
                      bitsPerComponent: 8,
                      bytesPerRow: sampleW * 4,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return false
            }
            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleW, height: sampleH))
            return true
        }
        #expect(drew)

        let pixelCount = sampleW * sampleH
        var lumas: [Double] = []
        lumas.reserveCapacity(pixelCount)
        var buckets: Set<Int> = []

        for idx in 0..<pixelCount {
            let offset = idx * 4
            let r = Double(rgba[offset]) / 255.0
            let g = Double(rgba[offset + 1]) / 255.0
            let b = Double(rgba[offset + 2]) / 255.0
            let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
            lumas.append(luma)

            let qr = Int(rgba[offset] >> 5)
            let qg = Int(rgba[offset + 1] >> 5)
            let qb = Int(rgba[offset + 2] >> 5)
            buckets.insert((qr << 6) | (qg << 3) | qb)
        }

        let mean = lumas.reduce(0.0, +) / Double(max(1, pixelCount))
        let variance = lumas.reduce(0.0) { acc, val in
            let diff = val - mean
            return acc + diff * diff
        } / Double(max(1, pixelCount))

        return PNGPixelMetrics(
            byteSize: data.count,
            width: cgImage.width,
            height: cgImage.height,
            meanLuma: mean,
            lumaStdDev: variance.squareRoot(),
            distinctQuantizedBuckets: buckets.count
        )
    }
}
