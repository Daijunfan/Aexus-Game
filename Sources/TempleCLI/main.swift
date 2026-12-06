import Foundation
import AppKit
import CoreGraphics
import TempleCore
import TempleLevels
import TempleRenderer
import TempleAudio
import TempleStorage

// TRACK 10C EXCLUSIVE FILE: Sources/TempleCLI/main.swift
// Full silent Unix CLI (`fireboy-watergirl`) with human-readable tables and `--json` output.

// MARK: - CLI JSON Models

private struct CLILevelRow: Sendable, Codable {
    let id: Int
    let title: String
    let subtitle: String
    let category: TempleLevelCategory
    let parTimeA: Double
    let parTimeB: Double
    let fireGems: Int
    let waterGems: Int
    let greenGems: Int
    let levers: Int
    let buttons: Int
    let platforms: Int
    let crates: Int
    let windZones: Int
    let hasDemoScript: Bool
}

private struct CLIVerifyResponse: Sendable, Codable {
    let totalLevels: Int
    let passedLevels: Int
    let failedLevels: Int
    let allPassed: Bool
    let reports: [LevelVerificationReport]
}

private struct CLISimulateResponse: Sendable, Codable {
    let mode: String
    let totalRuns: Int
    let completedCount: Int
    let allCompleted: Bool
    let results: [SimulationRunResult]
}

private struct CLISnapshotItem: Sendable, Codable {
    let scene: String
    let levelID: Int?
    let width: Int
    let height: Int
    let outputPath: String
}

private struct CLISnapshotResponse: Sendable, Codable {
    let count: Int
    let snapshots: [CLISnapshotItem]
}

private struct CLIRenderIconResponse: Sendable, Codable {
    let size: Int
    let outputPath: String
}

private struct CLIAudioCheckResponse: Sendable, Codable {
    let totalChecked: Int
    let passedCount: Int
    let allPassed: Bool
    let reports: [TempleAudioCheckReport]
}

private struct CLIBenchResponse: Sendable, Codable {
    let levelID: Int
    let physicsFrames: Int
    let avgPhysicsTickMs: Double
    let p95PhysicsTickMs: Double
    let maxPhysicsTickMs: Double
    let effectivePhysicsHz: Double
    let renderFrames: Int
    let renderResolution: String
    let avgRenderFrameMs: Double
    let p95RenderFrameMs: Double
    let maxRenderFrameMs: Double
    let effectiveRenderFPS: Double
}

private struct CLIStatsResponse: Sendable, Codable {
    let summary: TempleAggregateStats
    let completedRecords: [LevelProgressRecord]
}

private struct SymbolicScriptStep: Decodable {
    let keys: [String]?
    let inputRawValue: UInt8?
    let ticks: Int?
    let durationTicks: Int?
}

private struct ReplayWrapperPayload: Decodable {
    let segments: [ReplaySegment]
}

// MARK: - Lightweight Argument Parser

private struct CLIArgs {
    let raw: [String]
    private let flags: Set<String>
    private let values: [String: String]

    init(_ tokens: [String]) {
        self.raw = tokens
        var fl: Set<String> = []
        var kv: [String: String] = [:]
        var i = 0
        while i < tokens.count {
            let tok = tokens[i]
            if tok.hasPrefix("--") {
                let body = String(tok.dropFirst(2))
                if let eqIdx = body.firstIndex(of: "=") {
                    let key = String(body[..<eqIdx]).lowercased()
                    let val = String(body[body.index(after: eqIdx)...])
                    kv[key] = val
                    fl.insert(key)
                } else {
                    let key = body.lowercased()
                    if i + 1 < tokens.count && !tokens[i + 1].hasPrefix("--") {
                        kv[key] = tokens[i + 1]
                        fl.insert(key)
                        i += 1
                    } else {
                        fl.insert(key)
                    }
                }
            } else if tok.hasPrefix("-") && tok.count > 1 {
                fl.insert(String(tok.dropFirst()).lowercased())
            }
            i += 1
        }
        self.flags = fl
        self.values = kv
    }

    func has(_ key: String) -> Bool {
        flags.contains(key.lowercased())
    }

    func string(_ key: String) -> String? {
        values[key.lowercased()]
    }

    func int(_ key: String) -> Int? {
        guard let s = string(key) else { return nil }
        return Int(s)
    }

    func double(_ key: String) -> Double? {
        guard let s = string(key) else { return nil }
        return Double(s)
    }
}

// MARK: - CLI Runner

private enum TempleCLIRunner {
    @MainActor
    static func run(arguments: [String]) -> Int32 {
        // Strictly prohibit GUI window creation, Dock icon, or focus stealing
        NSApplication.shared.setActivationPolicy(.prohibited)

        guard let subcommand = arguments.first else {
            printUsage()
            return 0
        }

        let rest = CLIArgs(Array(arguments.dropFirst()))
        switch subcommand.lowercased() {
        case "help", "-h", "--help":
            printUsage()
            return 0
        case "list-levels":
            return handleListLevels(rest)
        case "verify-levels":
            return handleVerifyLevels(rest)
        case "simulate":
            return handleSimulate(rest)
        case "snapshot":
            return handleSnapshot(rest)
        case "render-icon":
            return handleRenderIcon(rest)
        case "audio-check":
            return handleAudioCheck(rest)
        case "bench":
            return handleBench(rest)
        case "stats":
            return handleStats(rest)
        default:
            writeStderr("Unknown subcommand '\(subcommand)'. Run 'fireboy-watergirl --help' for usage.\n")
            return 2
        }
    }

    // MARK: 1. list-levels

