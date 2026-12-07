import AppKit
import AVFoundation
import CryptoKit
import Foundation

struct CLIModeInfo: Codable {
    let id: String
    let title: String
    let version: String
    let releaseYear: Int
    let developer: String
    let stageWidth: Int
    let stageHeight: Int
    let frameRate: Int
    let singlePlayerLevels: Int
    let twoPlayerLevels: Int
    let weaponsCount: Int
    let originalSHA256: String
    let liveSHA256: String
    let originalBytes: Int
    let liveBytes: Int
}

struct VerifyResult: Codable {
    let ok: Bool
    let originalSHA256: String
    let liveSHA256: String
    let filesChecked: Int
    let details: [String]
}

struct AudioCheckResult: Codable {
    let ok: Bool
    let sampleRate: Double
    let channels: Int
    let framesRendered: Int
}

enum CLI {
    static let expectedOriginalSHA = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
    static let expectedLiveSHA = "ab83f6f7460d514e8f81bef82f9b66de73863979ffa1d258e524ed2cef996a51"
    static let installedApp = URL(fileURLWithPath: "/Applications/Pirate Legion Treasure.app")
    static let installedAppBinary = installedApp.appendingPathComponent("Contents/MacOS/PirateLegionTreasureApp")

    static let requiredFiles = [
        "index.html", "host.js", "audio-bridge.js", "gamepad.js", "NOTICE.txt",
        "original.swf", "live.swf",
        "player/ruffle.js", "player/LICENSE_MIT", "player/LICENSE_APACHE",
        "player/ruffle_web_bg.QDRSAAAZ.wasm", "player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"
    ]

    static func locateResources() -> URL? {
        let fm = FileManager.default
        let candidates = [
            installedApp.appendingPathComponent("Contents/Resources/OriginalPlayer", isDirectory: true),
            URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("OriginalPlayer", isDirectory: true),
            URL(fileURLWithPath: "/Users/djf/develop/CS/Aexus-Game/pirate-legion-treasure/OriginalPlayer", isDirectory: true)
        ]
        for dir in candidates {
            if fm.fileExists(atPath: dir.appendingPathComponent("live.swf").path) {
                return dir
            }
        }
        return nil
    }

    static func locateMasterIcon() -> URL? {
        let fm = FileManager.default
        let candidates = [
            URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("assets/icon.png"),
            URL(fileURLWithPath: "/Users/djf/develop/CS/Aexus-Game/pirate-legion-treasure/assets/icon.png")
        ]
        return candidates.first { fm.fileExists(atPath: $0.path) }
    }

    static func sha256Hex(of url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func printJSON<T: Encodable>(_ value: T) {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(value), let s = String(data: data, encoding: .utf8) {
            print(s)
        }
    }

    static func runAudioCheck(json: Bool) -> Int32 {
        let frames: AVAudioFrameCount = 1024
        let rate = 48_000.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
              let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let inPlanes = input.floatChannelData else {
            return 1
        }
        input.frameLength = frames
        for i in 0..<Int(frames) {
            let s = sinf(2 * .pi * Float(i) / 64) * 0.25
            inPlanes[0][i] = s
            inPlanes[1][i] = -s * 0.5
        }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        var ok = false
        do {
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: frames)
            player.scheduleBuffer(input)
            try engine.start()
            player.play()
            for _ in 0..<4 {
                if try engine.renderOffline(frames, to: output) == .success, let out = output.floatChannelData {
                    for i in 0..<Int(output.frameLength) where abs(out[0][i]) > 0.1 {
                        if abs(out[1][i] + 0.5 * out[0][i]) < 0.001 { ok = true; break }
                    }
                }
                if ok { break }
            }
            player.stop()
            engine.stop()
        } catch {
            ok = false
        }
        if json {
            printJSON(AudioCheckResult(ok: ok, sampleRate: rate, channels: 2, framesRendered: Int(frames)))
        } else {
            print(ok ? "AUDIO_CHECK_OK (48000 Hz stereo offline AVAudioEngine)" : "AUDIO_CHECK_FAILED")
        }
        return ok ? 0 : 1
    }

