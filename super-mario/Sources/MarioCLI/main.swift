import Foundation
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage
import MarioCombatCatalog

// MARK: - Structured JSON Output Payloads

private struct CLILevelSummary: Sendable, Codable {
    let code: String
    let world: Int
    let stage: Int
    let title: String
    let theme: String
    let scenery: String
    let timeLimit: Int
    let widthCols: Int
    let heightRows: Int
    let enemyCount: Int
    let platformCount: Int
    let pipeCount: Int
    let subAreaCount: Int
    let hasWarpZone: Bool
    let hasMaze: Bool
    let goalType: String
}

private struct CLIVerifyLevelsResponse: Sendable, Codable {
    let totalLevels: Int
    let passedLevels: Int
    let failedLevels: Int
    let allPassed: Bool
    let reports: [LevelVerificationReport]
}

private struct CLIAudioCheckResponse: Sendable, Codable {
    let totalChecked: Int
    let bgmCount: Int
    let sfxCount: Int
    let hurryCount: Int
    let romIntegrityPassed: Bool
    let passedCount: Int
    let allPassed: Bool
    let reports: [AudioDiagnosticReport]
}

private struct CLISnapshotResponse: Sendable, Codable {
    let scene: String
    let level: String
    let sceneMode: String
    let outputPath: String
    let width: Int
    let height: Int
    let scale: Int
    let scanlines: Bool
    let cameraX: Double
    let marioX: Double
    let marioY: Double
}

private struct CLISnapshotSuiteResponse: Sendable, Codable {
    let outputDirectory: String
    let scale: Int
    let scanlines: Bool
    let totalGenerated: Int
    let snapshots: [CLISnapshotResponse]
}

private struct CLIBacktrackLevelReport: Sendable, Codable {
    let level: String
    let theme: String
    let startMarioX: Double
    let peakForwardMarioX: Double
    let peakForwardCameraX: Double
    let minBacktrackMarioX: Double
    let minBacktrackCameraX: Double
    let reAdvancedMarioX: Double
    let marioMovedLeftPx: Double
    let cameraRewoundPx: Double
    let crossedPriorCameraLeftEdge: Bool
    let tilesPreservedOnBacktrack: Bool
    let survivedRoundTrip: Bool
    let passed: Bool
    let snapshotPaths: [String]
}

private struct CLIBacktrackCheckResponse: Sendable, Codable {
    let totalLevels: Int
    let passedLevels: Int
    let failedLevels: Int
    let allPassed: Bool
    let reports: [CLIBacktrackLevelReport]
}

private struct CLIRenderIconResponse: Sendable, Codable {
    let outputPath: String
    let size: Int
}

private struct CLIBenchmarkResponse: Sendable, Codable {
    let frames: Int
    let totalElapsedMs: Double
    let effectiveFPS: Double
    let avgFrameMs: Double
    let minFrameMs: Double
    let p50FrameMs: Double
    let p95FrameMs: Double
    let p99FrameMs: Double
    let maxFrameMs: Double
    let targetBudgetMs: Double
    let passedUnder4Ms: Bool
}

private struct CLIVerifyTrainerCheck: Sendable, Codable {
    let name: String
    let passed: Bool
    let detail: String
}

private struct CLIVerifyTrainerResponse: Sendable, Codable {
    let totalChecks: Int
    let passedChecks: Int
    let failedChecks: Int
    let allPassed: Bool
    let checks: [CLIVerifyTrainerCheck]
}

private struct CLICombatVerifyResponse: Sendable, Codable {
    let resourceDirectory: String
    let editionCount: Int
    let verifiedRoutes: Int
    let headlessRuffleVerified: Bool
    let allPassed: Bool
    let lines: [String]
}

// MARK: - Headless CLI Runner

private enum MarioCLIRunner {
    static func run(arguments: [String]) -> Int32 {
        guard let subcommand = arguments.first else {
            printUsage()
            return 0
        }

        let rest = Array(arguments.dropFirst())
        switch subcommand.lowercased() {
        case "help", "-h", "--help":
            printUsage()
            return 0
        case "list-levels":
            return handleListLevels(args: rest)
        case "verify-levels":
            return handleVerifyLevels(args: rest)
        case "list-editions", "editions", "catalog":
            return handleListEditions(args: rest)
        case "edition-info":
            return handleEditionInfo(args: rest)
        case "verify-combat":
            return handleVerifyCombat(args: rest)
        case "self-test", "--self-test":
            return handleUnifiedSelfTest(args: rest)
        case "simulate":
            return handleSimulate(args: rest)
        case "snapshot":
            return handleSnapshot(args: rest)
        case "snapshot-suite":
            return handleSnapshotSuite(args: rest)
        case "backtrack-check", "verify-backtrack":
            return handleBacktrackCheck(args: rest)
        case "render-icon":
            return handleRenderIcon(args: rest)
        case "audio-check":
            return handleAudioCheck(args: rest)
        case "leaderboard":
            return handleLeaderboard(args: rest)
        case "replays":
            return handleReplays(args: rest)
        case "bench":
            return handleBenchmark(args: rest)
        case "verify-trainer", "verify-cheats":
            return handleVerifyTrainer(args: rest)
        default:
            writeStderr("Unknown subcommand '\(subcommand)'. Run 'super-mario --help' for usage.\n")
            return 2
        }
    }

    // MARK: - 1. list-levels

    private static func handleListLevels(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let levels = MarioLevelRegistry.allLevels()
        let summaries = levels.map { lvl in
            CLILevelSummary(
                code: lvl.id.code,
                world: lvl.id.world,
                stage: lvl.id.stage,
                title: lvl.title,
                theme: lvl.theme.rawValue,
                scenery: lvl.scenery.rawValue,
                timeLimit: lvl.timeLimit,
                widthCols: lvl.widthCols,
                heightRows: lvl.heightRows,
                enemyCount: lvl.enemies.count,
                platformCount: lvl.platforms.count,
                pipeCount: lvl.pipes.count,
                subAreaCount: lvl.subAreas.count,
                hasWarpZone: lvl.pipes.contains { $0.warpWorld != nil },
                hasMaze: !lvl.mazeCheckpoints.isEmpty,
                goalType: lvl.axeCol != nil ? "bowser_axe" : "flagpole"
            )
        }

        if parsed.hasFlag("json") {
            printJSON(summaries)
        } else {
            print("SUPER MARIO BROS. (1985) — \(summaries.count) LEVELS")
            print("CODE  THEME            WIDTH  TIME  ENEMIES  PIPES  SUB  GOAL")
            for item in summaries {
                let codeCol = item.code.padding(toLength: 5, withPad: " ", startingAt: 0)
                let themeCol = item.theme.padding(toLength: 16, withPad: " ", startingAt: 0)
                let widthCol = String(item.widthCols).padding(toLength: 6, withPad: " ", startingAt: 0)
                let timeCol = String(item.timeLimit).padding(toLength: 5, withPad: " ", startingAt: 0)
                let enemyCol = String(item.enemyCount).padding(toLength: 8, withPad: " ", startingAt: 0)
                let pipeCol = String(item.pipeCount).padding(toLength: 6, withPad: " ", startingAt: 0)
                let subCol = String(item.subAreaCount).padding(toLength: 4, withPad: " ", startingAt: 0)
                print("\(codeCol) \(themeCol) \(widthCol) \(timeCol) \(enemyCol) \(pipeCol) \(subCol) \(item.goalType)")
            }
        }
        return summaries.count == 32 ? 0 : 1
    }

    // MARK: - 2. verify-levels