    private static func handleListLevels(_ args: CLIArgs) -> Int32 {
        let levels = TempleLevelRegistry.allLevels
        let rows: [CLILevelRow] = levels.map { lvl in
            CLILevelRow(
                id: lvl.id,
                title: lvl.title,
                subtitle: lvl.subtitle,
                category: lvl.category,
                parTimeA: lvl.parTimeA,
                parTimeB: lvl.parTimeB,
                fireGems: lvl.gems.filter { $0.kind == .fireRed }.count,
                waterGems: lvl.gems.filter { $0.kind == .waterBlue }.count,
                greenGems: lvl.gems.filter { $0.kind == .greenEmerald }.count,
                levers: lvl.levers.count,
                buttons: lvl.buttons.count,
                platforms: lvl.platforms.count,
                crates: lvl.crates.count,
                windZones: lvl.windZones.count,
                hasDemoScript: !lvl.demoClearScript.isEmpty
            )
        }

        if args.has("json") {
            printJSON(rows)
        } else {
            print("FIREBOY & WATERGIRL: THE FOREST TEMPLE — \(rows.count) LEVELS")
            print("ID  CATEGORY       PAR_A   PAR_B   GEMS(R/B/G)  MECH(L/B/P/C/W)  DEMO  TITLE")
            for r in rows {
                let idStr = String(format: "%02d", r.id).padding(toLength: 3, withPad: " ", startingAt: 0)
                let catStr = r.category.rawValue.padding(toLength: 14, withPad: " ", startingAt: 0)
                let parAStr = String(format: "%5.1fs", r.parTimeA).padding(toLength: 7, withPad: " ", startingAt: 0)
                let parBStr = String(format: "%5.1fs", r.parTimeB).padding(toLength: 7, withPad: " ", startingAt: 0)
                let gemStr = "\(r.fireGems)/\(r.waterGems)/\(r.greenGems)".padding(toLength: 12, withPad: " ", startingAt: 0)
                let mechStr = "\(r.levers)/\(r.buttons)/\(r.platforms)/\(r.crates)/\(r.windZones)"
                    .padding(toLength: 16, withPad: " ", startingAt: 0)
                let demoStr = (r.hasDemoScript ? "YES" : "-").padding(toLength: 5, withPad: " ", startingAt: 0)
                print("\(idStr) \(catStr) \(parAStr) \(parBStr) \(gemStr) \(mechStr) \(demoStr) \(r.title)")
            }
        }
        return rows.count == 32 ? 0 : 1
    }

    // MARK: 2. verify-levels

