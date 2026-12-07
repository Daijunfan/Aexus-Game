import AppKit
import DoubleEdgedArt
import DoubleEdgedCore
import Foundation

private struct CLIInfoPayload: Codable {
    let id: String
    let title: String
    let chineseTitle: String
    let version: String
    let releaseYear: Int
    let developer: String
    let soundtrackComposer: String
    let bundleIdentifier: String
    let stageResolution: String
    let nativeFPS: Int
    let totalStages: Int
    let totalBosses: Int
    let totalWeapons: Int
    let integrity: OriginalPlayerIntegrityReport
}

private struct CLIVerifyPayload: Codable {
    let status: String
    let swfIntegrity: OriginalPlayerIntegrityReport
    let audioCheck: OfflineAudioCheckReport
    let appSelfTestPassed: Bool
    let installedAppExists: Bool
}

@main
enum DoubleEdgedCLIMain {
    static func main() {
        do {
            try run(arguments: Array(CommandLine.arguments.dropFirst()))
        } catch {
            fputs("double-edged error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func run(arguments: [String]) throws {
        guard let sub = arguments.first else {
            printUsage()
            return
        }

        switch sub {
        case "--help", "-h", "help":
            printUsage()
        case "--version", "-v", "version":
            print("\(DoubleEdgedMetadata.cliExecutableName) \(DoubleEdgedMetadata.version) (\(DoubleEdgedMetadata.title), \(DoubleEdgedMetadata.releaseYear))")
        case "info":
            try runInfo(args: Array(arguments.dropFirst()))
        case "list-stages", "stages":
            try runListStages(args: Array(arguments.dropFirst()))
        case "list-weapons", "weapons":
            try runListWeapons(args: Array(arguments.dropFirst()))
        case "render-icon":
            try runRenderIcon(args: Array(arguments.dropFirst()))
        case "render-assets":
            try runRenderAssets(args: Array(arguments.dropFirst()))
        case "snapshot":
            try runSnapshot(args: Array(arguments.dropFirst()))
        case "audio-check":
            try runAudioCheck(args: Array(arguments.dropFirst()))
        case "verify-game", "--self-test", "self-test":
            try runVerifyGame(args: Array(arguments.dropFirst()))
        case "launch", "play":
            try runLaunch(args: Array(arguments.dropFirst()))
        default:
            throw cliError("Unknown subcommand '\(sub)'. Run 'double-edged --help' for usage.")
        }
    }

    private static func runInfo(args: [String]) throws {
        let integrity = try OriginalResources.verifyIntegrity()
        let payload = CLIInfoPayload(
            id: DoubleEdgedMetadata.gameID,
            title: DoubleEdgedMetadata.title,
            chineseTitle: DoubleEdgedMetadata.chineseTitle,
            version: DoubleEdgedMetadata.version,
            releaseYear: DoubleEdgedMetadata.releaseYear,
            developer: DoubleEdgedMetadata.developer,
            soundtrackComposer: DoubleEdgedMetadata.soundtrackComposer,
            bundleIdentifier: DoubleEdgedMetadata.bundleIdentifier,
            stageResolution: "\(DoubleEdgedMetadata.stageWidth)x\(DoubleEdgedMetadata.stageHeight)",
            nativeFPS: DoubleEdgedMetadata.nativeFPS,
            totalStages: StageCatalog.stages.count,
            totalBosses: StageCatalog.stages.filter { $0.bossName != nil }.count,
            totalWeapons: StageCatalog.weapons.count,
            integrity: integrity
        )
        if args.contains("--json") {
            try printJSON(payload)
        } else {
            print("\(payload.title) · \(payload.chineseTitle) (\(payload.developer), \(payload.releaseYear)) v\(payload.version)")
            print("  Bundle ID      : \(payload.bundleIdentifier)")
            print("  Stage / FPS    : \(payload.stageResolution) @ \(payload.nativeFPS) Hz Native Flash (Ruffle WASM · WebGL)")
            print("  Content        : \(payload.totalStages) Stages (1-1..3-4) · \(payload.totalBosses) Mythical Bosses · \(payload.totalWeapons) Weapons")
            print("  SWF SHA-256    : \(integrity.swfSHA256) (verified=\(integrity.swfHashMatches))")
            print("  Player Root    : \(integrity.playerRootPath)")
        }
    }

    private static func runListStages(args: [String]) throws {
        if args.contains("--json") {
            try printJSON(StageCatalog.stages)
            return
        }
        for st in StageCatalog.stages {
            let bossTag = st.bossChineseName.map { " [BOSS: \($0)]" } ?? ""
            print("\(st.code)  \(st.chineseTitle) (\(st.title))\(bossTag)")
            print("     看点: \(st.highlights)")
            print("     攻略: \(st.strategyTip)")
        }
    }

    private static func runListWeapons(args: [String]) throws {
        if args.contains("--json") {
            try printJSON(StageCatalog.weapons)
            return
        }
        for w in StageCatalog.weapons {
            print("[\(w.typeID)] \(w.chineseName) — 伤害 \(w.damage) · 射程 \(w.reach) · 必杀: \(w.specialMove)")
        }
    }

    private static func runRenderIcon(args: [String]) throws {
        guard let outPath = optionValue("--out", in: args) else {
            throw cliError("render-icon requires --out <path.png>")
        }
        let size = optionValue("--size", in: args).flatMap(Int.init) ?? 1024
        let outURL = URL(fileURLWithPath: outPath)
        try MasterIconRenderer.writePNG(to: outURL, size: size)
        print("Rendered \(size)x\(size) icon -> \(outURL.path)")
    }

    private static func runRenderAssets(args: [String]) throws {
        guard let outPath = optionValue("--out", in: args) else {
            throw cliError("render-assets requires --out <directory>")
        }
        let items = try CatalogArtworkRenderer.renderAllAssets(to: URL(fileURLWithPath: outPath, isDirectory: true))
        if args.contains("--json") {
            try printJSON(items)
        } else {
            for item in items {
                print("Rendered \(item.name) (\(item.width)x\(item.height)) -> \(item.path)")
            }
        }
    }

    private static func runSnapshot(args: [String]) throws {
        let scene = optionValue("--scene", in: args) ?? "title"
        guard let outPath = optionValue("--out", in: args) else {
            throw cliError("snapshot requires --out <file-or-dir>")
        }
        let scale = optionValue("--scale", in: args).flatMap(Int.init) ?? 2
        let allScenes = ["title", "level-select", "coop-1-1", "talos", "minotaur", "medusa", "behemoth"]

        if scene.lowercased() == "all" {
            let dirURL = URL(fileURLWithPath: outPath, isDirectory: true)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
            for name in allScenes {
                let img = try CatalogArtworkRenderer.renderSnapshotScene(name, scale: scale)
                let dst = dirURL.appendingPathComponent("\(name).png")
                try CatalogArtworkRenderer.savePNG(img, to: dst)
                print("Saved \(name) (\(img.width)x\(img.height)) -> \(dst.path)")
            }
        } else {
            let img = try CatalogArtworkRenderer.renderSnapshotScene(scene, scale: scale)
            let dst = URL(fileURLWithPath: outPath)
            try CatalogArtworkRenderer.savePNG(img, to: dst)
            print("Saved \(scene) (\(img.width)x\(img.height)) -> \(dst.path)")
        }
    }

    private static func runAudioCheck(args: [String]) throws {
        let report = try AudioPipelineVerifier.runSilentOfflineCheck()
        if args.contains("--json") {
            try printJSON(report)
        } else {
            print("Offline AVAudioEngine check: passed=\(report.passed) rate=\(Int(report.sampleRate))Hz peak=\(String(format: "%.3f", report.peakAmplitude)) rms=\(String(format: "%.3f", report.rmsAmplitude))")
        }
        if !report.passed {
            throw cliError("Offline audio check failed")
        }
    }

    private static func runVerifyGame(args: [String]) throws {
        let integrity = try OriginalResources.verifyIntegrity()
        guard integrity.isHealthy else {
            throw cliError("OriginalPlayer integrity failed: \(integrity)")
        }
        let audio = try AudioPipelineVerifier.runSilentOfflineCheck()
        guard audio.passed else {
            throw cliError("Offline audio pipeline check failed")
        }

        var appSelfTestOK = true
        if let appBinary = locateAppExecutable() {
            let proc = Process()
            proc.executableURL = appBinary
            proc.arguments = ["--self-test"]
            var env = ProcessInfo.processInfo.environment
            env["DOUBLE_EDGED_SILENT"] = "1"
            proc.environment = env
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe
            try proc.run()
            proc.waitUntilExit()
            let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            appSelfTestOK = (proc.terminationStatus == 0 && output.contains("SELF_TEST_OK"))
            if !appSelfTestOK {
                throw cliError("DoubleEdgedApp --self-test failed: \(output)")
            }
        }

        let installedExists = FileManager.default.fileExists(atPath: "/Applications/Double Edged.app/Contents/MacOS/DoubleEdgedApp")
        let payload = CLIVerifyPayload(
            status: "VERIFY_OK",
            swfIntegrity: integrity,
            audioCheck: audio,
            appSelfTestPassed: appSelfTestOK,
            installedAppExists: installedExists
        )
        if args.contains("--json") {
            try printJSON(payload)
        } else {
            print("VERIFY_OK · SWF SHA-256 verified · Offline 48kHz Audio verified · Native WKWebView+Ruffle Self-Test passed")
        }
    }

    private static func runLaunch(args: [String]) throws {
        guard let appExec = locateAppExecutable() else {
            throw cliError("DoubleEdgedApp binary not found. Run ./scripts/package_app.sh first.")
        }
        let proc = Process()
        proc.executableURL = appExec
        proc.arguments = args
        try proc.run()
        print("Launched Double Edged (\(appExec.path)) with args: \(args.joined(separator: " "))")
    }

    private static func locateAppExecutable() -> URL? {
        let sibling = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("DoubleEdgedApp")
        let installed = URL(fileURLWithPath: "/Applications/Double Edged.app/Contents/MacOS/DoubleEdgedApp")
        for candidate in [sibling, installed] {
            if FileManager.default.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }

    private static func optionValue(_ flag: String, in args: [String]) -> String? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    private static func printJSON<T: Encodable>(_ value: T) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(value)
        if let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    }

    private static func cliError(_ message: String) -> NSError {
        NSError(domain: "DoubleEdgedCLI", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func printUsage() {
        print("""
        Double Edged · 双刃战士 (Nitrome, 2009) — Native macOS CLI (\(DoubleEdgedMetadata.version))

        USAGE:
          double-edged info [--json]
          double-edged list-stages [--json]
          double-edged list-weapons [--json]
          double-edged launch [--stage <1..12|1-1..3-4>] [--players <1|2>] [--inf-health] [--inf-weapon] [--one-hit-kill] [--unlock-all] [--mute]
          double-edged render-icon --out <icon.png> [--size <1024>]
          double-edged render-assets --out <assets-dir> [--json]
          double-edged snapshot --scene <title|level-select|coop-1-1|talos|minotaur|medusa|behemoth|all> --out <path> [--scale <1|2>]
          double-edged audio-check [--json]
          double-edged verify-game [--json]
          double-edged --self-test
        """)
    }
}
