import Foundation
import Darwin
import AppKit
import CoreGraphics
import ImageIO
import OldGamesCore
import OldGamesStorage
import OldGamesDiscovery
import OldGamesArt
import OldGamesUI

// MARK: - Structured JSON Payloads

private struct CLIErrorPayload: Codable, Sendable {
    let ok: Bool
    let error: String
    let code: String
}

private struct CLIListPayload: Codable, Sendable {
    let gamesRootPath: String
    let totalCount: Int
    let installedCount: Int
    let readyToBuildCount: Int
    let favoritesCount: Int
    let diskOverview: HubDiskOverview
    let games: [DiscoveredGame]
}

private struct CLIInspectPayload: Codable, Sendable {
    let game: DiscoveredGame
    let diskOverview: HubDiskOverview
    let validation: SpecValidationReport
    let preference: GameUserPreference
    let latestBuildLog: BuildLogRecord?
}

private struct CLIBuildPayload: Codable, Sendable {
    let outcome: GameBuildOutcome
    let updatedGame: DiscoveredGame?
}

private struct CLILaunchPayload: Codable, Sendable {
    let gameID: String
    let title: String
    let appPath: String?
    let selfTestOnly: Bool
    let launched: Bool
}

private struct CLIFavoritePayload: Codable, Sendable {
    let gameID: String
    let title: String
    let isFavorite: Bool
    let updatedAt: Date
}

private struct CLIGamePlayStatRow: Codable, Sendable {
    let gameID: String
    let title: String
    let primarySeries: String
    let installStateBadge: String
    let formattedAppSize: String
    let isFavorite: Bool
    let totalPlaySeconds: Int
    let formattedPlaytime: String
    let launchCount: Int
    let lastPlayedAt: Date?
    let externalStats: ExternalGameAchievementSummary?
}

private struct CLIStatsPayload: Codable, Sendable {
    let databasePath: String
    let totalGames: Int
    let installedGames: Int
    let readyToBuildGames: Int
    let favoriteGames: Int
    let totalPlaySeconds: Int
    let totalLaunches: Int
    let diskOverview: HubDiskOverview
    let games: [CLIGamePlayStatRow]
    let recentSessions: [PlaySessionRecord]
}

private struct CLIRenderIconPayload: Codable, Sendable {
    let ok: Bool
    let size: Int
    let outputPath: String?
    let icnsPath: String?
    let pngBytes: Int64?
    let icnsBytes: Int64?
}

private struct CLISnapshotFileEntry: Codable, Sendable {
    let scene: String
    let theme: String
    let outputPath: String
    let logicalWidth: Int
    let logicalHeight: Int
    let pixelWidth: Int
    let pixelHeight: Int
    let bytes: Int64
}

private struct CLISnapshotPayload: Codable, Sendable {
    let count: Int
    let scale: Double
    let snapshots: [CLISnapshotFileEntry]
}

private struct CLIDoctorGameCheck: Codable, Sendable {
    let id: String
    let title: String
    let series: String
    let installBadge: String
    let appSizeBytes: Int64?
    let formattedAppSize: String
    let installedAppPath: String?
    let packageScriptPath: String?
    let tier: String
    let isValidGameDirectory: Bool
    let issueCount: Int
}

private struct CLIDoctorPayload: Codable, Sendable {
    let healthy: Bool
    let version: String
    let build: String
    let gamesRootPath: String
    let gamesRootExists: Bool
    let specFilePath: String
    let specFileExists: Bool
    let databasePath: String
    let databaseHealthy: Bool
    let iconRendererHealthy: Bool
    let artworkRendererHealthy: Bool
    let installedHubAppExists: Bool
    let installedCLIExists: Bool
    let discoveredCount: Int
    let installedGameCount: Int
    let readyToBuildCount: Int
    let diskOverview: HubDiskOverview
    let games: [CLIDoctorGameCheck]
    let warnings: [String]
}

// MARK: - Argument Parser

private struct CLIArguments: Sendable {
    let raw: [String]
    let positionals: [String]
    private let flags: Set<String>
    private let options: [String: String]

    private static let booleanFlags: Set<String> = [
        "json", "help", "h", "version", "v",
        "on", "off", "self-test",
        "installed", "ready", "favorites"
    ]

    init(_ tokens: [String]) {
        self.raw = tokens
        var pos: [String] = []
        var fl: Set<String> = []
        var opt: [String: String] = [:]

        var idx = 0
        while idx < tokens.count {
            let token = tokens[idx]
            if token == "--" {
                if idx + 1 < tokens.count {
                    pos.append(contentsOf: tokens[(idx + 1)...])
                }
                break
            } else if token.hasPrefix("--") {
                let body = String(token.dropFirst(2))
                if let eqIndex = body.firstIndex(of: "=") {
                    let key = String(body[..<eqIndex]).lowercased()
                    let val = String(body[body.index(after: eqIndex)...])
                    fl.insert(key)
                    opt[key] = val
                } else {
                    let key = body.lowercased()
                    fl.insert(key)
                    if !Self.booleanFlags.contains(key),
                       idx + 1 < tokens.count,
                       !tokens[idx + 1].hasPrefix("-") {
                        opt[key] = tokens[idx + 1]
                        idx += 1
                    }
                }
            } else if token.hasPrefix("-"), token.count > 1 {
                let shortKey = String(token.dropFirst()).lowercased()
                fl.insert(shortKey)
            } else {
                pos.append(token)
            }
            idx += 1
        }

        self.positionals = pos
        self.flags = fl
        self.options = opt
    }

    func hasFlag(_ name: String) -> Bool {
        flags.contains(name.lowercased())
    }