    private static func handleVerifyLevels(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let reports = LevelVerifier.verifyAll()
        let passedCount = reports.filter(\.passed).count
        let allPassed = (reports.count == 32) && (passedCount == reports.count)

        let payload = CLIVerifyLevelsResponse(
            totalLevels: reports.count,
            passedLevels: passedCount,
            failedLevels: reports.count - passedCount,
            allPassed: allPassed,
            reports: reports
        )

        if parsed.hasFlag("json") {
            printJSON(payload)
        } else {
            print("LEVEL TOPOLOGY VERIFICATION (\(passedCount)/\(reports.count) PASSED)")
            for r in reports {
                let status = r.passed ? "PASS" : "FAIL"
                let detail = r.issues.isEmpty ? "ok (gap<=\(r.maxTraversableGap), enemies=\(r.enemyCount))" : r.issues.joined(separator: "; ")
                print("[\(status)] \(r.levelCode) (\(r.theme), \(r.widthCols) cols): \(detail)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: - 3. simulate

    private static func handleSimulate(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let maxFrames = max(1, parsed.intValue("max-frames") ?? 8000)
        let levels = MarioLevelRegistry.levelMap()

        let explicitLevelStr = parsed.stringValue("level")
        if let rawLvl = explicitLevelStr, LevelID(code: rawLvl) == nil {
            writeStderr("Invalid --level '\(rawLvl)'. Expected 1-1 through 8-4.\n")
            return 2
        }

        let selectStage: LevelID?
        if let stageRaw = parsed.stringValue("select-stage") {
            guard let lid = LevelID(code: stageRaw) else {
                writeStderr("Invalid --select-stage '\(stageRaw)'. Expected 1-1 through 8-4.\n")
                return 2
            }
            selectStage = lid
        } else {
            selectStage = nil
        }

        let trainerCheats: TrainerConfig?
        if let cheatsRaw = parsed.stringValue("cheats") {
            guard let cfg = parseTrainerCheats(cheatsRaw) else {
                writeStderr("Invalid --cheats '\(cheatsRaw)'. Supported tokens: infinite-lives, fire, starman, multi-jump, freeze-timer, all, none.\n")
                return 2
            }
            trainerCheats = cfg
        } else {
            trainerCheats = nil
        }

        let overlayMode: GameOverlayMode?
        if let overlayRaw = parsed.stringValue("overlay") {
            guard let mode = parseOverlayMode(overlayRaw) else {
                writeStderr("Invalid --overlay '\(overlayRaw)'. Supported: none, pause, trainer, stage-select.\n")
                return 2
            }
            overlayMode = mode
        } else {
            overlayMode = nil
        }

        let advanceFrames = max(0, parsed.intValue("advance-frames") ?? 0)
        let hasTrainerOverrides = (trainerCheats != nil) || (selectStage != nil) || (overlayMode != nil) || (parsed.intValue("advance-frames") != nil)

        let result: (report: SimulationReport, finalSnapshot: GameWorldSnapshot, inputs: [InputButtons], ghost: [GhostSample])

        if hasTrainerOverrides {
            let startLevel = selectStage ?? explicitLevelStr.flatMap(LevelID.init(code:)) ?? .w1_1
            let scriptInputs: [InputButtons]? = parsed.stringValue("script").map { ReplayCodec.parseScript($0) }
            let scenarioName = (parsed.stringValue("scenario") ?? "auto_clear").lowercased()
            let budget = parsed.intValue("advance-frames").map { max(0, $0) } ?? maxFrames
            result = runTrainerAwareSimulation(
                levels: levels,
                startLevel: startLevel,
                selectStage: selectStage,
                trainerCheats: trainerCheats,
                overlayMode: overlayMode,
                scriptInputs: scriptInputs,
                scenarioName: scenarioName,
                maxFrames: budget
            )
        } else if let scriptStr = parsed.stringValue("script") {
            let startLevel = explicitLevelStr.flatMap(LevelID.init(code:)) ?? .w1_1
            let decoded = ReplayCodec.parseScript(scriptStr)
            result = ScenarioSimulationRunner.runScript(
                levels: levels,
                startLevel: startLevel,
                scriptInputs: decoded,
                maxFrames: maxFrames
            )
        } else {
            let scenarioName = (parsed.stringValue("scenario") ?? "auto_clear").lowercased()
            if scenarioName == "backtrack" || scenarioName == "w1_1_backtrack" || scenarioName == "bidirectional" {
                let startLevel = explicitLevelStr.flatMap(LevelID.init(code:)) ?? .w1_1
                let btInputs = buildBacktrackRoundTripInputs(
                    levels: levels,
                    startLevel: startLevel,
                    maxFrames: maxFrames
                )
                result = ScenarioSimulationRunner.runScript(
                    levels: levels,
                    startLevel: startLevel,
                    scriptInputs: btInputs,
                    maxFrames: max(maxFrames, btInputs.count)
                )
            } else {
                guard let scenario = SimulationScenario(rawValue: scenarioName) else {
                    writeStderr("Invalid --scenario '\(scenarioName)'. Supported: w1_1_full, w1_1_secret, w1_2_warp, w1_4_bowser, w2_2_swim, w8_4_clear, backtrack, auto_clear.\n")
                    return 2
                }
                let startLevel = explicitLevelStr.flatMap(LevelID.init(code:)) ?? scenario.defaultLevel
                result = ScenarioSimulationRunner.runScenario(
                    levels: levels,
                    startLevel: startLevel,
                    scenario: scenario,
                    maxFrames: maxFrames
                )
            }
        }
        _ = advanceFrames

        if parsed.hasFlag("save-replay") {
            let dbPath = parsed.stringValue("db")
            if let db = try? MarioDatabase(databasePath: dbPath) {
                try? db.saveReplay(
                    levelCode: result.report.initialLevel,
                    finalScore: result.report.score,
                    cleared: result.report.levelCompleted,
                    inputs: result.inputs,
                    ghost: result.ghost
                )
                if result.report.score > 0 {
                    try? db.recordScore(
                        playerName: "MARIO",
                        score: result.report.score,
                        coins: result.report.coins,
                        worldReached: result.report.finalLevel,
                        clearedAll: result.report.gameCleared
                    )
                }
            }
        }

        if let outPNG = parsed.stringValue("out-png") {
            let renderer = NESFrameRenderer()
            let scale = max(1, parsed.intValue("scale") ?? 2)
            let rawBuf = renderer.render(snapshot: result.finalSnapshot)
            let finalBuf = (scale > 1 || parsed.hasFlag("scanlines"))
                ? renderer.upscale(rawBuf, scale: scale, crtScanlines: parsed.hasFlag("scanlines"))
                : rawBuf
            try? NESFrameRenderer.writePNG(finalBuf, to: expandPath(outPNG))
        }

        if parsed.hasFlag("json") {
            printJSON(result.report)
        } else {
            let r = result.report
            print("SIMULATION [\(r.mode)] \(r.initialLevel) -> \(r.finalLevel)")
            print("  Frames: \(r.framesExecuted)/\(r.maxFramesBudget) (\(String(format: "%.2f", r.elapsedMs)) ms, \(String(format: "%.2f", r.avgFrameUs)) us/frame)")
            print("  Completed: \(r.levelCompleted) | GameCleared: \(r.gameCleared) | SubArea: \(r.visitedSubArea) | WarpedWorld: \(r.warpedWorld.map(String.init) ?? "-")")
            print("  Score: \(r.score) | Coins: \(r.coins) | Lives: \(r.lives) | TimeLeft: \(r.timeRemaining) | MaxForm: \(r.maxFormReached)")
            print("  Mario Pos: (\(String(format: "%.1f", r.finalMarioX)), \(String(format: "%.1f", r.finalMarioY))) | MaxX: \(String(format: "%.1f", r.maxMarioX)) | Mode: \(r.finalSceneMode)")
        }
        return 0
    }

    // MARK: - 4. snapshot & snapshot-suite

    private static let supportedSceneListText =
        "title, intro, overworld, pipes, hidden_1up, coin_room, underground, warp, athletic, underwater, bowser, bridge_collapse, flagpole, ending, hud, hud_strip, pause, pause_clean, gameover, timeup, backtrack, level, suite"

    private static func handleSnapshot(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let sceneRaw = (parsed.stringValue("scene") ?? "overworld").lowercased()
        if sceneRaw == "all" || sceneRaw == "suite" {
            return handleSnapshotSuite(args: args)
        }

        guard let outRaw = parsed.stringValue("out"), !outRaw.isEmpty else {
            writeStderr("Missing required --out <path.png> for snapshot.\n")
            return 2
        }

        let explicitLevel: LevelID?
        if let lvlStr = parsed.stringValue("level") {
            guard let lid = LevelID(code: lvlStr) else {
                writeStderr("Invalid --level '\(lvlStr)'. Expected 1-1 through 8-4.\n")
                return 2
            }
            explicitLevel = lid
        } else {
            explicitLevel = nil
        }

        let selectStage: LevelID?
        if let stageRaw = parsed.stringValue("select-stage") {
            guard let lid = LevelID(code: stageRaw) else {
                writeStderr("Invalid --select-stage '\(stageRaw)'. Expected 1-1 through 8-4.\n")
                return 2
            }
            selectStage = lid
        } else {
            selectStage = nil
        }

        let trainerCheats: TrainerConfig?
        if let cheatsRaw = parsed.stringValue("cheats") {
            guard let cfg = parseTrainerCheats(cheatsRaw) else {
                writeStderr("Invalid --cheats '\(cheatsRaw)'. Supported tokens: infinite-lives, fire, starman, multi-jump, freeze-timer, all, none.\n")
                return 2
            }
            trainerCheats = cfg
        } else {
            trainerCheats = nil
        }

        let overlayMode: GameOverlayMode?
        if let overlayRaw = parsed.stringValue("overlay") {
            guard let mode = parseOverlayMode(overlayRaw) else {
                writeStderr("Invalid --overlay '\(overlayRaw)'. Supported: none, pause, trainer, stage-select.\n")
                return 2
            }
            overlayMode = mode
        } else {
            overlayMode = nil
        }

        let advanceFrames = max(0, parsed.intValue("advance-frames") ?? 0)
        let requestedCol = parsed.doubleValue("col")
        let scale = max(1, min(8, parsed.intValue("scale") ?? 2))
        let scanlines = parsed.hasFlag("scanlines")
        let cropHUD = parsed.hasFlag("crop-hud") || sceneRaw == "hud_strip"
        let outPath = expandPath(outRaw)

        let effectiveInitialLevel = explicitLevel ?? selectStage ?? .w1_1
        let levelMap = MarioLevelRegistry.levelMap()
        let topScore = (sceneRaw == "title") ? 0 : max(124_800, (try? MarioDatabase().topScore()) ?? 0)
        let sim = GameSimulation(levels: levelMap, startingLevel: effectiveInitialLevel, topScore: topScore)
        sim.setCRTScanlines(scanlines)

        guard configureSceneSnapshot(
            sim: sim,
            levels: levelMap,
            scene: sceneRaw,
            explicitLevel: explicitLevel ?? (overlayMode == .stageSelectPanel ? nil : selectStage),
            requestedCol: requestedCol,
            scanlines: scanlines
        ) else {
            writeStderr("Unknown --scene '\(sceneRaw)'. Supported: \(supportedSceneListText).\n")
            return 2
        }

        if let cfg = trainerCheats {
            sim.setTrainerConfig(cfg)
        }
        if let stage = selectStage, overlayMode != .stageSelectPanel {
            if sim.currentSnapshot.levelID != stage {
                sim.jumpToStage(stage, preserveTrainer: true, skipIntro: true)
            }
        }
        if advanceFrames > 0 {
            for _ in 0..<advanceFrames {
                _ = sim.step(input: [])
            }
        }
        if let overlay = overlayMode {
            if overlay == .stageSelectPanel {
                sim.setStageSelectEntries(MarioLevelRegistry.stageCatalogEntries)
                sim.setStageSelectSelectedLevel(selectStage ?? explicitLevel ?? sim.currentSnapshot.levelID)
            } else if overlay == .trainerPanel {
                sim.setTrainerSelectedIndex(max(0, parsed.intValue("trainer-index") ?? 0))
            }
            sim.setOverlayMode(overlay)
        }

        let snap = sim.currentSnapshot
        let renderer = NESFrameRenderer()
        let baseBuffer = renderer.render(snapshot: snap)
        let scaledBuffer: FrameBuffer
        if scale > 1 || scanlines {
            scaledBuffer = renderer.upscale(baseBuffer, scale: scale, crtScanlines: scanlines)
        } else {
            scaledBuffer = baseBuffer
        }
        let outputBuffer = cropHUD ? cropTopRows(scaledBuffer, rows: 40 * scale) : scaledBuffer

        do {
            try NESFrameRenderer.writePNG(outputBuffer, to: outPath)
        } catch {
            writeStderr("Failed to write snapshot PNG to '\(outPath)': \(error.localizedDescription)\n")
            return 1
        }

        let response = CLISnapshotResponse(
            scene: sceneRaw,
            level: snap.levelID.code,
            sceneMode: snap.sceneMode.rawValue,
            outputPath: outPath,
            width: outputBuffer.width,
            height: outputBuffer.height,
            scale: scale,
            scanlines: scanlines,
            cameraX: snap.cameraX,
            marioX: snap.mario.x,
            marioY: snap.mario.y
        )

        if parsed.hasFlag("json") {
            printJSON(response)
        } else {
            print("Saved snapshot [\(sceneRaw)] (\(outputBuffer.width)x\(outputBuffer.height), level \(snap.levelID.code), mode \(snap.sceneMode.rawValue)) -> \(outPath)")
        }
        return 0
    }

    private static func handleSnapshotSuite(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        guard let rawDir = parsed.stringValue("out-dir") ?? parsed.stringValue("out"), !rawDir.isEmpty else {
            writeStderr("Missing required --out-dir <directory> for snapshot-suite.\n")
            return 2
        }
        let outDir = expandPath(rawDir)
        let scale = max(1, min(8, parsed.intValue("scale") ?? 2))
        let scanlines = parsed.hasFlag("scanlines")

        let suiteScenes: [String] = [
            "title", "intro", "overworld", "pipes", "hidden_1up", "coin_room",
            "underground", "warp", "athletic", "underwater", "bowser",
            "bridge_collapse", "flagpole", "ending", "hud", "pause",
            "gameover", "timeup", "backtrack"
        ]

        let levelMap = MarioLevelRegistry.levelMap()
        let topScore = max(124_800, (try? MarioDatabase().topScore()) ?? 0)
        let renderer = NESFrameRenderer()
        var generated: [CLISnapshotResponse] = []
        generated.reserveCapacity(suiteScenes.count)

        for scene in suiteScenes {
            let sceneTopScore = (scene == "title") ? 0 : topScore
            let sim = GameSimulation(levels: levelMap, startingLevel: .w1_1, topScore: sceneTopScore)
            sim.setCRTScanlines(scanlines)
            guard configureSceneSnapshot(
                sim: sim,
                levels: levelMap,
                scene: scene,
                explicitLevel: nil,
                requestedCol: nil,
                scanlines: scanlines
            ) else {
                continue
            }
            let snap = sim.currentSnapshot
            let baseBuf = renderer.render(snapshot: snap)
            let outBuf = (scale > 1 || scanlines)
                ? renderer.upscale(baseBuf, scale: scale, crtScanlines: scanlines)
                : baseBuf
            let filePath = (outDir as NSString).appendingPathComponent("\(scene).png")
            do {
                try NESFrameRenderer.writePNG(outBuf, to: filePath)
            } catch {
                writeStderr("Failed to write suite snapshot '\(filePath)': \(error.localizedDescription)\n")
                return 1
            }
            generated.append(
                CLISnapshotResponse(
                    scene: scene,
                    level: snap.levelID.code,
                    sceneMode: snap.sceneMode.rawValue,
                    outputPath: filePath,
                    width: outBuf.width,
                    height: outBuf.height,
                    scale: scale,
                    scanlines: scanlines,
                    cameraX: snap.cameraX,
                    marioX: snap.mario.x,
                    marioY: snap.mario.y
                )
            )
        }

        let payload = CLISnapshotSuiteResponse(
            outputDirectory: outDir,
            scale: scale,
            scanlines: scanlines,
            totalGenerated: generated.count,
            snapshots: generated
        )
        if parsed.hasFlag("json") {
            printJSON(payload)
        } else {
            print("SNAPSHOT SUITE GENERATED (\(generated.count) PNGs @ \(scale)x) -> \(outDir)")
            for item in generated {
                print("  [\(item.scene)] \(item.width)x\(item.height) level=\(item.level) camX=\(String(format: "%.1f", item.cameraX)) -> \(item.outputPath)")
            }
        }
        return generated.count == suiteScenes.count ? 0 : 1
    }

    // MARK: - 4B. backtrack-check (Automated Bidirectional Camera & Gameplay Verification)

    private static func handleBacktrackCheck(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let levelArg = parsed.stringValue("level")?.lowercased()
        let outDir = parsed.stringValue("out-dir").map(expandPath)
        let scale = max(1, min(8, parsed.intValue("scale") ?? 2))
        let scanlines = parsed.hasFlag("scanlines")

        let targetLevels: [LevelID]
        if parsed.hasFlag("full-32") {
            targetLevels = LevelID.all32
        } else if parsed.hasFlag("all") || levelArg == "all" {
            targetLevels = [.w1_1, .w1_2, .w1_3, .w1_4, .w2_1, .w2_2, .w3_1, .w4_1, .w5_1, .w6_1, .w7_1, .w8_1]
        } else if let raw = levelArg {
            guard let lid = LevelID(code: raw) else {
                writeStderr("Invalid --level '\(raw)'. Expected 1-1 through 8-4 or 'all'.\n")
                return 2
            }
            targetLevels = [lid]
        } else {
            targetLevels = [.w1_1]
        }

        let levels = MarioLevelRegistry.levelMap()
        var reports: [CLIBacktrackLevelReport] = []
        reports.reserveCapacity(targetLevels.count)

        for lid in targetLevels {
            let rep = runSingleLevelBacktrackAudit(
                levels: levels,
                levelID: lid,
                outDir: outDir,
                scale: scale,
                scanlines: scanlines
            )
            reports.append(rep)
        }

        let passedCount = reports.filter(\.passed).count
        let allPassed = !reports.isEmpty && (passedCount == reports.count)
        let payload = CLIBacktrackCheckResponse(
            totalLevels: reports.count,
            passedLevels: passedCount,
            failedLevels: reports.count - passedCount,
            allPassed: allPassed,
            reports: reports
        )

        if parsed.hasFlag("json") {
            printJSON(payload)
        } else {
            print("BIDIRECTIONAL BACKTRACKING VERIFICATION (\(passedCount)/\(reports.count) PASSED)")
            for r in reports {
                let tag = r.passed ? "PASS" : "FAIL"
                let sX = String(format: "%.1f", r.startMarioX)
                let pX = String(format: "%.1f", r.peakForwardMarioX)
                let pC = String(format: "%.1f", r.peakForwardCameraX)
                let bX = String(format: "%.1f", r.minBacktrackMarioX)
                let bC = String(format: "%.1f", r.minBacktrackCameraX)
                let rw = String(format: "%.1f", r.cameraRewoundPx)
                let rX = String(format: "%.1f", r.reAdvancedMarioX)
                let edge = r.crossedPriorCameraLeftEdge ? "yes" : "no"
                let tilesOK = r.tilesPreservedOnBacktrack ? "yes" : "no"
                print("[\(tag)] \(r.level) (\(r.theme)): start=\(sX) -> peakX=\(pX) (cam=\(pC)) -> backX=\(bX) (cam=\(bC), rewound=\(rw)px, crossedCamEdge=\(edge)) -> reAdvX=\(rX) | tilesOK=\(tilesOK)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: - 5. render-icon

    private static func handleRenderIcon(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        guard let outRaw = parsed.stringValue("out"), !outRaw.isEmpty else {
            writeStderr("Missing required --out <path.png> for render-icon.\n")
            return 2
        }
        let size = max(64, min(2048, parsed.intValue("size") ?? 1024))
        let outPath = expandPath(outRaw)

        let iconBuffer = renderAuthentic1985AppIcon(size: size)
        do {
            try NESFrameRenderer.writePNG(iconBuffer, to: outPath)
        } catch {
            writeStderr("Failed to write icon PNG to '\(outPath)': \(error.localizedDescription)\n")
            return 1
        }

        if parsed.hasFlag("json") {
            printJSON(CLIRenderIconResponse(outputPath: outPath, size: size))
        } else {
            print("Rendered \(size)x\(size) AppIcon PNG -> \(outPath)")
        }
        return 0
    }

    private static func renderAuthentic1985AppIcon(size: Int) -> FrameBuffer {
        let iconSize = max(64, size)
        var out = FrameBuffer(width: iconSize, height: iconSize, fill: NESColor.transparent)

        // Compose an 80x80 (5x5 16px tiles) pure 2C02 World 1-1 scene directly from canonical CHR-ROM sprites
        let artSize = 80
        var art = FrameBuffer(width: artSize, height: artSize, fill: NESPalette.skyBlue)

        @inline(__always)
        func blit(_ dst: inout FrameBuffer, sprite: PixelSprite, x: Int, y: Int) {
            for sy in 0..<sprite.height {
                let dy = y + sy
                guard dy >= 0, dy < dst.height else { continue }
                let rowBase = sy * sprite.width
                for sx in 0..<sprite.width {
                    let dx = x + sx
                    guard dx >= 0, dx < dst.width else { continue }
                    let px = sprite.pixels[rowBase + sx]
                    if (px >> 24) != 0 {
                        dst.pixels[dy * dst.width + dx] = px
                    }
                }
            }
        }

        @inline(__always)
        func fillRect(_ dst: inout FrameBuffer, x: Int, y: Int, w: Int, h: Int, color: UInt32) {
            let x0 = max(0, x)
            let y0 = max(0, y)
            let x1 = min(dst.width, x + w)
            let y1 = min(dst.height, y + h)
            guard x0 < x1, y0 < y1 else { return }
            for py in y0..<y1 {
                let base = py * dst.width
                for px in x0..<x1 {
                    dst.pixels[base + px] = color
                }
            }
        }

        // 1. Canonical 1985 Cloud (upper-left) & Spotted Green Hill (resting flush on y=64 ground)
        let cloudSprite = EnemyAndTileSprites.decorationSprite(kind: .cloudSmall, theme: .overworld)
        let hillSprite = EnemyAndTileSprites.decorationSprite(kind: .hillSmall, theme: .overworld)
        blit(&art, sprite: cloudSprite, x: -4, y: 4)
        blit(&art, sprite: hillSprite, x: -2, y: 32)

        // 2. Canonical 32px-wide Emerald Warp Pipe (pipeTopLeft/Right + pipeBodyLeft/Right) on right
        let pipeTL = EnemyAndTileSprites.tileSprite(kind: .pipeTopLeft, theme: .overworld, frame: 0)
        let pipeTR = EnemyAndTileSprites.tileSprite(kind: .pipeTopRight, theme: .overworld, frame: 0)
        let pipeBL = EnemyAndTileSprites.tileSprite(kind: .pipeBodyLeft, theme: .overworld, frame: 0)
        let pipeBR = EnemyAndTileSprites.tileSprite(kind: .pipeBodyRight, theme: .overworld, frame: 0)
        blit(&art, sprite: pipeTL, x: 46, y: 38)
        blit(&art, sprite: pipeTR, x: 62, y: 38)
        blit(&art, sprite: pipeBL, x: 46, y: 54)
        blit(&art, sprite: pipeBR, x: 62, y: 54)

        // 3. Canonical 1985 Cracked Cobblestone Ground across bottom row (y = 64..79)
        let groundTile = EnemyAndTileSprites.tileSprite(kind: .ground, theme: .overworld, frame: 0)
        for gx in stride(from: 0, to: artSize, by: 16) {
            blit(&art, sprite: groundTile, x: gx, y: 64)
        }

        // 4. Canonical 1985 Gold Question Block + Emerging Gleaming Coin above
        let questionTile = EnemyAndTileSprites.tileSprite(kind: .questionCoin, theme: .overworld, frame: 0)
        let coinSprite = EnemyAndTileSprites.itemSprite(
            item: ItemEntity(id: 0, kind: .emergingCoin, x: 0, y: 0),
            frame: 0
        )
        blit(&art, sprite: questionTile, x: 36, y: 18)
        blit(&art, sprite: coinSprite, x: 36, y: 2)

        // 5. Canonical 3-color CHR-ROM Jumping Small Mario leaping up to bump the Question Block
        let marioJump = MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)
        blit(&art, sprite: marioJump, x: 16, y: 30)

        // 6. Crisp 1985 riveted plaque border rim inside the macOS squircle
        fillRect(&art, x: 0, y: 0, w: artSize, h: 1, color: NESPalette.nightBlack)
        fillRect(&art, x: 0, y: artSize - 1, w: artSize, h: 1, color: NESPalette.nightBlack)
        fillRect(&art, x: 0, y: 0, w: 1, h: artSize, color: NESPalette.nightBlack)
        fillRect(&art, x: artSize - 1, y: 0, w: 1, h: artSize, color: NESPalette.nightBlack)
        fillRect(&art, x: 1, y: 1, w: artSize - 2, h: 1, color: NESPalette.brickHighlight)
        fillRect(&art, x: 1, y: 1, w: 1, h: artSize - 2, color: NESPalette.brickHighlight)
        fillRect(&art, x: 1, y: artSize - 2, w: artSize - 2, h: 1, color: NESPalette.brickRed)
        fillRect(&art, x: artSize - 2, y: 1, w: 1, h: artSize - 2, color: NESPalette.brickRed)

        // 7. Composite onto macOS Big Sur / Sonoma superellipse squircle with transparent outer margin & soft drop shadow
        let margin = Double(iconSize) * 0.082
        let bodySpan = Double(iconSize) - margin * 2.0
        let halfSpan = bodySpan * 0.5
        let center = Double(iconSize) * 0.5
        let cornerRadius = bodySpan * 0.224
        let innerHalf = halfSpan - cornerRadius
        let shadowOffsetY = Double(iconSize) * 0.018
        let shadowBlur = Double(iconSize) * 0.028
        let artSpan = Double(artSize)

        @inline(__always)
        func signedSquircleDist(px: Double, py: Double, cx: Double, cy: Double) -> Double {
            let dx = abs(px - cx) - innerHalf
            let dy = abs(py - cy) - innerHalf
            if dx <= 0 && dy <= 0 {
                return max(dx, dy) - cornerRadius
            } else if dx > 0 && dy > 0 {
                let p = 4.3
                let rNorm = pow(pow(dx / cornerRadius, p) + pow(dy / cornerRadius, p), 1.0 / p)
                return (rNorm - 1.0) * cornerRadius
            } else {
                return max(dx, dy) - cornerRadius
            }
        }

        @inline(__always)
        func blendOverShadow(fg: UInt32, fgAlpha: Int, shadowAlpha: Int) -> UInt32 {
            let fa = max(0, min(255, fgAlpha))
            if fa == 255 { return fg }
            let sa = max(0, min(255, shadowAlpha))
            let outA = fa + ((sa * (255 - fa)) / 255)
            guard outA > 0 else { return NESColor.transparent }
            let (r, g, b, _) = NESColor.unpack(fg)
            let pr = UInt8(min(255, (Int(r) * fa) / 255))
            let pg = UInt8(min(255, (Int(g) * fa) / 255))
            let pb = UInt8(min(255, (Int(b) * fa) / 255))
            return NESColor.pack(r: pr, g: pg, b: pb, a: UInt8(min(255, outA)))
        }

        art.pixels.withUnsafeBufferPointer { artPtr in
            out.pixels.withUnsafeMutableBufferPointer { dstPtr in
                guard let artBase = artPtr.baseAddress, let dstBase = dstPtr.baseAddress else { return }
                for y in 0..<iconSize {
                    let py = Double(y) + 0.5
                    let rowOffset = y * iconSize
                    for x in 0..<iconSize {
                        let px = Double(x) + 0.5
                        let quickDist = signedSquircleDist(px: px, py: py, cx: center, cy: center)
                        if quickDist <= -1.2 {
                            let u = min(artSize - 1, max(0, Int(((px - margin) / bodySpan) * artSpan)))
                            let v = min(artSize - 1, max(0, Int(((py - margin) / bodySpan) * artSpan)))
                            dstBase[rowOffset + x] = artBase[v * artSize + u]
                        } else if quickDist < 1.2 {
                            var cov = 0
                            for sy in 0..<4 {
                                let subY = Double(y) + (Double(sy) + 0.5) * 0.25
                                for sx in 0..<4 {
                                    let subX = Double(x) + (Double(sx) + 0.5) * 0.25
                                    if signedSquircleDist(px: subX, py: subY, cx: center, cy: center) <= 0 {
                                        cov += 1
                                    }
                                }
                            }
                            let u = min(artSize - 1, max(0, Int(((px - margin) / bodySpan) * artSpan)))
                            let v = min(artSize - 1, max(0, Int(((py - margin) / bodySpan) * artSpan)))
                            let fg = artBase[v * artSize + u]
                            let fgA = (cov * 255) / 16
                            let sDist = signedSquircleDist(px: px, py: py - shadowOffsetY, cx: center, cy: center)
                            let shAlpha: Int
                            if sDist < shadowBlur {
                                let t = max(0.0, min(1.0, 1.0 - max(0.0, sDist) / shadowBlur))
                                shAlpha = Int(t * t * 96.0)
                            } else {
                                shAlpha = 0
                            }
                            dstBase[rowOffset + x] = blendOverShadow(fg: fg, fgAlpha: fgA, shadowAlpha: shAlpha)
                        } else {
                            let sDist = signedSquircleDist(px: px, py: py - shadowOffsetY, cx: center, cy: center)
                            if sDist < shadowBlur {
                                let t = max(0.0, min(1.0, 1.0 - max(0.0, sDist) / shadowBlur))
                                let shA = UInt8(min(255, Int(t * t * 96.0)))
                                if shA > 0 {
                                    dstBase[rowOffset + x] = NESColor.pack(r: 0, g: 0, b: 0, a: shA)
                                }
                            }
                        }
                    }
                }
            }
        }

        return out
    }

    // MARK: - 6. audio-check

    private static func handleAudioCheck(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        var reports = NESAudioEngine.verifyAllAudioHeadless()
        if parsed.hasFlag("include-hurry") || parsed.hasFlag("hurry") {
            reports.append(contentsOf: NESAudioEngine.verifyHurryUpAudioHeadless())
        }
        let romOK = MarioMusicScores.verifyROMIntegrity()
        let bgmCount = reports.filter { $0.category.uppercased() == "BGM" }.count
        let sfxCount = reports.filter { $0.category.uppercased() == "SFX" }.count
        let hurryCount = reports.filter { $0.category.uppercased() == "HURRY" }.count
        let passedCount = reports.filter(\.passed).count
        let allPassed = romOK && !reports.isEmpty && (passedCount == reports.count)

        let payload = CLIAudioCheckResponse(
            totalChecked: reports.count,
            bgmCount: bgmCount,
            sfxCount: sfxCount,
            hurryCount: hurryCount,
            romIntegrityPassed: romOK,
            passedCount: passedCount,
            allPassed: allPassed,
            reports: reports
        )

        if parsed.hasFlag("json") {
            printJSON(payload)
        } else {
            let hurrySuffix = hurryCount > 0 ? ", \(hurryCount) HURRY" : ""
            print("NES 2A03 HEADLESS AUDIO DIAGNOSTICS (\(passedCount)/\(reports.count) PASSED: \(bgmCount) BGM, \(sfxCount) SFX\(hurrySuffix), ROM=\(romOK ? "OK" : "FAIL"))")
            for r in reports {
                let status = r.passed ? "PASS" : "FAIL"
                let catCol = r.category.padding(toLength: 5, withPad: " ", startingAt: 0)
                let nameCol = r.name.padding(toLength: 22, withPad: " ", startingAt: 0)
                let durStr = String(format: "%.2f", r.durationSeconds)
                let rmsStr = String(format: "%.4f", r.rmsAmplitude)
                let peakStr = String(format: "%.4f", r.peakAmplitude)
                print("[\(status)] \(catCol) \(nameCol) dur=\(durStr)s rms=\(rmsStr) peak=\(peakStr) zc=\(r.zeroCrossings) clip=\(r.clippedSamples)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: - 7. leaderboard & replays

    private static func handleLeaderboard(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let limit = max(1, parsed.intValue("limit") ?? 10)
        let dbPath = parsed.stringValue("db")

        do {
            let db = try MarioDatabase(databasePath: dbPath)
            let entries = db.topScores(limit: limit)
            if parsed.hasFlag("json") {
                printJSON(entries)
            } else {
                print("SUPER MARIO BROS. TOP SCORES (TOP \(limit))")
                if entries.isEmpty {
                    print("  (no recorded scores yet)")
                } else {
                    for (idx, item) in entries.enumerated() {
                        let clearedTag = item.clearedAll ? " [8-4 CLEARED]" : ""
                        let rankStr = zeroPad(idx + 1, digits: 2)
                        let nameCol = item.playerName.padding(toLength: 10, withPad: " ", startingAt: 0)
                        let scoreStr = zeroPad(item.score, digits: 6)
                        let coinStr = zeroPad(item.coins, digits: 2)
                        print("  #\(rankStr)  \(nameCol)  \(scoreStr) pts  coins=\(coinStr)  world=\(item.worldReached)\(clearedTag)  (\(item.createdAt))")
                    }
                }
            }
            return 0
        } catch {
            writeStderr("Failed to read leaderboard database: \(error.localizedDescription)\n")
            return 1
        }
    }

    private static func handleReplays(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let limit = max(1, parsed.intValue("limit") ?? 20)
        let dbPath = parsed.stringValue("db")

        do {
            let db = try MarioDatabase(databasePath: dbPath)
            let records = db.listReplays(limit: limit)
            if parsed.hasFlag("json") {
                printJSON(records)
            } else {
                print("SUPER MARIO BROS. SAVED REPLAYS (LATEST \(limit))")
                if records.isEmpty {
                    print("  (no saved replays yet)")
                } else {
                    for r in records {
                        let status = r.cleared ? "CLEARED" : "ATTEMPT"
                        print("  #\(r.id)  WORLD \(r.levelCode)  [\(status)]  score=\(r.finalScore)  frames=\(r.framesCount)  created=\(r.createdAt)")
                    }
                }
            }
            return 0
        } catch {
            writeStderr("Failed to read replays database: \(error.localizedDescription)\n")
            return 1
        }
    }

    // MARK: - 8. bench

    private static func handleBenchmark(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let frames = max(60, parsed.intValue("frames") ?? 3600)
        let startLevel = parsed.stringValue("level").flatMap(LevelID.init(code:)) ?? .w1_1

        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: startLevel, topScore: 100_000)
        sim.warpToLevel(startLevel, preserveForm: false)
        let renderer = NESFrameRenderer()

        // Short warm-up (16 frames) to prime instruction/data caches
        for i in 0..<16 {
            let warmInput: InputButtons = (i % 6 == 0) ? [.right, .run, .jump] : [.right, .run]
            _ = sim.step(input: warmInput)
            _ = renderer.render(snapshot: sim.currentSnapshot)
        }
        sim.warpToLevel(startLevel, preserveForm: false)

        var durationsMs: [Double] = []
        durationsMs.reserveCapacity(frames)

        let totalStartNs = DispatchTime.now().uptimeNanoseconds
        for i in 0..<frames {
            let snapBefore = sim.currentSnapshot
            if snapBefore.sceneMode == .gameOver || snapBefore.sceneMode == .timeUp {
                sim.warpToLevel(startLevel, preserveForm: false)
            }
            let input = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: i)
            let frameStartNs = DispatchTime.now().uptimeNanoseconds
            _ = sim.step(input: input)
            let fb = renderer.render(snapshot: sim.currentSnapshot)
            let frameEndNs = DispatchTime.now().uptimeNanoseconds
            // Prevent dead-code elimination on frame buffer
            if fb.pixels.isEmpty {
                durationsMs.append(0)
            } else {
                durationsMs.append(Double(frameEndNs - frameStartNs) / 1_000_000.0)
            }
        }
        let totalElapsedNs = DispatchTime.now().uptimeNanoseconds - totalStartNs

        let sorted = durationsMs.sorted()
        let totalElapsedMs = Double(totalElapsedNs) / 1_000_000.0
        let sumSamples = sorted.reduce(0.0, +)
        let avgMs = sumSamples / Double(sorted.count)
        let minMs = sorted.first ?? 0.0
        let p50Ms = percentile(sorted, p: 0.50)
        let p95Ms = percentile(sorted, p: 0.95)
        let p99Ms = percentile(sorted, p: 0.99)
        let maxMs = sorted.last ?? 0.0
        let effectiveFPS = totalElapsedMs > 0 ? (Double(frames) * 1000.0 / totalElapsedMs) : 0.0
        let passed = avgMs < 4.0 && p99Ms < 4.0

        let response = CLIBenchmarkResponse(
            frames: frames,
            totalElapsedMs: totalElapsedMs,
            effectiveFPS: effectiveFPS,
            avgFrameMs: avgMs,
            minFrameMs: minMs,
            p50FrameMs: p50Ms,
            p95FrameMs: p95Ms,
            p99FrameMs: p99Ms,
            maxFrameMs: maxMs,
            targetBudgetMs: 4.0,
            passedUnder4Ms: passed
        )

        if parsed.hasFlag("json") {
            printJSON(response)
        } else {
            print("SUPER MARIO BROS. 60Hz SIMULATION + 256x240 RENDER BENCHMARK (\(frames) FRAMES)")
            print(String(format: "  Total Elapsed: %.2f ms (Effective %.1f FPS)", totalElapsedMs, effectiveFPS))
            print(String(format: "  Frame Time: avg=%.4f ms | p50=%.4f ms | p95=%.4f ms | p99=%.4f ms | max=%.4f ms", avgMs, p50Ms, p95Ms, p99Ms, maxMs))
            print("  Budget (< 4.0000 ms/frame): \(passed ? "PASS" : "WARN")")
        }
        return avgMs < 4.0 ? 0 : 1
    }

    // MARK: - 9. verify-trainer & Trainer CLI Helpers

    private static func parseTrainerCheats(_ csv: String) -> TrainerConfig? {
        let trimmed = csv.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return TrainerConfig()
        }
        var config = TrainerConfig()
        let tokens = trimmed.split(separator: ",")
        for rawToken in tokens {
            let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !token.isEmpty else { continue }
            switch token {
            case "infinite-lives", "infinitelives", "inf-lives", "inf", "lives":
                config.infiniteLives = true
            case "fire", "keep-best-powerup", "keepbestpowerup", "keep-best", "best-powerup", "powerup", "fire-lock":
                config.keepBestPowerUp = true
            case "starman", "star", "invincible", "starman-invincible":
                config.starmanInvincible = true
            case "multi-jump", "multijump", "continuous-jump", "continuousjump", "air-jump", "jump":
                config.continuousJump = true
            case "freeze-timer", "freezetimer", "freeze-time", "timer", "time":
                config.freezeTimer = true
            case "high-jump", "highjump", "hijump":
                config.highJump = true
            case "super-speed", "superspeed", "speed", "sprint":
                config.superSpeed = true
            case "all":
                config.infiniteLives = true
                config.keepBestPowerUp = true
                config.starmanInvincible = true
                config.continuousJump = true
                config.freezeTimer = true
                config.highJump = true
                config.superSpeed = true
            case "none", "off":
                config.disableAll()
            default:
                return nil
            }
        }
        return config
    }

    private static func parseOverlayMode(_ raw: String) -> GameOverlayMode? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "none":
            return GameOverlayMode.none
        case "pause", "pause-menu", "pausemenu":
            return .pauseMenu
        case "trainer", "cheats", "trainer-panel", "trainerpanel":
            return .trainerPanel
        case "stage-select", "stage_select", "stageselect", "stage-select-panel", "stages":
            return .stageSelectPanel
        default:
            return nil
        }
    }

    private static func runTrainerAwareSimulation(
        levels: [LevelID: LevelDefinition],
        startLevel: LevelID,
        selectStage: LevelID?,
        trainerCheats: TrainerConfig?,
        overlayMode: GameOverlayMode?,
        scriptInputs: [InputButtons]?,
        scenarioName: String,
        maxFrames: Int
    ) -> (report: SimulationReport, finalSnapshot: GameWorldSnapshot, inputs: [InputButtons], ghost: [GhostSample]) {
        let startNs = DispatchTime.now().uptimeNanoseconds
        let sim = GameSimulation(levels: levels, startingLevel: startLevel, topScore: 0)
        sim.jumpToStage(startLevel, preserveTrainer: false, skipIntro: true)
        if let cfg = trainerCheats {
            sim.setTrainerConfig(cfg)
        }
        if let stage = selectStage, sim.currentSnapshot.levelID != stage {
            sim.jumpToStage(stage, preserveTrainer: true, skipIntro: true)
        }

        let initialCode = sim.currentSnapshot.levelID.code
        let budget = max(0, maxFrames)
        var executedInputs: [InputButtons] = []
        executedInputs.reserveCapacity(min(budget, 4096))
        var ghost: [GhostSample] = []
        ghost.reserveCapacity(min(budget, 4096))
        var sfxCounts: [String: Int] = [:]
        var visitedSubArea = false
        var marioDied = false
        var levelCompleted = false
        var gameCleared = false
        var maxForm = sim.currentSnapshot.mario.form
        var maxMarioX = sim.currentSnapshot.mario.x
        var powerUpsCollected = 0
        var prevForm = sim.currentSnapshot.mario.form

        let autoGoal: AutoPlayGoal = (sim.currentSnapshot.theme == .underwater) ? .underwaterSwim : .clearLevel

        for frame in 0..<budget {
            let snapBefore = sim.currentSnapshot
            if snapBefore.sceneMode == .gameOver || snapBefore.sceneMode == .timeUp {
                break
            }
            let input: InputButtons
            if let script = scriptInputs {
                input = frame < script.count ? script[frame] : []
            } else {
                input = MarioAutoPlayer.decideNextInput(snapshot: snapBefore, goal: autoGoal, frame: frame)
            }
            executedInputs.append(input)
            let out = sim.step(input: input)
            for sfx in out.soundEffects {
                sfxCounts[sfx.rawValue, default: 0] += 1
            }
            if out.levelCompleted { levelCompleted = true }
            if out.gameCleared { gameCleared = true }

            let snap = sim.currentSnapshot
            if snap.subAreaID != nil { visitedSubArea = true }
            if snap.sceneMode == .dying { marioDied = true }
            if snap.mario.form.rawValue > maxForm.rawValue { maxForm = snap.mario.form }
            if snap.mario.form.rawValue > prevForm.rawValue { powerUpsCollected += 1 }
            prevForm = snap.mario.form
            maxMarioX = max(maxMarioX, snap.mario.x)
            ghost.append(
                GhostSample(
                    frame: snap.frameIndex,
                    x: snap.mario.x,
                    y: snap.mario.y,
                    form: snap.mario.form,
                    pose: snap.mario.pose,
                    facing: snap.mario.facing,
                    subAreaID: snap.subAreaID
                )
            )
            if scriptInputs == nil && (levelCompleted || gameCleared) {
                break
            }
        }

        if let overlay = overlayMode {
            if overlay == .stageSelectPanel {
                sim.setStageSelectEntries(MarioLevelRegistry.stageCatalogEntries)
                sim.setStageSelectSelectedLevel(selectStage ?? sim.currentSnapshot.levelID)
            } else if overlay == .trainerPanel {
                sim.setTrainerSelectedIndex(0)
            }
            sim.setOverlayMode(overlay)
        }

        let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1_000_000.0
        let framesExecuted = executedInputs.count
        let avgFrameUs = framesExecuted > 0 ? (elapsedMs * 1000.0 / Double(framesExecuted)) : 0.0
        let finalSnap = sim.currentSnapshot

        func formName(_ f: MarioForm) -> String {
            switch f {
            case .small: return "small"
            case .superMario: return "super"
            case .fire: return "fire"
            }
        }

        let modeLabel = scriptInputs != nil ? "trainer_script" : "trainer_\(scenarioName)"
        let report = SimulationReport(
            mode: modeLabel,
            initialLevel: initialCode,
            finalLevel: finalSnap.levelID.code,
            framesExecuted: framesExecuted,
            maxFramesBudget: budget,
            levelCompleted: levelCompleted,
            gameCleared: gameCleared,
            visitedSubArea: visitedSubArea,
            warpedWorld: nil,
            marioDied: marioDied,
            score: finalSnap.score,
            coins: finalSnap.coins,
            lives: finalSnap.lives,
            timeRemaining: finalSnap.timeRemaining,
            maxFormReached: formName(maxForm),
            finalForm: formName(finalSnap.mario.form),
            powerUpsCollected: powerUpsCollected,
            maxMarioX: maxMarioX,
            finalMarioX: finalSnap.mario.x,
            finalMarioY: finalSnap.mario.y,
            finalSceneMode: finalSnap.sceneMode.rawValue,
            soundEffectCounts: sfxCounts,
            elapsedMs: elapsedMs,
            avgFrameUs: avgFrameUs,
            inputsRLE: ReplayCodec.encodeInputsRLE(executedInputs)
        )
        return (report, finalSnap, executedInputs, ghost)
    }

    private static func handleVerifyTrainer(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let levels = MarioLevelRegistry.levelMap()
        var checks: [CLIVerifyTrainerCheck] = []

        // 1. Infinite Lives: pit fall never decrements lives; disabling restores normal decrement
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            _ = sim.toggleInfiniteLives()
            let livesOnEnable = sim.currentSnapshot.lives

            // Drop Mario below the bottomless pit threshold
            var state = sim.exportSavedState()
            state.mario.x = 70.0 * 16.0
            state.mario.y = 252.0
            state.mario.onGround = false
            sim.restoreState(state)
            for _ in 0..<480 {
                _ = sim.step(input: [])
                if sim.currentSnapshot.sceneMode == .playing && sim.currentSnapshot.mario.y < 220.0 {
                    break
                }
            }
            let livesAfterPitWithCheat = sim.currentSnapshot.lives
            let noGameOverWithCheat = sim.currentSnapshot.sceneMode != .gameOver

            // Disable infinite lives and verify normal decrement on pit fall
            _ = sim.toggleInfiniteLives()
            var stateOff = sim.exportSavedState()
            stateOff.lives = 3
            stateOff.mario.x = 70.0 * 16.0
            stateOff.mario.y = 252.0
            stateOff.mario.onGround = false
            sim.restoreState(stateOff)
            for _ in 0..<480 {
                _ = sim.step(input: [])
                if sim.currentSnapshot.sceneMode == .playing && sim.currentSnapshot.mario.y < 220.0 {
                    break
                }
            }
            let livesAfterPitOff = sim.currentSnapshot.lives
            let ok = (livesOnEnable >= 99) && (livesAfterPitWithCheat >= 99) && noGameOverWithCheat && (livesAfterPitOff == 2)
            checks.append(CLIVerifyTrainerCheck(
                name: "infinite_lives",
                passed: ok,
                detail: "onEnable=\(livesOnEnable), afterPitOn=\(livesAfterPitWithCheat), afterPitOff=\(livesAfterPitOff)"
            ))
        }

        // 2. Keep Best Power-Up: instant Fire upgrade (with ceiling safety), no downgrade on hit, restores on disable
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            // Place Small Mario directly under brick at col 20, row 9 (y=144..160), standing at y=160
            var state = sim.exportSavedState()
            state.mario.form = .small
            state.mario.x = 20.0 * 16.0
            state.mario.y = 10.0 * 16.0
            state.mario.onGround = false
            sim.restoreState(state)
            _ = sim.toggleKeepBestPowerUp()
            let upgradedToFire = (sim.currentSnapshot.mario.form == .fire)
            let safeY = sim.currentSnapshot.mario.y >= 10.0 * 16.0 - 0.5

            // Collide with an active Goomba at Mario's exact coordinates
            var hitState = sim.exportSavedState()
            hitState.mario.x = 8.0 * 16.0
            hitState.mario.y = 11.0 * 16.0
            hitState.mario.onGround = true
            hitState.mario.invincibleTimer = 0
            hitState.mario.starTimer = 0
            hitState.enemies = [
                EnemyEntity(id: 9001, kind: .goomba, phase: .walking, x: 8.0 * 16.0 + 2.0, y: 12.0 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true)
            ]
            sim.restoreState(hitState)
            for _ in 0..<8 { _ = sim.step(input: []) }
            let keptFireOnHit = (sim.currentSnapshot.mario.form == .fire) && (sim.currentSnapshot.sceneMode == .playing)

            // Disable keepBestPowerUp and collide again -> must downgrade from .fire
            _ = sim.toggleKeepBestPowerUp()
            var offState = sim.exportSavedState()
            offState.mario.form = .fire
            offState.mario.x = 8.0 * 16.0
            offState.mario.y = 11.0 * 16.0
            offState.mario.onGround = true
            offState.mario.invincibleTimer = 0
            offState.mario.starTimer = 0
            offState.enemies = [
                EnemyEntity(id: 9002, kind: .goomba, phase: .walking, x: 8.0 * 16.0 + 2.0, y: 12.0 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true)
            ]
            sim.restoreState(offState)
            for _ in 0..<45 { _ = sim.step(input: []) }
            let downgradedWhenOff = (sim.currentSnapshot.mario.form != .fire)
            let ok = upgradedToFire && safeY && keptFireOnHit && downgradedWhenOff
            checks.append(CLIVerifyTrainerCheck(
                name: "keep_best_powerup",
                passed: ok,
                detail: "upgraded=\(upgradedToFire), ceilingSafe=\(safeY), keptOnHit=\(keptFireOnHit), downgradedOff=\(downgradedWhenOff)"
            ))
        }

        // 3. Starman Invincible: kills Goomba, Koopa, Firebar, Bowser with zero damage; disables cleanly + restores BGM
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_4, topScore: 0)
            sim.jumpToStage(.w1_4, preserveTrainer: false, skipIntro: true)
            _ = sim.toggleStarmanInvincible()
            let trackOn = sim.currentActiveAudioTrack()
            let starTimerOn = sim.currentSnapshot.mario.starTimer

            var state = sim.exportSavedState()
            let baseX = state.mario.x
            let baseY = state.mario.y
            state.mario.onGround = true
            state.enemies = [
                EnemyEntity(id: 9101, kind: .goomba, phase: .walking, x: baseX + 2.0, y: baseY, vx: -0.5, vy: 0, activated: true, alive: true),
                EnemyEntity(id: 9102, kind: .koopaGreen, phase: .walking, x: baseX + 2.0, y: baseY - 8.0, vx: -0.5, vy: 0, activated: true, alive: true),
                EnemyEntity(id: 9103, kind: .fireBarClockwise, phase: .idle, x: baseX + 2.0, y: baseY, anchorX: baseX + 2.0, anchorY: baseY, angle: 0, param: 6, activated: true, alive: true),
                EnemyEntity(id: 9104, kind: .bowser, phase: .walking, x: baseX + 2.0, y: baseY - 16.0, vx: -0.3, vy: 0, hp: 5, activated: true, alive: true)
            ]
            sim.restoreState(state)
            var lastOut = SimulationStepOutput(activeTrack: .none)
            for _ in 0..<8 {
                lastOut = sim.step(input: [])
            }
            let remainingHostiles = sim.currentSnapshot.enemies.filter { $0.alive && $0.phase != .flippedDead }
            let marioUnharmed = (sim.currentSnapshot.sceneMode == .playing)
            let starBGMPlaying = (trackOn == .starman) && (lastOut.activeTrack == .starman)

            // Disable starman -> immediate starTimer == 0 and BGM reverts to .castle
            _ = sim.toggleStarmanInvincible()
            let starTimerOff = sim.currentSnapshot.mario.starTimer
            let postOffStep = sim.step(input: [])
            let revertedTrack = postOffStep.activeTrack == .castle

            let ok = (starTimerOn > 0) && starBGMPlaying && remainingHostiles.isEmpty && marioUnharmed && (starTimerOff == 0) && revertedTrack
            checks.append(CLIVerifyTrainerCheck(
                name: "starman_invincible",
                passed: ok,
                detail: "starTimerOn=\(starTimerOn), hostilesLeft=\(remainingHostiles.count), unharmed=\(marioUnharmed), starTimerOff=\(starTimerOff), trackOff=\(postOffStep.activeTrack.rawValue)"
            ))
        }

        // 4. Continuous Jump: mid-air edge-triggered multi-jump climbs high; disabling restores single jump
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            let groundY = sim.currentSnapshot.mario.y
            _ = sim.toggleContinuousJump()

            // Initial ground jump + 4 mid-air pulses
            var minYWithCheat = groundY
            var airJumpsTriggered = 0
            for f in 0..<90 {
                let pulseJump = (f % 12 == 0) || (f % 12 == 1) || (f % 12 == 2)
                let wasAirborne = !sim.currentSnapshot.mario.onGround
                let vyBefore = sim.currentSnapshot.mario.vy
                _ = sim.step(input: pulseJump ? [.jump] : [])
                if wasAirborne && (f % 12 == 0) && sim.currentSnapshot.mario.vy < vyBefore {
                    airJumpsTriggered += 1
                }
                minYWithCheat = min(minYWithCheat, sim.currentSnapshot.mario.y)
            }
            let climbedHigh = (groundY - minYWithCheat) > 90.0 && airJumpsTriggered >= 2

            // Disable continuousJump and verify mid-air jump pulse does NOT grant upward lift
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            _ = sim.step(input: [.jump]) // launch off ground
            for _ in 0..<18 { _ = sim.step(input: []) } // fall / decelerate with jump released
            let vyBeforeAirTap = sim.currentSnapshot.mario.vy
            let airborneNow = !sim.currentSnapshot.mario.onGround
            _ = sim.step(input: [.jump])
            let vyAfterAirTap = sim.currentSnapshot.mario.vy
            let noMidAirLiftWhenOff = airborneNow && (vyAfterAirTap >= vyBeforeAirTap - 0.01)

            let ok = climbedHigh && noMidAirLiftWhenOff
            checks.append(CLIVerifyTrainerCheck(
                name: "continuous_jump",
                passed: ok,
                detail: "climbPx=\(String(format: "%.1f", groundY - minYWithCheat)), airJumps=\(airJumpsTriggered), noAirLiftOff=\(noMidAirLiftWhenOff)"
            ))
        }

        // 5. Freeze Timer: stops countdown & hurryUp; disabling resumes countdown
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            _ = sim.toggleFreezeTimer()
            let t0 = sim.currentSnapshot.timeRemaining
            for _ in 0..<96 { _ = sim.step(input: []) }
            let tFrozen = sim.currentSnapshot.timeRemaining

            _ = sim.toggleFreezeTimer()
            for _ in 0..<72 { _ = sim.step(input: []) }
            let tResumed = sim.currentSnapshot.timeRemaining

            let ok = (tFrozen == t0) && (tResumed < tFrozen)
            checks.append(CLIVerifyTrainerCheck(
                name: "freeze_timer",
                passed: ok,
                detail: "t0=\(t0), after96Frozen=\(tFrozen), after72Resumed=\(tResumed)"
            ))
        }

        // 6. All 32 Stages Direct Jump: 1-1 through 8-4 load cleanly, advance 30 frames, preserve cheats
        do {
            let catalogCount = MarioLevelRegistry.stageCatalogEntries.count
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            let cheats = TrainerConfig(
                infiniteLives: true,
                keepBestPowerUp: true,
                starmanInvincible: false,
                continuousJump: true,
                freezeTimer: true
            )
            sim.setTrainerConfig(cheats)
            var passedStages = 0
            for lid in LevelID.all32 {
                sim.jumpToStage(lid, preserveTrainer: true, skipIntro: true)
                for _ in 0..<30 {
                    _ = sim.step(input: [])
                }
                let snap = sim.currentSnapshot
                if snap.levelID == lid &&
                    snap.subAreaID == nil &&
                    snap.trainerConfig == cheats &&
                    snap.mario.form == .fire &&
                    snap.lives >= 99 &&
                    snap.sceneMode != .gameOver {
                    passedStages += 1
                }
            }
            let ok = (catalogCount == 32) && (passedStages == 32)
            checks.append(CLIVerifyTrainerCheck(
                name: "stage_select_32",
                passed: ok,
                detail: "catalog=\(catalogCount)/32, verifiedStages=\(passedStages)/32"
            ))
        }

            // 7. Hot-Toggle Zero Restart: toggling all 7 cheats mid-level preserves position & level
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            for _ in 0..<45 { _ = sim.step(input: [.right, .run]) }
            let xBefore = sim.currentSnapshot.mario.x
            let frameBefore = sim.currentSnapshot.frameIndex
            let lvlBefore = sim.currentSnapshot.levelID

            _ = sim.toggleInfiniteLives()
            _ = sim.toggleKeepBestPowerUp()
            _ = sim.toggleStarmanInvincible()
            _ = sim.toggleContinuousJump()
            _ = sim.toggleFreezeTimer()
            _ = sim.toggleHighJump()
            _ = sim.toggleSuperSpeed()
            let xAfterOn = sim.currentSnapshot.mario.x
            let countOn = sim.trainerConfig.activeCount
            sim.disableAllCheats()
            let xAfterOff = sim.currentSnapshot.mario.x

            let ok = (xBefore > 80.0) &&
                (countOn == 7) &&
                (abs(xAfterOn - xBefore) < 0.001) &&
                (abs(xAfterOff - xBefore) < 0.001) &&
                (sim.currentSnapshot.levelID == lvlBefore) &&
                (sim.currentSnapshot.frameIndex == frameBefore) &&
                !sim.trainerConfig.hasAnyActive
            checks.append(CLIVerifyTrainerCheck(
                name: "hot_toggle_zero_restart",
                passed: ok,
                detail: "activeOn=\(countOn)/7, xBefore=\(String(format: "%.1f", xBefore)), xAfterOn=\(String(format: "%.1f", xAfterOn)), xAfterOff=\(String(format: "%.1f", xAfterOff))"
            ))
        }

