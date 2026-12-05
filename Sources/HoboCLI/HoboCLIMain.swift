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
    static func main() {
        // Strictly headless: never show Dock icon, window, or play external audio
        setenv("HOBO_SILENT", "1", 1)
        let args = Array(CommandLine.arguments.dropFirst())
        guard let subcommand = args.first else {
            printUsage()
            return
        }

        do {
            switch subcommand {
            case "render-icon":
                try handleRenderIcon(args: Array(args.dropFirst()))
            case "render-assets":
                try handleRenderAssets(args: Array(args.dropFirst()))
            case "snapshot":
                try handleSnapshot(args: Array(args.dropFirst()))
            case "verify-game":
                try handleVerifyGame(args: Array(args.dropFirst()))
            case "simulate":
                try handleSimulate(args: Array(args.dropFirst()))
            case "audio-check":
                try handleAudioCheck(args: Array(args.dropFirst()))
            case "bench":
                try handleBench(args: Array(args.dropFirst()))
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

    private static func flagValue(_ flag: String, in args: [String]) -> String? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    private static func handleRenderIcon(args: [String]) throws {
        let outPath = flagValue("--out", in: args) ?? "/tmp/hobo_icon.png"
        let size = Int(flagValue("--size", in: args) ?? "1024") ?? 1024
        try HoboMasterCompositor.renderIconPNG(size: size, to: URL(fileURLWithPath: outPath))
        if args.contains("--json") {
            print("{\"status\":\"ok\",\"out\":\"\(outPath)\",\"size\":\(size)}")
        } else {
            print("Rendered \(size)x\(size) AppIcon -> \(outPath)")
        }
    }

    private static func handleRenderAssets(args: [String]) throws {
        let outDir = flagValue("--out", in: args) ?? "./assets"
        let world = HoboCampaignBuilder.buildCatalog()
        try HoboMasterCompositor.renderContainerAssets(to: URL(fileURLWithPath: outDir), world: world)
        print("Rendered cover.png, hero.png, and shot1..shot4.png -> \(outDir)")
    }

    private static func handleSnapshot(args: [String]) throws {
        let scene = flagValue("--scene", in: args) ?? "title"
        let outArg = flagValue("--out", in: args) ?? "/tmp/hobo_snapshot.png"
        let scale = CGFloat(Double(flagValue("--scale", in: args) ?? "2") ?? 2.0)
        let world = HoboCampaignBuilder.buildCatalog()

        let allScenes = [
            "title", "difficulty", "intro", "combos", "checkpoint",
            "section1", "section2", "section3", "section4",
            "ending", "superhobo", "gameover"
        ]

        if scene == "all" {
            let dirURL = URL(fileURLWithPath: outArg)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
            for sc in allScenes {
                let st = HoboMasterCompositor.buildShowcaseState(scene: sc, world: world)
                let fileURL = dirURL.appendingPathComponent("\(sc).png")
                try HoboMasterCompositor.renderOffscreenPNG(state: st, world: world, scale: scale, to: fileURL)
            }
            if args.contains("--json") {
                print("{\"status\":\"ok\",\"scenes\":\(allScenes.count),\"dir\":\"\(outArg)\"}")
            } else {
                print("Rendered \(allScenes.count) @\(Int(scale))x snapshots -> \(outArg)")
            }
        } else {
            let st = HoboMasterCompositor.buildShowcaseState(scene: scene, world: world)
            try HoboMasterCompositor.renderOffscreenPNG(state: st, world: world, scale: scale, to: URL(fileURLWithPath: outArg))
            if args.contains("--json") {
                print("{\"status\":\"ok\",\"scene\":\"\(scene)\",\"out\":\"\(outArg)\"}")
            } else {
                print("Rendered snapshot '\(scene)' -> \(outArg)")
            }
        }
    }

    private static func handleSimulate(args: [String]) throws {
        let secArg = flagValue("--section", in: args) ?? "all"
        let diffRaw = (flagValue("--difficulty", in: args) ?? "normal").lowercased()
        let difficulty = HoboDifficulty(rawValue: diffRaw) ?? .normal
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
        } else if let idx1 = Int(secArg), (1...world.sections.count).contains(idx1) {
            let report = HoboCampaignSimulator.simulateSection(
                sectionIndex: idx1 - 1,
                difficulty: difficulty,
                allCombosUnlocked: args.contains("--all-combos"),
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

    private static func handleAudioCheck(args: [String]) throws {
        let report = HoboAudioEngine.runSilentDiagnostics()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(report)
        print(String(data: data, encoding: .utf8) ?? "{}")
        if !report.healthy {
            Foundation.exit(2)
        }
    }

    private static func handleVerifyGame(args: [String]) throws {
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

        if args.contains("--json") {
            let payload: [String: Any] = [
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
            let json = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            print(String(data: json, encoding: .utf8) ?? "{}")
        } else {
            print("VERIFY_GAME_OK: sections=4, cleared=\(sim.allSectionsCleared), combos=6/6, kills=\(sim.totalKills), score=\(sim.totalScore), audioPeak=\(String(format: "%.4f", audio.maxPeakAmplitude))")
        }

        if !healthy {
            Foundation.exit(2)
        }
    }

    private static func handleBench(args: [String]) throws {
        let simFrames = Int(flagValue("--frames", in: args) ?? "2400") ?? 2400
        let renderFrames = Int(flagValue("--render-frames", in: args) ?? "120") ?? 120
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
            "physicsFrames": simFrames,
            "physicsStepsPerSec": round(physicsHz * 10) / 10,
            "renderFramesAt2xRetina": renderFrames,
            "msPerFrame2x": round(msPerRender * 1000) / 1000,
            "effectiveRenderFPS": round(effectiveFPS * 10) / 10
        ]
        let json = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        print(String(data: json, encoding: .utf8) ?? "{}")
    }

    private static func printUsage() {
        print("""
        hobo-brawl — Native Swift 6 CLI for Hobo Brawl (2008 SeethingSwarm Remake)

        Subcommands:
          render-icon   --out <path.png> --size <16..1024> [--json]
          render-assets --out <assets-dir>
          snapshot      --scene <title|difficulty|intro|combos|checkpoint|section1..4|ending|superhobo|gameover|all> --out <path> [--scale 2] [--json]
          verify-game   [--json]
          simulate      [--section <1..4|all>] [--difficulty <easy|normal|hard>] [--json]
          audio-check   [--json]
          bench         [--frames 2400] [--render-frames 120] [--json]
        """)
    }
}
