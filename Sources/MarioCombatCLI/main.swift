import AppKit
import Darwin
import Foundation
import MarioCombatCore

private struct GameSummary: Encodable {
    let id: String
    let title: String
    let titleZh: String
    let year: Int
    let creator: String
    let players: Int
    let width: Int
    let height: Int
    let fps: Double
}

private struct EditionInfo: Encodable {
    let id: String
    let title: String
    let titleZh: String
    let year: Int
    let creator: String
    let sourceURL: String
    let description: String
    let controls: [GameControl]
    let combos: [String]
    let gamepad: [String]
    let gamepadP2: [String]
    let mode: String
    let movie: String
    let sha256: String
}

private struct CommandResult: Encodable {
    let success: Bool
    let message: String
    let lines: [String]
}

private enum CLIError: LocalizedError {
    case usage(String)
    case appNotFound
    case processFailed(String)

    var errorDescription: String? {
        switch self {
        case .usage(let message), .processFailed(let message): return message
        case .appNotFound: return "MarioCombatApp was not found beside the mario-combat executable."
        }
    }
}

@main
@MainActor
struct MarioCombatCLI {
    static func main() {
        do {
            try run(Array(CommandLine.arguments.dropFirst()))
        } catch {
            FileHandle.standardError.write(Data("mario-combat: \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func run(_ arguments: [String]) throws {
        guard let command = arguments.first else { throw CLIError.usage(usage) }
        let options = Array(arguments.dropFirst())
        switch command {
        case "list":
            let json = options.contains("--json")
            guard options.allSatisfy({ $0 == "--json" }) else {
                throw CLIError.usage("list accepts only --json.")
            }
            let games = try GameCatalog.load(from: GameResources.directory())
            if json {
                try printJSON(games.map {
                    GameSummary(id: $0.id, title: $0.title, titleZh: $0.titleZh,
                                year: $0.year, creator: $0.creator, players: $0.players,
                                width: $0.width, height: $0.height, fps: $0.fps)
                })
            } else {
                for game in games {
                    print("\(game.id)\t\(game.title) (\(game.year))\t\(game.players)P\t\(game.width)×\(game.height) @ \(game.fps)Hz")
                }
            }

        case "verify":
            guard options.allSatisfy({ $0 == "--all" || $0 == "--json" }) else {
                throw CLIError.usage("verify accepts --all and/or --json.")
            }
            do {
                let lines = try GameCatalog.validate(root: GameResources.directory())
                if options.contains("--json") {
                    try printJSON(CommandResult(success: true, message: "All game resources passed SHA-256 validation.", lines: lines))
                } else {
                    lines.forEach { print($0) }
                    print("Verified \(lines.count) game resources.")
                }
            } catch {
                guard options.contains("--json") else { throw error }
                try printJSON(CommandResult(success: false, message: error.localizedDescription, lines: []))
                exit(EXIT_FAILURE)
            }

        case "info":
            let parsed = try parseInfo(options)
            let root = try GameResources.directory()
            let game = try GameCatalog.edition(id: parsed.edition, from: root)
            let invincible = parsed.mode == "invincible"
            let info = EditionInfo(
                id: game.id, title: game.title, titleZh: game.titleZh,
                year: game.year, creator: game.creator, sourceURL: game.sourceURL, description: game.description,
                controls: game.controls, combos: game.combos, gamepad: game.gamepad,
                gamepadP2: game.gamepadP2, mode: parsed.mode,
                movie: game.movie(invincible: invincible),
                sha256: game.sha256(invincible: invincible)
            )
            if parsed.json {
                try printJSON(info)
            } else {
                print("\(game.title) / \(game.titleZh)")
                print("ID: \(game.id)  Year: \(game.year)  Creator: \(game.creator)")
                print("Source: \(game.sourceURL)")
                print("Mode: \(parsed.mode)")
                print("Movie: \(game.movie(invincible: invincible))")
                print("SHA-256: \(game.sha256(invincible: invincible))")
                print(game.description)
                for control in game.controls { print("\(control.action): \(control.key)") }
            }

        case "self-test":
            guard options.isEmpty else { throw CLIError.usage("self-test takes no options.") }
            let status = try launchApp(arguments: ["--self-test-all"])
            if status == 0 { print("Native self-test passed.") }
            if status != 0 { exit(EXIT_FAILURE) }

        case "snapshot":
            let parsed = try parseSnapshot(options)
            let nativeArguments: [String]
            if parsed.scene == "lobby" {
                nativeArguments = [
                    "--render-lobby", parsed.output.path,
                    "--edition", parsed.edition,
                    "--mode", parsed.mode,
                    "--scale", String(parsed.scale)
                ]
            } else {
                nativeArguments = [
                    "--player-snapshot", parsed.output.path,
                    "--edition", parsed.edition,
                    "--mode", parsed.mode
                ]
            }
            let status = try launchApp(arguments: nativeArguments)
            if status == 0 { print("Snapshot exported: \(parsed.output.path)") }
            if status != 0 { exit(EXIT_FAILURE) }

        case "render-icon":
            let parsed = try parseRenderIcon(options)
            try renderIcon(to: parsed.output, size: parsed.size)
            print("Icon rendered: \(parsed.output.path) (\(parsed.size)×\(parsed.size))")

        case "play":
            let parsed = try parsePlay(options)
            let appArguments = ["--edition", parsed.edition, "--mode", parsed.mode] + (parsed.mute ? ["--mute"] : [])
            let status = try launchApp(arguments: appArguments)
            if status != 0 { exit(EXIT_FAILURE) }

        case "help", "--help", "-h":
            print(usage)

        default:
            throw CLIError.usage("Unknown command: \(command)\n\n\(usage)")
        }
    }

    private static func parseInfo(_ options: [String]) throws -> (edition: String, mode: String, json: Bool) {
        var edition: String?
        var mode = "original"
        var json = false
        var index = 0
        while index < options.count {
            switch options[index] {
            case "--edition":
                index += 1
                guard options.indices.contains(index), !options[index].hasPrefix("--") else {
                    throw CLIError.usage("info --edition requires an id.")
                }
                edition = options[index]
            case "--mode":
                index += 1
                guard options.indices.contains(index), ["original", "invincible", "god"].contains(options[index]) else {
                    throw CLIError.usage("info --mode requires original or invincible.")
                }
                mode = options[index] == "god" ? "invincible" : options[index]
            case "--json": json = true
            default: throw CLIError.usage("Unknown info option: \(options[index])")
            }
            index += 1
        }
        guard let edition, !edition.isEmpty else { throw CLIError.usage("info requires --edition <id>.") }
        return (edition, mode, json)
    }

    private static func parsePlay(_ options: [String]) throws -> (edition: String, mode: String, mute: Bool) {
        var edition: String?
        var mode = "original"
        var mute = false
        var index = 0
        while index < options.count {
            switch options[index] {
            case "--edition":
                index += 1
                guard options.indices.contains(index), !options[index].hasPrefix("--") else {
                    throw CLIError.usage("play --edition requires an id.")
                }
                edition = options[index]
            case "--mode":
                index += 1
                guard options.indices.contains(index), ["original", "invincible", "god"].contains(options[index]) else {
                    throw CLIError.usage("play --mode requires original or invincible.")
                }
                mode = options[index] == "god" ? "invincible" : options[index]
            case "--mute": mute = true
            default: throw CLIError.usage("Unknown play option: \(options[index])")
            }
            index += 1
        }
        guard let edition, !edition.isEmpty else { throw CLIError.usage("play requires --edition <id>.") }
        return (edition, mode, mute)
    }

    private static func parseSnapshot(_ options: [String]) throws -> (
        scene: String, edition: String, output: URL, scale: Int, mode: String
    ) {
        var scene: String?
        var edition: String?
        var output: URL?
        var scale = 2
        var mode = "original"
        var index = 0
        while index < options.count {
            switch options[index] {
            case "--scene":
                index += 1
                guard options.indices.contains(index), ["lobby", "gameplay"].contains(options[index]) else {
                    throw CLIError.usage("snapshot --scene requires lobby or gameplay.")
                }
                scene = options[index]
            case "--edition":
                index += 1
                guard options.indices.contains(index), !options[index].hasPrefix("--") else {
                    throw CLIError.usage("snapshot --edition requires an id.")
                }
                edition = options[index]
            case "--out":
                index += 1
                guard options.indices.contains(index), !options[index].hasPrefix("--") else {
                    throw CLIError.usage("snapshot --out requires a PNG path.")
                }
                output = URL(fileURLWithPath: options[index]).standardizedFileURL
            case "--scale":
                index += 1
                guard options.indices.contains(index), let value = Int(options[index]), (1...4).contains(value) else {
                    throw CLIError.usage("snapshot --scale must be an integer from 1 through 4.")
                }
                scale = value
            case "--mode":
                index += 1
                guard options.indices.contains(index), ["original", "invincible", "god"].contains(options[index]) else {
                    throw CLIError.usage("snapshot --mode requires original or invincible.")
                }
                mode = options[index] == "god" ? "invincible" : options[index]
            default:
                throw CLIError.usage("Unknown snapshot option: \(options[index])")
            }
            index += 1
        }
        guard let scene, let edition, !edition.isEmpty, let output else {
            throw CLIError.usage("snapshot requires --scene lobby|gameplay --edition <id> --out <path.png>.")
        }
        guard output.pathExtension.lowercased() == "png" else {
            throw CLIError.usage("snapshot output must use the .png extension.")
        }
        guard scene != "gameplay" || scale == 2 else {
            throw CLIError.usage("gameplay snapshots are captured at the verified native 2× scale.")
        }
        return (scene, edition, output, scale, mode)
    }

    private static func parseRenderIcon(_ options: [String]) throws -> (output: URL, size: Int) {
        var output: URL?
        var size = 1024
        var index = 0
        while index < options.count {
            switch options[index] {
            case "--out":
                index += 1
                guard options.indices.contains(index), !options[index].hasPrefix("--") else {
                    throw CLIError.usage("render-icon --out requires a PNG path.")
                }
                output = URL(fileURLWithPath: options[index]).standardizedFileURL
            case "--size":
                index += 1
                guard options.indices.contains(index), let value = Int(options[index]), (64...4096).contains(value) else {
                    throw CLIError.usage("render-icon --size must be between 64 and 4096.")
                }
                size = value
            default:
                throw CLIError.usage("Unknown render-icon option: \(options[index])")
            }
            index += 1
        }
        guard let output else { throw CLIError.usage("render-icon requires --out <path.png>.") }
        guard output.pathExtension.lowercased() == "png" else {
            throw CLIError.usage("render-icon output must use the .png extension.")
        }
        return (output, size)
    }

    private static func renderIcon(to output: URL, size: Int) throws {
        let resourceRoot = try GameResources.directory()
        let repositoryRoot = resourceRoot.deletingLastPathComponent()
        let candidates = [
            resourceRoot.appendingPathComponent("artwork/icon-master.png"),
            repositoryRoot.appendingPathComponent("assets/AppIcon-1024.png"),
            Bundle.main.resourceURL?.appendingPathComponent("AppIcon-1024.png")
        ].compactMap { $0 }
        guard let sourceURL = candidates.first(where: { FileManager.default.isReadableFile(atPath: $0.path) }),
              sourceURL.standardizedFileURL != output.standardizedFileURL,
              let source = NSImage(contentsOf: sourceURL),
              source.size.width > 0, source.size.height > 0 else {
            throw CLIError.processFailed(
                "No readable icon master found at OriginalPlayer/artwork/icon-master.png or assets/AppIcon-1024.png."
            )
        }
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw CLIError.processFailed("Could not allocate the icon bitmap context.")
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: CGFloat(size), height: CGFloat(size)).fill()
        let factor = min(CGFloat(size) / source.size.width, CGFloat(size) / source.size.height)
        let drawSize = NSSize(width: source.size.width * factor, height: source.size.height * factor)
        let destination = NSRect(
            x: (CGFloat(size) - drawSize.width) / 2,
            y: (CGFloat(size) - drawSize.height) / 2,
            width: drawSize.width,
            height: drawSize.height
        )
        source.draw(in: destination)
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()

        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CLIError.processFailed("Could not encode the icon as PNG.")
        }
        try FileManager.default.createDirectory(
            at: output.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try png.write(to: output, options: .atomic)
    }

    private static func launchApp(arguments: [String]) throws -> Int32 {
        let executable = (Bundle.main.executableURL
            ?? URL(fileURLWithPath: CommandLine.arguments[0]))
            .standardizedFileURL.resolvingSymlinksInPath()
        let app = executable.deletingLastPathComponent().appendingPathComponent("MarioCombatApp")
        guard FileManager.default.isExecutableFile(atPath: app.path) else { throw CLIError.appNotFound }
        let process = Process()
        process.executableURL = app
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            throw CLIError.processFailed("Could not start MarioCombatApp: \(error.localizedDescription)")
        }
    }

    private static func printJSON<T: Encodable>(_ value: T) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(value)
        guard let output = String(data: data, encoding: .utf8) else {
            throw CLIError.processFailed("Could not encode JSON output as UTF-8.")
        }
        print(output)
    }

    private static let usage = """
    Mario Combat — classic Flash action collection

    Commands:
      mario-combat list [--json]
      mario-combat verify [--all] [--json]
      mario-combat info --edition <id> [--mode original|invincible] [--json]
      mario-combat self-test
      mario-combat snapshot --scene lobby|gameplay --edition <id> --out <path.png> [--scale 2]
      mario-combat render-icon --out <path.png> [--size 1024]
      mario-combat play --edition <id> [--mode original|invincible] [--mute]

    verify checks original and invincible SWF SHA-256 hashes for every catalog
    entry. self-test and snapshot delegate to the bundled native app's silent
    diagnostics. render-icon exports a square PNG from the icon master. play is
    the only command that opens the game UI.
    """
}