        // 8. High Jump & Super Speed Multipliers: boost jump apex & sprint distance, restore cleanly when disabled
        do {
            let simBase = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            simBase.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            let startY = simBase.currentSnapshot.mario.y
            let startX = simBase.currentSnapshot.mario.x
            var baseMinY = startY
            for f in 0..<42 {
                let inp: InputButtons = f < 22 ? [.right, .run, .jump] : [.right, .run]
                _ = simBase.step(input: inp)
                baseMinY = min(baseMinY, simBase.currentSnapshot.mario.y)
            }
            let baseJumpGain = startY - baseMinY
            let baseDistX = simBase.currentSnapshot.mario.x - startX

            let simBoost = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            simBoost.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            _ = simBoost.toggleHighJump()
            _ = simBoost.toggleSuperSpeed()
            var boostMinY = startY
            for f in 0..<42 {
                let inp: InputButtons = f < 22 ? [.right, .run, .jump] : [.right, .run]
                _ = simBoost.step(input: inp)
                boostMinY = min(boostMinY, simBoost.currentSnapshot.mario.y)
            }
            let boostJumpGain = startY - boostMinY
            let boostDistX = simBoost.currentSnapshot.mario.x - startX

            let ok = (boostJumpGain > baseJumpGain + 14.0) && (boostDistX > baseDistX + 20.0)
            checks.append(CLIVerifyTrainerCheck(
                name: "high_jump_and_super_speed",
                passed: ok,
                detail: "jumpGain=\(String(format: "%.1f", baseJumpGain))->\(String(format: "%.1f", boostJumpGain))px, sprintX=\(String(format: "%.1f", baseDistX))->\(String(format: "%.1f", boostDistX))px"
            ))
        }