    static func runRenderIcon(args: [String]) -> Int32 {
        guard let outIdx = args.firstIndex(of: "--out"), args.indices.contains(outIdx + 1) else {
            fputs("Usage: pirate-legion-treasure render-icon --out <path.png> [--size 1024]\n", stderr)
            return 1
        }
        let outURL = URL(fileURLWithPath: args[outIdx + 1])
        var size = 1024
        if let sIdx = args.firstIndex(of: "--size"), args.indices.contains(sIdx + 1), let parsed = Int(args[sIdx + 1]), parsed > 0 {
            size = parsed
        }
        guard let srcURL = locateMasterIcon(), let srcImg = NSImage(contentsOf: srcURL) else {
            fputs("Master icon assets/icon.png not found\n", stderr)
            return 1
        }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return 1 }
        rep.size = NSSize(width: size, height: size)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        srcImg.draw(in: NSRect(x: 0, y: 0, width: size, height: size), from: .zero, operation: .copy, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { return 1 }
        do {
            try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: outURL, options: .atomic)
            return 0
        } catch {
            fputs("Failed writing icon: \(error)\n", stderr)
            return 1
        }
    }

    static func runVerify(json: Bool) -> Int32 {
        guard let root = locateResources() else {
            fputs("OriginalPlayer resources not found\n", stderr)
            return 1
        }
        let fm = FileManager.default
        var details: [String] = []
        var ok = true
        for rel in requiredFiles {
            let p = root.appendingPathComponent(rel)
            if !fm.fileExists(atPath: p.path) {
                ok = false
                details.append("MISSING: \(rel)")
            }
        }
        if fm.fileExists(atPath: root.appendingPathComponent("god.swf").path) {
            ok = false
            details.append("OBSOLETE god.swf still present (must use single live.swf)")
        }
        let origSHA = (try? sha256Hex(of: root.appendingPathComponent("original.swf"))) ?? ""
        let liveSHA = (try? sha256Hex(of: root.appendingPathComponent("live.swf"))) ?? ""
        if origSHA != expectedOriginalSHA {
            ok = false
            details.append("original.swf SHA mismatch: \(origSHA)")
        } else {
            details.append("original.swf SHA-256 verified")
        }
        if liveSHA != expectedLiveSHA {
            ok = false
            details.append("live.swf SHA mismatch: \(liveSHA)")
        } else {
            details.append("live.swf SHA-256 verified (zero-reload AVM1 bridge)")
        }
        if origSHA == liveSHA {
            ok = false
            details.append("original.swf and live.swf are identical")
        }
        if json {
            printJSON(VerifyResult(ok: ok, originalSHA256: origSHA, liveSHA256: liveSHA, filesChecked: requiredFiles.count, details: details))
        } else {
            print(ok ? "VERIFY_OK (\(requiredFiles.count) files, original & live SHA-256 matched)" : "VERIFY_FAILED: \(details.joined(separator: "; "))")
        }
        return ok ? 0 : 1
    }

    static func runInfo(json: Bool) -> Int32 {
        guard let root = locateResources() else {
            fputs("OriginalPlayer resources not found\n", stderr)
            return 1
        }
        let origURL = root.appendingPathComponent("original.swf")
        let liveURL = root.appendingPathComponent("live.swf")
        guard let origSHA = try? sha256Hex(of: origURL),
              let liveSHA = try? sha256Hex(of: liveURL),
              let origSize = try? origURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              let liveSize = try? liveURL.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
            fputs("Failed reading SWF metadata\n", stderr)
            return 1
        }
        let info = CLIModeInfo(
            id: "pirate-legion-treasure",
            title: "Pirate Legion Treasure (Nitrome Mutiny)",
            version: "2.1.0",
            releaseYear: 2008,
            developer: "Nitrome",
            stageWidth: 550,
            stageHeight: 400,
            frameRate: 25,
            singlePlayerLevels: 15,
            twoPlayerLevels: 18,
            weaponsCount: 15,
            originalSHA256: origSHA,
            liveSHA256: liveSHA,
            originalBytes: origSize,
            liveBytes: liveSize
        )
        if json {
            printJSON(info)
        } else {
            print("Pirate Legion Treasure · Nitrome Mutiny (2008) v2.1.0")
            print("  Stage:        550 x 400 @ 25 fps (AVM1 Flash 8 · 15 1P + 18 2P levels · 15 weapons)")
            print("  original.swf: \(origSHA) (\(origSize) bytes)")
            print("  live.swf:     \(liveSHA) (\(liveSize) bytes)")
        }
        return 0
    }

    static func runSnapshot(args: [String]) -> Int32 {
        guard let outIdx = args.firstIndex(of: "--out"), args.indices.contains(outIdx + 1) else {
            fputs("Usage: pirate-legion-treasure snapshot [--mode original|god] [--guide] --out <path.png>\n", stderr)
            return 1
        }
        let outPath = args[outIdx + 1]
        guard FileManager.default.isExecutableFile(atPath: installedAppBinary.path) else {
            fputs("Installed app binary not found at \(installedAppBinary.path)\n", stderr)
            return 1
        }
        var procArgs: [String] = []
        if args.contains("--guide") {
            procArgs = ["--guide-snapshot", outPath]
        } else {
            var modeFlag = "--original"
            if let mIdx = args.firstIndex(of: "--mode"), args.indices.contains(mIdx + 1), args[mIdx + 1] == "god" {
                modeFlag = "--god-mode"
            }
            if args.contains("--god-mode") { modeFlag = "--god-mode" }
            procArgs = [modeFlag, "--player-snapshot", outPath]
        }
        let p = Process()
        p.executableURL = installedAppBinary
        p.arguments = procArgs
        var env = ProcessInfo.processInfo.environment
        env["MUTINY_SILENT"] = "1"
        p.environment = env
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus
        } catch {
            fputs("Snapshot failed: \(error)\n", stderr)
            return 1
        }
    }

    static func runSelfTest(args: [String]) -> Int32 {
        guard FileManager.default.isExecutableFile(atPath: installedAppBinary.path) else {
            fputs("Installed app binary not found at \(installedAppBinary.path)\n", stderr)
            return 1
        }
        let modes = args.contains("--god-mode") ? ["--god-mode"]
            : (args.contains("--original") ? ["--original"] : ["--original", "--god-mode"])
        for modeFlag in modes {
            let p = Process()
            p.executableURL = installedAppBinary
            p.arguments = ["--self-test", modeFlag]
            var env = ProcessInfo.processInfo.environment
            env["MUTINY_SILENT"] = "1"
            p.environment = env
            do {
                try p.run()
                p.waitUntilExit()
                if p.terminationStatus != 0 { return p.terminationStatus }
            } catch {
                fputs("Self-test failed: \(error)\n", stderr)
                return 1
            }
        }
        return 0
    }

    static func runLaunch(args: [String]) -> Int32 {
        let god = args.contains("--god-mode") || args.contains("--god")
        let muted = args.contains("--mute")
        let mode = god ? "god" : "original"
        var urlString = "pirate-legion-treasure://play?mode=\(mode)&mute=\(muted ? "1" : "0")"
        if let lIdx = args.firstIndex(of: "--level"), args.indices.contains(lIdx + 1), let lv = Int(args[lIdx + 1]), (1...33).contains(lv) {
            urlString += "&level=\(lv)"
        }
        guard let url = URL(string: urlString) else { return 1 }
        let ok = NSWorkspace.shared.open(url)
        return ok ? 0 : 1
    }

    static func usage() {
        print("""
        pirate-legion-treasure — Nitrome Mutiny (2008) macOS CLI

        Commands:
          info [--json]                                         Show SWF SHA-256 hashes and stage metadata
          verify-game [--json]                                  Verify bundled Ruffle WASM and pinned SWF hashes
          self-test [--original | --god-mode]                   Run silent headless WebKit + live bridge + audio self-test
          audio-check [--json]                                  Verify offline AVAudioEngine stereo rendering
          snapshot [--mode original|god] [--guide] --out <png>  Capture headless @2x PNG frame (stage or 15-weapon guide)
          render-icon --out <png> [--size 1024]                 Render macOS AppIcon PNG
          launch [--original | --god-mode] [--level 1..33]      Launch /Applications/Pirate Legion Treasure.app
        """)
    }
}

let args = Array(CommandLine.arguments.dropFirst())
let cmd = args.first ?? "help"
let json = args.contains("--json")

let code: Int32
switch cmd {
case "help", "--help", "-h":
    CLI.usage()
    code = 0
case "--self-test", "self-test":
    code = CLI.runSelfTest(args: args)
case "info":
    code = CLI.runInfo(json: json)
case "verify-game":
    code = CLI.runVerify(json: json)
case "audio-check":
    code = CLI.runAudioCheck(json: json)
case "snapshot":
    code = CLI.runSnapshot(args: args)
case "render-icon":
    code = CLI.runRenderIcon(args: args)
case "launch":
    code = CLI.runLaunch(args: args)
default:
    CLI.usage()
    code = 1
}
exit(code)
