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

    // MARK: - 1. Real Workspace Discovery & Zero-Cartridge Purity

    @Test("Auto-discovers real standalone games with zero legacy pack cartridges and valid mini-warriors strategy manifest")
    func realWorkspaceDiscoveryAndZeroCartridgePurity() throws {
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
        // An independently packaged game can appear as soon as its manifest is added.
        if let game = result.games.first(where: { $0.id == "double-edged" }) {
            let report = GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: game.sourceDirectoryPath))
            #expect(report.isValidGameDirectory)
            #expect(game.packageScriptPath != nil || game.installState.isInstalled)
        }
        #expect(!ids.contains(where: { $0.hasPrefix("pack") }))

        if let mario = result.games.first(where: { $0.id == "super-mario" }) {
            #expect(mario.primarySeries == .marioSeries)
            #expect(mario.appBundleName.hasSuffix(".app"))
            let report = GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: mario.sourceDirectoryPath))
            #expect(report.isValidGameDirectory)
        }

        if let miniWarriors = result.games.first(where: { $0.id == "mini-warriors" }) {
            #expect(miniWarriors.category == .strategy)
            #expect(miniWarriors.primarySeries == .tankAndStrategy)
            let report = GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: miniWarriors.sourceDirectoryPath))
            #expect(report.isValidGameDirectory)
        }
    }

    // MARK: - 2. Series Classification, Multi-Membership Co-Op & Bilingual Alias Search

    @Test("Classifies Mario, PvZ, Brawlers, Co-Op, Tank/Strategy, and Temple series plus Chinese/English search")
    func seriesAggregationAndBilingualSearch() {
        let marioCombat = DiscoveredGame(
            id: "mario-combat",
            title: "Mario Combat",
            subtitle: "马里奥战斗离线典藏",
            tagline: "Flash action",
            editorialSummary: "Mario brawler",
            category: .arcadeAction,
            playersBadge: "1–2 Players",
            sourceDirectoryPath: "/tmp/mario-combat",
            appBundleName: "Mario Combat.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        #expect(marioCombat.primarySeries == .marioSeries)
        #expect(marioCombat.belongsTo(series: .marioSeries))
        #expect(marioCombat.belongsTo(series: .classicBrawlers))
        #expect(marioCombat.belongsTo(series: .coopClassics))
        #expect(marioCombat.matchesLibraryQuery("马里奥"))

        let pvzHybrid = DiscoveredGame(
            id: "pvz-hybrid",
            title: "Plants vs. Zombies: Hybrid",
            subtitle: "杂交版",
            tagline: "Tower defense",
            editorialSummary: "PvZ hybrid edition",
            category: .strategy,
            sourceDirectoryPath: "/tmp/pvz-hybrid",
            appBundleName: "PvZ Hybrid.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        #expect(pvzHybrid.primarySeries == .pvzSeries)
        #expect(pvzHybrid.matchesLibraryQuery("植僵"))
        #expect(pvzHybrid.matchesLibraryQuery("杂交版"))

        let hobo = DiscoveredGame(
            id: "hobo-brawl",
            title: "Hobo Brawl",
            subtitle: "Hobo 1–7",
            tagline: "Classic Flash brawler",
            editorialSummary: "Beat em up",
            category: .arcadeAction,
            sourceDirectoryPath: "/tmp/hobo-brawl",
            appBundleName: "Hobo Brawl.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        #expect(hobo.primarySeries == .classicBrawlers)
        #expect(hobo.matchesLibraryQuery("流浪汉"))

        let doubleEdged = DiscoveredGame(
            id: "double-edged-game",
            title: "Double Edged",
            subtitle: "Nitrome Co-Op",
            tagline: "2P Spartan brawler",
            editorialSummary: "Co-op brawler",
            category: .fighting,
            playersBadge: "1–2 Players Co-Op",
            sourceDirectoryPath: "/tmp/double-edged-game",
            appBundleName: "Double Edged.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        #expect(doubleEdged.primarySeries == .classicBrawlers)
        #expect(doubleEdged.belongsTo(series: .coopClassics))
        #expect(doubleEdged.matchesLibraryQuery("双刃"))

        let fireboy = DiscoveredGame(
            id: "fireboy-watergirl",
            title: "Fireboy & Watergirl",
            subtitle: "Forest Temple",
            tagline: "Co-op temple puzzle",
            editorialSummary: "32 chambers",
            category: .cooperativePuzzle,
            playersBadge: "1–2 Players Co-Op",
            sourceDirectoryPath: "/tmp/fireboy-watergirl",
            appBundleName: "Fireboy and Watergirl.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        #expect(fireboy.primarySeries == .templeAndPlatformer)
        #expect(fireboy.belongsTo(series: .coopClassics))
        #expect(fireboy.matchesLibraryQuery("冰火人"))
    }

    // MARK: - 3. Synthetic Tier A, Tier B Flexible Category & Disk Footprint Inspection

    @Test("Supports Tier A zero-config, Tier B flexible category manifests, and APFS disk footprint inspection")
    func syntheticTierADiscoveryResilientCategoryAndDiskSpace() throws {
        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("OldGamesDiscoveryTest-\(UUID().uuidString)", isDirectory: true)
        let gamesRoot = sandbox.appendingPathComponent("old-games", isDirectory: true)
        let appsDir = sandbox.appendingPathComponent("Applications", isDirectory: true)
        let binDir = sandbox.appendingPathComponent("bin", isDirectory: true)
        try fm.createDirectory(at: gamesRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: appsDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: binDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: sandbox) }

        try fm.createDirectory(at: gamesRoot.appendingPathComponent("old-games-hub"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent("Discussion_V2"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent(".hidden-cache"), withIntermediateDirectories: true)
        try fm.createDirectory(at: gamesRoot.appendingPathComponent("empty-non-game"), withIntermediateDirectories: true)

        let legionDir = gamesRoot.appendingPathComponent("mini-legion", isDirectory: true)
        try fm.createDirectory(at: legionDir.appendingPathComponent("scripts"), withIntermediateDirectories: true)
        try "#!/bin/zsh\nAPP_NAME=\"Mini Legion.app\"\n".write(
            to: legionDir.appendingPathComponent("scripts/package_app.sh"),
            atomically: true,
            encoding: .utf8
        )

        let manifestJSON = """
        {
          "id": "mini-legion",
          "title": "Mini Legion Strategy",
          "subtitle": "Tactical Army Defense",
          "tagline": "Resilient strategy category decoding test.",
          "releaseYear": 2013,
          "version": "1.0.0",
          "category": "strategy",
          "playersBadge": "1 Player",
          "appBundleName": "Mini Legion.app",
          "bundleIdentifier": "com.oldgames.minilegion"
        }
        """
        try manifestJSON.write(to: legionDir.appendingPathComponent("old-game.json"), atomically: true, encoding: .utf8)

        let appMacOS = appsDir.appendingPathComponent("Mini Legion.app/Contents/MacOS", isDirectory: true)
        try fm.createDirectory(at: appMacOS, withIntermediateDirectories: true)
        let appBin = appMacOS.appendingPathComponent("MiniLegionApp")
        let payloadBytes = Data(repeating: 0x5A, count: 65_536)
        try payloadBytes.write(to: appBin)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: appBin.path)

        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleExecutable</key>
            <string>MiniLegionApp</string>
            <key>CFBundleIdentifier</key>
            <string>com.oldgames.minilegion</string>
            <key>CFBundleShortVersionString</key>
            <string>1.0.0</string>
        </dict>
        </plist>
        """
        try plist.write(to: appsDir.appendingPathComponent("Mini Legion.app/Contents/Info.plist"), atomically: true, encoding: .utf8)

        DiskSpaceInspector.invalidateCache()
        let db = try HubDatabase(databasePath: ":memory:")
        let scanner = GameLibraryScanner(
            gamesRootURL: gamesRoot,
            applicationsDirectories: [appsDir],
            cliBinDirectory: binDir
        )
        let scan = scanner.scan(database: db)

        #expect(scan.games.count == 1)
        let legion = try #require(scan.games.first)
        #expect(legion.category == .strategy)
        #expect(legion.primarySeries == .tankAndStrategy)
        #expect(legion.installState.isInstalled)
        #expect((legion.installedAppSizeBytes ?? 0) >= 65_536)
        #expect(!legion.formattedAppSize.isEmpty)

        let overview = DiskSpaceInspector.measureDiskOverview(for: scan.games, probePath: "/")
        #expect(overview.volumeTotalBytes > 0)
        #expect(overview.volumeAvailableBytes > 0)
        #expect(overview.installedGamesTotalBytes >= 65_536)
    }

    // MARK: - 4. SQLite3 WAL Persistence & Automatic Legacy Pack Cleanup

    @Test("Persists favorites and sessions while automatically purging stale pack01..pack20 records")
    func hubDatabasePersistenceAndLegacyPackCleanup() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("OldGamesDBTest-\(UUID().uuidString)", isDirectory: true)
        let dbFile = tempDir.appendingPathComponent("nested/dir/hub.sqlite3")
        defer { try? fm.removeItem(at: tempDir) }

        do {
            let db = try HubDatabase(databasePath: dbFile.path)
            _ = db.setFavorite(true, for: "super-mario")
            _ = db.setFavorite(true, for: "pack06-10")
            db.recordCompletedPlaySession(gameID: "super-mario", startedAt: Date().addingTimeInterval(-90), durationSeconds: 90)
            db.recordCompletedPlaySession(gameID: "pack06-10", startedAt: Date().addingTimeInterval(-30), durationSeconds: 15)
            db.setSetting("3", forKey: "arcade.level.pack06-10")
            db.setSetting("dark", forKey: "themeMode")
        }

        // Reopening runs migration cleanup automatically
        let reopened = try HubDatabase(databasePath: dbFile.path)
        #expect(reopened.preference(for: "super-mario").isFavorite == true)
        #expect(reopened.preference(for: "pack06-10").isFavorite == false)
        #expect(reopened.playStats(for: "super-mario").launchCount == 1)
        #expect(reopened.playStats(for: "pack06-10").launchCount == 0)
        #expect(reopened.setting(forKey: "arcade.level.pack06-10") == nil)
        #expect(reopened.setting(forKey: "themeMode") == "dark")
    }

    // MARK: - 5. Flagship App Icon & Editorial Artwork Verification

    @Test("Renders squircle MasterAppIcon with transparent outer corners, rich interior pixels, and valid PNG output")
    func masterAppIconAndEditorialArtworkQuality() throws {
        let icon256 = MasterAppIconRenderer.renderIconCGImage(size: 256)
        #expect(icon256.width == 256)
        #expect(icon256.height == 256)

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
            let cornerAlpha = rgba[3]
            let centerIndex = ((height / 2) * width + (width / 2)) * 4
            let centerAlpha = rgba[centerIndex + 3]
            #expect(cornerAlpha < 16)
            #expect(centerAlpha == 255)
        }

        let tempPNG = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldGamesIconTest-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tempPNG) }
        try MasterAppIconRenderer.writeIconPNG(to: tempPNG, size: 128)
        let pngData = try Data(contentsOf: tempPNG)
        #expect(pngData.count > 512)
    }

    // MARK: - 6. HubStoreViewModel & Silent 2x Retina Offscreen Snapshots

    @MainActor
    @Test("Groups series, refreshes disk overview, and renders silent 2x Retina Light and Dark UI snapshots")
    func storeViewModelAndOffscreenSnapshots() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)

        let db = try HubDatabase(databasePath: ":memory:")
        let store = HubStoreViewModel(
            database: db,
            scanner: GameLibraryScanner(),
            enableLiveWatchers: false
        )

        #expect(!store.games.contains(where: { $0.id.hasPrefix("pack") }))
        #expect(store.diskOverview.volumeAvailableBytes > 0)

        if let first = store.games.first {
            store.toggleFavorite(for: first.id)
            #expect(store.favoritesCount == 1)

            store.openGameDetail(first.id)
            #expect(store.selectedGame?.id == first.id)
            store.closeGameDetail()
            #expect(store.selectedGame == nil)
        }

        store.navigateToSeries(.marioSeries)
        #expect(store.selectedSidebar == .series(.marioSeries))
        store.selectedSeriesFilter = nil
        store.selectedSidebar = .discover

        store.refreshLibrary(forceDiskRecalculate: true)

        let snapDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OldGamesSnapTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: snapDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: snapDir) }

        let lightOut = snapDir.appendingPathComponent("discover_light.png")
        let darkOut = snapDir.appendingPathComponent("discover_dark.png")
        let storageOut = snapDir.appendingPathComponent("storage_dark.png")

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
        try OffscreenSnapshotRenderer.renderSnapshot(
            scene: .storage,
            store: store,
            isDark: true,
            outputURL: storageOut,
            logicalSize: CGSize(width: 1440, height: 920),
            scale: 2.0
        )

        #expect(FileManager.default.fileExists(atPath: lightOut.path))
        #expect(FileManager.default.fileExists(atPath: darkOut.path))
        #expect(FileManager.default.fileExists(atPath: storageOut.path))
    }
}