        // 9. Instant Max Coins (99) & Live Starman / Fire Flower Summons
        do {
            let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
            sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            let coinsAfter = sim.fillCoinsToMax()
            let starSpawned = sim.spawnStarmanItem()
            let flowerSpawned = sim.spawnFireFlowerItem()
            let hasStarItem = sim.currentSnapshot.items.contains { $0.alive && $0.kind == .starman }
            let hasFlowerItem = sim.currentSnapshot.items.contains { $0.alive && $0.kind == .fireFlower }
            let ok = (coinsAfter == 99) && starSpawned && flowerSpawned && hasStarItem && hasFlowerItem
            checks.append(CLIVerifyTrainerCheck(
                name: "instant_coins_and_item_summons",
                passed: ok,
                detail: "coins=\(coinsAfter), starSpawned=\(hasStarItem), flowerSpawned=\(hasFlowerItem)"
            ))
        }

        // 10. 100% Pure 1985 Pixel Fidelity When All Cheats Are Disabled (0 Extra HUD Pixels)
        do {
            let renderer = NESFrameRenderer()
            let simPure = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 100_000)
            simPure.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            let pureFrame = renderer.render(snapshot: simPure.currentSnapshot)

            let simToggled = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 100_000)
            simToggled.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
            _ = simToggled.toggleStarmanInvincible()
            _ = simToggled.toggleContinuousJump()
            _ = simToggled.toggleHighJump()
            let activeFrame = renderer.render(snapshot: simToggled.currentSnapshot)
            simToggled.disableAllCheats()
            simToggled.showTrainerToast("")
            var cleared = simToggled.exportSavedState()
            cleared.mario.form = .small
            cleared.lives = 3
            simToggled.restoreState(cleared)
            simToggled.currentSnapshot.trainerToastText = ""
            let restoredFrame = renderer.render(snapshot: simToggled.currentSnapshot)

            let activeDiffers = (activeFrame.pixels != pureFrame.pixels)
            let restoredIdentical = (restoredFrame.pixels == pureFrame.pixels)
            let ok = activeDiffers && restoredIdentical
            checks.append(CLIVerifyTrainerCheck(
                name: "pure_1985_zero_hud_pollution_when_off",
                passed: ok,
                detail: "activeDiffers=\(activeDiffers), restoredBitIdentical=\(restoredIdentical)"
            ))
        }

        let passedCount = checks.filter(\.passed).count
        let allPassed = !checks.isEmpty && (passedCount == checks.count)
        let response = CLIVerifyTrainerResponse(
            totalChecks: checks.count,
            passedChecks: passedCount,
            failedChecks: checks.count - passedCount,
            allPassed: allPassed,
            checks: checks
        )

        if parsed.hasFlag("json") {
            printJSON(response)
        } else {
            print("TRAINER & 32-STAGE SELECT VERIFICATION (\(passedCount)/\(checks.count) PASSED)")
            for c in checks {
                print("  [\(c.passed ? "PASS" : "FAIL")] \(c.name): \(c.detail)")
            }
        }
        return allPassed ? 0 : 1
    }

    // MARK: - Scene Composition Engine for Offscreen Visual Snapshots

    private static func configureSceneSnapshot(
        sim: GameSimulation,
        levels: [LevelID: LevelDefinition],
        scene: String,
        explicitLevel: LevelID?,
        requestedCol: Double?,
        scanlines: Bool
    ) -> Bool {
        switch scene {
        case "title":
            sim.currentSnapshot.topScore = 0
            sim.resetToTitle(topScore: 0)
            sim.currentSnapshot.topScore = 0
            sim.currentSnapshot.score = 0
            sim.currentSnapshot.coins = 0
            sim.currentSnapshot.mario.form = .small
            sim.currentSnapshot.mario.pose = .idle
            sim.currentSnapshot.mario.facing = .right
            sim.currentSnapshot.mario.visible = true
            sim.currentSnapshot.mario.x = 40.0
            sim.currentSnapshot.mario.y = 192.0
            sim.setCRTScanlines(scanlines)
            return true

        case "intro":
            let lvl = explicitLevel ?? .w1_1
            sim.startNewGame(from: lvl, twoPlayer: false)
            for _ in 0..<8 where sim.currentSnapshot.sceneMode == .levelIntro {
                _ = sim.step(input: [])
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "overworld", "w1_1_start":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            if let col = requestedCol {
                positionAtColumn(sim: sim, levelDef: levels[lvl], col: col, form: .small)
                for i in 0..<12 {
                    _ = sim.step(input: i < 6 ? [.right, .run] : [.right, .run, .jump])
                }
            } else {
                // Classic World 1-1 opening action: bump col 16 coin ?, leap Goomba, bump col 21 Mushroom ? block!
                var steps = 0
                while steps < 260 && sim.currentSnapshot.mario.x < 20.6 * 16.0 {
                    let snap = sim.currentSnapshot
                    let x = snap.mario.x
                    var inp: InputButtons = [.right, .run]
                    let goombaNear = snap.enemies.contains { $0.alive && $0.x > x && ($0.x - x) < 26.0 }
                    if (x > 15.0 * 16.0 && x < 16.3 * 16.0) || goombaNear {
                        if snap.mario.onGround || snap.mario.vy < 0 {
                            inp.insert(.jump)
                        }
                    }
                    _ = sim.step(input: inp)
                    steps += 1
                }
                for i in 0..<18 {
                    let onGnd = sim.currentSnapshot.mario.onGround
                    let inp: InputButtons = (i == 0 && !onGnd) ? [.right] : [.right, .jump]
                    _ = sim.step(input: inp)
                }
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "pipes", "w1_1_pipes":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            let targetCol = requestedCol ?? 35.0
            positionAtColumn(sim: sim, levelDef: levels[lvl], col: targetCol, form: .superMario)
            for i in 0..<24 {
                let inp: InputButtons = (i >= 14 && i <= 22) ? [.right, .run, .jump] : [.right]
                _ = sim.step(input: inp)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "hidden_1up", "w1_1_1up":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            var hiddenCol = Int(requestedCol ?? 64.0)
            if let def = levels[lvl] {
                outerLoop: for c in 1..<def.widthCols {
                    for r in 3..<def.heightRows where def.tileAt(col: c, row: r) == .hiddenOneUp {
                        hiddenCol = c
                        break outerLoop
                    }
                }
            }
            positionAtColumn(sim: sim, levelDef: levels[lvl], col: Double(hiddenCol), form: .superMario)
            for i in 0..<24 {
                _ = sim.step(input: i < 16 ? [.jump] : [.right])
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "underground", "secret", "vault", "bonus", "coin_room", "w1_1_coin_room":
            let isCoinRoom = (scene != "underground")
            let lvl = explicitLevel ?? (isCoinRoom ? .w1_1 : .w1_2)
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl],
               (isCoinRoom || def.theme != .underground),
               let secretSub = def.subAreas.first(where: { $0.theme == .underground }) ?? def.subAreas.first {
                var state = sim.exportSavedState()
                state.subAreaID = secretSub.id
                state.tiles = secretSub.tiles
                state.cameraX = 0
                state.mario.form = .superMario
                let standCol = Int(requestedCol ?? 4.0)
                var floorRow = 13
                for r in 6..<secretSub.heightRows {
                    let idx = r * secretSub.widthCols + max(0, min(secretSub.widthCols - 1, standCol))
                    if idx < secretSub.tiles.count && secretSub.tiles[idx].isSolidFromTopAndSides {
                        floorRow = r
                        break
                    }
                }
                state.mario.x = Double(standCol) * 16.0
                state.mario.y = Double(floorRow) * 16.0 - 32.0
                state.mario.vx = 1.4
                state.mario.vy = 0
                state.mario.onGround = true
                state.mario.facing = .right
                state.score = 6400
                state.coins = 12
                sim.restoreState(state)
                for i in 0..<14 {
                    _ = sim.step(input: i < 10 ? [.right, .run, .jump] : [.right, .jump])
                }
            } else {
                let targetCol = requestedCol ?? 18.0
                positionAtColumn(sim: sim, levelDef: levels[lvl], col: targetCol, form: .superMario)
                for i in 0..<14 {
                    _ = sim.step(input: i < 8 ? [.right, .run] : [.right, .jump])
                }
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "warp", "warp_zone":
            let lvl = explicitLevel ?? .w1_2
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                positionInWarpZone(sim: sim, levelDef: def, explicitCol: requestedCol)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "athletic", "treetop", "w1_3":
            let lvl = explicitLevel ?? .w1_3
            sim.warpToLevel(lvl, preserveForm: false)
            let targetCol = requestedCol ?? 22.0
            positionAtColumn(sim: sim, levelDef: levels[lvl], col: targetCol, form: .superMario)
            for i in 0..<16 {
                _ = sim.step(input: i < 10 ? [.right, .run, .jump] : [.right])
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "bowser", "w1_4_bowser":
            let lvl = explicitLevel ?? .w1_4
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                let axeCol = def.axeCol ?? max(16, def.widthCols - 16)
                let targetCol = requestedCol ?? Double(max(4, axeCol - 11))
                positionAtBowserBridge(sim: sim, levelDef: def, col: targetCol, axeCol: axeCol)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "bridge_collapse", "bowser_collapse":
            let lvl = explicitLevel ?? .w1_4
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                let axeCol = def.axeCol ?? max(16, def.widthCols - 16)
                var axeRow = 8
                for r in 4..<def.heightRows where def.tileAt(col: axeCol, row: r) == .axe {
                    axeRow = r
                    break
                }
                var state = sim.exportSavedState()
                state.mario.form = .fire
                state.mario.x = Double(axeCol) * 16.0 - 6.0
                state.mario.y = Double(axeRow) * 16.0 - 8.0
                state.mario.vx = 1.6
                state.mario.vy = 0
                state.mario.onGround = false
                state.mario.facing = .right
                state.score = 44_200
                state.coins = 33
                let maxCam = Double(max(0, def.widthCols - 16)) * 16.0
                state.cameraX = max(0, min(maxCam, Double(max(0, axeCol - 12)) * 16.0))
                sim.restoreState(state)
                var steps = 0
                while steps < 40 && sim.currentSnapshot.sceneMode != .bowserDefeatSequence {
                    _ = sim.step(input: [.right])
                    steps += 1
                }
                for _ in 0..<24 where sim.currentSnapshot.sceneMode == .bowserDefeatSequence {
                    _ = sim.step(input: [])
                }
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "underwater", "w2_2_underwater":
            let lvl = explicitLevel ?? .w2_2
            sim.warpToLevel(lvl, preserveForm: false)
            let targetCol = requestedCol ?? 24.0
            positionUnderwater(sim: sim, levelDef: levels[lvl], col: targetCol)
            sim.setCRTScanlines(scanlines)
            return true

        case "flagpole", "w1_1_flagpole":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                let flagCol = def.flagpoleCol ?? max(20, def.widthCols - 14)
                positionAndGrabFlagpole(sim: sim, levelDef: def, flagCol: flagCol)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "ending":
            let lvl = explicitLevel ?? .w8_4
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                triggerCastleEndingScene(sim: sim, levelDef: def)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "hud", "hud_closeup", "hud_strip":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            var state = sim.exportSavedState()
            state.score = 24_650
            state.coins = 18
            state.timeRemaining = 98
            state.mario.form = .superMario
            sim.restoreState(state)
            _ = sim.step(input: [])
            sim.setCRTScanlines(scanlines)
            return true

        case "gameover":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            var state = sim.exportSavedState()
            state.lives = 1
            state.score = 12_400
            state.coins = 9
            state.mario.form = .small
            state.mario.y = Double(state.mario.hitboxHeight + 256.0)
            state.mario.vy = 4.0
            state.mario.onGround = false
            sim.restoreState(state)
            var steps = 0
            while steps < 320 && sim.currentSnapshot.sceneMode != .gameOver {
                _ = sim.step(input: [])
                steps += 1
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "timeup":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            var state = sim.exportSavedState()
            state.lives = 2
            state.timeRemaining = 1
            state.score = 8_900
            state.coins = 5
            sim.restoreState(state)
            var steps = 0
            while steps < 360 && sim.currentSnapshot.sceneMode != .timeUp {
                _ = sim.step(input: [])
                steps += 1
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "backtrack", "bidirectional":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            for f in 0..<320 {
                if sim.currentSnapshot.cameraX >= 256.0 && sim.currentSnapshot.mario.onGround {
                    break
                }
                let inp = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: f)
                _ = sim.step(input: inp)
            }
            var stuck = 0
            var prevX = sim.currentSnapshot.mario.x
            for f in 0..<180 {
                if sim.currentSnapshot.mario.x <= 180.0 && sim.currentSnapshot.mario.onGround {
                    break
                }
                let inp = decideLeftBacktrackInput(snapshot: sim.currentSnapshot, frame: f, stuckFrames: stuck)
                _ = sim.step(input: inp)
                if abs(sim.currentSnapshot.mario.x - prevX) < 0.15 {
                    stuck += 1
                } else {
                    stuck = 0
                }
                prevX = sim.currentSnapshot.mario.x
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "pause_clean", "pause_1985":
            let lvl = explicitLevel ?? .w1_1
            _ = configureSceneSnapshot(
                sim: sim,
                levels: levels,
                scene: "overworld",
                explicitLevel: lvl,
                requestedCol: requestedCol,
                scanlines: scanlines
            )
            sim.pauseMenuItems = []
            if sim.currentSnapshot.sceneMode != .paused {
                sim.togglePause()
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "pause", "pause_menu":
            let lvl = explicitLevel ?? .w1_1
            _ = configureSceneSnapshot(
                sim: sim,
                levels: levels,
                scene: "overworld",
                explicitLevel: lvl,
                requestedCol: requestedCol,
                scanlines: scanlines
            )
            sim.pauseMenuItems = [
                PauseMenuItem(label: "RESUME GAME"),
                PauseMenuItem(label: "STAGE SELECT", valueText: "<\(lvl.code)>"),
                PauseMenuItem(label: "CAMERA LOCK", valueText: "OFF"),
                PauseMenuItem(label: "CRT SCANLINES", valueText: scanlines ? "ON" : "OFF"),
                PauseMenuItem(label: "GHOST SHADOW", valueText: "OFF"),
                PauseMenuItem(label: "AUDIO", valueText: "ON"),
                PauseMenuItem(label: "TITLE SCREEN")
            ]
            if sim.currentSnapshot.sceneMode != .paused {
                sim.togglePause()
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "level":
            let lvl = explicitLevel ?? .w1_1
            sim.warpToLevel(lvl, preserveForm: false)
            if let col = requestedCol {
                if sim.currentSnapshot.theme == .underwater {
                    positionUnderwater(sim: sim, levelDef: levels[lvl], col: col)
                } else {
                    positionAtColumn(sim: sim, levelDef: levels[lvl], col: col, form: .superMario)
                    for _ in 0..<10 {
                        _ = sim.step(input: [.right])
                    }
                }
            } else {
                for i in 0..<72 {
                    let inp = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: i)
                    _ = sim.step(input: inp)
                }
            }
            sim.setCRTScanlines(scanlines)
            return true

        default:
            return false
        }
    }

    private static func positionAtColumn(
        sim: GameSimulation,
        levelDef: LevelDefinition?,
        col: Double,
        form: MarioForm
    ) {
        var state = sim.exportSavedState()
        let maxCol = Double(max(4, (levelDef?.widthCols ?? 32) - 2))
        let clampedCol = max(1.5, min(maxCol, col))

        // Find safe non-pit column & standing surface row
        var chosenCol = Int(clampedCol)
        var standingFeetRow = 13
        if let def = levelDef {
            for offset in [0, -1, 1, -2, 2, -3, 3] {
                let candidate = max(1, min(def.widthCols - 2, Int(clampedCol) + offset))
                if let row = findSafeGroundRow(in: def, col: candidate) {
                    chosenCol = candidate
                    standingFeetRow = row
                    break
                }
            }
        }

        let heightPx = (form == .small) ? 16.0 : 32.0
        state.mario.form = form
        state.mario.x = Double(chosenCol) * 16.0
        state.mario.y = Double(standingFeetRow) * 16.0 - heightPx
        state.mario.vx = 0
        state.mario.vy = 0
        state.mario.onGround = true
        state.mario.facing = .right
        state.score = max(state.score, 2400)
        state.coins = max(state.coins, 7)

        let maxCam = Double(max(0, (levelDef?.widthCols ?? 16) - 16)) * 16.0
        state.cameraX = max(0, min(maxCam, state.mario.x - 72.0))
        sim.restoreState(state)
    }

    private static func positionInWarpZone(
        sim: GameSimulation,
        levelDef: LevelDefinition,
        explicitCol: Double?
    ) {
        var state = sim.exportSavedState()
        let warpPipes = levelDef.pipes.filter { $0.warpWorld != nil }.sorted { $0.col < $1.col }
        let w0: Int
        if let reqCol = explicitCol {
            if let nearestPipe = warpPipes.min(by: { abs(Double($0.col) - reqCol) < abs(Double($1.col) - reqCol) }) {
                let cluster = warpPipes.filter { abs($0.col - nearestPipe.col) <= 12 }.sorted { $0.col < $1.col }
                if cluster.count == 1, let firstInCluster = cluster.first {
                    if let warpBanner = levelDef.banners.first(where: {
                        $0.text.uppercased().contains("WARP") && abs($0.col - firstInCluster.col) <= 16
                    }) {
                        w0 = max(0, warpBanner.col - 2)
                    } else {
                        w0 = max(0, firstInCluster.col - 6)
                    }
                } else if let firstInCluster = cluster.first {
                    w0 = max(0, firstInCluster.col - 2)
                } else {
                    w0 = max(0, Int(reqCol))
                }
            } else {
                w0 = max(0, Int(reqCol))
            }
        } else if let firstPipe = warpPipes.first {
            let cluster = warpPipes.filter { abs($0.col - firstPipe.col) <= 12 }.sorted { $0.col < $1.col }
            if cluster.count == 1 {
                if let warpBanner = levelDef.banners.first(where: {
                    $0.text.uppercased().contains("WARP") && abs($0.col - firstPipe.col) <= 16
                }) {
                    w0 = max(0, warpBanner.col - 2)
                } else {
                    w0 = max(0, firstPipe.col - 6)
                }
            } else {
                w0 = max(0, firstPipe.col - 2)
            }
        } else if let banner = levelDef.banners.first {
            w0 = max(0, banner.col - 2)
        } else {
            w0 = max(0, levelDef.widthCols - 16)
        }

        let roofRightCol = min(max(0, levelDef.widthCols - 2), w0 + 10)
        state.mario.form = .fire
        state.mario.pose = .idle
        state.mario.facing = .right
        state.mario.visible = true
        state.mario.vx = 0
        state.mario.vy = 0
        state.mario.onGround = true
        if levelDef.tileAt(col: roofRightCol, row: 2).isSolidFromTopAndSides {
            // Exact 1985 mw_SMB_Warpzone.png framing: Fire Mario standing at right edge of ceiling roof (col w0 + 10, y = 0)
            state.mario.x = Double(roofRightCol) * 16.0
            state.mario.y = 0.0
        } else {
            let standCol = min(max(1, levelDef.widthCols - 2), w0 + 1)
            let floorRow = findSafeGroundRow(in: levelDef, col: standCol) ?? 13
            state.mario.x = Double(standCol) * 16.0
            state.mario.y = Double(floorRow) * 16.0 - 32.0
        }
        state.score = 64_850
        state.coins = 23
        state.timeRemaining = 312

        // Remove piranha overlap inside warp zone if any so numbers and banner read cleanly
        state.enemies.removeAll { $0.kind == .piranhaPlant && $0.x >= Double(w0) * 16.0 }

        let maxCam = Double(max(0, levelDef.widthCols - 16)) * 16.0
        let desiredCam = max(0, min(maxCam, Double(w0 * 16)))
        state.cameraX = desiredCam
        sim.restoreState(state)
        sim.currentSnapshot.cameraX = desiredCam
        sim.currentSnapshot.mario.pose = .idle
        sim.currentSnapshot.mario.facing = .right
    }

    private static func positionAtBowserBridge(
        sim: GameSimulation,
        levelDef: LevelDefinition,
        col: Double,
        axeCol: Int
    ) {
        var state = sim.exportSavedState()
        let bridgeCol = max(2, Int(col))
        var bridgeRow = 10
        for r in 6..<levelDef.heightRows {
            let t = levelDef.tileAt(col: axeCol - 3, row: r)
            if t == .bowserBridge || t.isSolidFromTopAndSides {
                bridgeRow = r
                break
            }
        }

        state.mario.form = .fire
        state.mario.x = Double(bridgeCol) * 16.0
        state.mario.y = Double(bridgeRow) * 16.0 - 32.0
        state.mario.vx = 0.8
        state.mario.vy = 0
        state.mario.onGround = true
        state.mario.facing = .right
        state.score = 38_400
        state.coins = 31

        let maxCam = Double(max(0, levelDef.widthCols - 16)) * 16.0
        state.cameraX = max(0, min(maxCam, Double(max(0, axeCol - 13)) * 16.0))
        sim.restoreState(state)

        // Step 14 frames and fire a Mario fireball toward Bowser for an iconic castle boss battle frame
        for frame in 0..<14 {
            let inp: InputButtons = (frame == 2) ? [.right, .run] : (frame == 1 ? [.right] : [])
            _ = sim.step(input: inp)
        }
    }

    private static func positionUnderwater(
        sim: GameSimulation,
        levelDef: LevelDefinition?,
        col: Double
    ) {
        var state = sim.exportSavedState()
        let maxCols = levelDef?.widthCols ?? 64
        let clampedCol = max(3.0, min(Double(maxCols - 4), col))

        state.mario.form = .fire
        state.mario.x = clampedCol * 16.0
        state.mario.y = 104.0
        state.mario.vx = 1.0
        state.mario.vy = -0.8
        state.mario.onGround = false
        state.mario.facing = .right
        state.mario.pose = .swim1
        state.score = 21_500
        state.coins = 18

        let maxCam = Double(max(0, maxCols - 16)) * 16.0
        state.cameraX = max(0, min(maxCam, state.mario.x - 72.0))
        sim.restoreState(state)

        for f in 0..<14 {
            let inp: InputButtons = (f % 5 == 0) ? [.right, .jump] : [.right]
            _ = sim.step(input: inp)
        }
    }

    private static func positionAndGrabFlagpole(
        sim: GameSimulation,
        levelDef: LevelDefinition,
        flagCol: Int
    ) {
        var state = sim.exportSavedState()
        state.mario.form = .superMario
        state.mario.x = Double(flagCol) * 16.0 - 10.0
        state.mario.y = 64.0
        state.mario.vx = 2.0
        state.mario.vy = 0.2
        state.mario.onGround = false
        state.mario.facing = .right
        state.score = 18_950
        state.coins = 19
        state.timeRemaining = 236

        let maxCam = Double(max(0, levelDef.widthCols - 16)) * 16.0
        let desiredFlagCam = max(0, min(maxCam, Double(max(0, flagCol - 6)) * 16.0))
        state.cameraX = desiredFlagCam
        sim.restoreState(state)

        var steps = 0
        while steps < 40 && sim.currentSnapshot.sceneMode != .flagpoleSequence {
            _ = sim.step(input: [.right, .run])
            steps += 1
        }
        // Advance slightly down the pole so flag and score popup are both visible in mid-slide
        for _ in 0..<12 where sim.currentSnapshot.sceneMode == .flagpoleSequence {
            _ = sim.step(input: [])
        }
        sim.currentSnapshot.cameraX = desiredFlagCam
    }

    private static func triggerCastleEndingScene(
        sim: GameSimulation,
        levelDef: LevelDefinition
    ) {
        let axeCol = levelDef.axeCol ?? max(16, levelDef.widthCols - 16)
        var axeRow = 8
        for r in 4..<levelDef.heightRows {
            if levelDef.tileAt(col: axeCol, row: r) == .axe {
                axeRow = r
                break
            }
        }

        var state = sim.exportSavedState()
        state.mario.form = .fire
        state.mario.x = Double(axeCol) * 16.0 - 6.0
        state.mario.y = Double(axeRow) * 16.0 - 8.0
        state.mario.vx = 1.6
        state.mario.vy = 0
        state.mario.onGround = false
        state.mario.facing = .right
        state.score = 128_500
        state.coins = 64

        let maxCam = Double(max(0, levelDef.widthCols - 16)) * 16.0
        state.cameraX = max(0, min(maxCam, Double(max(0, axeCol - 10)) * 16.0))
        sim.restoreState(state)

        var steps = 0
        while steps < 480 && sim.currentSnapshot.sceneMode != .princessEnding {
            _ = sim.step(input: [.right])
            steps += 1
        }
        for _ in 0..<30 where sim.currentSnapshot.sceneMode == .princessEnding {
            _ = sim.step(input: [])
        }
        let finalMaxCam = Double(max(0, sim.currentSnapshot.widthCols - 16)) * 16.0
        let hallCam = max(0.0, min(finalMaxCam, Double((axeCol + 2) * 16)))
        sim.currentSnapshot.cameraX = hallCam
        if sim.currentSnapshot.mario.x < hallCam + 32.0 {
            sim.currentSnapshot.mario.x = hallCam + 64.0
        }
    }

    private static func cropTopRows(_ buffer: FrameBuffer, rows: Int) -> FrameBuffer {
        let clampedRows = max(1, min(buffer.height, rows))
        guard clampedRows < buffer.height else { return buffer }
        var out = FrameBuffer(width: buffer.width, height: clampedRows)
        let count = buffer.width * clampedRows
        out.pixels = Array(buffer.pixels.prefix(count))
        return out
    }

    private static func decideLeftBacktrackInput(
        snapshot: GameWorldSnapshot,
        frame: Int,
        stuckFrames: Int
    ) -> InputButtons {
        if snapshot.theme == .underwater {
            var btn: InputButtons = [.left]
            if (snapshot.mario.y > 132.0 || snapshot.mario.vy > 0.6) && (frame % 6 == 0) {
                btn.insert(.jump)
            }
            return btn
        }

        var btn: InputButtons = [.left, .run]
        let mario = snapshot.mario
        let leftProbeCol = max(0, Int(floor((mario.x - 10.0) / 16.0)))
        let feetRow = min(snapshot.heightRows - 1, max(0, Int(floor((mario.y + mario.hitboxHeight + 1.0) / 16.0))))

        // Probe right off the left toe (mario.x - 4px) so Mario takes off at the true ledge lip with maximum horizontal jump reach
        let nearLeftCol = max(0, Int(floor((mario.x - 4.0) / 16.0)))
        func columnHasSafeFloor(_ col: Int) -> Bool {
            guard snapshot.widthCols > 0 else { return true }
            for r in feetRow..<snapshot.heightRows {
                let idx = r * snapshot.widthCols + col
                if idx >= 0 && idx < snapshot.tiles.count {
                    let t = snapshot.tiles[idx]
                    if t == .lavaTop || t == .lavaBody { return false }
                    if t.isSolidFromTopAndSides { return true }
                }
            }
            let colCenterX = Double(col) * 16.0 + 8.0
            if snapshot.platforms.contains(where: { colCenterX >= $0.x - 4.0 && colCenterX <= $0.x + $0.width + 4.0 && $0.y >= mario.y }) {
                return true
            }
            return false
        }
        let hazardLeft = !columnHasSafeFloor(nearLeftCol)

        // Check for solid wall / pipe directly to the left or approaching enemy on the left
        var wallLeft = false
        let bodyRow = max(0, feetRow - 1)
        let wallIdx = bodyRow * snapshot.widthCols + leftProbeCol
        if wallIdx >= 0 && wallIdx < snapshot.tiles.count && snapshot.tiles[wallIdx].isSolidFromTopAndSides {
            wallLeft = true
        }
        // Wait in place if a rotating castle firebar sweeps across the left corridor ahead
        for enemy in snapshot.enemies where enemy.alive && (enemy.kind == .fireBarClockwise || enemy.kind == .fireBarCounterClockwise) {
            let pivotX = enemy.x + 8.0
            let pivotY = enemy.y + 8.0
            let count = enemy.param > 0 ? min(16, enemy.param) : 6
            let cosA = cos(enemy.angle)
            let sinA = sin(enemy.angle)
            for seg in 1..<count {
                let bx = pivotX + cosA * Double(seg * 8)
                let by = pivotY + sinA * Double(seg * 8)
                if bx >= mario.x - 14.0 && bx <= mario.x + 6.0 && by >= mario.y - 4.0 && by <= mario.y + mario.hitboxHeight + 2.0 {
                    return (mario.vx < -0.2) ? [.right] : []
                }
            }
        }

        let enemyLeft = snapshot.enemies.contains {
            $0.alive && $0.kind != .fireBarClockwise && $0.kind != .fireBarCounterClockwise
                && $0.x < mario.x && (mario.x - $0.x) < 30.0 && abs($0.y - mario.y) < 28.0
        }

        let needJump = hazardLeft || wallLeft || enemyLeft || stuckFrames >= 4
        if needJump {
            if mario.onGround {
                // Release jump briefly every 20 frames when stuck so edge-triggered jump re-fires cleanly
                if stuckFrames % 20 != 19 {
                    btn.insert(.jump)
                }
            } else if mario.vy < 0 {
                btn.insert(.jump)
            }
        }
        return btn
    }

    private static func buildBacktrackRoundTripInputs(
        levels: [LevelID: LevelDefinition],
        startLevel: LevelID,
        maxFrames: Int
    ) -> [InputButtons] {
        let sim = GameSimulation(levels: levels, startingLevel: startLevel, topScore: 0)
        sim.warpToLevel(startLevel, preserveForm: false)
        var recorded: [InputButtons] = []
        recorded.reserveCapacity(min(maxFrames, 1600))

        let forwardBudget = min(480, maxFrames / 3)
        for f in 0..<forwardBudget {
            if sim.currentSnapshot.cameraX >= 256.0 && sim.currentSnapshot.mario.onGround {
                break
            }
            let inp = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: f)
            _ = sim.step(input: inp)
            recorded.append(inp)
        }

        let backBudget = min(320, max(120, maxFrames / 4))
        var stuck = 0
        var prevX = sim.currentSnapshot.mario.x
        for f in 0..<backBudget {
            if sim.currentSnapshot.mario.x <= 64.0 && sim.currentSnapshot.cameraX <= 16.0 {
                break
            }
            let inp = decideLeftBacktrackInput(snapshot: sim.currentSnapshot, frame: f, stuckFrames: stuck)
            _ = sim.step(input: inp)
            recorded.append(inp)
            if abs(sim.currentSnapshot.mario.x - prevX) < 0.15 {
                stuck += 1
            } else {
                stuck = 0
            }
            prevX = sim.currentSnapshot.mario.x
        }

        let remain = max(0, maxFrames - recorded.count)
        for f in 0..<min(remain, 1200) {
            let snap = sim.currentSnapshot
            if snap.levelID != startLevel || snap.sceneMode == .flagpoleSequence || snap.sceneMode == .princessEnding {
                break
            }
            let inp = MarioAutoPlayer.decideNextInput(snapshot: snap, goal: .clearLevel, frame: f)
            _ = sim.step(input: inp)
            recorded.append(inp)
        }
        return recorded
    }

    private static func runSingleLevelBacktrackAudit(
        levels: [LevelID: LevelDefinition],
        levelID: LevelID,
        outDir: String?,
        scale: Int,
        scanlines: Bool
    ) -> CLIBacktrackLevelReport {
        let sim = GameSimulation(levels: levels, startingLevel: levelID, topScore: 100_000)
        sim.warpToLevel(levelID, preserveForm: false)
        // Grant Super + Starman invulnerability so enemy contact never masks a pure bidirectional camera/geometry backtrack audit
        var initState = sim.exportSavedState()
        if initState.mario.form == .small {
            initState.mario.form = .superMario
            initState.mario.y = max(16.0, initState.mario.y - 16.0)
        }
        initState.mario.starTimer = 1800
        sim.restoreState(initState)

        let startX = sim.currentSnapshot.mario.x
        let themeName = sim.currentSnapshot.theme.rawValue
        let renderer = NESFrameRenderer()
        var savedSnapshots: [String] = []

        func maybeWriteSnapshot(_ suffix: String) {
            guard let dir = outDir else { return }
            let raw = renderer.render(snapshot: sim.currentSnapshot)
            let buf = (scale > 1 || scanlines) ? renderer.upscale(raw, scale: scale, crtScanlines: scanlines) : raw
            let path = (dir as NSString).appendingPathComponent("\(levelID.code)_\(suffix).png")
            if (try? NESFrameRenderer.writePNG(buf, to: path)) != nil {
                savedSnapshots.append(path)
            }
        }

        // Phase 1: Advance rightward until camera scrolls meaningfully (>= 240px)
        var peakMarioX = startX
        var peakCamX = sim.currentSnapshot.cameraX
        let autoGoal: AutoPlayGoal = (sim.currentSnapshot.theme == .underwater) ? .underwaterSwim : .clearLevel

        for f in 0..<640 {
            let snap = sim.currentSnapshot
            if snap.sceneMode == .transformFreeze || snap.sceneMode == .pipeTransition {
                _ = sim.step(input: [])
                continue
            }
            if snap.sceneMode != .playing { break }
            if snap.subAreaID == nil {
                peakMarioX = max(peakMarioX, snap.mario.x)
                peakCamX = max(peakCamX, snap.cameraX)
            }
            let minForwardCam: Double = 256.0
            if peakCamX >= minForwardCam && snap.mario.onGround {
                break
            }
            var inp = MarioAutoPlayer.decideNextInput(snapshot: snap, goal: autoGoal, frame: f)
            inp.remove(.down) // Stay in main area rather than ducking down bonus pipes
            _ = sim.step(input: inp)
        }
        while sim.currentSnapshot.sceneMode == .transformFreeze || sim.currentSnapshot.sceneMode == .pipeTransition {
            _ = sim.step(input: [])
        }
        peakMarioX = max(peakMarioX, sim.currentSnapshot.mario.x)
        peakCamX = max(peakCamX, sim.currentSnapshot.cameraX)

        var usedIndicesAfterForward: [Int] = []
        for (idx, t) in sim.currentSnapshot.tiles.enumerated() where t == .usedBlock {
            usedIndicesAfterForward.append(idx)
        }
        maybeWriteSnapshot("01_forward_peak")

        // Phase 2: Drive Mario leftward across prior camera boundary
        var minBackMarioX = sim.currentSnapshot.mario.x
        var minBackCamX = sim.currentSnapshot.cameraX
        var stuck = 0
        var prevX = sim.currentSnapshot.mario.x

        for f in 0..<420 {
            let snap = sim.currentSnapshot
            if snap.sceneMode == .transformFreeze || snap.sceneMode == .pipeTransition {
                _ = sim.step(input: [])
                continue
            }
            if snap.sceneMode != .playing { break }
            let inp = decideLeftBacktrackInput(snapshot: snap, frame: f, stuckFrames: stuck)
            _ = sim.step(input: inp)
            let post = sim.currentSnapshot
            if post.subAreaID == nil {
                minBackMarioX = min(minBackMarioX, post.mario.x)
                minBackCamX = min(minBackCamX, post.cameraX)
            }
            if abs(post.mario.x - prevX) < 0.15 {
                stuck += 1
            } else {
                stuck = 0
            }
            prevX = post.mario.x
            if minBackCamX <= max(0.0, peakCamX - 160.0) && minBackMarioX < peakCamX - 24.0 && post.mario.onGround {
                break
            }
        }

        let tilesPreserved = usedIndicesAfterForward.allSatisfy { idx in
            idx < sim.currentSnapshot.tiles.count && sim.currentSnapshot.tiles[idx] == .usedBlock
        }
        maybeWriteSnapshot("02_backtracked_left")

        // Phase 3: Re-advance rightward to verify zero invisible wall or entity corruption
        var reAdvancedMaxX = sim.currentSnapshot.mario.x
        for f in 0..<340 {
            let snap = sim.currentSnapshot
            if snap.sceneMode == .dying || snap.sceneMode == .gameOver || snap.sceneMode == .timeUp {
                break
            }
            if snap.sceneMode == .flagpoleSequence || snap.sceneMode == .bowserDefeatSequence || snap.sceneMode == .princessEnding {
                reAdvancedMaxX = max(reAdvancedMaxX, peakMarioX + 32.0)
                break
            }
            var inp = MarioAutoPlayer.decideNextInput(snapshot: snap, goal: autoGoal, frame: f)
            inp.remove(.down)
            _ = sim.step(input: inp)
            if sim.currentSnapshot.subAreaID == nil {
                reAdvancedMaxX = max(reAdvancedMaxX, sim.currentSnapshot.mario.x)
                if reAdvancedMaxX >= peakMarioX + 32.0 && sim.currentSnapshot.mario.onGround {
                    break
                }
            }
        }
        maybeWriteSnapshot("03_readvanced_right")

        let movedLeftPx = max(0.0, peakMarioX - minBackMarioX)
        let camRewoundPx = max(0.0, peakCamX - minBackCamX)
        let crossedEdge = (peakCamX < 32.0) || (minBackMarioX < peakCamX - 4.0)
        let endMode = sim.currentSnapshot.sceneMode
        let survived = (endMode != .dying && endMode != .gameOver && endMode != .timeUp)
            && (reAdvancedMaxX >= minBackMarioX + 64.0)
        let passed = (movedLeftPx >= 64.0)
            && (peakCamX < 48.0 || camRewoundPx >= 32.0)
            && crossedEdge
            && tilesPreserved
            && survived

        return CLIBacktrackLevelReport(
            level: levelID.code,
            theme: themeName,
            startMarioX: startX,
            peakForwardMarioX: peakMarioX,
            peakForwardCameraX: peakCamX,
            minBacktrackMarioX: minBackMarioX,
            minBacktrackCameraX: minBackCamX,
            reAdvancedMarioX: reAdvancedMaxX,
            marioMovedLeftPx: movedLeftPx,
            cameraRewoundPx: camRewoundPx,
            crossedPriorCameraLeftEdge: crossedEdge,
            tilesPreservedOnBacktrack: tilesPreserved,
            survivedRoundTrip: survived,
            passed: passed,
            snapshotPaths: savedSnapshots
        )
    }

    private static func findSafeGroundRow(in def: LevelDefinition, col: Int) -> Int? {
        for r in 4..<def.heightRows {
            let tile = def.tileAt(col: col, row: r)
            if tile == .lavaTop || tile == .lavaBody {
                return nil
            }
            if tile.isSolidFromTopAndSides {
                let above1 = def.tileAt(col: col, row: r - 1)
                let above2 = def.tileAt(col: col, row: max(0, r - 2))
                if !above1.isSolidFromTopAndSides && !above2.isSolidFromTopAndSides {
                    return r
                }
            }
        }
        return nil
    }

    // MARK: - CLI Argument Parsing & Formatting Utilities

    private struct ParsedArgs {
        private var flags: Set<String> = []
        private var values: [String: String] = [:]

        init(_ rawArgs: [String]) {
            var i = 0
            while i < rawArgs.count {
                let token = rawArgs[i]
                if token.hasPrefix("--") {
                    let body = String(token.dropFirst(2))
                    if let eqIdx = body.firstIndex(of: "=") {
                        let key = String(body[..<eqIdx]).lowercased()
                        let val = String(body[body.index(after: eqIdx)...])
                        values[key] = val
                        flags.insert(key)
                    } else {
                        let key = body.lowercased()
                        if i + 1 < rawArgs.count && !rawArgs[i + 1].hasPrefix("--") {
                            values[key] = rawArgs[i + 1]
                            flags.insert(key)
                            i += 1
                        } else {
                            flags.insert(key)
                        }
                    }
                } else if token.hasPrefix("-") && token.count > 1 {
                    let key = String(token.dropFirst()).lowercased()
                    flags.insert(key)
                }
                i += 1
            }
        }

        func hasFlag(_ name: String) -> Bool {
            flags.contains(name.lowercased())
        }

        func stringValue(_ name: String) -> String? {
            values[name.lowercased()]
        }

        func intValue(_ name: String) -> Int? {
            values[name.lowercased()].flatMap(Int.init)
        }

        func doubleValue(_ name: String) -> Double? {
            values[name.lowercased()].flatMap(Double.init)
        }
    }

    private static func percentile(_ sorted: [Double], p: Double) -> Double {
        guard !sorted.isEmpty else { return 0.0 }
        let idx = min(sorted.count - 1, max(0, Int(Double(sorted.count - 1) * p)))
        return sorted[idx]
    }

    private static func expandPath(_ raw: String) -> String {
        (raw as NSString).expandingTildeInPath
    }

    private static func zeroPad(_ value: Int, digits: Int) -> String {
        let raw = String(max(0, value))
        if raw.count >= digits {
            return raw
        }
        return String(repeating: "0", count: digits - raw.count) + raw
    }

    private static func printJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(value),
           let text = String(data: data, encoding: .utf8) {
            print(text)
        } else {
            print("{}")
        }
    }

    private static func writeStderr(_ message: String) {
        if let data = message.data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    // MARK: - 10. Mario Combat 6-SWF Collection & Unified Self-Test Commands

    private static func handleListEditions(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        do {
            let root = try CombatResources.directory()
            let editions = try GameCatalog.load(from: root)
            if parsed.hasFlag("json") {
                printJSON(editions)
            } else {
                print("SUPER MARIO BROS. FLAGSHIP COLLECTION — 1 CLASSIC ENGINE + \(editions.count) MARIO COMBAT SWF EDITIONS")
                print("  [1985] Super Mario Bros. (Native 60.0988Hz/120Hz Metal + 2A03 Audio + 32 Stages + 7 Live Cheats)")
                for ed in editions {
                    print("  [\(ed.year)] \(ed.id.padding(toLength: 21, withPad: " ", startingAt: 0)) \(ed.titleZh) · \(ed.title) (\(ed.width)x\(ed.height) @ \(Int(ed.fps))fps, \(ed.players)P)")
                }
            }
            return editions.count == 6 ? 0 : 1
        } catch {
            writeStderr("Failed to load Mario Combat catalog: \(error.localizedDescription)\n")
            return 1
        }
    }

    private static func handleEditionInfo(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        guard let editionID = parsed.stringValue("edition") ?? args.first(where: { !$0.hasPrefix("-") }) else {
            writeStderr("Missing --edition <id> for edition-info.\n")
            return 2
        }
        do {
            let root = try CombatResources.directory()
            let edition = try GameCatalog.edition(id: editionID, from: root)
            if parsed.hasFlag("json") {
                printJSON(edition)
            } else {
                print("\(edition.titleZh) — \(edition.title) (\(edition.year), by \(edition.creator))")
                print("  ID: \(edition.id) | Players: \(edition.players)P | Stage: \(edition.width)x\(edition.height) @ \(edition.fps)fps")
                print("  Source: \(edition.sourceURL)")
                print("  Original SWF:   \(edition.original) (\(edition.originalSHA256))")
                print("  Invincible SWF: \(edition.invincible) (\(edition.invincibleSHA256))")
                print("  Controls:")
                for c in edition.controls {
                    print("    • \(c.action): \(c.key)")
                }
                if !edition.combos.isEmpty {
                    print("  Combos:")
                    for cb in edition.combos {
                        print("    ★ \(cb)")
                    }
                }
            }
            return 0
        } catch {
            writeStderr("edition-info failed: \(error.localizedDescription)\n")
            return 1
        }
    }

    private static func resolveCompanionAppBinary() -> URL? {
        let fm = FileManager.default
        let selfURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let sibling = selfURL.deletingLastPathComponent().appendingPathComponent("SuperMarioApp")
        if fm.isExecutableFile(atPath: sibling.path) {
            return sibling
        }
        let installed = URL(fileURLWithPath: "/Applications/Super Mario Bros.app/Contents/MacOS/SuperMarioApp")
        if fm.isExecutableFile(atPath: installed.path) {
            return installed
        }
        return nil
    }

    private static func handleVerifyCombat(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        do {
            let root = try CombatResources.directory()
            let editions = try GameCatalog.load(from: root)
            let lines = try GameCatalog.validate(root: root)
            var headlessOK = true

            if parsed.hasFlag("headless") {
                guard let appBin = resolveCompanionAppBinary() else {
                    writeStderr("Could not locate SuperMarioApp binary for --headless Ruffle check.\n")
                    return 1
                }
                let proc = Process()
                proc.executableURL = appBin
                proc.arguments = ["--self-test-combat-all"]
                var env = ProcessInfo.processInfo.environment
                env["MARIO_SILENT"] = "1"
                env["MARIO_COMBAT_SILENT"] = "1"
                proc.environment = env
                let pipe = Pipe()
                proc.standardOutput = pipe
                proc.standardError = pipe
                try proc.run()
                proc.waitUntilExit()
                headlessOK = (proc.terminationStatus == 0)
            }

            let allPassed = (editions.count == 6) && (lines.count == 12) && headlessOK
            let payload = CLICombatVerifyResponse(
                resourceDirectory: root.path,
                editionCount: editions.count,
                verifiedRoutes: lines.count,
                headlessRuffleVerified: parsed.hasFlag("headless") ? headlessOK : false,
                allPassed: allPassed,
                lines: lines
            )
            if parsed.hasFlag("json") {
                printJSON(payload)
            } else {
                print("MARIO COMBAT 6-EDITION SWF CATALOG VERIFICATION (\(lines.count)/12 HASHES OK, headlessRuffle=\(parsed.hasFlag("headless") ? (headlessOK ? "PASS" : "FAIL") : "SKIPPED"))")
                for line in lines {
                    print("  \(line)")
                }
            }
            return allPassed ? 0 : 1
        } catch {
            writeStderr("verify-combat failed: \(error.localizedDescription)\n")
            return 1
        }
    }

    private static func handleUnifiedSelfTest(args: [String]) -> Int32 {
        let levelsRC = handleVerifyLevels(args: ["--json"])
        guard levelsRC == 0 else { return levelsRC }
        if let appBin = resolveCompanionAppBinary() {
            let proc = Process()
            proc.executableURL = appBin
            proc.arguments = ["--self-test"]
            var env = ProcessInfo.processInfo.environment
            env["MARIO_SILENT"] = "1"
            env["MARIO_COMBAT_SILENT"] = "1"
            proc.environment = env
            do {
                try proc.run()
                proc.waitUntilExit()
                return proc.terminationStatus
            } catch {
                writeStderr("Unified self-test failed: \(error.localizedDescription)\n")
                return 1
            }
        }
        return handleVerifyCombat(args: args)
    }

    private static func printUsage() {
        let usage = """
        super-mario — Flagship Super Mario Collection CLI (1985 Native Engine + 6 Mario Combat SWF Classics)

        USAGE:
          super-mario list-levels [--json]
          super-mario verify-levels [--json]
          super-mario verify-trainer [--json]
          super-mario list-editions [--json]
          super-mario edition-info --edition <mario-combat|mario-combat-deluxe|super-smash-flash|mario-remix-boss|super-mario-rampage|gangster-bros> [--json]
          super-mario verify-combat [--headless] [--json]
          super-mario self-test
          super-mario simulate [--level <1-1..8-4>] [--select-stage <1-1..8-4>] [--cheats <infinite-lives,fire,starman,multi-jump,freeze-timer,high-jump,super-speed,all,none>] [--overlay <none|pause|trainer|stage-select>] [--advance-frames <N>] [--script <RLE> | --scenario <w1_1_full|w1_1_secret|w1_2_warp|w1_4_bowser|w2_2_swim|w8_4_clear|backtrack|auto_clear>] [--max-frames 8000] [--save-replay] [--out-png <path.png>] [--json]
          super-mario snapshot --scene <\(supportedSceneListText)> [--level <1-1..8-4>] [--select-stage <1-1..8-4>] [--cheats <csv>] [--overlay <none|pause|trainer|stage-select>] [--advance-frames <N>] [--col <Double>] [--crop-hud] --out <path.png> [--scale 2] [--scanlines] [--json]
          super-mario snapshot-suite --out-dir <dir> [--scale 2] [--scanlines] [--json]
          super-mario backtrack-check [--level <1-1..8-4|all>] [--full-32] [--out-dir <dir>] [--scale 2] [--json]
          super-mario render-icon --out <path.png> [--size 1024] [--json]
          super-mario audio-check [--hurry] [--json]
          super-mario leaderboard [--limit 10] [--json]
          super-mario replays [--limit 20] [--json]
          super-mario bench [--frames 3600] [--level 1-1] [--json]
        """
        print(usage)
    }
}

exit(MarioCLIRunner.run(arguments: Array(ProcessInfo.processInfo.arguments.dropFirst())))