    func string(_ name: String) -> String? {
        options[name.lowercased()]
    }

    func int(_ name: String) -> Int? {
        guard let rawVal = string(name) else { return nil }
        return Int(rawVal)
    }

    func double(_ name: String) -> Double? {
        guard let rawVal = string(name) else { return nil }
        return Double(rawVal)
    }
}

// MARK: - CLI Runner

@MainActor
private enum OldGamesCLIRunner {
    static func run(arguments: [String]) async -> Int32 {
        NSApplication.shared.setActivationPolicy(.prohibited)

        guard let first = arguments.first else {
            printUsage()
            return 0
        }

        let subcommand = first.lowercased()
        let args = CLIArguments(Array(arguments.dropFirst()))

        if subcommand == "help" || subcommand == "-h" || subcommand == "--help" {
            printUsage()
            return 0
        }
        if subcommand == "version" || subcommand == "-v" || subcommand == "--version" {
            if args.hasFlag("json") {
                printJSON([
                    "name": "old-games",
                    "version": HubConstants.appVersion,
                    "build": HubConstants.buildNumber,
                    "bundleIdentifier": HubConstants.bundleIdentifier
                ])
            } else {
                print("old-games \(HubConstants.appVersion) (\(HubConstants.buildNumber))")
            }
            return 0
        }

        if args.hasFlag("help") || args.hasFlag("h") {
            printUsage()
            return 0
        }

        switch subcommand {
        case "search":
            let query = args.positionals.joined(separator: " ")
            guard !query.isEmpty else {
                return emitError(
                    message: "Usage: old-games search <query>",
                    code: "MISSING_QUERY",
                    asJSON: args.hasFlag("json"),
                    exitCode: 2
                )
            }
            return handleList(args, query: query)
        case "list", "ls":
            return handleList(args)
        case "inspect", "info", "show":
            return handleInspect(args)
        case "verify":
            return handleScan(args, verify: true)
        case "scan":
            return handleScan(args)
        case "build":
            return await handleBuild(args)
        case "launch", "play", "run":
            return await handleLaunch(args)
        case "favorite", "fav":
            return handleFavorite(args)
        case "stats", "telemetry", "disk":
            return handleStats(args)
        case "render-icon":
            return handleRenderIcon(args)
        case "ui-snapshot", "snapshot":
            return handleUISnapshot(args)
        case "doctor", "check":
            return handleDoctor(args)
        default:
            return emitError(
                message: "Unknown subcommand '\(first)'. Run 'old-games --help' for usage.",
                code: "UNKNOWN_SUBCOMMAND",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }
    }

    // MARK: - Database & Lookup Helpers

    private static func openDatabase(customPath: String? = nil) -> HubDatabase? {
        let opened: HubDatabase?
        if let customPath, !customPath.isEmpty {
            opened = try? HubDatabase(databasePath: customPath == ":memory:" ? customPath : expandPath(customPath))
        } else if let envPath = ProcessInfo.processInfo.environment["OLD_GAMES_DB_PATH"],
                  !envPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            opened = try? HubDatabase(databasePath: envPath == ":memory:" ? envPath : expandPath(envPath))
        } else if let db = try? HubDatabase() {
            opened = db
        } else {
            opened = try? HubDatabase(databasePath: ":memory:")
        }
        opened?.purgeLegacyCartridgeArtifacts()
        return opened
    }

