import Foundation
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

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
        case "simulate":
            return handleSimulate(args: rest)
        case "snapshot":
            return handleSnapshot(args: rest)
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

        let result: (report: SimulationReport, finalSnapshot: GameWorldSnapshot, inputs: [InputButtons], ghost: [GhostSample])

        if let scriptStr = parsed.stringValue("script") {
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
            guard let scenario = SimulationScenario(rawValue: scenarioName) else {
                writeStderr("Invalid --scenario '\(scenarioName)'. Supported: w1_1_full, w1_1_secret, w1_2_warp, w1_4_bowser, w2_2_swim, w8_4_clear, auto_clear.\n")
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

    // MARK: - 4. snapshot

    private static func handleSnapshot(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let sceneRaw = (parsed.stringValue("scene") ?? "overworld").lowercased()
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

        let requestedCol = parsed.doubleValue("col")
        let scale = max(1, min(8, parsed.intValue("scale") ?? 2))
        let scanlines = parsed.hasFlag("scanlines")
        let outPath = expandPath(outRaw)

        let levelMap = MarioLevelRegistry.levelMap()
        let topScore = max(124_800, (try? MarioDatabase().topScore()) ?? 0)
        let sim = GameSimulation(levels: levelMap, startingLevel: explicitLevel ?? .w1_1, topScore: topScore)
        sim.setCRTScanlines(scanlines)

        guard configureSceneSnapshot(
            sim: sim,
            levels: levelMap,
            scene: sceneRaw,
            explicitLevel: explicitLevel,
            requestedCol: requestedCol,
            scanlines: scanlines
        ) else {
            writeStderr("Unknown --scene '\(sceneRaw)'. Supported: title, intro, overworld, underground, warp, bowser, underwater, flagpole, ending, pause, level.\n")
            return 2
        }

        let snap = sim.currentSnapshot
        let renderer = NESFrameRenderer()
        let baseBuffer = renderer.render(snapshot: snap)
        let outputBuffer: FrameBuffer
        if scale > 1 || scanlines {
            outputBuffer = renderer.upscale(baseBuffer, scale: scale, crtScanlines: scanlines)
        } else {
            outputBuffer = baseBuffer
        }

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

    // MARK: - 5. render-icon

    private static func handleRenderIcon(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        guard let outRaw = parsed.stringValue("out"), !outRaw.isEmpty else {
            writeStderr("Missing required --out <path.png> for render-icon.\n")
            return 2
        }
        let size = max(64, min(2048, parsed.intValue("size") ?? 1024))
        let outPath = expandPath(outRaw)

        let iconBuffer = NESFrameRenderer.renderAppIcon(size: size)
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

    // MARK: - 6. audio-check

    private static func handleAudioCheck(args: [String]) -> Int32 {
        let parsed = ParsedArgs(args)
        let reports = NESAudioEngine.verifyAllAudioHeadless()
        let bgmCount = reports.filter { $0.category.uppercased() == "BGM" }.count
        let sfxCount = reports.filter { $0.category.uppercased() == "SFX" }.count
        let passedCount = reports.filter(\.passed).count
        let allPassed = !reports.isEmpty && (passedCount == reports.count)

        let payload = CLIAudioCheckResponse(
            totalChecked: reports.count,
            bgmCount: bgmCount,
            sfxCount: sfxCount,
            passedCount: passedCount,
            allPassed: allPassed,
            reports: reports
        )

        if parsed.hasFlag("json") {
            printJSON(payload)
        } else {
            print("NES 2A03 HEADLESS AUDIO DIAGNOSTICS (\(passedCount)/\(reports.count) PASSED: \(bgmCount) BGM, \(sfxCount) SFX)")
            for r in reports {
                let status = r.passed ? "PASS" : "FAIL"
                let catCol = r.category.padding(toLength: 4, withPad: " ", startingAt: 0)
                let nameCol = r.name.padding(toLength: 20, withPad: " ", startingAt: 0)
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
            sim.resetToTitle(topScore: max(124_800, sim.currentSnapshot.topScore))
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

        case "overworld":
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

        case "underground", "secret", "vault", "bonus":
            let lvl = explicitLevel ?? (scene == "underground" ? .w1_2 : .w1_1)
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl],
               (scene != "underground" || def.theme != .underground),
               let secretSub = def.subAreas.first(where: { $0.theme == .underground }) ?? def.subAreas.first {
                var state = sim.exportSavedState()
                state.subAreaID = secretSub.id
                state.tiles = secretSub.tiles
                state.cameraX = 0
                state.mario.form = .superMario
                state.mario.x = (requestedCol ?? 5.0) * 16.0
                state.mario.y = 8.0 * 16.0
                state.mario.vx = 1.2
                state.mario.vy = -2.8
                state.mario.onGround = false
                state.mario.facing = .right
                state.score = 6400
                state.coins = 12
                sim.restoreState(state)
                for _ in 0..<6 {
                    _ = sim.step(input: [.right, .jump])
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

        case "warp":
            let lvl = explicitLevel ?? .w1_2
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                let warpPipes = def.pipes.filter { $0.warpWorld != nil }.sorted { $0.col < $1.col }
                let anchorCol: Double
                if let firstWarp = warpPipes.first {
                    anchorCol = requestedCol ?? Double(max(2, firstWarp.col - 2))
                } else if let banner = def.banners.first {
                    anchorCol = requestedCol ?? Double(max(2, banner.col - 1))
                } else {
                    anchorCol = requestedCol ?? Double(max(2, def.widthCols - 14))
                }
                positionInWarpZone(sim: sim, levelDef: def, col: anchorCol)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "bowser":
            let lvl = explicitLevel ?? .w1_4
            sim.warpToLevel(lvl, preserveForm: false)
            if let def = levels[lvl] {
                let axeCol = def.axeCol ?? max(16, def.widthCols - 16)
                let targetCol = requestedCol ?? Double(max(4, axeCol - 11))
                positionAtBowserBridge(sim: sim, levelDef: def, col: targetCol, axeCol: axeCol)
            }
            sim.setCRTScanlines(scanlines)
            return true

        case "underwater":
            let lvl = explicitLevel ?? .w2_2
            sim.warpToLevel(lvl, preserveForm: false)
            let targetCol = requestedCol ?? 24.0
            positionUnderwater(sim: sim, levelDef: levels[lvl], col: targetCol)
            sim.setCRTScanlines(scanlines)
            return true

        case "flagpole":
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

        case "pause":
            let lvl = explicitLevel ?? .w1_1
            _ = configureSceneSnapshot(
                sim: sim,
                levels: levels,
                scene: "overworld",
                explicitLevel: lvl,
                requestedCol: requestedCol,
                scanlines: scanlines
            )
            if sim.pauseMenuItems.isEmpty {
                sim.pauseMenuItems = [
                    PauseMenuItem(label: "RESUME GAME"),
                    PauseMenuItem(label: "STAGE SELECT", valueText: lvl.code),
                    PauseMenuItem(label: "QUICK SAVE"),
                    PauseMenuItem(label: "QUICK LOAD"),
                    PauseMenuItem(label: "CRT SCANLINES", valueText: scanlines ? "ON" : "OFF"),
                    PauseMenuItem(label: "GHOST SHADOW", valueText: "ON"),
                    PauseMenuItem(label: "AUDIO", valueText: "ON"),
                    PauseMenuItem(label: "RESTART LEVEL"),
                    PauseMenuItem(label: "TITLE SCREEN")
                ]
            }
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
        col: Double
    ) {
        var state = sim.exportSavedState()
        let warpPipes = levelDef.pipes.filter { $0.warpWorld != nil }.sorted { $0.col < $1.col }
        let firstPipeCol = warpPipes.first?.col ?? Int(col)
        let standCol = max(1, firstPipeCol - 1)
        let floorRow = findSafeGroundRow(in: levelDef, col: standCol) ?? 13

        state.mario.form = .superMario
        state.mario.x = Double(standCol) * 16.0
        state.mario.y = Double(floorRow) * 16.0 - 32.0
        state.mario.vx = 0
        state.mario.vy = 0
        state.mario.onGround = true
        state.mario.facing = .right
        state.score = 14_600
        state.coins = 23

        // Remove piranha overlap inside warp zone if any so numbers and banner read cleanly
        state.enemies.removeAll { $0.kind == .piranhaPlant && $0.x >= Double(firstPipeCol - 2) * 16.0 }

        let maxCam = Double(max(0, levelDef.widthCols - 16)) * 16.0
        let desiredCam = Double(max(0, firstPipeCol - 3)) * 16.0
        state.cameraX = max(0, min(maxCam, desiredCam))
        sim.restoreState(state)
        for _ in 0..<4 {
            _ = sim.step(input: [])
        }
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
        let launchCol = max(2, flagCol - 2)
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
        state.cameraX = max(0, min(maxCam, Double(max(0, launchCol - 8)) * 16.0))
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

    private static func printUsage() {
        let usage = """
        super-mario — Native 1985 Super Mario Bros. Headless Engine & Diagnostics CLI

        USAGE:
          super-mario list-levels [--json]
          super-mario verify-levels [--json]
          super-mario simulate [--level <1-1..8-4>] [--script <RLE> | --scenario <w1_1_full|w1_1_secret|w1_2_warp|w1_4_bowser|w2_2_swim|w8_4_clear|auto_clear>] [--max-frames 8000] [--save-replay] [--json]
          super-mario snapshot --scene <title|intro|overworld|underground|warp|bowser|underwater|flagpole|ending|pause|level> [--level <1-1..8-4>] [--col <Double>] --out <path.png> [--scale 2] [--scanlines] [--json]
          super-mario render-icon --out <path.png> [--size 1024] [--json]
          super-mario audio-check [--json]
          super-mario leaderboard [--limit 10] [--json]
          super-mario replays [--limit 20] [--json]
          super-mario bench [--frames 3600] [--level 1-1] [--json]
        """
        print(usage)
    }
}

exit(MarioCLIRunner.run(arguments: Array(ProcessInfo.processInfo.arguments.dropFirst())))