    private static func handleVerifyLevels(_ args: CLIArgs) -> Int32 {
        let reports: [LevelVerificationReport]
        if let singleID = args.int("level") {
            guard (1...32).contains(singleID) else {
                writeStderr("Invalid --level '\(singleID)'. Expected 1..32.\n")
                return 2
            }
            reports = [TempleLevelVerifier.verify(level: TempleLevelRegistry.level(id: singleID))]
        } else {
            reports = TempleLevelVerifier.verifyAll()
        }

        let passedCount = reports.filter(\.passed).count
        let expectedTotal = args.int("level") != nil ? 1 : 32
        let allPassed = (reports.count == expectedTotal) && (passedCount == reports.count)

        let response = CLIVerifyResponse(
            totalLevels: reports.count,
            passedLevels: passedCount,
            failedLevels: reports.count - passedCount,
            allPassed: allPassed,
            reports: reports
        )

        if args.has("json") {
            printJSON(response)
        } else {
            print("FOREST TEMPLE LEVEL VERIFICATION (\(passedCount)/\(reports.count) PASSED)")
            for r in reports {
                let badge = r.passed ? "PASS" : "FAIL"
                let idStr = String(format: "L%02d", r.levelID)
                let detail = r.issues.isEmpty
                    ? "ok (gems=\(r.fireGems)R/\(r.waterGems)B/\(r.greenGems)G, mech=\(r.mechanismCount), area=\(r.reachableAreaTiles))"
                    : r.issues.joined(separator: "; ")
                print("[\(badge)] \(idStr) [\(r.category.rawValue)] \(r.title): \(detail)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: 3. simulate

    private static func runLevelWithAutoSolverFallback(
        level: TempleLevelSpec,
        customSegments: [ReplaySegment]?,
        maxTicks: Int
    ) -> (result: SimulationRunResult, segments: [ReplaySegment]) {
        if let customSegments {
            let res = TempleWorld.runSimulation(level: level, segments: customSegments, maxTicks: maxTicks)
            return (res, customSegments)
        }
        if !level.demoClearScript.isEmpty {
            let demoRes = TempleWorld.runSimulation(level: level, segments: level.demoClearScript, maxTicks: maxTicks)
            if demoRes.status == .completed {
                return (demoRes, level.demoClearScript)
            }
        }
        return TempleAutoSolver.solveOrRunDemo(level: level)
    }

    private static func handleSimulate(_ args: CLIArgs) -> Int32 {
        let maxSeconds = max(1.0, args.double("max-seconds") ?? 90.0)
        let maxTicks = Int((maxSeconds * Double(TempleConstants.ticksPerSecond)).rounded())
        let defaultMode = args.has("showcase") ? "showcase" : (args.has("all") ? "all" : "all-demos")
        let levelArg = (args.string("level") ?? defaultMode).lowercased()

        var customSegments: [ReplaySegment]?
        if let scriptPath = args.string("script") {
            do {
                customSegments = try loadReplayScript(from: scriptPath)
            } catch {
                writeStderr("Failed to load --script '\(scriptPath)': \(error.localizedDescription)\n")
                return 2
            }
        }

        let allLevels = TempleLevelRegistry.allLevels
        var results: [SimulationRunResult] = []
        var lastSolvedSegments: [ReplaySegment] = []
        let modeLabel: String

        if levelArg == "showcase" {
            modeLabel = "showcase"
            let l1 = TempleLevelRegistry.level(id: 1)
            let simLvl = allLevels.first(where: { $0.category == .simultaneous && $0.id != 1 && $0.id != 32 })
                ?? TempleLevelRegistry.level(id: 3)
            let greenLvl = allLevels.first(where: { $0.category == .greenDiamond && $0.id != 1 && $0.id != 32 })
                ?? TempleLevelRegistry.level(id: 4)
            let l32 = TempleLevelRegistry.level(id: 32)

            var seen: Set<Int> = []
            for lvl in [l1, simLvl, greenLvl, l32] where seen.insert(lvl.id).inserted {
                let out = runLevelWithAutoSolverFallback(level: lvl, customSegments: customSegments, maxTicks: maxTicks)
                results.append(out.result)
                lastSolvedSegments = out.segments
            }
        } else if levelArg == "all-demos" {
            modeLabel = "all-demos"
            let demoLevels = allLevels.filter { !$0.demoClearScript.isEmpty }
            let targetLevels: [TempleLevelSpec]
            if demoLevels.isEmpty {
                let l1 = TempleLevelRegistry.level(id: 1)
                let simLvl = allLevels.first(where: { $0.category == .simultaneous && $0.id != 1 && $0.id != 32 })
                    ?? TempleLevelRegistry.level(id: 3)
                let greenLvl = allLevels.first(where: { $0.category == .greenDiamond && $0.id != 1 && $0.id != 32 })
                    ?? TempleLevelRegistry.level(id: 4)
                let l32 = TempleLevelRegistry.level(id: 32)
                var seen: Set<Int> = []
                targetLevels = [l1, simLvl, greenLvl, l32].filter { seen.insert($0.id).inserted }
            } else {
                targetLevels = demoLevels
            }
            for lvl in targetLevels {
                let out = runLevelWithAutoSolverFallback(level: lvl, customSegments: customSegments, maxTicks: maxTicks)
                results.append(out.result)
                lastSolvedSegments = out.segments
            }
        } else if levelArg == "all" {
            modeLabel = "all"
            for lvl in allLevels {
                let out = runLevelWithAutoSolverFallback(level: lvl, customSegments: customSegments, maxTicks: maxTicks)
                results.append(out.result)
                lastSolvedSegments = out.segments
            }
        } else if let levelID = Int(levelArg), (1...32).contains(levelID) {
            modeLabel = "level-\(levelID)"
            let lvl = TempleLevelRegistry.level(id: levelID)
            let out = runLevelWithAutoSolverFallback(level: lvl, customSegments: customSegments, maxTicks: maxTicks)
            results.append(out.result)
            lastSolvedSegments = out.segments
        } else {
            writeStderr("Invalid --level '\(levelArg)'. Expected 1..32, showcase, all-demos, or all.\n")
            return 2
        }

        if let exportPath = args.string("export-script"), results.count == 1, !lastSolvedSegments.isEmpty {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? enc.encode(lastSolvedSegments) {
                try? data.write(to: URL(fileURLWithPath: exportPath))
            }
        }

        let completedCount = results.filter { $0.status == .completed }.count
        let allCompleted = !results.isEmpty && (completedCount == results.count)
        let payload = CLISimulateResponse(
            mode: modeLabel,
            totalRuns: results.count,
            completedCount: completedCount,
            allCompleted: allCompleted,
            results: results
        )

        if args.has("json") {
            printJSON(payload)
        } else {
            print("SIMULATION RESULTS (\(completedCount)/\(results.count) COMPLETED)")
            for res in results {
                let idStr = String(format: "L%02d", res.levelID)
                let gemsFound = res.fireGemsCollected + res.waterGemsCollected + res.greenGemsCollected
                let timeStr = String(format: "%.2fs", res.elapsedSeconds)
                let hazardInfo = res.deathCause.map { " death=\($0.rawValue)" } ?? ""
                print("[\(res.status.rawValue.uppercased())] \(idStr) \(res.title) | time=\(timeStr) (\(res.ticksExecuted) ticks) | gems=\(gemsFound)/\(res.totalGems) | rank=\(res.rank.rawValue)\(hazardInfo)")
            }
        }

        return allCompleted ? 0 : 1
    }

    // MARK: 4. snapshot

    private static func handleSnapshot(_ args: CLIArgs) -> Int32 {
        let scene = (args.string("scene") ?? "all").lowercased()
        guard let outArg = args.string("out"), !outArg.isEmpty else {
            writeStderr("Missing required --out <file_or_dir> for snapshot.\n")
            return 2
        }

        let scale = max(1, min(3, args.int("scale") ?? 2))
        let pixelWidth = args.int("width") ?? (Int(TempleConstants.logicalWidth) * scale)
        let pixelHeight = args.int("height") ?? (Int(TempleConstants.logicalHeight) * scale)
        let requestedLevelID = max(1, min(32, args.int("level") ?? 1))
        let explicitTicks = args.int("ticks")

        do {
            var exported: [CLISnapshotItem] = []

            if scene == "all" {
                let outDir = URL(fileURLWithPath: outArg, isDirectory: true)
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

                // 1. Title Screen
                let titleURL = outDir.appendingPathComponent("title.png")
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: titleURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: nil,
                    presentation: AppPresentationState(screenMode: .title, animationTime: 1.35)
                )
                exported.append(CLISnapshotItem(scene: "title", levelID: nil, width: pixelWidth, height: pixelHeight, outputPath: titleURL.path))

                // 2. 32-Node Temple Map Screen (with sample progress showcasing ranks, unlocked branches & hover)
                let mapURL = outDir.appendingPathComponent("temple_map.png")
                let sampleProgress = makeShowcaseMapProgress()
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: mapURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: nil,
                    presentation: AppPresentationState(
                        screenMode: .templeMap,
                        animationTime: 1.80,
                        selectedLevelID: 5,
                        hoveredLevelID: 5,
                        progressByLevel: sampleProgress
                    )
                )
                exported.append(CLISnapshotItem(scene: "temple_map", levelID: nil, width: pixelWidth, height: pixelHeight, outputPath: mapURL.path))

                // 3. Level 01 Gameplay
                let lvl1URL = outDir.appendingPathComponent("level_01_gameplay.png")
                let lvl1World = prepareShowcaseWorld(levelID: 1, ticks: explicitTicks ?? 72)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: lvl1URL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: lvl1World,
                    presentation: AppPresentationState(screenMode: .playing(levelID: 1), animationTime: 1.10, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "level_01_gameplay", levelID: 1, width: pixelWidth, height: pixelHeight, outputPath: lvl1URL.path))

                // 4. Simultaneous (Triangle) Chamber
                let simLevel = TempleLevelRegistry.allLevels.first(where: { $0.category == .simultaneous }) ?? TempleLevelRegistry.level(id: 3)
                let simURL = outDir.appendingPathComponent("level_simultaneous.png")
                let simWorld = prepareShowcaseWorld(levelID: simLevel.id, ticks: explicitTicks ?? 64)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: simURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: simWorld,
                    presentation: AppPresentationState(screenMode: .playing(levelID: simLevel.id), animationTime: 1.45, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "level_simultaneous", levelID: simLevel.id, width: pixelWidth, height: pixelHeight, outputPath: simURL.path))

                // 5. Green Diamond (Rhombus) Vault Chamber
                let greenLevel = TempleLevelRegistry.allLevels.first(where: { $0.category == .greenDiamond }) ?? TempleLevelRegistry.level(id: 4)
                let greenURL = outDir.appendingPathComponent("level_green_diamond.png")
                let greenWorld = prepareShowcaseWorld(levelID: greenLevel.id, ticks: explicitTicks ?? 64)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: greenURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: greenWorld,
                    presentation: AppPresentationState(screenMode: .playing(levelID: greenLevel.id), animationTime: 1.65, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "level_green_diamond", levelID: greenLevel.id, width: pixelWidth, height: pixelHeight, outputPath: greenURL.path))

                // 6. Level 32 Apex Sanctum
                let apexURL = outDir.appendingPathComponent("level_32_apex.png")
                let apexWorld = prepareShowcaseWorld(levelID: 32, ticks: explicitTicks ?? 72)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: apexURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: apexWorld,
                    presentation: AppPresentationState(screenMode: .playing(levelID: 32), animationTime: 2.10, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "level_32_apex", levelID: 32, width: pixelWidth, height: pixelHeight, outputPath: apexURL.path))

                // 7. Victory Stone Tablet
                let vicURL = outDir.appendingPathComponent("victory_tablet.png")
                let vicWorld = makeVictoryShowcaseWorld(levelID: 1)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: vicURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: vicWorld,
                    presentation: AppPresentationState(screenMode: .victory(levelID: 1), animationTime: 2.40, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "victory_tablet", levelID: 1, width: pixelWidth, height: pixelHeight, outputPath: vicURL.path))