    private static func makeScanner(rootOverride: String? = nil) -> GameLibraryScanner {
        if let rootOverride, !rootOverride.isEmpty {
            return GameLibraryScanner(gamesRootURL: URL(fileURLWithPath: expandPath(rootOverride)))
        }
        if let envRoot = ProcessInfo.processInfo.environment["OLD_GAMES_ROOT"],
           !envRoot.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return GameLibraryScanner(gamesRootURL: URL(fileURLWithPath: expandPath(envRoot)))
        }
        return GameLibraryScanner()
    }

    private static func resolveTargetGame(query: String, in games: [DiscoveredGame]) -> DiscoveredGame? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()

        if let exactID = games.first(where: { $0.id.lowercased() == lowered }) {
            return exactID
        }
        if let exactDir = games.first(where: {
            URL(fileURLWithPath: $0.sourceDirectoryPath).lastPathComponent.lowercased() == lowered
        }) {
            return exactDir
        }
        if let exactTitle = games.first(where: { $0.title.lowercased() == lowered }) {
            return exactTitle
        }
        if let exactApp = games.first(where: {
            $0.appBundleName.lowercased() == lowered
                || $0.appBundleName.replacingOccurrences(of: ".app", with: "").lowercased() == lowered
        }) {
            return exactApp
        }
        return games.first(where: { $0.subtitle.lowercased() == lowered })
            ?? games.first(where: { $0.matchesLibraryQuery(trimmed) })
    }

    private static func expandPath(_ rawPath: String) -> String {
        let expanded = (rawPath as NSString).expandingTildeInPath
        if expanded.hasPrefix("/") {
            return URL(fileURLWithPath: expanded).standardizedFileURL.path
        }
        let cwd = FileManager.default.currentDirectoryPath
        return URL(fileURLWithPath: cwd).appendingPathComponent(expanded).standardizedFileURL.path
    }

    // MARK: - 1. list

    private static func handleList(_ args: CLIArguments, query: String = "") -> Int32 {
        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)
        let diskOverview = DiskSpaceInspector.measureDiskOverview(for: scanResult.games)

        var games = query.isEmpty ? scanResult.games : scanResult.games.filter { $0.matchesLibraryQuery(query) }
        if args.hasFlag("installed") {
            games = games.filter { $0.installState.isInstalled }
        }
        if args.hasFlag("ready") {
            games = games.filter { !$0.installState.isInstalled }
        }
        if args.hasFlag("favorites") {
            games = games.filter(\.isFavorite)
        }
        if let seriesStr = args.string("series"),
           let matchedSeries = GameSeries.fromFlexibleString(seriesStr) {
            games = games.filter { $0.belongsTo(series: matchedSeries) }
        }
        if let catStr = args.string("category")?.lowercased() {
            games = games.filter {
                $0.category.rawValue.lowercased() == catStr
                    || $0.category.displayTitle.lowercased().contains(catStr)
            }
        }

        let installedCount = games.filter { $0.installState.isInstalled }.count
        let readyCount = games.filter { !$0.installState.isInstalled }.count
        let favCount = games.filter(\.isFavorite).count

        if args.hasFlag("json") {
            let payload = CLIListPayload(
                gamesRootPath: scanResult.gamesRootPath,
                totalCount: games.count,
                installedCount: installedCount,
                readyToBuildCount: readyCount,
                favoritesCount: favCount,
                diskOverview: diskOverview,
                games: games
            )
            printJSON(payload)
        } else {
            print("OLD GAMES HUB — \(games.count) CURATED GAMES (\(installedCount) INSTALLED, \(readyCount) SOURCE READY)")
            print("DISK FOOTPRINT: Installed Games \(diskOverview.formattedInstalledGamesTotal) | Free Disk Space \(diskOverview.formattedAvailableSpace)")
            print("ID                       STATUS          SIZE       SERIES             YEAR  TITLE")
            for g in games {
                let idCol = pad(g.id, 24)
                let stCol = pad(g.installState.badgeText, 15)
                let szCol = pad(g.formattedAppSize, 10)
                let srCol = pad(g.primarySeries.displayTitle, 14)
                let yrCol = pad(String(g.releaseYear), 5)
                print("\(idCol) \(stCol) \(szCol) \(srCol) \(yrCol) \(g.title)")
            }
        }
        return 0
    }

    // MARK: - 2. inspect

    private static func handleInspect(_ args: CLIArguments) -> Int32 {
        guard let targetQuery = args.positionals.first ?? args.string("game") ?? args.string("id") else {
            return emitError(
                message: "Missing <game-id>. Usage: old-games inspect <game-id> [--json]",
                code: "MISSING_GAME_ID",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)
        let diskOverview = DiskSpaceInspector.measureDiskOverview(for: scanResult.games)

        guard let game = resolveTargetGame(query: targetQuery, in: scanResult.games) else {
            return emitError(
                message: "Game '\(targetQuery)' not found in \(scanResult.gamesRootPath).",
                code: "GAME_NOT_FOUND",
                asJSON: args.hasFlag("json"),
                exitCode: 1
            )
        }

        let validation = scanResult.validationReports.first(where: { $0.gameID == game.id })
            ?? GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: game.sourceDirectoryPath))
        let pref = db?.preference(for: game.id) ?? GameUserPreference(gameID: game.id, isFavorite: game.isFavorite)
        let latestBuild = db?.latestBuildLog(for: game.id)

        if args.hasFlag("json") {
            let payload = CLIInspectPayload(
                game: game,
                diskOverview: diskOverview,
                validation: validation,
                preference: pref,
                latestBuildLog: latestBuild
            )
            printJSON(payload)
        } else {
            print("\(game.title) (\(game.releaseYear)) — [\(game.installState.badgeText)]")
            print("  ID:              \(game.id)")
            print("  Series:          \(game.primarySeries.displayTitle) (\(game.matchedSeries.map(\.displayTitle).joined(separator: ", ")))")
            print("  Category:        \(game.category.displayTitle)")
            print("  Subtitle:        \(game.subtitle)")
            print("  Tagline:         \(game.tagline)")
            print("  App Size:        \(game.formattedAppSize)\(game.formattedSourceSize.map { " (Source: \($0))" } ?? "")")
            print("  Disk Available:  \(diskOverview.formattedAvailableSpace) / \(diskOverview.formattedTotalVolumeSpace)")
            print("  Engine:          \(game.engineBadge) (\(game.frameRateBadge))")
            print("  Players:         \(game.playersBadge) | Controller: \(game.controllerSupport ? "Yes" : "No")")
            print("  Source Dir:      \(game.sourceDirectoryPath)")
            print("  Package Script:  \(game.packageScriptPath ?? "None")")
            print("  App Bundle:      \(game.installedAppPath ?? "/Applications/\(game.appBundleName) (Not Installed)")")
            print("  CLI Binary:      \(game.installedCLIBinaryPath ?? (game.cliExecutableName ?? "None"))")
            print("  Discovery Tier:  \(validation.tier) (valid: \(validation.isValidGameDirectory))")
            print("  Favorite:        \(game.isFavorite ? "Yes" : "No")")
            print("  Playtime:        \(game.formattedPlaytime) (\(game.launchCount) launches)")
            if let ext = game.externalStats {
                print("  Achievements:    \(ext.headlineMetricLabel): \(ext.headlineMetricValue) | \(ext.secondaryMetricLabel): \(ext.secondaryMetricValue)")
            }
            if !game.controls.isEmpty {
                print("  Controls:")
                for ctrl in game.controls {
                    print("    - \(pad(ctrl.action, 20)) Keyboard: \(pad(ctrl.keyboard, 22)) Gamepad: \(ctrl.controller)")
                }
            }
        }
        return 0
    }

    // MARK: - 3. scan

    private static func handleScan(_ args: CLIArguments, verify: Bool = false) -> Int32 {
        let customRoot = args.string("path") ?? args.positionals.first
        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: customRoot)
        let result = scanner.scan(database: db)

        if args.hasFlag("json") {
            printJSON(result)
        } else {
            print("SCANNED: \(result.gamesRootPath)")
            print("DISCOVERED GAMES: \(result.games.count)")
            for report in result.validationReports {
                let mark = report.isValidGameDirectory ? "VALID" : "SKIP"
                let matched = result.games.first(where: { $0.id == report.gameID })
                let stateLabel = matched?.installState.badgeText ?? "EXCLUDED"
                print("  [\(mark)] \(pad(report.gameID, 24)) tier=\(pad(report.tier, 23)) state=\(pad(stateLabel, 14)) issues=\(report.issues.count)")
            }
        }
        if verify && (result.games.isEmpty || result.validationReports.contains { !$0.isValidGameDirectory }) { return 1 }
        return 0
    }

    // MARK: - 4. build

    private static func handleBuild(_ args: CLIArguments) async -> Int32 {
        guard let targetQuery = args.positionals.first ?? args.string("game") ?? args.string("id") else {
            return emitError(
                message: "Missing <game-id>. Usage: old-games build <game-id> [--json]",
                code: "MISSING_GAME_ID",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let asJSON = args.hasFlag("json")
        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)

        guard let game = resolveTargetGame(query: targetQuery, in: scanResult.games) else {
            return emitError(
                message: "Game '\(targetQuery)' not found.",
                code: "GAME_NOT_FOUND",
                asJSON: asJSON,
                exitCode: 1
            )
        }

        if !asJSON {
            print("Building '\(game.title)' (\(game.id)) from \(game.sourceDirectoryPath)...")
            fflush(nil)
        }

        let coordinator = GameBuildCoordinator()
        let progressHandler: @Sendable (GameBuildUpdate) -> Void = { update in
            if !asJSON {
                let pct = Int((update.progress * 100.0).rounded())
                print("  [\(pct)%] \(update.stepDescription)")
                fflush(nil)
            }
        }
        let outcome = await coordinator.buildAndInstall(
            game: game,
            database: db,
            onProgress: progressHandler
        )

        DiskSpaceInspector.invalidateCache()
        let refreshedScan = scanner.scan(database: db)
        let updatedGame = refreshedScan.games.first(where: { $0.id == game.id })

        if asJSON {
            printJSON(CLIBuildPayload(outcome: outcome, updatedGame: updatedGame))
        } else if outcome.succeeded {
            let durationText = String(format: "%.1fs", outcome.durationSeconds)
            print("BUILD SUCCEEDED in \(durationText) -> \(outcome.installedAppPath ?? "/Applications/\(game.appBundleName)")")
        } else {
            writeStderr("BUILD FAILED (exit \(outcome.exitCode)):\n\(outcome.logOutput)\n")
        }

        return outcome.succeeded ? 0 : (outcome.exitCode != 0 ? outcome.exitCode : 1)
    }

    // MARK: - 5. launch

    private static func handleLaunch(_ args: CLIArguments) async -> Int32 {
        guard let targetQuery = args.positionals.first ?? args.string("game") ?? args.string("id") else {
            return emitError(
                message: "Missing <game-id>. Usage: old-games launch <game-id> [--self-test] [--json]",
                code: "MISSING_GAME_ID",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let asJSON = args.hasFlag("json")
        let selfTestOnly = args.hasFlag("self-test")
        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)

        guard let game = resolveTargetGame(query: targetQuery, in: scanResult.games) else {
            return emitError(
                message: "Game '\(targetQuery)' not found.",
                code: "GAME_NOT_FOUND",
                asJSON: asJSON,
                exitCode: 1
            )
        }

        guard game.installState.isInstalled else {
            return emitError(
                message: "'\(game.title)' is not installed yet. Run 'old-games build \(game.id)' first.",
                code: "GAME_NOT_INSTALLED",
                asJSON: asJSON,
                exitCode: 1
            )
        }

        let launcher = GameLaunchCoordinator()
        do {
            let ok = try await launcher.launch(game: game, database: db, selfTestOnly: selfTestOnly)
            if asJSON {
                printJSON(CLILaunchPayload(
                    gameID: game.id,
                    title: game.title,
                    appPath: game.installedAppPath,
                    selfTestOnly: selfTestOnly,
                    launched: ok
                ))
            } else if ok {
                let modeLabel = selfTestOnly ? "headless --self-test passed" : "launched"
                print("\(game.title): \(modeLabel) (\(game.installedAppPath ?? game.appBundleName))")
            } else {
                writeStderr("Failed to launch \(game.title).\n")
            }
            return ok ? 0 : 1
        } catch {
            return emitError(
                message: "Launch failed for '\(game.title)': \(error.localizedDescription)",
                code: "LAUNCH_FAILED",
                asJSON: asJSON,
                exitCode: 1
            )
        }
    }

    // MARK: - 6. favorite

    private static func handleFavorite(_ args: CLIArguments) -> Int32 {
        guard let targetQuery = args.positionals.first ?? args.string("game") ?? args.string("id") else {
            return emitError(
                message: "Missing <game-id>. Usage: old-games favorite <game-id> [--on|--off] [--json]",
                code: "MISSING_GAME_ID",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        guard let db = openDatabase(customPath: args.string("db")) else {
            return emitError(
                message: "Unable to open HubDatabase.",
                code: "DATABASE_UNAVAILABLE",
                asJSON: args.hasFlag("json"),
                exitCode: 1
            )
        }

        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)
        let matched = resolveTargetGame(query: targetQuery, in: scanResult.games)
        let resolvedID = matched?.id ?? targetQuery
        let resolvedTitle = matched?.title ?? targetQuery

        let updatedPref: GameUserPreference
        if args.hasFlag("on") {
            updatedPref = db.setFavorite(true, for: resolvedID)
        } else if args.hasFlag("off") {
            updatedPref = db.setFavorite(false, for: resolvedID)
        } else {
            _ = db.toggleFavorite(for: resolvedID)
            updatedPref = db.preference(for: resolvedID)
        }

        if args.hasFlag("json") {
            printJSON(CLIFavoritePayload(
                gameID: resolvedID,
                title: resolvedTitle,
                isFavorite: updatedPref.isFavorite,
                updatedAt: updatedPref.updatedAt
            ))
        } else {
            print("\(resolvedTitle) (\(resolvedID)) favorite = \(updatedPref.isFavorite ? "ON ★" : "OFF")")
        }
        return 0
    }

    // MARK: - 7. stats

    private static func handleStats(_ args: CLIArguments) -> Int32 {
        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let scanResult = scanner.scan(database: db)
        let games = scanResult.games
        let diskOverview = DiskSpaceInspector.measureDiskOverview(for: games)
        let validIDs = Set(games.map(\.id))
        let recent = (db?.recentSessions(limit: args.int("limit") ?? 20) ?? []).filter { validIDs.contains($0.gameID) }

        let totalSeconds = games.reduce(0) { $0 + $1.totalPlaySeconds }
        let totalLaunches = games.reduce(0) { $0 + $1.launchCount }
        let installedCount = games.filter { $0.installState.isInstalled }.count
        let readyCount = games.filter { !$0.installState.isInstalled }.count
        let favCount = games.filter(\.isFavorite).count

        let rows = games.map { g in
            CLIGamePlayStatRow(
                gameID: g.id,
                title: g.title,
                primarySeries: g.primarySeries.displayTitle,
                installStateBadge: g.installState.badgeText,
                formattedAppSize: g.formattedAppSize,
                isFavorite: g.isFavorite,
                totalPlaySeconds: g.totalPlaySeconds,
                formattedPlaytime: g.formattedPlaytime,
                launchCount: g.launchCount,
                lastPlayedAt: g.lastPlayedAt,
                externalStats: g.externalStats
            )
        }

        let payload = CLIStatsPayload(
            databasePath: db?.databasePath ?? HubDatabase.defaultDatabasePath(),
            totalGames: games.count,
            installedGames: installedCount,
            readyToBuildGames: readyCount,
            favoriteGames: favCount,
            totalPlaySeconds: totalSeconds,
            totalLaunches: totalLaunches,
            diskOverview: diskOverview,
            games: rows,
            recentSessions: recent
        )

        if args.hasFlag("json") {
            printJSON(payload)
        } else {
            print("OLD GAMES HUB TELEMETRY & DISK SUMMARY")
            print("  Database:        \(payload.databasePath)")
            print("  Library:         \(payload.totalGames) games (\(installedCount) installed, \(readyCount) source ready, \(favCount) favorites)")
            print("  Installed Apps:  \(diskOverview.formattedInstalledGamesTotal) | Hub App: \(diskOverview.formattedHubAppSize)")
            print("  Disk Available:  \(diskOverview.formattedAvailableSpace) / \(diskOverview.formattedTotalVolumeSpace)")
            print("  Total Playtime:  \(totalSeconds)s across \(totalLaunches) launches")
            print("")
            print("GAME                     SIZE       LAUNCHES  PLAYTIME       SERIES")
            for row in rows {
                print("\(pad(row.gameID, 24)) \(pad(row.formattedAppSize, 10)) \(pad(String(row.launchCount), 9)) \(pad(row.formattedPlaytime, 14)) \(row.primarySeries)")
            }
        }
        return 0
    }

    // MARK: - 8. render-icon

    private static func handleRenderIcon(_ args: CLIArguments) -> Int32 {
        let size = max(16, min(2048, args.int("size") ?? 1024))
        let outRaw = args.string("out") ?? args.positionals.first
        let icnsRaw = args.string("icns")

        if outRaw == nil && icnsRaw == nil {
            return emitError(
                message: "Specify --out <path.png> and/or --icns <path.icns>. Usage: old-games render-icon --out <path.png> [--size 1024] [--icns <path.icns>] [--json]",
                code: "MISSING_OUTPUT_PATH",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let outURL = outRaw.map { URL(fileURLWithPath: expandPath($0)) }
        let icnsURL = icnsRaw.map { URL(fileURLWithPath: expandPath($0)) }

        do {
            if let outURL {
                try FileManager.default.createDirectory(
                    at: outURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
            }
            if let icnsURL {
                try FileManager.default.createDirectory(
                    at: icnsURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try MasterAppIconRenderer.compileICNS(
                    to: icnsURL,
                    masterPNGOutURL: (size == 1024) ? outURL : nil
                )
            }
            if let outURL, (!FileManager.default.fileExists(atPath: outURL.path) || size != 1024) {
                try MasterAppIconRenderer.writeIconPNG(to: outURL, size: size)
            }

            let pngBytes = outURL.flatMap { fileSizeBytes(at: $0.path) }
            let icnsBytes = icnsURL.flatMap { fileSizeBytes(at: $0.path) }

            if args.hasFlag("json") {
                printJSON(CLIRenderIconPayload(
                    ok: true,
                    size: size,
                    outputPath: outURL?.path,
                    icnsPath: icnsURL?.path,
                    pngBytes: pngBytes,
                    icnsBytes: icnsBytes
                ))
            } else {
                if let outURL {
                    print("Rendered \(size)x\(size) flagship AppIcon PNG -> \(outURL.path)")
                }
                if let icnsURL {
                    print("Compiled multi-resolution AppIcon.icns -> \(icnsURL.path)")
                }
            }
            return 0
        } catch {
            return emitError(
                message: "Icon rendering failed: \(error.localizedDescription)",
                code: "ICON_RENDER_FAILED",
                asJSON: args.hasFlag("json"),
                exitCode: 1
            )
        }
    }

    // MARK: - 9. ui-snapshot

    private static func handleUISnapshot(_ args: CLIArguments) -> Int32 {
        guard let outRaw = args.string("out") ?? args.positionals.first else {
            return emitError(
                message: "Missing --out <file-or-dir>. Usage: old-games ui-snapshot --scene <discover|library|series|category|detail|search|favorites|build-queue|storage|all> [--series <name>] [--game <id>] [--query <text>] [--theme <light|dark|both>] --out <file-or-dir> [--scale 2] [--json]",
                code: "MISSING_OUTPUT_PATH",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let sceneArg = (args.string("scene") ?? "discover").lowercased()
        let themeArg = args.string("theme")?.lowercased()
        let scale = CGFloat(max(1.0, min(4.0, args.double("scale") ?? 2.0)))
        let width = CGFloat(max(800, args.int("width") ?? 1440))
        let height = CGFloat(max(600, args.int("height") ?? 920))
        let logicalSize = CGSize(width: width, height: height)

        let db = openDatabase(customPath: args.string("db"))
        let scanner = makeScanner(rootOverride: args.string("path"))
        let store = HubStoreViewModel(
            database: db,
            scanner: scanner,
            enableLiveWatchers: false
        )

        let defaultGameID = store.games.first?.id ?? "super-mario"
        let requestedGameID: String = {
            if let explicit = args.string("game"),
               let matched = resolveTargetGame(query: explicit, in: store.games) {
                return matched.id
            }
            return args.string("game") ?? defaultGameID
        }()
        let searchQuery = args.string("query") ?? "Mario"

        var scenesToRender: [(slug: String, scene: HubSnapshotScene)] = []
        switch sceneArg {
        case "discover", "home":
            scenesToRender.append(("discover", .discover))
        case "library", "all-games", "arcade":
            scenesToRender.append(("library", .library))
        case "series":
            let rawSeries = args.string("series") ?? "marioSeries"
            let series = GameSeries.fromFlexibleString(rawSeries) ?? .marioSeries
            scenesToRender.append(("series_\(series.rawValue)", .series(series)))
        case "category":
            let raw = args.string("category") ?? "arcadeAction"
            let genre = GameCategory.fromFlexibleString(raw)
            scenesToRender.append(("category_\(genre.rawValue)", .category(genre)))
        case "detail":
            scenesToRender.append(("detail_\(requestedGameID)", .detail(gameID: requestedGameID)))
        case "search":
            scenesToRender.append(("search", .search(query: searchQuery)))
        case "favorites", "fav":
            scenesToRender.append(("favorites", .favorites))
        case "build-queue", "ready-to-build", "readytobuild", "queue":
            scenesToRender.append(("build_queue", .readyToBuild))
        case "storage", "settings", "disk":
            scenesToRender.append(("storage", .storage))
        case "all":
            scenesToRender.append(("discover", .discover))
            scenesToRender.append(("library", .library))
            scenesToRender.append(("storage", .storage))
            if let explicitGame = args.string("game") {
                let gid = resolveTargetGame(query: explicitGame, in: store.games)?.id ?? explicitGame
                scenesToRender.append(("detail_\(gid)", .detail(gameID: gid)))
            } else if let firstGame = store.games.first {
                scenesToRender.append(("detail_\(firstGame.id)", .detail(gameID: firstGame.id)))
            }
        default:
            return emitError(
                message: "Unknown --scene '\(sceneArg)'. Expected discover, library, series, category, detail, search, favorites, build-queue, storage, or all.",
                code: "INVALID_SCENE",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let darkModes: [Bool]
        switch themeArg {
        case "light", "aqua":
            darkModes = [false]
        case "dark", "darkaqua":
            darkModes = [true]
        case "both", "all":
            darkModes = [false, true]
        case nil:
            if sceneArg == "all" {
                darkModes = [false, true]
            } else if outRaw.lowercased().contains("light") {
                darkModes = [false]
            } else {
                darkModes = [true]
            }
        default:
            return emitError(
                message: "Unknown --theme '\(themeArg ?? "")'. Expected light, dark, or both.",
                code: "INVALID_THEME",
                asJSON: args.hasFlag("json"),
                exitCode: 2
            )
        }

        let resolvedOutPath = expandPath(outRaw)
        let outURL = URL(fileURLWithPath: resolvedOutPath)
        let totalOutputs = scenesToRender.count * darkModes.count
        let outLooksLikePNGFile = outURL.pathExtension.lowercased() == "png"

        var writtenEntries: [CLISnapshotFileEntry] = []
        do {
            for (slug, scene) in scenesToRender {
                for isDark in darkModes {
                    let themeSlug = isDark ? "dark" : "light"
                    let destinationURL: URL

                    if totalOutputs == 1 && outLooksLikePNGFile {
                        destinationURL = outURL
                    } else if scenesToRender.count == 1 && outLooksLikePNGFile {
                        let stem = outURL.deletingPathExtension().lastPathComponent
                        destinationURL = outURL
                            .deletingLastPathComponent()
                            .appendingPathComponent("\(stem)_\(themeSlug).png")
                    } else {
                        let baseDir = outLooksLikePNGFile ? outURL.deletingLastPathComponent() : outURL
                        destinationURL = baseDir.appendingPathComponent("\(slug)_\(themeSlug).png")
                    }

                    try FileManager.default.createDirectory(
                        at: destinationURL.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )

                    try OffscreenSnapshotRenderer.renderSnapshot(
                        scene: scene,
                        store: store,
                        isDark: isDark,
                        outputURL: destinationURL,
                        logicalSize: logicalSize,
                        scale: scale
                    )

                    let bytes = fileSizeBytes(at: destinationURL.path) ?? 0
                    writtenEntries.append(CLISnapshotFileEntry(
                        scene: slug,
                        theme: themeSlug,
                        outputPath: destinationURL.path,
                        logicalWidth: Int(logicalSize.width),
                        logicalHeight: Int(logicalSize.height),
                        pixelWidth: Int((logicalSize.width * scale).rounded()),
                        pixelHeight: Int((logicalSize.height * scale).rounded()),
                        bytes: bytes
                    ))
                }
            }

            if args.hasFlag("json") {
                printJSON(CLISnapshotPayload(
                    count: writtenEntries.count,
                    scale: Double(scale),
                    snapshots: writtenEntries
                ))
            } else {
                print("Rendered \(writtenEntries.count) @\(Int(scale))x offscreen UI snapshot(s):")
                for entry in writtenEntries {
                    print("  [\(entry.theme.uppercased())] \(pad(entry.scene, 24)) \(entry.pixelWidth)x\(entry.pixelHeight) -> \(entry.outputPath)")
                }
            }
            return 0
        } catch {
            return emitError(
                message: "UI snapshot rendering failed: \(error.localizedDescription)",
                code: "SNAPSHOT_FAILED",
                asJSON: args.hasFlag("json"),
                exitCode: 1
            )
        }
    }

    // MARK: - 10. doctor

    private static func handleDoctor(_ args: CLIArguments) -> Int32 {
        let fm = FileManager.default
        let scanner = makeScanner(rootOverride: args.string("path"))
        let rootPath = scanner.gamesRootURL.path

        var isDir: ObjCBool = false
        let rootExists = fm.fileExists(atPath: rootPath, isDirectory: &isDir) && isDir.boolValue
        let specExists = fm.fileExists(atPath: HubConstants.specFilePath)

        var warnings: [String] = []
        if !specExists {
            warnings.append("Specification file missing at \(HubConstants.specFilePath)")
        }

        var dbHealthy = false
        var dbPath = HubDatabase.defaultDatabasePath()
        let activeDB: HubDatabase?
        do {
            let requestedPath = args.string("db") ?? ProcessInfo.processInfo.environment["OLD_GAMES_DB_PATH"]
            let db = try requestedPath.map { try HubDatabase(databasePath: $0 == ":memory:" ? $0 : expandPath($0)) } ?? HubDatabase()
            db.purgeLegacyCartridgeArtifacts()
            dbPath = db.databasePath
            let prev = db.setting(forKey: "doctor_last_check")
            db.setSetting(Date().ISO8601Format(), forKey: "doctor_last_check")
            if db.setting(forKey: "doctor_last_check") != nil || prev != nil {
                dbHealthy = true
            }
            activeDB = db
        } catch {
            warnings.append("Default HubDatabase check failed: \(error.localizedDescription)")
            activeDB = try? HubDatabase(databasePath: ":memory:")
        }

        let scanResult = scanner.scan(database: activeDB)
        let games = scanResult.games
        let installedCount = games.filter { $0.installState.isInstalled }.count
        let readyCount = games.filter { !$0.installState.isInstalled }.count
        let diskOverview = DiskSpaceInspector.measureDiskOverview(for: games)

        let hasLegacyPack = games.contains { $0.id.hasPrefix("pack") }
        if hasLegacyPack {
            warnings.append("Unexpected legacy pack cartridge entry detected in scan result.")
        }

        let iconCG = MasterAppIconRenderer.renderIconCGImage(size: 64)
        let iconHealthy = (iconCG.width == 64 && iconCG.height == 64)
        if !iconHealthy {
            warnings.append("MasterAppIconRenderer failed 64x64 check.")
        }

        let sample = games.first ?? DiscoveredGame(
            id: "doctor-probe",
            title: "Doctor Probe",
            subtitle: "Synthetic Probe",
            tagline: "Doctor artwork verification probe",
            editorialSummary: "Synthetic probe",
            sourceDirectoryPath: rootPath,
            appBundleName: "Doctor Probe.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        let artCG = EditorialArtworkRenderer.renderArtworkCGImage(for: sample, style: .cardCover)
        let artworkHealthy = (artCG.width > 0 && artCG.height > 0)
        if !artworkHealthy {
            warnings.append("EditorialArtworkRenderer failed cardCover check.")
        }

        let hubAppPath = "/Applications/\(HubConstants.appBundleName)"
        let cliPath = (NSHomeDirectory() as NSString).appendingPathComponent(".local/bin/old-games")
        let hubAppExists = fm.fileExists(atPath: hubAppPath)
        let cliExists = fm.fileExists(atPath: cliPath)

        let gameChecks: [CLIDoctorGameCheck] = games.map { g in
            let report = scanResult.validationReports.first(where: { $0.gameID == g.id })
                ?? GameDirectoryInspector.validateDirectory(at: URL(fileURLWithPath: g.sourceDirectoryPath))
            return CLIDoctorGameCheck(
                id: g.id,
                title: g.title,
                series: g.primarySeries.displayTitle,
                installBadge: g.installState.badgeText,
                appSizeBytes: g.installedAppSizeBytes,
                formattedAppSize: g.formattedAppSize,
                installedAppPath: g.installedAppPath,
                packageScriptPath: g.packageScriptPath,
                tier: report.tier,
                isValidGameDirectory: report.isValidGameDirectory,
                issueCount: report.issues.count
            )
        }

        let healthy = rootExists && dbHealthy && iconHealthy && artworkHealthy && !games.isEmpty && !hasLegacyPack
        let payload = CLIDoctorPayload(
            healthy: healthy,
            version: HubConstants.appVersion,
            build: HubConstants.buildNumber,
            gamesRootPath: rootPath,
            gamesRootExists: rootExists,
            specFilePath: HubConstants.specFilePath,
            specFileExists: specExists,
            databasePath: dbPath,
            databaseHealthy: dbHealthy,
            iconRendererHealthy: iconHealthy,
            artworkRendererHealthy: artworkHealthy,
            installedHubAppExists: hubAppExists,
            installedCLIExists: cliExists,
            discoveredCount: games.count,
            installedGameCount: installedCount,
            readyToBuildCount: readyCount,
            diskOverview: diskOverview,
            games: gameChecks,
            warnings: warnings
        )

        if args.hasFlag("json") {
            printJSON(payload)
        } else {
            print("OLD GAMES HUB DOCTOR — \(healthy ? "HEALTHY" : "DEGRADED")")
            print("  Version:          \(payload.version) (\(payload.build))")
            print("  Games Root:       \(payload.gamesRootPath) [\(rootExists ? "OK" : "MISSING")]")
            print("  Spec File:        \(payload.specFilePath) [\(specExists ? "OK" : "MISSING")]")
            print("  SQLite WAL DB:    \(payload.databasePath) [\(dbHealthy ? "OK" : "FAIL")]")
            print("  Icon Renderer:    \(iconHealthy ? "OK" : "FAIL")")
            print("  Artwork Engine:   \(artworkHealthy ? "OK" : "FAIL")")
            print("  Hub App Bundle:   \(hubAppExists ? "\(hubAppPath) (\(diskOverview.formattedHubAppSize))" : "Not Installed Yet")")
            print("  Global CLI:       \(cliExists ? cliPath : "Not Installed Yet")")
            print("  Disk Available:   \(diskOverview.formattedAvailableSpace) / \(diskOverview.formattedTotalVolumeSpace) (Games: \(diskOverview.formattedInstalledGamesTotal))")
            print("  Discovered Games: \(games.count) (\(installedCount) installed, \(readyCount) ready to build)")
            for chk in gameChecks {
                print("    - [\(chk.installBadge)] \(chk.title) (\(chk.id)) · \(chk.series) · \(chk.formattedAppSize)")
            }
            if !warnings.isEmpty {
                print("  Warnings:")
                for w in warnings {
                    print("    ! \(w)")
                }
            }
        }

        return healthy ? 0 : 1
    }

    // MARK: - Formatting & Output Utilities

    private static func printUsage() {
        let usage = """
        old-games \(HubConstants.appVersion) — Curated Native macOS Retro Game Hub CLI

        USAGE:
          old-games <subcommand> [options]

        SUBCOMMANDS:
          list [--installed|--ready|--favorites] [--series <name>] [--category <name>] [--json]
              List curated standalone games discovered under \(HubConstants.defaultGamesRootPath).

          search <query> [--json]
              Search games by title, series, English/Chinese aliases, or engine keywords.

          inspect <game-id> [--json]
              Inspect series classification, app size, disk space, controls, and spec validation.

          scan [--path <dir>] [--json]
              Scan a directory for compliant Tier A / Tier B retro game repositories.

          build <game-id> [--json]
              Build and install a source-only or existing game via scripts/package_app.sh.

          launch <game-id> [--self-test] [--json]
              Launch an installed game .app (or run its silent headless --self-test).

          favorite <game-id> [--on|--off] [--json]
              Toggle or explicitly set favorite status in SQLite WAL storage.

          stats [--json]
              Show playtime, per-app disk footprint, free disk space, and external game achievements.

          render-icon --out <path.png> [--size 1024] [--icns <path.icns>] [--json]
              Render the flagship macOS squircle AppIcon PNG and optional 10-size .icns bundle.

          ui-snapshot --scene <discover|library|series|category|detail|search|favorites|build-queue|storage|all>
                      [--series <name>] [--game <id>] [--query <text>] [--theme <light|dark|both>]
                      --out <file-or-dir> [--scale 2] [--json]
              Render silent offscreen @2x Retina Light/Dark window snapshots.

          verify [--path <directory>] [--json]
              Validate discovered game directories. Returns failure for empty or invalid catalogs.

          doctor [--json]
              Run end-to-end health diagnostics across storage, discovery, disk space, and art pipelines.
        """
        print(usage)
    }

    private static func printJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(value),
           let text = String(data: data, encoding: .utf8) {
            print(text)
        } else {
            print("{}")
        }
    }

    private static func emitError(
        message: String,
        code: String,
        asJSON: Bool,
        exitCode: Int32
    ) -> Int32 {
        if asJSON {
            printJSON(CLIErrorPayload(ok: false, error: message, code: code))
        } else {
            writeStderr("Error [\(code)]: \(message)\n")
        }
        return exitCode
    }

    private static func writeStderr(_ text: String) {
        if let data = text.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        if text.count >= width {
            return String(text.prefix(width))
        }
        return text.padding(toLength: width, withPad: " ", startingAt: 0)
    }

    private static func fileSizeBytes(at path: String) -> Int64? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let num = attrs[.size] as? NSNumber else {
            return nil
        }
        return num.int64Value
    }
}

// MARK: - CLI Main Entry

@MainActor
@main
struct OldGamesCLIMain {
    static func main() async {
        let status = await OldGamesCLIRunner.run(arguments: Array(CommandLine.arguments.dropFirst()))
        fflush(nil)
        Darwin.exit(status)
    }
}
