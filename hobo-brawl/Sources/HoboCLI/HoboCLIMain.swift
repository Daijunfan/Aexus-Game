import AppKit
import CoreGraphics
import Foundation
import HoboAudio
import HoboCore
import HoboRenderer
import HoboStorage
import HoboWorld

@main
struct HoboCLIMain {
    @MainActor
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let subcommand = args.first else {
            printUsage()
            return
        }

        // Interactive launch requests inherit the user's audio configuration.
        if subcommand != "play" && subcommand != "launch" { setenv("HOBO_SILENT", "1", 1) }
        let arguments = args.dropFirst()
        do {
            switch subcommand {
            case "list-editions":
                try listEditions(options(arguments, valueFlags: []))
            case "edition-info":
                try editionInfo(options(arguments, valueFlags: ["--edition", "--mode"], switches: ["--original", "--god-mode", "--json"]))
            case "play", "launch":
                try await playEdition(options(arguments, valueFlags: ["--edition", "--mode"], switches: ["--original", "--god-mode", "--mute", "--json"]))
            case "render-icon":
                try handleRenderIcon(args: options(arguments, valueFlags: ["--out", "--size"]))
            case "render-assets":
                try handleRenderAssets(args: options(arguments, valueFlags: ["--out"]))
            case "snapshot":
                let parsed = try options(arguments, valueFlags: ["--edition", "--scene", "--out", "--scale"])
                if parsed["--edition"] != nil {
                    try exportEditionFrame(parsed)
                } else {
                    try handleSnapshot(args: parsed)
                }
            case "verify-game":
                try handleVerifyGame(args: options(arguments, valueFlags: []))
            case "simulate":
                try handleSimulate(args: options(arguments, valueFlags: ["--section", "--difficulty"], switches: ["--json", "--all-combos"]))
            case "audio-check":
                try handleAudioCheck(args: options(arguments, valueFlags: []))
            case "bench":
                try handleBench(args: options(arguments, valueFlags: ["--frames", "--render-frames"]))
            case "--help", "-h", "help":
                printUsage()
            default:
                FileHandle.standardError.write(Data("Unknown subcommand: \(subcommand)\n".utf8))
                printUsage()
                Foundation.exit(1)
            }
        } catch {
            FileHandle.standardError.write(Data("Error: \(error.localizedDescription)\n".utf8))
            Foundation.exit(1)
        }
    }

    static func argumentError(_ message: String) -> NSError {
        NSError(domain: "HoboCLI", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func options(
        _ arguments: ArraySlice<String>,
        valueFlags: Set<String>,
        switches: Set<String> = ["--json"]
    ) throws -> [String: String] {
        var parsed: [String: String] = [:]
        var iterator = arguments.makeIterator()
        while let key = iterator.next() {
            guard parsed[key] == nil else { throw argumentError("Duplicate option \(key)") }
            if switches.contains(key) {
                parsed[key] = "true"
            } else if valueFlags.contains(key) {
                guard let value = iterator.next(), !value.isEmpty, !value.hasPrefix("--") else {
                    throw argumentError("Missing value for \(key)")
                }
                parsed[key] = value
            } else {
                throw argumentError("Unknown option \(key)")
            }
        }
        return parsed
    }

    static func printJSON(_ payload: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }

    private static func handleRenderIcon(args: [String: String]) throws {
        let path = args["--out"] ?? "/tmp/hobo_icon.png"
        guard let size = Int(args["--size"] ?? "1024"), (16...1024).contains(size) else {
            throw argumentError("--size must be an integer between 16 and 1024")
        }
        try OriginalFrameArtwork.renderIcon(size: size, to: URL(fileURLWithPath: path))
        if args["--json"] != nil {
            try printJSON(["status": "ok", "out": path, "size": size, "source": "original-frame"])
        } else {
            print("Exported \(size)x\(size) icon from original artwork -> \(path)")
        }
    }

    private static func handleRenderAssets(args: [String: String]) throws {
        let path = args["--out"] ?? "./assets"
        try OriginalFrameArtwork.renderAssets(to: URL(fileURLWithPath: path, isDirectory: true))
        if args["--json"] != nil {
            try printJSON(["status": "ok", "dir": path, "source": "original-frame"])
        } else {
            print("Exported original-frame cover, banner and screenshots -> \(path)")
        }
    }

    private static func handleSnapshot(args: [String: String]) throws {
        let scene = args["--scene"] ?? "title"
        guard let scale = Double(args["--scale"] ?? "2"), scale.isFinite, scale > 0 else {
            throw argumentError("--scale must be a finite positive number")
        }
        if scene == "all" {
            let path = args["--out"] ?? "/tmp/hobo_snapshots"
            try OriginalFrameArtwork.snapshots(scale: scale, to: URL(fileURLWithPath: path, isDirectory: true))
            let count = OriginalFrameArtwork.scenes.count
            if args["--json"] != nil {
                try printJSON(["status": "ok", "scenes": count, "dir": path, "source": "original-frame"])
            } else {
                print("Exported \(count) original snapshots at \(scale)x -> \(path)")
            }
        } else {
            let path = args["--out"] ?? "/tmp/hobo_snapshot.png"
            try OriginalFrameArtwork.snapshot(scene: scene, scale: scale, to: URL(fileURLWithPath: path))
            if args["--json"] != nil {
                try printJSON(["status": "ok", "scene": scene, "out": path, "source": "original-frame"])
            } else {
                print("Exported original snapshot '\(scene)' -> \(path)")
            }
        }
    }

    private static func handleSimulate(args: [String: String]) throws {
        // Preserve the Codable reports on stdout for existing simulation consumers.
        FileHandle.standardError.write(Data("Running independent Swift campaign regression\n".utf8))
        let secArg = args["--section"] ?? "all"
        let diffRaw = (args["--difficulty"] ?? "normal").lowercased()
        guard let difficulty = HoboDifficulty(rawValue: diffRaw) else {
            throw argumentError("Invalid --difficulty \(diffRaw)")
        }
        let world = HoboCampaignBuilder.buildCatalog()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        if secArg == "all" {
            let summary = HoboCampaignSimulator.simulateFullCampaign(difficulty: difficulty, world: world)
            let data = try encoder.encode(summary)
            print(String(data: data, encoding: .utf8) ?? "{}")
            if !summary.allSectionsCleared {
                Foundation.exit(2)
            }
        } else if let idx1 = Int(secArg), idx1 >= 1, idx1 <= world.sections.count {
            let report = HoboCampaignSimulator.simulateSection(
                sectionIndex: idx1 - 1,
                difficulty: difficulty,
                allCombosUnlocked: args["--all-combos"] != nil,
                world: world,
                maxFrames: 120 * 120
            )
            let data = try encoder.encode(report)
            print(String(data: data, encoding: .utf8) ?? "{}")
            if !report.cleared {
                Foundation.exit(2)
            }
        } else {
            throw NSError(domain: "HoboCLI", code: 10, userInfo: [NSLocalizedDescriptionKey: "Invalid --section \(secArg)"])
        }
    }

    private static func handleAudioCheck(args: [String: String]) throws {
        let report = HoboAudioEngine.runSilentDiagnostics()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(report)
        print(String(data: data, encoding: .utf8) ?? "{}")
        if !report.healthy {
            Foundation.exit(2)
        }
    }

    private static func handleVerifyGame(args: [String: String]) throws {
        let world = HoboCampaignBuilder.buildCatalog()
        guard world.sections.count == 4 else {
            throw NSError(domain: "HoboCLI", code: 20, userInfo: [NSLocalizedDescriptionKey: "Expected 4 sections, got \(world.sections.count)"])
        }
        guard world.introBeats.count == 11, world.endingBeats.count == 5 else {
            throw NSError(domain: "HoboCLI", code: 21, userInfo: [NSLocalizedDescriptionKey: "Cutscene beat count mismatch"])
        }

        let passwords = ["HOTDOGS", "PARKLIFE", "PUSSYCAT", "SUPERHOBO", "SUPERDOGS", "SUPERPARK"]
        for pw in passwords {
            guard HoboCombatEngine.resolvePassword(pw) != nil else {
                throw NSError(domain: "HoboCLI", code: 22, userInfo: [NSLocalizedDescriptionKey: "Password failed: \(pw)"])
            }
        }

        let sim = HoboCampaignSimulator.simulateFullCampaign(difficulty: .normal, world: world)
        let audio = HoboAudioEngine.runSilentDiagnostics()

        let tmpDB = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hobo_verify_\(UUID().uuidString).sqlite3")
        defer {
            try? FileManager.default.removeItem(at: tmpDB)
            try? FileManager.default.removeItem(atPath: tmpDB.path + "-wal")
            try? FileManager.default.removeItem(atPath: tmpDB.path + "-shm")
        }
        let db = try HoboDatabase(customPath: tmpDB.path)
        var prog = HoboSavedProgress(
            unlockedCombos: Set(HoboComboID.allCases),
            unlockedPasswords: Set(passwords),
            highestSectionReached: 3,
            superhoboUnlocked: true,
            preferredDifficulty: .normal,
            totalKills: sim.totalKills,
            totalCampaignClears: 1
        )
        try db.saveProgress(prog)
        prog = try db.loadProgress()
        try db.recordHighScore(score: sim.totalScore, difficulty: .normal, sectionsCleared: 4, kills: sim.totalKills)
        let top = try db.topHighScores(limit: 5)

        let healthy = sim.allSectionsCleared
            && sim.allSixCombosExecuted
            && sim.allSixPasswordsVerified
            && audio.healthy
            && prog.unlockedCombos.count == 6
            && !top.isEmpty

        if args["--json"] != nil {
            let payload: [String: Any] = [
                "source": "swift-regression",
                "healthy": healthy,
                "sections": world.sections.count,
                "introBeats": world.introBeats.count,
                "endingBeats": world.endingBeats.count,
                "allSectionsCleared": sim.allSectionsCleared,
                "allSixCombosExecuted": sim.allSixCombosExecuted,
                "allSixPasswordsVerified": sim.allSixPasswordsVerified,
                "totalKills": sim.totalKills,
                "totalScore": sim.totalScore,
                "audioHealthy": audio.healthy,
                "sqliteWALHealthy": !top.isEmpty
            ]
            try printJSON(payload)
        } else {
            let verdict = healthy ? "VERIFY_GAME_OK" : "VERIFY_GAME_FAILED"
            print("\(verdict): source=swift-regression, sections=4, cleared=\(sim.allSectionsCleared), combos=6/6, kills=\(sim.totalKills), score=\(sim.totalScore), audioPeak=\(String(format: "%.4f", audio.maxPeakAmplitude))")
        }

        if !healthy {
            Foundation.exit(2)
        }
    }

    private static func handleBench(args: [String: String]) throws {
        guard let simFrames = Int(args["--frames"] ?? "2400"), simFrames >= 0 else {
            throw argumentError("--frames must be a nonnegative integer")
        }
        guard let renderFrames = Int(args["--render-frames"] ?? "120"), renderFrames > 0 else {
            throw argumentError("--render-frames must be a positive integer")
        }
        let world = HoboCampaignBuilder.buildCatalog()
        var state = HoboMasterCompositor.buildShowcaseState(scene: "section4_dumptruck", world: world)

        let t0 = CFAbsoluteTimeGetCurrent()
        for i in 0..<simFrames {
            let input = HoboInputFrame(
                moveX: (i % 120 < 60) ? 1.0 : -0.5,
                moveY: (i % 80 < 40) ? 0.5 : -0.5,
                punchPressed: i % 15 == 0,
                kickPressed: i % 23 == 0
            )
            _ = HoboCombatEngine.step(state: &state, input: input, world: world, dt: HoboConstants.fixedDeltaTime)
        }
        let simElapsed = max(0.000001, CFAbsoluteTimeGetCurrent() - t0)

        let width = 1200, height = 940
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageByteOrderInfo.order32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw NSError(domain: "HoboCLI", code: 30, userInfo: [NSLocalizedDescriptionKey: "Bench CGContext failed"])
        }

        // Warm up caches once (mirrors section start before 120Hz gameplay loop)
        HoboMasterCompositor.renderFrame(
            in: ctx,
            pixelSize: CGSize(width: width, height: height),
            state: state,
            world: world
        )

        let r0 = CFAbsoluteTimeGetCurrent()
        for _ in 0..<renderFrames {
            state.frameTick += 1
            HoboMasterCompositor.renderFrame(
                in: ctx,
                pixelSize: CGSize(width: width, height: height),
                state: state,
                world: world
            )
        }
        let renderElapsed = max(0.000001, CFAbsoluteTimeGetCurrent() - r0)
        let msPerRender = (renderElapsed * 1000.0) / Double(renderFrames)
        let effectiveFPS = Double(renderFrames) / renderElapsed
        let physicsHz = Double(simFrames) / simElapsed

        let payload: [String: Any] = [
            "source": "swift-regression",
            "physicsFrames": simFrames,
            "physicsStepsPerSec": round(physicsHz * 10) / 10,
            "renderFramesAt2xRetina": renderFrames,
            "msPerFrame2x": round(msPerRender * 1000) / 1000,
            "effectiveRenderFPS": round(effectiveFPS * 10) / 10
        ]
        try printJSON(payload)
    }

    private static func printUsage() {
        print("""
        hobo-brawl — Hobo 1–7

        Game collection:
          list-editions [--json]
          edition-info  --edition <hobo1..hobo7> [--mode original|god] [--json]
          launch | play --edition <hobo1..hobo7> [--mode original|god] [--mute] [--json]
          snapshot      --edition <hobo1..hobo7> [--scene cover|gameplay] [--out <path.png>] [--scale <factor>] [--json]
        Mode defaults to original. --original and --god-mode are shorthand for --mode.
        Edition snapshots export the captured PNG at its native size unless scaled.

        Original Flash frame exports (missing frames cause an error):
          render-icon   --out <path.png> --size <16..1024> [--json]
          render-assets --out <assets-dir> [--json]
          snapshot      --scene <preloader|title|difficulty|intro|tutorial|combos|unlock|checkpoint|section1..4|ending|superhobo|gameover|all> --out <path> [--scale 2] [--json]

        Independent Swift regression tools:
          verify-game   [--json]
          simulate      [--section <1..4|all>] [--difficulty <easy|normal|hard>] [--all-combos] [--json]
          audio-check   [--json]
          bench         [--frames 2400] [--render-frames 120] [--json]
        """)
    }
}