                // 8. GameOver / Instant Retry Stone Tablet
                let goURL = outDir.appendingPathComponent("gameover_tablet.png")
                let goWorld = makeGameOverShowcaseWorld(levelID: 1)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: goURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: goWorld,
                    presentation: AppPresentationState(screenMode: .gameOver(levelID: 1), animationTime: 1.90, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "gameover_tablet", levelID: 1, width: pixelWidth, height: pixelHeight, outputPath: goURL.path))

                // 9. Pause Stone Tablet
                let pauseURL = outDir.appendingPathComponent("pause_menu.png")
                let pauseWorld = prepareShowcaseWorld(levelID: 1, ticks: explicitTicks ?? 48)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: pauseURL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: pauseWorld,
                    presentation: AppPresentationState(screenMode: .paused(levelID: 1), animationTime: 1.50, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "pause_menu", levelID: 1, width: pixelWidth, height: pixelHeight, outputPath: pauseURL.path))

                // 10. 1024x1024 AppIcon
                let iconURL = outDir.appendingPathComponent("app_icon_1024.png")
                try TempleMasterCompositor.exportAppIconPNG(to: iconURL, size: 1024)
                exported.append(CLISnapshotItem(scene: "app_icon_1024", levelID: nil, width: 1024, height: 1024, outputPath: iconURL.path))
            } else if scene == "assets" {
                let outDir = URL(fileURLWithPath: outArg, isDirectory: true)
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
                let sampleProgress = makeShowcaseMapProgress()

                let iconURL = outDir.appendingPathComponent("icon.png")
                try TempleMasterCompositor.exportAppIconPNG(to: iconURL, size: 1024)
                exported.append(CLISnapshotItem(scene: "icon", levelID: nil, width: 1024, height: 1024, outputPath: iconURL.path))

                let coverURL = outDir.appendingPathComponent("cover.png")
                try TempleMasterCompositor.exportEditorialCoverPNG(to: coverURL, pixelWidth: 960, pixelHeight: 600)
                exported.append(CLISnapshotItem(scene: "cover", levelID: nil, width: 960, height: 600, outputPath: coverURL.path))

                let heroURL = outDir.appendingPathComponent("hero.png")
                try TempleMasterCompositor.exportEditorialHeroPNG(to: heroURL, pixelWidth: 1600, pixelHeight: 900)
                exported.append(CLISnapshotItem(scene: "hero", levelID: nil, width: 1600, height: 900, outputPath: heroURL.path))

                let shot1URL = outDir.appendingPathComponent("shot1.png")
                let lvl1World = prepareShowcaseWorld(levelID: 1, ticks: explicitTicks ?? 72)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: shot1URL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: lvl1World,
                    presentation: AppPresentationState(screenMode: .playing(levelID: 1), animationTime: 1.10, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "shot1", levelID: 1, width: pixelWidth, height: pixelHeight, outputPath: shot1URL.path))

                let shot2URL = outDir.appendingPathComponent("shot2.png")
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: shot2URL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: nil,
                    presentation: AppPresentationState(
                        screenMode: .templeMap,
                        animationTime: 1.80,
                        selectedLevelID: 5,
                        hoveredLevelID: 5,
                        progressByLevel: sampleProgress
                    )
                )
                exported.append(CLISnapshotItem(scene: "shot2", levelID: nil, width: pixelWidth, height: pixelHeight, outputPath: shot2URL.path))

                let greenLevel = TempleLevelRegistry.allLevels.first(where: { $0.category == .greenDiamond }) ?? TempleLevelRegistry.level(id: 7)
                let shot3URL = outDir.appendingPathComponent("shot3.png")
                let greenWorld = prepareShowcaseWorld(levelID: greenLevel.id, ticks: explicitTicks ?? 64)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: shot3URL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: greenWorld,
                    presentation: AppPresentationState(screenMode: .playing(levelID: greenLevel.id), animationTime: 1.65, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "shot3", levelID: greenLevel.id, width: pixelWidth, height: pixelHeight, outputPath: shot3URL.path))

                let shot4URL = outDir.appendingPathComponent("shot4.png")
                let apexWorld = prepareShowcaseWorld(levelID: 32, ticks: explicitTicks ?? 72)
                try TempleMasterCompositor.exportOffscreenPNG(
                    to: shot4URL,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight,
                    world: apexWorld,
                    presentation: AppPresentationState(screenMode: .playing(levelID: 32), animationTime: 2.10, progressByLevel: sampleProgress)
                )
                exported.append(CLISnapshotItem(scene: "shot4", levelID: 32, width: pixelWidth, height: pixelHeight, outputPath: shot4URL.path))
            } else {
                let outURL = resolveSingleOutputURL(outArg: outArg, defaultFilename: "\(scene).png")
                let sampleProgress = makeShowcaseMapProgress()

                switch scene {
                case "title":
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: nil,
                        presentation: AppPresentationState(screenMode: .title, animationTime: 1.35)
                    )
                    exported.append(CLISnapshotItem(scene: scene, levelID: nil, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                case "map", "temple-map", "temple_map":
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: nil,
                        presentation: AppPresentationState(
                            screenMode: .templeMap,
                            animationTime: 1.80,
                            selectedLevelID: requestedLevelID,
                            hoveredLevelID: requestedLevelID,
                            progressByLevel: sampleProgress
                        )
                    )
                    exported.append(CLISnapshotItem(scene: "map", levelID: nil, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                case "level", "playing", "gameplay":
                    let world = prepareShowcaseWorld(levelID: requestedLevelID, ticks: explicitTicks ?? 60)
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: world,
                        presentation: AppPresentationState(
                            screenMode: .playing(levelID: requestedLevelID),
                            animationTime: Double(world.tickCount) * TempleConstants.fixedDeltaTime + 0.6,
                            progressByLevel: sampleProgress
                        )
                    )
                    exported.append(CLISnapshotItem(scene: "level", levelID: requestedLevelID, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                case "victory":
                    let world = makeVictoryShowcaseWorld(levelID: requestedLevelID)
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: world,
                        presentation: AppPresentationState(
                            screenMode: .victory(levelID: requestedLevelID),
                            animationTime: 2.40,
                            progressByLevel: sampleProgress
                        )
                    )
                    exported.append(CLISnapshotItem(scene: "victory", levelID: requestedLevelID, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                case "gameover", "failed", "retry":
                    let world = makeGameOverShowcaseWorld(levelID: requestedLevelID)
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: world,
                        presentation: AppPresentationState(
                            screenMode: .gameOver(levelID: requestedLevelID),
                            animationTime: 1.90,
                            progressByLevel: sampleProgress
                        )
                    )
                    exported.append(CLISnapshotItem(scene: "gameover", levelID: requestedLevelID, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                case "pause", "paused":
                    let world = prepareShowcaseWorld(levelID: requestedLevelID, ticks: explicitTicks ?? 48)
                    try TempleMasterCompositor.exportOffscreenPNG(
                        to: outURL,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        world: world,
                        presentation: AppPresentationState(
                            screenMode: .paused(levelID: requestedLevelID),
                            animationTime: 1.50,
                            progressByLevel: sampleProgress
                        )
                    )
                    exported.append(CLISnapshotItem(scene: "pause", levelID: requestedLevelID, width: pixelWidth, height: pixelHeight, outputPath: outURL.path))

                default:
                    writeStderr("Unknown --scene '\(scene)'. Expected title|map|level|victory|gameover|pause|all.\n")
                    return 2
                }
            }

            let resp = CLISnapshotResponse(count: exported.count, snapshots: exported)
            if args.has("json") {
                printJSON(resp)
            } else {
                for item in exported {
                    print("Exported [\(item.scene)] (\(item.width)x\(item.height)) -> \(item.outputPath)")
                }
            }
            return 0
        } catch {
            writeStderr("Snapshot export failed: \(error.localizedDescription)\n")
            return 1
        }
    }

    // MARK: 5. render-icon

    private static func handleRenderIcon(_ args: CLIArgs) -> Int32 {
        let outPath = args.string("out") ?? "/tmp/fireboy_watergirl_icon_1024.png"
        let size = max(64, min(2048, args.int("size") ?? 1024))
        do {
            let url = URL(fileURLWithPath: outPath)
            try TempleMasterCompositor.exportAppIconPNG(to: url, size: size)
            let payload = CLIRenderIconResponse(size: size, outputPath: url.path)
            if args.has("json") {
                printJSON(payload)
            } else {
                print("Rendered \(size)x\(size) AppIcon -> \(url.path)")
            }
            return 0
        } catch {
            writeStderr("Failed to render icon: \(error.localizedDescription)\n")
            return 1
        }
    }

    // MARK: 6. audio-check

    private static func handleAudioCheck(_ args: CLIArgs) -> Int32 {
        let reports = TempleAudioSynthesizer.runSilentDiagnostics()
        let passed = reports.filter(\.passed).count
        let allPassed = !reports.isEmpty && (passed == reports.count)
        let response = CLIAudioCheckResponse(
            totalChecked: reports.count,
            passedCount: passed,
            allPassed: allPassed,
            reports: reports
        )

        if args.has("json") {
            printJSON(response)
        } else {
            print("SILENT TEMPLE DSP AUDIO DIAGNOSTICS (\(passed)/\(reports.count) PASSED)")
            for r in reports {
                let badge = r.passed ? "PASS" : "FAIL"
                let nameCol = r.name.padding(toLength: 24, withPad: " ", startingAt: 0)
                let catCol = r.category.padding(toLength: 6, withPad: " ", startingAt: 0)
                let rmsStr = String(format: "rms=%.4f", r.rmsAmplitude)
                let peakStr = String(format: "peak=%.4f", r.peakAmplitude)
                print("[\(badge)] \(catCol) \(nameCol) \(rmsStr)  \(peakStr)  clipped=\(r.clippedSamples)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: 7. bench

    private static func handleBench(_ args: CLIArgs) -> Int32 {
        let physicsFrames = max(60, args.int("frames") ?? 600)
        let renderFrames = max(5, args.int("render-frames") ?? 60)
        let levelID = max(1, min(32, args.int("level") ?? 1))
        let level = TempleLevelRegistry.level(id: levelID)

        // 1. 120Hz Physics Simulation Benchmark
        let world = TempleWorld(level: level)
        var physSamplesMs: [Double] = []
        physSamplesMs.reserveCapacity(physicsFrames)

        for tick in 0..<physicsFrames {
            var bits: PlayerInputBits = []
            if (tick / 60) % 2 == 0 {
                bits.formUnion([.fireRight, .waterRight])
            } else {
                bits.formUnion([.fireLeft, .waterLeft])
            }
            if tick % 90 == 10 {
                bits.formUnion([.fireJump, .waterJump])
            }

            let t0 = CFAbsoluteTimeGetCurrent()
            world.step(input: bits)
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
            physSamplesMs.append(elapsedMs)
            _ = world.drainAudioCues()

            if world.status == .failed || world.status == .completed {
                world.reset()
            }
        }

        let sortedPhys = physSamplesMs.sorted()
        let avgPhys = physSamplesMs.reduce(0, +) / Double(max(1, physSamplesMs.count))
        let p95Phys = sortedPhys[min(sortedPhys.count - 1, Int(Double(sortedPhys.count) * 0.95))]
        let maxPhys = sortedPhys.last ?? 0.0
        let effPhysHz = avgPhys > 0 ? (1000.0 / avgPhys) : 999_999.0

        // 2. 2560x1800 2x Retina Render Benchmark (Reused BGRA8 CGContext)
        let rw = 2560
        let rh = 1800
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        var renderSamplesMs: [Double] = []
        renderSamplesMs.reserveCapacity(renderFrames)

        if let ctx = CGContext(
            data: nil,
            width: rw,
            height: rh,
            bitsPerComponent: 8,
            bytesPerRow: rw * 4,
            space: cs,
            bitmapInfo: bitmapInfo
        ) {
            ctx.interpolationQuality = .high
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            let renderWorld = prepareShowcaseWorld(levelID: levelID, ticks: 48)
            // Warm up static chamber layer cache once (equivalent to level-entry prebake) before timing steady-state 120Hz frames
            TempleMasterCompositor.renderFrame(
                in: ctx,
                canvasSize: CGSize(width: rw, height: rh),
                world: renderWorld,
                presentation: AppPresentationState(screenMode: .playing(levelID: levelID), animationTime: 0.0)
            )
            for f in 0..<renderFrames {
                let state = AppPresentationState(
                    screenMode: .playing(levelID: levelID),
                    animationTime: Double(f) * (1.0 / 120.0)
                )
                let t0 = CFAbsoluteTimeGetCurrent()
                TempleMasterCompositor.renderFrame(
                    in: ctx,
                    canvasSize: CGSize(width: rw, height: rh),
                    world: renderWorld,
                    presentation: state
                )
                let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
                renderSamplesMs.append(elapsedMs)
            }
        }

        let sortedRender = renderSamplesMs.sorted()
        let avgRender = renderSamplesMs.isEmpty ? 0.0 : (renderSamplesMs.reduce(0, +) / Double(renderSamplesMs.count))
        let p95Render = sortedRender.isEmpty ? 0.0 : sortedRender[min(sortedRender.count - 1, Int(Double(sortedRender.count) * 0.95))]
        let maxRender = sortedRender.last ?? 0.0
        let effRenderFPS = avgRender > 0 ? (1000.0 / avgRender) : 0.0

        let resp = CLIBenchResponse(
            levelID: levelID,
            physicsFrames: physicsFrames,
            avgPhysicsTickMs: avgPhys,
            p95PhysicsTickMs: p95Phys,
            maxPhysicsTickMs: maxPhys,
            effectivePhysicsHz: effPhysHz,
            renderFrames: renderFrames,
            renderResolution: "\(rw)x\(rh)",
            avgRenderFrameMs: avgRender,
            p95RenderFrameMs: p95Render,
            maxRenderFrameMs: maxRender,
            effectiveRenderFPS: effRenderFPS
        )

        if args.has("json") {
            printJSON(resp)
        } else {
            print("TEMPLE 120HZ PERFORMANCE BENCHMARK (Level \(levelID))")
            print(String(format: "  Physics (%d ticks): avg=%.4f ms  p95=%.4f ms  max=%.4f ms  (~%.0f Hz capacity)", physicsFrames, avgPhys, p95Phys, maxPhys, effPhysHz))
            print(String(format: "  2x Retina Render (%dx%d, %d frames): avg=%.3f ms  p95=%.3f ms  max=%.3f ms  (~%.1f FPS)", rw, rh, renderFrames, avgRender, p95Render, maxRender, effRenderFPS))
        }
        return 0
    }

    // MARK: 8. stats

    private static func handleStats(_ args: CLIArgs) -> Int32 {
        do {
            let db = try TempleDatabase(customPath: args.string("db"))
            let summary = db.computeAggregateStats(totalLevelCount: 32)
            let completed = db.loadAllProgress().values
                .filter(\.completed)
                .sorted { $0.levelID < $1.levelID }
            let resp = CLIStatsResponse(summary: summary, completedRecords: completed)

            if args.has("json") {
                printJSON(resp)
            } else {
                print("FOREST TEMPLE PLAYER PROGRESS STATS")
                print("  Database: \(summary.databasePath)")
                print("  Completed Chambers: \(summary.completedLevels)/\(summary.totalLevels)  (A: \(summary.rankACount), B: \(summary.rankBCount), C: \(summary.rankCCount))")
                print("  Total Gems Collected: \(summary.totalGemsBest)  |  Clears/Attempts: \(summary.totalClears)/\(summary.totalAttempts)  |  Ghosts: \(summary.storedGhostCount)")
                if !completed.isEmpty {
                    print("  CLEARED LEVELS:")
                    for rec in completed {
                        let tStr = rec.bestTimeSeconds.map { String(format: "%.2fs", $0) } ?? "-"
                        print(String(format: "    L%02d  Rank %@  BestTime=%@  Gems=%d/%d  Clears=%d", rec.levelID, rec.bestRank.rawValue, tStr, rec.bestGemsCollected, rec.totalGems, rec.clears))
                    }
                }
            }
            return 0
        } catch {
            writeStderr("Failed to read Temple stats database: \(error.localizedDescription)\n")
            return 1
        }
    }

    // MARK: - Helpers & Showcase Builders

    private static func loadReplayScript(from pathOrInline: String) throws -> [ReplaySegment] {
        let fm = FileManager.default
        if fm.fileExists(atPath: pathOrInline) {
            let data = try Data(contentsOf: URL(fileURLWithPath: pathOrInline))
            let decoder = JSONDecoder()

            if let direct = try? decoder.decode([ReplaySegment].self, from: data) {
                return direct
            }
            if let wrapped = try? decoder.decode(ReplayWrapperPayload.self, from: data) {
                return wrapped.segments
            }
            if let symbolic = try? decoder.decode([SymbolicScriptStep].self, from: data) {
                return symbolic.compactMap { step in
                    let dur = step.durationTicks ?? step.ticks ?? 0
                    guard dur > 0 else { return nil }
                    if let raw = step.inputRawValue {
                        return ReplaySegment(input: PlayerInputBits(rawValue: raw), durationTicks: dur)
                    }
                    let bits = parseSymbolicKeys(step.keys ?? [])
                    return ReplaySegment(input: bits, durationTicks: dur)
                }
            }
            if let text = String(data: data, encoding: .utf8) {
                return parseCompactRLEString(text)
            }
            throw NSError(domain: "TempleCLI", code: 10, userInfo: [NSLocalizedDescriptionKey: "Unrecognized replay JSON format"])
        }
        return parseCompactRLEString(pathOrInline)
    }

    private static func parseSymbolicKeys(_ names: [String]) -> PlayerInputBits {
        var bits: PlayerInputBits = []
        for raw in names {
            switch raw.lowercased() {
            case "fireleft", "fl", "left": bits.insert(.fireLeft)
            case "fireright", "fr", "right": bits.insert(.fireRight)
            case "firejump", "fj", "up": bits.insert(.fireJump)
            case "waterleft", "wl", "a": bits.insert(.waterLeft)
            case "waterright", "wr", "d": bits.insert(.waterRight)
            case "waterjump", "wj", "w": bits.insert(.waterJump)
            default: break
            }
        }
        return bits
    }

    private static func parseCompactRLEString(_ text: String) -> [ReplaySegment] {
        var out: [ReplaySegment] = []
        let chunks = text.split(whereSeparator: { $0 == "," || $0 == ";" || $0.isNewline })
        for chunk in chunks {
            let trimmed = chunk.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(separator: ":")
            guard parts.count == 2, let ticks = Int(parts[1].trimmingCharacters(in: .whitespaces)), ticks > 0 else {
                continue
            }
            let keyTokens = parts[0].split(separator: "+").map { String($0).trimmingCharacters(in: .whitespaces) }
            let bits = keyTokens == ["idle"] || keyTokens == ["none"] || keyTokens == ["-"] ? [] : parseSymbolicKeys(keyTokens)
            out.append(ReplaySegment(input: bits, durationTicks: ticks))
        }
        return out
    }

    private static func resolveSingleOutputURL(outArg: String, defaultFilename: String) -> URL {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: outArg, isDirectory: &isDir), isDir.boolValue {
            return URL(fileURLWithPath: outArg, isDirectory: true).appendingPathComponent(defaultFilename)
        }
        if outArg.hasSuffix("/") || URL(fileURLWithPath: outArg).pathExtension.isEmpty {
            return URL(fileURLWithPath: outArg, isDirectory: true).appendingPathComponent(defaultFilename)
        }
        return URL(fileURLWithPath: outArg)
    }

    private static func makeShowcaseMapProgress() -> [Int: LevelProgressRecord] {
        [
            1: LevelProgressRecord(levelID: 1, completed: true, bestTimeSeconds: 28.4, bestGemsCollected: 6, totalGems: 6, bestRank: .rankA, attempts: 2, clears: 2),
            2: LevelProgressRecord(levelID: 2, completed: true, bestTimeSeconds: 36.2, bestGemsCollected: 6, totalGems: 6, bestRank: .rankA, attempts: 3, clears: 2),
            3: LevelProgressRecord(levelID: 3, completed: true, bestTimeSeconds: 41.8, bestGemsCollected: 4, totalGems: 4, bestRank: .rankB, attempts: 4, clears: 1),
            4: LevelProgressRecord(levelID: 4, completed: true, bestTimeSeconds: 39.0, bestGemsCollected: 5, totalGems: 5, bestRank: .rankA, attempts: 2, clears: 1)
        ]
    }

    private static func prepareShowcaseWorld(levelID: Int, ticks: Int) -> TempleWorld {
        let spec = TempleLevelRegistry.level(id: levelID)
        let world = TempleWorld(level: spec)
        guard ticks > 0 else { return world }

        if !spec.demoClearScript.isEmpty {
            var lastSafe = world.captureSnapshot()
            for t in 0..<ticks {
                if t % 6 == 0 && world.status == .playing {
                    lastSafe = world.captureSnapshot()
                }
                let input = TempleWorld.inputAtTick(t, in: spec.demoClearScript)
                world.step(input: input)
                if world.status != .playing && world.status != .doorOpening {
                    world.restoreSnapshot(lastSafe)
                    break
                }
            }
        } else {
            // Safe short showcase motion rolling back to last safe frame if a pool lies immediately ahead
            let safeTicks = min(ticks, 36)
            var lastSafe = world.captureSnapshot()
            for t in 0..<safeTicks {
                if world.status == .playing {
                    lastSafe = world.captureSnapshot()
                }
                var bits: PlayerInputBits = [.fireRight, .waterRight]
                if t == 12 {
                    bits.insert(.fireJump)
                }
                world.step(input: bits)
                if world.status != .playing {
                    world.restoreSnapshot(lastSafe)
                    break
                }
            }
        }
        _ = world.drainAudioCues()
        return world
    }

    private static func makeVictoryShowcaseWorld(levelID: Int) -> TempleWorld {
        let spec = TempleLevelRegistry.level(id: levelID)
        let world = TempleWorld(level: spec)
        world.fireboy.position = spec.fireDoor
        world.fireboy.previousPosition = spec.fireDoor
        world.fireboy.isGrounded = true
        world.fireboy.atMatchingDoor = true
        world.watergirl.position = spec.waterDoor
        world.watergirl.previousPosition = spec.waterDoor
        world.watergirl.isGrounded = true
        world.watergirl.atMatchingDoor = true
        world.fireDoorOpenProgress = 1.0
        world.waterDoorOpenProgress = 1.0
        for i in world.gems.indices {
            world.gems[i].isCollected = true
            world.gems[i].collectAnimProgress = 1.0
        }
        world.elapsedSeconds = max(12.8, spec.parTimeA * 0.74)
        world.tickCount = Int((world.elapsedSeconds * Double(TempleConstants.ticksPerSecond)).rounded())
        world.status = .completed
        return world
    }

    private static func makeGameOverShowcaseWorld(levelID: Int) -> TempleWorld {
        let spec = TempleLevelRegistry.level(id: levelID)
        let world = TempleWorld(level: spec)
        world.fireboy.deathCause = .waterHazard
        world.fireboy.deathAnimTimer = 0.55
        world.elapsedSeconds = 14.6
        world.tickCount = Int(14.6 * Double(TempleConstants.ticksPerSecond))
        world.status = .failed
        for idx in 0..<14 {
            let angle = Double(idx) * 0.45
            world.particles.append(
                VisualParticle(
                    kind: .steamPuff,
                    position: world.fireboy.position + Vec2(cos(angle) * 14.0, Double(idx) * 3.5 + 8.0),
                    velocity: Vec2(cos(angle) * 18.0, 42.0),
                    age: 0.22,
                    lifetime: 0.85,
                    size: 9.0,
                    colorSeed: UInt32(idx)
                )
            )
        }
        return world
    }

    private static func printJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(value), let str = String(data: data, encoding: .utf8) {
            print(str)
        } else {
            print("{}")
        }
    }

    private static func writeStderr(_ msg: String) {
        if let data = msg.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    private static func printUsage() {
        let text = """
        fireboy-watergirl — Native Swift 6 Forest Temple Engine, Verifier & Retina Snapshot CLI

        USAGE:
          fireboy-watergirl list-levels [--json]
          fireboy-watergirl verify-levels [--level <1..32>] [--json]
          fireboy-watergirl simulate [--level <1..32|showcase|all-demos|all>] [--script <json_or_rle>] [--export-script <path>] [--max-seconds 90] [--json]
          fireboy-watergirl snapshot --scene <title|map|level|victory|gameover|pause|all> [--level <1..32>] [--ticks <N>] --out <file_or_dir> [--json]
          fireboy-watergirl render-icon --out <png_path> [--size 1024] [--json]
          fireboy-watergirl audio-check [--json]
          fireboy-watergirl bench [--frames 600] [--render-frames 60] [--level <1..32>] [--json]
          fireboy-watergirl stats [--db <sqlite_path>] [--json]
        """
        print(text)
    }
}

exit(TempleCLIRunner.run(arguments: Array(CommandLine.arguments.dropFirst())))
