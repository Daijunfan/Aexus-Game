import Foundation
import AppKit
import CoreGraphics
import Testing
@testable import OldGamesCore
@testable import OldGamesStorage
@testable import OldGamesDiscovery
@testable import OldGamesArt
@testable import OldGamesUI

@Suite("Old Games Hub End-to-End Verification Suite")
struct OldGamesHubTests {

    // MARK: - 1. Real Workspace Discovery (super-mario & fireboy-watergirl)

    @Test("Auto-discovers real super-mario and fireboy-watergirl repositories while excluding old-games-hub")
    func realWorkspaceDiscovery() throws {
        let rootURL = URL(fileURLWithPath: HubConstants.defaultGamesRootPath)
        guard FileManager.default.fileExists(atPath: rootURL.path) else {
            return
        }

        let db = try HubDatabase(databasePath: ":memory:")
        let scanner = GameLibraryScanner(gamesRootURL: rootURL)
        let result = scanner.scan(database: db)

        let ids = Set(result.games.map(\.id))
        #expect(ids.contains("super-mario"))
        #expect(ids.contains("fireboy-watergirl"))
        #expect(!ids.contains("old-games-hub"))

        if let mario = result.games.first(where: { $0.id == "super-mario" }) {
            #expect(!mario.title.isEmpty)
            #expect(mario.appBundleName.hasSuffix(".app"))
            #expect(!mario.controls.isEmpty)
            let report = GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: mario.sourceDirectoryPath))
            #expect(report.isValidGameDirectory)
        }

        if let temple = result.games.first(where: { $0.id == "fireboy-watergirl" }) {
            #expect(!temple.title.isEmpty)
            #expect(temple.appBundleName == "Fireboy and Watergirl.app")
            #expect(temple.packageScriptPath != nil)
            let report = GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: temple.sourceDirectoryPath))
            #expect(report.isValidGameDirectory)
        }
    }

    // MARK: - 2. Synthetic Tier A (Zero-Config) & Tier B (old-game.json) Discovery

    @Test("Supports both Tier A zero-config convention repos and Tier B old-game.json manifest repos")
    func syntheticTierAAndTierBDiscovery() throws {
        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("OldGamesDiscoveryTest-\(UUID().uuidString)", isDirectory: true)
        let gamesRoot = sandbox.appendingPathComponent("old-games", isDirectory: true)
        let appsDir = sandbox.appendingPathComponent("Applications", isDirectory: true)
        let binDir = sandbox.appendingPathComponent("bin", isDirectory: true)
        try fm.createDirectory(at: gamesRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: appsDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: binDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: sandbox) }

        // Excluded directories that MUST be ignored
        try fm.createDirectory(at: gamesRoot.appendingPathComponent("old-games-hub"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent("Discussion_V2"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent(".hidden-cache"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent("empty-non-game"), withIntermediateDirectories: true)

        // 1) Tier B game with old-game.json + simulated installed .app bundle
        let pacDir = gamesRoot.appendingPathComponent("pac-man", isDirectory: true)
        try fm.createDirectory(at: pacDir.appendingPathComponent("scripts"), withIntermediateDirectories: true)

        let pacScriptURL = pacDir.appendingPathComponent("scripts/package_app.sh")
        try "#!/bin/zsh\nAPP_NAME=\"Pac-Man.app\"\n".write(to: pacScriptURL, atomically: true, encoding: .utf8)

        let manifestJSON = """
        {
          "id": "pac-man",
          "title": "Pac-Man Championship",
          "subtitle": "1980 Arcade Maze Classic",
          "tagline": "Authentic Namco Z80 maze chase at 60.61Hz.",
          "editorialSummary": "Pure native Swift 6 arcade cabinet recreation.",
          "releaseYear": 1980,
          "version": "1.2.0",
          "developer": "Old Games Studio",
          "category": "arcadeAction",
          "playersBadge": "1-2 Players",
          "frameRateBadge": "60.61 Hz",
          "engineBadge": "Swift 6 · Metal",
          "controllerSupport": true,
          "accentHex": "#FFD60A",
          "secondaryAccentHex": "#00E5FF",
          "appBundleName": "Pac-Man.app",
          "bundleIdentifier": "com.oldgames.pacman",
          "cliExecutableName": "pac-man",
          "packageScript": "scripts/package_app.sh",
          "controls": [
            { "action": "Steer", "keyboard": "Arrows / WASD", "controller": "D-Pad" }
          ]
        }
        """
        try manifestJSON.write(to: pacDir.appendingPathComponent("old-game.json"), atomically: true, encoding: .utf8)

        // Create simulated installed Pac-Man.app with executable binary and Info.plist
        let pacAppMacOS = appsDir.appendingPathComponent("Pac-Man.app/Contents/MacOS", isDirectory: true)
        try fm.createDirectory(at: pacAppMacOS, withIntermediateDirectories: true)
        let pacBin = pacAppMacOS.appendingPathComponent("PacManApp")
        try "#!/bin/zsh\nexit 0\n".write(to: pacBin, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pacBin.path)

        let pacPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleExecutable</key>
            <string>PacManApp</string>
            <key>CFBundleIdentifier</key>
            <string>com.oldgames.pacman</string>
            <key>CFBundleShortVersionString</key>
            <string>1.2.0</string>
        </dict>
        </plist>
        """
        try pacPlist.write(
            to: appsDir.appendingPathComponent("Pac-Man.app/Contents/Info.plist"),
            atomically: true,
            encoding: .utf8
        )

        // 2) Tier A zero-config game (source-only, NOT installed in Applications)
        let tetrisDir = gamesRoot.appendingPathComponent("brick-drop", isDirectory: true)
        try fm.createDirectory(at: tetrisDir.appendingPathComponent("scripts"), withIntermediateDirectories: true)

        let tetrisPkg = """
        // swift-tools-version: 6.0
        import PackageDescription
        let package = Package(name: "BrickDrop", platforms: [.macOS(.v14)], products: [], targets: [])
        """
        try tetrisPkg.write(to: tetrisDir.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)

        let tetrisScript = """
        #!/bin/zsh
        APP_BUNDLE_NAME="Brick Drop.app"
        DEST_APP="/Applications/$APP_BUNDLE_NAME"
        CLI_DEST="$HOME/.local/bin/brick-drop"
        """
        try tetrisScript.write(
            to: tetrisDir.appendingPathComponent("scripts/package_app.sh"),
            atomically: true,
            encoding: .utf8
        )

        let tetrisReadme = """
        # Brick Drop 1989

        Precision 120Hz falling-block puzzle classic built with Swift 6 and Metal.
        """
        try tetrisReadme.write(to: tetrisDir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)

        let db = try HubDatabase(databasePath: ":memory:")
        let scanner = GameLibraryScanner(
            gamesRootURL: gamesRoot,
            applicationsDirectories: [appsDir],
            cliBinDirectory: binDir
        )
        let scan = scanner.scan(database: db)

        #expect(scan.games.count == 2)
        let discoveredIDs = Set(scan.games.map(\.id))
        #expect(discoveredIDs == Set(["pac-man", "brick-drop"]))

        let pac = try #require(scan.games.first(where: { $0.id == "pac-man" }))
        #expect(pac.title == "Pac-Man Championship")
        #expect(pac.releaseYear == 1980)
        #expect(pac.installState.isInstalled)
        #expect(pac.accentHex == "#FFD60A")

        let pacValidation = GameDirectoryInspector.validateDirectory(at: pacDir)
        #expect(pacValidation.isValidGameDirectory)
        #expect(pacValidation.tier == "manifest+convention")

        let brick = try #require(scan.games.first(where: { $0.id == "brick-drop" }))
        #expect(!brick.installState.isInstalled)
        #expect(brick.appBundleName == "Brick Drop.app")

        let brickValidation = GameDirectoryInspector.validateDirectory(at: brickDirOrURL(tetrisDir))
        #expect(brickValidation.isValidGameDirectory)
        #expect(brickValidation.tier == "zero-config-convention")
    }

    private func brickDirOrURL(_ url: URL) -> URL { url }

    // MARK: - 3. SQLite3 WAL Storage & Telemetry Persistence

    @Test("Persists favorites, sessions, playtime, build logs, and settings across SQLite WAL reopens")
    func hubDatabasePersistenceRoundTrip() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("OldGamesDBTest-\(UUID().uuidString)", isDirectory: true)
        let dbFile = tempDir.appendingPathComponent("nested/dir/hub.sqlite3")
        defer { try? fm.removeItem(at: tempDir) }

        do {
            let db = try HubDatabase(databasePath: dbFile.path)
            #expect(fm.fileExists(atPath: dbFile.path))

            // Favorites
            #expect(db.preference(for: "super-mario").isFavorite == false)
            let toggledOn = db.toggleFavorite(for: "super-mario")
            #expect(toggledOn == true)
            #expect(db.preference(for: "super-mario").isFavorite == true)

            // Play sessions
            let start = Date().addingTimeInterval(-125)
            let sid = db.beginPlaySession(gameID: "super-mario", launchMode: "gui", startedAt: start)
            db.endPlaySession(sessionID: sid, endedAt: start.addingTimeInterval(95))

            db.recordCompletedPlaySession(
                gameID: "super-mario",
                startedAt: Date().addingTimeInterval(-30),
                durationSeconds: 30,
                launchMode: "cli"
            )

            let stats = db.playStats(for: "super-mario")
            #expect(stats.launchCount == 2)
            #expect(stats.totalSeconds >= 120)
            #expect(stats.lastPlayedAt != nil)

            // Build logs
            let buildStart = Date().addingTimeInterval(-12)
            let logID = db.recordBuildLog(
                gameID: "fireboy-watergirl",
                startedAt: buildStart,
                finishedAt: Date(),
                succeeded: true,
                logTail: "[6/6] Package assembled cleanly."
            )
            #expect(logID > 0)

            // Settings
            db.setSetting("dark", forKey: "themeMode")
            #expect(db.setting(forKey: "themeMode") == "dark")
        }

        // Reopen same database file to verify durable disk persistence
        let reopened = try HubDatabase(databasePath: dbFile.path)
        #expect(reopened.preference(for: "super-mario").isFavorite == true)
        #expect(reopened.allPreferences()["super-mario"]?.isFavorite == true)
        #expect(reopened.playStats(for: "super-mario").launchCount == 2)
        #expect(reopened.recentSessions(limit: 10).count == 2)
        #expect(reopened.latestBuildLog(for: "fireboy-watergirl")?.succeeded == true)
        #expect(reopened.setting(forKey: "themeMode") == "dark")

        reopened.setSetting(nil, forKey: "themeMode")
        #expect(reopened.setting(forKey: "themeMode") == nil)
    }

    // MARK: - 4. Flagship App Icon & Editorial Artwork Verification

    @Test("Renders squircle MasterAppIcon with transparent outer corners, rich interior pixels, and valid PNG output")
    func masterAppIconAndEditorialArtworkQuality() throws {
        let icon256 = MasterAppIconRenderer.renderIconCGImage(size: 256)
        #expect(icon256.width == 256)
        #expect(icon256.height == 256)

        // Inspect pixel RGBA buffer to guarantee genuine squircle silhouette (transparent corner, opaque center)
        let width = icon256.width
        let height = icon256.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        if let ctx = CGContext(
            data: &rgba,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) {
            ctx.draw(icon256, in: CGRect(x: 0, y: 0, width: width, height: height))
            let cornerAlpha = rgba[3] // (0, 0) extreme corner must be transparent outside squircle
            let centerIndex = ((height / 2) * width + (width / 2)) * 4
            let centerAlpha = rgba[centerIndex + 3]
            #expect(cornerAlpha < 16)
            #expect(centerAlpha == 255)
        }

        // Verify PNG write
        let tempPNG = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldGamesIconTest-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tempPNG) }
        try MasterAppIconRenderer.writeIconPNG(to: tempPNG, size: 128)
        let pngData = try Data(contentsOf: tempPNG)
        #expect(pngData.count > 512)

        // Verify EditorialArtworkRenderer across Mario, Fireboy & Watergirl, and unknown future game
        let marioGame = DiscoveredGame(
            id: "super-mario",
            title: "Super Mario Bros.",
            subtitle: "1985 NES Classic",
            tagline: "World 1-1 to 8-4",
            editorialSummary: "Classic platformer",
            sourceDirectoryPath: "/tmp/super-mario",
            appBundleName: "Super Mario Bros.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        let templeGame = DiscoveredGame(
            id: "fireboy-watergirl",
            title: "Fireboy & Watergirl",
            subtitle: "The Forest Temple",
            tagline: "Dual elemental co-op",
            editorialSummary: "32 cooperative chambers",
            category: .cooperativePuzzle,
            accentHex: "#FF6B2C",
            secondaryAccentHex: "#24B6FF",
            sourceDirectoryPath: "/tmp/fireboy-watergirl",
            appBundleName: "Fireboy and Watergirl.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        let futureGame = DiscoveredGame(
            id: "star-fighter-2099",
            title: "Star Fighter 2099",
            subtitle: "Vector Synth Shooter",
            tagline: "120Hz arcade vector starfighter",
            editorialSummary: "Procedural vector shooter",
            category: .arcadeAction,
            accentHex: "#BF5AF2",
            secondaryAccentHex: "#32D74B",
            sourceDirectoryPath: "/tmp/star-fighter-2099",
            appBundleName: "Star Fighter 2099.app",
            installState: .sourceOnly(scriptPath: nil)
        )

        for game in [marioGame, templeGame, futureGame] {
            let hero = EditorialArtworkRenderer.renderArtworkCGImage(for: game, style: .heroBanner)
            let cover = EditorialArtworkRenderer.renderArtworkCGImage(for: game, style: .cardCover)
            let fallback = EditorialArtworkRenderer.renderArtworkCGImage(for: game, style: .fallbackIcon)
            #expect(hero.width > 0 && hero.height > 0)
            #expect(cover.width > 0 && cover.height > 0)
            #expect(fallback.width > 0 && fallback.height > 0)

            let cached = EditorialArtworkRenderer.cachedArtwork(for: game, style: .cardCover)
            let resolvedIcon = EditorialArtworkRenderer.resolveGameIcon(for: game, size: 128)
            #expect(cached.size.width > 0)
            #expect(resolvedIcon.size.width > 0)
        }
    }

    // MARK: - 5. HubStoreViewModel & Silent 2x Retina Offscreen Snapshot

    @MainActor
    @Test("Filters, sorts, manages favorites, and renders silent 2x Retina Light and Dark UI snapshots")
    func storeViewModelAndOffscreenSnapshots() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)

        let db = try HubDatabase(databasePath: ":memory:")
        let store = HubStoreViewModel(
            database: db,
            scanner: GameLibraryScanner(),
            enableLiveWatchers: false
        )

        if let first = store.games.first {
            store.toggleFavorite(for: first.id)
            #expect(store.favoritesCount == 1)

            store.openGameDetail(first.id)
            #expect(store.selectedGame?.id == first.id)
            store.closeGameDetail()
            #expect(store.selectedGame == nil)
        }

        store.sortOrder = .title
        let sortedTitles = store.filteredGames.map(\.title)
        #expect(sortedTitles.count == store.games.count)

        store.searchQuery = "zzzz-nonexistent-query-9999"
        #expect(store.filteredGames.isEmpty)
        store.searchQuery = ""
        #expect(store.filteredGames.count == store.games.count)

        store.cycleHero(delta: 1)
        store.setTheme(.dark)
        #expect(store.themeMode == .dark)
        store.setTheme(.light)
        #expect(store.themeMode == .light)

        // Render both Light and Dark offscreen snapshots silently without foreground windows
        let snapDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldGamesSnapTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: snapDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: snapDir) }

        let lightOut = snapDir.appendingPathComponent("discover_light.png")
        let darkOut = snapDir.appendingPathComponent("discover_dark.png")

        try OffscreenSnapshotRenderer.renderSnapshot(
            scene: .discover,
            store: store,
            isDark: false,
            outputURL: lightOut,
            logicalSize: CGSize(width: 1440, height: 920),
            scale: 2.0
        )
        try OffscreenSnapshotRenderer.renderSnapshot(
            scene: .discover,
            store: store,
            isDark: true,
            outputURL: darkOut,
            logicalSize: CGSize(width: 1440, height: 920),
            scale: 2.0
        )

        #expect(FileManager.default.fileExists(atPath: lightOut.path))
        #expect(FileManager.default.fileExists(atPath: darkOut.path))
    }
}
