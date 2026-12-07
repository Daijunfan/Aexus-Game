import Foundation
import TankCore
import TankRenderer

@main
struct TankCLIMain {
    static func main() {
        do {
            let exitCode = try run(Array(CommandLine.arguments.dropFirst()))
            exit(exitCode)
        } catch {
            FileHandle.standardError.write(Data("tank-classics: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    private static func run(_ args: [String]) throws -> Int32 {
        guard let command = args.first else {
            printUsage()
            return 0
        }
        let rest = Array(args.dropFirst())

        switch command {
        case "list-games":
            return try handleListGames(rest)
        case "game-info":
            return try handleGameInfo(rest)
        case "launch":
            return try handleLaunch(rest)
        case "snapshot":
            return try handleSnapshot(rest)
        case "render-icon":
            return try handleRenderIcon(rest)
        case "render-assets":
            return try handleRenderAssets(rest)
        case "verify-catalog":
            return try handleVerifyCatalog(rest)
        case "--self-test":
            guard let exe = resolveAppExecutable() else { throw TankCoreError.invalidArgument("找不到 Tank Classics.app") }
            let process = Process()
            process.executableURL = exe
            process.arguments = ["--self-test", "--mute"] + rest
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        case "--version", "-v", "version":
            print("tank-classics 2.0.0")
            return 0
        case "--help", "-h", "help":
            printUsage()
            return 0
        default:
            throw TankCoreError.invalidArgument("Unknown command '\(command)'. Run 'tank-classics --help' for usage.")
        }
    }

    // MARK: - Commands

    private static func handleListGames(_ args: [String]) throws -> Int32 {
        let json = args.contains("--json")
        let categoryRaw = optionValue("--category", in: args)
        let resources = try resolveResources(in: args)
        let catalog = try TankCatalog.load(from: resources)

        let games: [TankGame]
        if let categoryRaw {
            guard let category = TankCategory(rawValue: categoryRaw) else {
                throw TankCoreError.invalidArgument("Invalid --category '\(categoryRaw)'. Expected one of: fc, campaign, maze, ballistics.")
            }
            games = catalog.games(in: category)
        } else {
            games = catalog.games
        }

        if json {
            struct Payload: Encodable {
                let count: Int
                let games: [TankGame]
            }
            try printJSON(Payload(count: games.count, games: games))
        } else {
            for game in games {
                print("\(game.id)\t[\(game.category.rawValue)/\(game.runtime.rawValue)]\t\(game.fullName)\t(\(game.year), \(game.playersBadge))")
            }
        }
        return 0
    }

    private static func handleGameInfo(_ args: [String]) throws -> Int32 {
        guard let gameID = optionValue("--game", in: args) ?? optionValue("--edition", in: args) else {
            throw TankCoreError.invalidArgument("game-info requires --game <id>")
        }
        let json = args.contains("--json")
        let mode = try parseMode(in: args)
        let resources = try resolveResources(in: args)
        let catalog = try TankCatalog.load(from: resources)
        guard let game = catalog.game(id: gameID) else {
            throw TankCoreError.unknownGame(gameID)
        }

        let mediaRel = game.mediaFile(for: mode)
        let mediaURL = resources.appendingPathComponent(mediaRel)
        let exists = FileManager.default.fileExists(atPath: mediaURL.path)
        let actualSHA = exists ? (try? TankCatalog.sha256Hex(of: mediaURL)) : nil

        if json {
            struct InfoPayload: Encodable {
                let game: TankGame
                let mode: TankPlayMode
                let mediaFile: String
                let mediaExists: Bool
                let expectedSHA256: String?
                let actualSHA256: String?
                let sha256Matches: Bool
            }
            let expected = game.expectedSHA256(for: mode)
            let matches = (expected != nil && actualSHA != nil && expected?.lowercased() == actualSHA?.lowercased())
            try printJSON(InfoPayload(
                game: game,
                mode: mode,
                mediaFile: mediaRel,
                mediaExists: exists,
                expectedSHA256: expected,
                actualSHA256: actualSHA,
                sha256Matches: matches
            ))
        } else {
            print("\(game.fullName) (\(game.year))")
            print("ID: \(game.id) | Category: \(game.category.displayName) | Runtime: \(game.runtime.displayName)")
            print("Mode: \(mode.displayName) | File: \(mediaRel) (\(exists ? "present" : "missing"))")
            if let actualSHA {
                print("SHA-256: \(actualSHA)")
            }
            print("")
            print(game.formattedControls)
        }
        return 0
    }

    private static func handleRenderIcon(_ args: [String]) throws -> Int32 {
        guard let outPath = optionValue("--out", in: args) else {
            throw TankCoreError.invalidArgument("render-icon requires --out <path.png>")
        }
        let size: Int
        if let rawSize = optionValue("--size", in: args) {
            guard let parsed = Int(rawSize), (16...2048).contains(parsed) else {
                throw TankCoreError.invalidArgument("--size must be an integer between 16 and 2048")
            }
            size = parsed
        } else {
            size = 1024
        }

        let outURL = URL(fileURLWithPath: outPath).standardizedFileURL
        try TankIconRenderer.writeIcon(to: outURL, size: size)
        print("Rendered icon (\(size)x\(size)) to \(outURL.path)")
        return 0
    }

    private static func handleRenderAssets(_ args: [String]) throws -> Int32 {
        guard let outDir = optionValue("--out", in: args) else {
            throw TankCoreError.invalidArgument("render-assets requires --out <dir>")
        }
        let resources = try resolveResources(in: args)
        let catalog = try TankCatalog.load(from: resources)
        let outURL = URL(fileURLWithPath: outDir, isDirectory: true).standardizedFileURL
        let files = try TankArtworkRenderer.renderAllAssets(
            catalog: catalog,
            resourcesRoot: resources,
            outputDirectory: outURL
        )
        for file in files {
            print("Rendered \(file.path)")
        }
        return 0
    }

    private static func handleSnapshot(_ args: [String]) throws -> Int32 {
        guard let outPath = optionValue("--out", in: args) else {
            throw TankCoreError.invalidArgument("snapshot requires --out <path.png>")
        }
        let scene = optionValue("--scene", in: args) ?? "gameplay"
        let scale = Int(optionValue("--scale", in: args) ?? "2") ?? 2
        let resources = try resolveResources(in: args)
        let catalog = try TankCatalog.load(from: resources)

        let game: TankGame
        if let gameID = optionValue("--game", in: args) ?? optionValue("--edition", in: args) {
            guard let found = catalog.game(id: gameID) else {
                throw TankCoreError.unknownGame(gameID)
            }
            game = found
        } else if let first = catalog.games.first {
            game = first
        } else {
            throw TankCoreError.invalidCatalogFormat("catalog contains no games")
        }

        let outURL = URL(fileURLWithPath: outPath).standardizedFileURL
        try TankArtworkRenderer.renderSnapshot(
            game: game,
            scene: scene,
            resourcesRoot: resources,
            outputURL: outURL,
            scale: scale
        )
        print("Exported snapshot (\(game.id) / \(scene)) to \(outURL.path)")
        return 0
    }

    private static func handleVerifyCatalog(_ args: [String]) throws -> Int32 {
        let json = args.contains("--json")
        let resources = try resolveResources(in: args)
        let catalog = try TankCatalog.load(from: resources)
        let report = catalog.verifyFiles(in: resources)

        if json {
            try printJSON(report)
        } else {
            print("Catalog verification: \(report.passedGames)/\(report.totalGames) passed (ok=\(report.ok))")
            for item in report.results where !item.ok {
                print("  FAIL \(item.id): \(item.issues.joined(separator: "; "))")
            }
        }
        return report.ok ? 0 : 1
    }

    private static func handleLaunch(_ args: [String]) throws -> Int32 {
        let appExecutable = resolveAppExecutable()
        guard let appExecutable else {
            throw TankCoreError.invalidArgument(
                "Could not locate installed Tank Classics.app (/Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp)."
            )
        }

        var forwardArgs: [String] = []
        if let gameID = optionValue("--game", in: args) ?? optionValue("--edition", in: args) {
            forwardArgs += ["--game", gameID]
        }
        let mode = try parseMode(in: args)
        if args.contains("--god-mode") || optionValue("--mode", in: args) == "god" {
            forwardArgs.append("--god-mode")
        } else if args.contains("--original") || optionValue("--mode", in: args) == "original" || mode == .original {
            if args.contains("--original") || optionValue("--mode", in: args) != nil {
                forwardArgs.append("--original")
            }
        }
        if args.contains("--mute") {
            forwardArgs.append("--mute")
        }

        let process = Process()
        process.executableURL = appExecutable
        process.arguments = forwardArgs
        try process.run()
        return 0
    }

    // MARK: - Helpers

    private static func optionValue(_ flag: String, in args: [String]) -> String? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    private static func explicitResourcesURL(in args: [String]) -> URL? {
        if let raw = optionValue("--resources", in: args) {
            return URL(fileURLWithPath: raw, isDirectory: true)
        }
        return nil
    }

    private static func resolveResources(in args: [String]) throws -> URL {
        if let explicit = explicitResourcesURL(in: args) {
            return try TankResources.directory(explicit: explicit)
        }
        if let local = try? TankResources.directory(explicit: nil) {
            return local
        }
        let installed = URL(fileURLWithPath: "/Applications/Tank Classics.app/Contents/Resources/OriginalPlayer", isDirectory: true)
        if TankResources.isValidResourcesDirectory(installed) {
            return installed
        }
        return try TankResources.directory(explicit: nil)
    }

    private static func parseMode(in args: [String]) throws -> TankPlayMode {
        if let raw = optionValue("--mode", in: args) {
            guard let parsed = TankPlayMode(rawValue: raw) else {
                throw TankCoreError.invalidArgument("--mode requires 'original' or 'god'")
            }
            return parsed
        }
        if args.contains("--god-mode") { return .god }
        return .original
    }

    private static func resolveAppExecutable() -> URL? {
        let fm = FileManager.default
        let candidates: [URL] = [
            URL(fileURLWithPath: "/Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp"),
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp"),
            URL(fileURLWithPath: CommandLine.arguments.first ?? "").deletingLastPathComponent().appendingPathComponent("TankClassicsApp")
        ]
        return candidates.first { fm.isExecutableFile(atPath: $0.path) }
    }

    private static func printJSON<T: Encodable>(_ value: T) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(value)
        if let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    }

    private static func printUsage() {
        print("""
        Usage: tank-classics <command> [options]

        Commands:
          list-games [--category <fc|campaign|maze|ballistics>] [--json]
          game-info --game <id> [--mode <original|god>] [--god-mode] [--json]
          launch [--game <id>] [--god-mode] [--original] [--mute]
          snapshot [--game <id>] [--scene <cover|gameplay>] --out <path.png> [--scale <1|2>]
          render-icon --out <path.png> [--size <16..2048>]
          render-assets --out <dir>
          verify-catalog [--json]
          --self-test [--game <id>] [--original | --god-mode]
        """)
    }
}
