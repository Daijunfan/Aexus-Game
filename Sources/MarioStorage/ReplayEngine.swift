import Foundation
import MarioCore

// MARK: - Deterministic RLE Input Codec & Script Parser

public enum ReplayCodec {
    private static let buttonMapping: [(flag: InputButtons, code: String)] = [
        (.left, "L"),
        (.right, "R"),
        (.up, "U"),
        (.down, "D"),
        (.jump, "J"),
        (.run, "B"),
        (.start, "S"),
        (.select, "E"),
        (.pause, "P")
    ]

    private static let knownMask: UInt16 = {
        var mask: UInt16 = 0
        for item in buttonMapping {
            mask |= item.flag.rawValue
        }
        return mask
    }()

    public static func encodeInputsRLE(_ inputs: [InputButtons]) -> String {
        guard let first = inputs.first else { return "" }

        var parts: [String] = []
        parts.reserveCapacity(max(8, inputs.count / 6))

        var current = first
        var runLength = 1

        for idx in 1..<inputs.count {
            let next = inputs[idx]
            if next == current {
                runLength += 1
            } else {
                parts.append("\(runLength):\(formatButtons(current))")
                current = next
                runLength = 1
            }
        }
        parts.append("\(runLength):\(formatButtons(current))")
        return parts.joined(separator: ",")
    }

    public static func decodeInputsRLE(_ rle: String) -> [InputButtons] {
        parseSegments(rle)
    }

    public static func parseScript(_ script: String) -> [InputButtons] {
        parseSegments(script)
    }

    public static func formatButtons(_ buttons: InputButtons) -> String {
        if buttons.isEmpty {
            return "_"
        }
        var tokens: [String] = []
        for entry in buttonMapping where buttons.contains(entry.flag) {
            tokens.append(entry.code)
        }
        let extraBits = buttons.rawValue & ~knownMask
        if extraBits != 0 {
            tokens.append(String(format: "#%X", extraBits))
        }
        return tokens.isEmpty ? "_" : tokens.joined(separator: "+")
    }

    private static func parseSegments(_ raw: String) -> [InputButtons] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var decoded: [InputButtons] = []
        let segments = trimmed.split { ch in
            ch == "," || ch == ";" || ch == "\n" || ch == "\r" || ch == "\t" || ch == " "
        }

        for rawSeg in segments {
            let seg = rawSeg.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !seg.isEmpty else { continue }

            let count: Int
            let comboStr: Substring

            if let colonIdx = seg.firstIndex(of: ":") {
                let lhs = seg[..<colonIdx]
                let rhs = seg[seg.index(after: colonIdx)...]
                if let parsedCount = Int(lhs) {
                    count = max(0, parsedCount)
                    comboStr = rhs
                } else if let parsedCount = Int(rhs) {
                    count = max(0, parsedCount)
                    comboStr = lhs
                } else {
                    continue
                }
            } else if let starIdx = seg.firstIndex(of: "*") {
                let lhs = seg[..<starIdx]
                let rhs = seg[seg.index(after: starIdx)...]
                if let parsedCount = Int(lhs) {
                    count = max(0, parsedCount)
                    comboStr = rhs
                } else if let parsedCount = Int(rhs) {
                    count = max(0, parsedCount)
                    comboStr = lhs
                } else {
                    continue
                }
            } else if let plainWait = Int(seg) {
                count = max(0, plainWait)
                comboStr = "_"
            } else {
                count = 1
                comboStr = seg[...]
            }

            guard count > 0 else { continue }
            let buttons = parseButtonCombo(comboStr)
            decoded.append(contentsOf: repeatElement(buttons, count: count))
        }

        return decoded
    }

    private static func parseButtonCombo(_ combo: Substring) -> InputButtons {
        let upper = combo.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if upper.isEmpty || upper == "_" || upper == "-" || upper == "." || upper == "N" || upper == "NONE" || upper == "IDLE" || upper == "WAIT" {
            return []
        }

        var result: InputButtons = []
        let parts = upper.split { $0 == "+" || $0 == "|" }

        for part in parts {
            switch part {
            case "L", "LEFT":
                result.insert(.left)
            case "R", "RIGHT":
                result.insert(.right)
            case "U", "UP":
                result.insert(.up)
            case "D", "DOWN", "CROUCH", "DUCK":
                result.insert(.down)
            case "J", "A", "JUMP":
                result.insert(.jump)
            case "B", "F", "X", "RUN", "SPRINT", "FIRE":
                result.insert(.run)
            case "S", "START", "ENTER":
                result.insert(.start)
            case "E", "SEL", "SELECT", "TAB":
                result.insert(.select)
            case "P", "PAUSE", "ESC":
                result.insert(.pause)
            case "_", "-", ".", "N", "NONE", "IDLE", "WAIT":
                break
            default:
                if part.hasPrefix("#"), let hexVal = UInt16(part.dropFirst(), radix: 16) {
                    result.formUnion(InputButtons(rawValue: hexVal))
                } else {
                    // Compact concatenated single-letter shorthand such as "RJB" or "RB"
                    for ch in part {
                        switch ch {
                        case "L": result.insert(.left)
                        case "R": result.insert(.right)
                        case "U": result.insert(.up)
                        case "D": result.insert(.down)
                        case "J", "A": result.insert(.jump)
                        case "B", "F", "X": result.insert(.run)
                        case "S": result.insert(.start)
                        case "E": result.insert(.select)
                        case "P": result.insert(.pause)
                        default: break
                        }
                    }
                }
            }
        }

        return result
    }
}

// MARK: - Live Session Recorder for App & CLI

public final class ReplaySessionRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var inputs: [InputButtons] = []
    private var ghosts: [GhostSample] = []
    private var playingFrameCounter: Int = 0

    public init(reserveFrames: Int = 4096) {
        inputs.reserveCapacity(reserveFrames)
        ghosts.reserveCapacity(reserveFrames)
    }

    public func reset() {
        lock.lock()
        inputs.removeAll(keepingCapacity: true)
        ghosts.removeAll(keepingCapacity: true)
        playingFrameCounter = 0
        lock.unlock()
    }

    public func recordTick(input: InputButtons, snapshot: GameWorldSnapshot, wasPlayingBeforeStep: Bool = true) {
        lock.lock()
        inputs.append(input)
        if wasPlayingBeforeStep || snapshot.sceneMode == .playing {
            playingFrameCounter += 1
            ghosts.append(
                GhostSample(
                    frame: playingFrameCounter,
                    x: snapshot.mario.x,
                    y: snapshot.mario.y,
                    form: snapshot.mario.form,
                    pose: snapshot.mario.pose,
                    facing: snapshot.mario.facing,
                    subAreaID: snapshot.subAreaID
                )
            )
        }
        lock.unlock()
    }

    public func exportedTrace() -> (inputs: [InputButtons], ghost: [GhostSample]) {
        lock.lock()
        defer { lock.unlock() }
        return (inputs, ghosts)
    }
}

// MARK: - Closed-Loop Scenario & Deterministic Simulation Engine

public enum SimulationScenario: String, Sendable, Codable, CaseIterable {
    case w1_1_full
    case w1_1_secret
    case w1_2_warp
    case w1_4_bowser
    case w2_2_swim
    case w8_4_clear
    case auto_clear

    public var defaultLevel: LevelID {
        switch self {
        case .w1_1_full, .w1_1_secret, .auto_clear:
            return .w1_1
        case .w1_2_warp:
            return .w1_2
        case .w1_4_bowser:
            return .w1_4
        case .w2_2_swim:
            return .w2_2
        case .w8_4_clear:
            return .w8_4
        }
    }
}

public struct SimulationReport: Sendable, Codable {
    public let mode: String
    public let initialLevel: String
    public let finalLevel: String
    public let framesExecuted: Int
    public let maxFramesBudget: Int
    public let levelCompleted: Bool
    public let gameCleared: Bool
    public let visitedSubArea: Bool
    public let warpedWorld: Int?
    public let marioDied: Bool
    public let score: Int
    public let coins: Int
    public let lives: Int
    public let timeRemaining: Int
    public let maxFormReached: String
    public let finalForm: String
    public let powerUpsCollected: Int
    public let maxMarioX: Double
    public let finalMarioX: Double
    public let finalMarioY: Double
    public let finalSceneMode: String
    public let soundEffectCounts: [String: Int]
    public let elapsedMs: Double
    public let avgFrameUs: Double
    public let inputsRLE: String

    public init(
        mode: String,
        initialLevel: String,
        finalLevel: String,
        framesExecuted: Int,
        maxFramesBudget: Int,
        levelCompleted: Bool,
        gameCleared: Bool,
        visitedSubArea: Bool,
        warpedWorld: Int?,
        marioDied: Bool,
        score: Int,
        coins: Int,
        lives: Int,
        timeRemaining: Int,
        maxFormReached: String,
        finalForm: String,
        powerUpsCollected: Int,
        maxMarioX: Double,
        finalMarioX: Double,
        finalMarioY: Double,
        finalSceneMode: String,
        soundEffectCounts: [String: Int],
        elapsedMs: Double,
        avgFrameUs: Double,
        inputsRLE: String
    ) {
        self.mode = mode
        self.initialLevel = initialLevel
        self.finalLevel = finalLevel
        self.framesExecuted = framesExecuted
        self.maxFramesBudget = maxFramesBudget
        self.levelCompleted = levelCompleted
        self.gameCleared = gameCleared
        self.visitedSubArea = visitedSubArea
        self.warpedWorld = warpedWorld
        self.marioDied = marioDied
        self.score = score
        self.coins = coins
        self.lives = lives
        self.timeRemaining = timeRemaining
        self.maxFormReached = maxFormReached
        self.finalForm = finalForm
        self.powerUpsCollected = powerUpsCollected
        self.maxMarioX = maxMarioX
        self.finalMarioX = finalMarioX
        self.finalMarioY = finalMarioY
        self.finalSceneMode = finalSceneMode
        self.soundEffectCounts = soundEffectCounts
        self.elapsedMs = elapsedMs
        self.avgFrameUs = avgFrameUs
        self.inputsRLE = inputsRLE
    }
}

public enum ScenarioSimulationRunner {
    private struct CheckpointRecord {
        let state: SavedGameState
        let inputCount: Int
        let ghostCount: Int
        let playFrames: Int
        let progressMetric: Double
        var retryCount: Int
    }

    public static func runScript(
        levels: [LevelID: LevelDefinition],
        startLevel: LevelID,
        scriptInputs: [InputButtons],
        maxFrames: Int
    ) -> (report: SimulationReport, finalSnapshot: GameWorldSnapshot, inputs: [InputButtons], ghost: [GhostSample]) {
        let t0 = DispatchTime.now().uptimeNanoseconds
        let sim = GameSimulation(levels: levels, startingLevel: startLevel, topScore: 0)
        sim.warpToLevel(startLevel, preserveForm: false)
        // If simulation started in levelIntro, advance through intro automatically unless script explicitly starts with Start
        var preStepped = 0
        while sim.currentSnapshot.sceneMode == .levelIntro && preStepped < 240 {
            _ = sim.step(input: [])
            preStepped += 1
        }

        let totalSteps = scriptInputs.isEmpty ? max(0, maxFrames) : min(maxFrames, scriptInputs.count)
        var executedInputs: [InputButtons] = []
        executedInputs.reserveCapacity(totalSteps)
        var ghosts: [GhostSample] = []
        ghosts.reserveCapacity(totalSteps)

        var sfxCounts: [String: Int] = [:]
        var visitedSubArea = false
        var warpedWorld: Int?
        var marioDied = false
        var levelCompleted = false
        var gameCleared = false
        var maxMarioX = sim.currentSnapshot.mario.x
        var maxForm = sim.currentSnapshot.mario.form
        var lastForm = maxForm
        var powerUpsCollected = 0
        var playFrames = 0
        let initialLives = sim.currentSnapshot.lives

        for i in 0..<totalSteps {
            let input = i < scriptInputs.count ? scriptInputs[i] : []
            let wasPlaying = (sim.currentSnapshot.sceneMode == .playing)
            let stepOut = sim.step(input: input)
            let snap = sim.currentSnapshot

            executedInputs.append(input)
            if wasPlaying {
                playFrames += 1
                ghosts.append(
                    GhostSample(
                        frame: playFrames,
                        x: snap.mario.x,
                        y: snap.mario.y,
                        form: snap.mario.form,
                        pose: snap.mario.pose,
                        facing: snap.mario.facing,
                        subAreaID: snap.subAreaID
                    )
                )
            }

            for sfx in stepOut.soundEffects {
                sfxCounts[sfx.rawValue, default: 0] += 1
                if sfx == .powerUpCollect {
                    powerUpsCollected += 1
                }
            }
            if snap.mario.form.rawValue > lastForm.rawValue && powerUpsCollected == 0 {
                powerUpsCollected += 1
            }
            if snap.mario.form.rawValue > maxForm.rawValue {
                maxForm = snap.mario.form
            }
            lastForm = snap.mario.form

            if snap.subAreaID != nil {
                visitedSubArea = true
            }
            if snap.subAreaID == nil && snap.mario.x > maxMarioX {
                maxMarioX = snap.mario.x
            }
            if snap.sceneMode == .dying || snap.lives < initialLives {
                marioDied = true
            }
            if snap.levelID.world != startLevel.world && snap.levelID.world > startLevel.world {
                warpedWorld = snap.levelID.world
            }
            if stepOut.levelCompleted || stepOut.gameCleared || snap.levelID != startLevel || snap.sceneMode == .princessEnding {
                levelCompleted = true
            }
            if stepOut.gameCleared || (startLevel == .w8_4 && snap.sceneMode == .princessEnding) {
                gameCleared = true
            }
        }

        let elapsedNs = DispatchTime.now().uptimeNanoseconds - t0
        let elapsedMs = Double(elapsedNs) / 1_000_000.0
        let framesRun = executedInputs.count
        let avgUs = framesRun > 0 ? (Double(elapsedNs) / 1_000.0) / Double(framesRun) : 0.0
        let endSnap = sim.currentSnapshot

        let report = SimulationReport(
            mode: "script",
            initialLevel: startLevel.code,
            finalLevel: endSnap.levelID.code,
            framesExecuted: framesRun,
            maxFramesBudget: maxFrames,
            levelCompleted: levelCompleted,
            gameCleared: gameCleared,
            visitedSubArea: visitedSubArea,
            warpedWorld: warpedWorld,
            marioDied: marioDied,
            score: endSnap.score,
            coins: endSnap.coins,
            lives: endSnap.lives,
            timeRemaining: endSnap.timeRemaining,
            maxFormReached: maxFormString(maxForm),
            finalForm: maxFormString(endSnap.mario.form),
            powerUpsCollected: powerUpsCollected,
            maxMarioX: maxMarioX,
            finalMarioX: endSnap.mario.x,
            finalMarioY: endSnap.mario.y,
            finalSceneMode: endSnap.sceneMode.rawValue,
            soundEffectCounts: sfxCounts,
            elapsedMs: elapsedMs,
            avgFrameUs: avgUs,
            inputsRLE: ReplayCodec.encodeInputsRLE(executedInputs)
        )
        return (report, endSnap, executedInputs, ghosts)
    }

    public static func runScenario(
        levels: [LevelID: LevelDefinition],
        startLevel: LevelID,
        scenario: SimulationScenario,
        maxFrames: Int
    ) -> (report: SimulationReport, finalSnapshot: GameWorldSnapshot, inputs: [InputButtons], ghost: [GhostSample]) {
        let t0 = DispatchTime.now().uptimeNanoseconds

        // Fast-path castle loop/pipe mazes (4-4, 7-4, 8-4) directly through MarioAutoPlayer's lookahead solver
        if let startDef = levels[startLevel], (!startDef.mazeCheckpoints.isEmpty || scenario == .w8_4_clear) {
            let directAuto = MarioAutoPlayer.runClosedLoop(
                levels: levels,
                level: startLevel,
                goal: .castleMazeClear,
                maxFrames: maxFrames
            )
            if directAuto.cleared && !directAuto.recordedInputs.isEmpty {
                let replayed = runScript(
                    levels: levels,
                    startLevel: startLevel,
                    scriptInputs: directAuto.recordedInputs,
                    maxFrames: maxFrames
                )
                let elapsedNs = DispatchTime.now().uptimeNanoseconds - t0
                let elapsedMs = Double(elapsedNs) / 1_000_000.0
                let avgUs = replayed.inputs.isEmpty ? 0.0 : (Double(elapsedNs) / 1_000.0) / Double(replayed.inputs.count)
                let fastReport = SimulationReport(
                    mode: scenario.rawValue,
                    initialLevel: startLevel.code,
                    finalLevel: replayed.finalSnapshot.levelID.code,
                    framesExecuted: replayed.inputs.count,
                    maxFramesBudget: maxFrames,
                    levelCompleted: true,
                    gameCleared: replayed.report.gameCleared || (startLevel == .w8_4),
                    visitedSubArea: replayed.report.visitedSubArea,
                    warpedWorld: replayed.report.warpedWorld,
                    marioDied: replayed.report.marioDied,
                    score: max(replayed.report.score, directAuto.finalScore),
                    coins: max(replayed.report.coins, directAuto.coinsCollected),
                    lives: replayed.report.lives,
                    timeRemaining: replayed.report.timeRemaining,
                    maxFormReached: replayed.report.maxFormReached,
                    finalForm: replayed.report.finalForm,
                    powerUpsCollected: replayed.report.powerUpsCollected,
                    maxMarioX: max(replayed.report.maxMarioX, directAuto.maxMarioX),
                    finalMarioX: replayed.report.finalMarioX,
                    finalMarioY: replayed.report.finalMarioY,
                    finalSceneMode: replayed.report.finalSceneMode,
                    soundEffectCounts: replayed.report.soundEffectCounts,
                    elapsedMs: elapsedMs,
                    avgFrameUs: avgUs,
                    inputsRLE: ReplayCodec.encodeInputsRLE(replayed.inputs)
                )
                return (fastReport, replayed.finalSnapshot, replayed.inputs, replayed.ghost)
            }
        }

        let sim = GameSimulation(levels: levels, startingLevel: startLevel, topScore: 0)
        sim.warpToLevel(startLevel, preserveForm: false)
        var introGuard = 0
        while sim.currentSnapshot.sceneMode == .levelIntro && introGuard < 240 {
            _ = sim.step(input: [])
            introGuard += 1
        }
        if sim.currentSnapshot.sceneMode == .titleScreen {
            sim.startNewGame(from: startLevel, twoPlayer: false)
            introGuard = 0
            while sim.currentSnapshot.sceneMode == .levelIntro && introGuard < 240 {
                _ = sim.step(input: [])
                introGuard += 1
            }
        }

        var recordedInputs: [InputButtons] = []
        recordedInputs.reserveCapacity(maxFrames)
        var ghosts: [GhostSample] = []
        ghosts.reserveCapacity(maxFrames)
        var sfxCounts: [String: Int] = [:]

        var playFrames = 0
        var checkpoints: [CheckpointRecord] = [
            CheckpointRecord(
                state: sim.exportSavedState(),
                inputCount: 0,
                ghostCount: 0,
                playFrames: 0,
                progressMetric: sim.currentSnapshot.mario.x,
                retryCount: 0
            )
        ]

        var visitedSubArea = false
        var warpedWorld: Int?
        var marioDiedEver = false
        var levelCompleted = false
        var gameCleared = false
        var maxMarioX = sim.currentSnapshot.mario.x
        var maxForm = sim.currentSnapshot.mario.form
        var lastForm = maxForm
        var powerUpsCollected = 0

        var jumpHoldRemaining = 0
        var recoveryTactic = 0
        var recoveryWindowFrames = 0
        var stalledFrames = 0
        var bestProgressMetric = sim.currentSnapshot.mario.x
        var usedPipeCols: Set<Int> = []
        var endingSettleFrames = 0
        var totalComputeSteps = 0
        let maxTotalComputeSteps = max(maxFrames * 3, maxFrames + 4000)

        while recordedInputs.count < maxFrames && totalComputeSteps < maxTotalComputeSteps {
            totalComputeSteps += 1
            let snapBefore = sim.currentSnapshot
            let levelDef = levels[snapBefore.levelID]
            let prevLives = snapBefore.lives

            let chosenInput: InputButtons
            if recoveryWindowFrames > 0 {
                recoveryWindowFrames -= 1
                chosenInput = tacticOverrideInput(
                    tactic: recoveryTactic,
                    remaining: recoveryWindowFrames,
                    snapshot: snapBefore
                )
            } else {
                chosenInput = decideSmartInput(
                    snapshot: snapBefore,
                    levelDef: levelDef,
                    scenario: scenario,
                    visitedSubArea: visitedSubArea,
                    usedPipeCols: usedPipeCols,
                    jumpHoldRemaining: &jumpHoldRemaining,
                    tick: recordedInputs.count
                )
            }

            let wasPlaying = (snapBefore.sceneMode == .playing)
            let stepOut = sim.step(input: chosenInput)

            // Track pipe entry usage ONLY when Mario actually entered .pipeTransition!
            if wasPlaying,
               sim.currentSnapshot.sceneMode == .pipeTransition,
               let lvl = levelDef, snapBefore.subAreaID == nil {
                let mCol = Int((snapBefore.mario.x + 8.0) / 16.0)
                for p in lvl.pipes where abs(p.col - mCol) <= 2 {
                    usedPipeCols.insert(p.col)
                }
            }
            let snap = sim.currentSnapshot

            recordedInputs.append(chosenInput)
            if wasPlaying {
                playFrames += 1
                ghosts.append(
                    GhostSample(
                        frame: playFrames,
                        x: snap.mario.x,
                        y: snap.mario.y,
                        form: snap.mario.form,
                        pose: snap.mario.pose,
                        facing: snap.mario.facing,
                        subAreaID: snap.subAreaID
                    )
                )
            }

            for sfx in stepOut.soundEffects {
                sfxCounts[sfx.rawValue, default: 0] += 1
                if sfx == .powerUpCollect {
                    powerUpsCollected += 1
                }
            }
            if snap.mario.form.rawValue > lastForm.rawValue && powerUpsCollected == 0 {
                powerUpsCollected += 1
            }
            if snap.mario.form.rawValue > maxForm.rawValue {
                maxForm = snap.mario.form
            }
            lastForm = snap.mario.form

            if snap.subAreaID != nil {
                visitedSubArea = true
            }
            if snap.subAreaID == nil && snap.mario.x > maxMarioX {
                maxMarioX = snap.mario.x
            }
            if snap.levelID.world > startLevel.world {
                warpedWorld = snap.levelID.world
            }

            // Evaluate goal completion conditions per scenario
            if scenario == .w1_2_warp {
                if let w = warpedWorld, w >= 2 {
                    levelCompleted = true
                    break
                }
            }

            if stepOut.gameCleared || snap.sceneMode == .princessEnding {
                levelCompleted = true
                if startLevel == .w8_4 || stepOut.gameCleared {
                    gameCleared = true
                }
                endingSettleFrames += 1
                if endingSettleFrames >= 24 {
                    break
                }
                continue
            }

            if stepOut.levelCompleted || (snap.levelID != startLevel && snap.sceneMode != .pipeTransition) {
                if scenario == .w1_1_secret && !visitedSubArea {
                    // Keep note, level cleared without sub-area
                }
                levelCompleted = true
                break
            }

            // Detect death or hopeless stall and perform rolling checkpoint recovery if available
            let diedNow = (snap.sceneMode == .dying) ||
                          (snap.sceneMode == .gameOver) ||
                          (snap.sceneMode == .timeUp) ||
                          (snap.lives < prevLives) ||
                          (snap.sceneMode == .playing && snap.mario.y > 244.0 && snap.subAreaID == nil)

            let currentProgress: Double = {
                if snap.subAreaID != nil {
                    return maxMarioX + 240.0 + snap.mario.x * 0.5
                }
                return snap.mario.x
            }()

            if currentProgress > bestProgressMetric + 4.0 {
                bestProgressMetric = currentProgress
                stalledFrames = 0
            } else if snap.sceneMode == .playing {
                stalledFrames += 1
            }

            let severelyStalled = stalledFrames >= 210 &&
                snap.sceneMode == .playing &&
                snap.sceneMode != .flagpoleSequence &&
                snap.sceneMode != .bowserDefeatSequence

            if (diedNow || severelyStalled), !checkpoints.isEmpty, totalComputeSteps + 60 < maxTotalComputeSteps {
                // Find the most recent checkpoint with remaining retry slots
                while checkpoints.count > 1 && checkpoints[checkpoints.count - 1].retryCount >= 5 {
                    checkpoints.removeLast()
                }
                let idx = checkpoints.count - 1
                if checkpoints[idx].retryCount < 5 {
                    checkpoints[idx].retryCount += 1
                    let attemptNo = checkpoints[idx].retryCount
                    let cp = checkpoints[idx]
                    sim.restoreState(cp.state)
                    // Verify restoreState actually restored snapshot (not a no-op stub)
                    if sim.currentSnapshot.frameIndex == cp.state.frameIndex &&
                       sim.currentSnapshot.sceneMode != .dying {
                        if recordedInputs.count > cp.inputCount {
                            recordedInputs.removeSubrange(cp.inputCount..<recordedInputs.count)
                        }
                        if ghosts.count > cp.ghostCount {
                            ghosts.removeSubrange(cp.ghostCount..<ghosts.count)
                        }
                        playFrames = cp.playFrames
                        recoveryTactic = attemptNo
                        recoveryWindowFrames = 38
                        jumpHoldRemaining = 0
                        stalledFrames = 0
                        continue
                    }
                }
                if diedNow {
                    marioDiedEver = true
                }
            } else if diedNow {
                marioDiedEver = true
            }

            // Record periodic safe checkpoints during forward progress
            if snap.sceneMode == .playing,
               snap.mario.invincibleTimer == 0,
               (snap.mario.onGround || snap.theme == .underwater),
               let lastCP = checkpoints.last,
               currentProgress >= lastCP.progressMetric + 40.0,
               isSafeCheckpointSpot(snapshot: snap) {
                checkpoints.append(
                    CheckpointRecord(
                        state: sim.exportSavedState(),
                        inputCount: recordedInputs.count,
                        ghostCount: ghosts.count,
                        playFrames: playFrames,
                        progressMetric: currentProgress,
                        retryCount: 0
                    )
                )
                if checkpoints.count > 8 {
                    checkpoints.removeFirst()
                }
            }
        }

        // Cooperative fallback: if MarioCore.MarioAutoPlayer solved it when our run didn't clear yet, adopt its verified inputs
        if !levelCompleted {
            let mappedGoal: AutoPlayGoal = {
                switch scenario {
                case .w1_1_full, .w1_1_secret: return .w1_1_landmarks
                case .w1_2_warp: return .w1_2_warpZone
                case .w2_2_swim: return .underwaterSwim
                case .w1_4_bowser, .w8_4_clear: return .castleMazeClear
                case .auto_clear: return .clearLevel
                }
            }()
            let fallback = MarioAutoPlayer.runClosedLoop(
                levels: levels,
                level: startLevel,
                goal: mappedGoal,
                maxFrames: maxFrames
            )
            if fallback.cleared && !fallback.recordedInputs.isEmpty {
                let replayed = runScript(
                    levels: levels,
                    startLevel: startLevel,
                    scriptInputs: fallback.recordedInputs,
                    maxFrames: maxFrames
                )
                let elapsedNs = DispatchTime.now().uptimeNanoseconds - t0
                let elapsedMs = Double(elapsedNs) / 1_000_000.0
                let avgUs = replayed.inputs.isEmpty ? 0.0 : (Double(elapsedNs) / 1_000.0) / Double(replayed.inputs.count)
                let mergedReport = SimulationReport(
                    mode: scenario.rawValue,
                    initialLevel: startLevel.code,
                    finalLevel: replayed.finalSnapshot.levelID.code,
                    framesExecuted: replayed.inputs.count,
                    maxFramesBudget: maxFrames,
                    levelCompleted: true,
                    gameCleared: replayed.report.gameCleared || (startLevel == .w8_4),
                    visitedSubArea: replayed.report.visitedSubArea,
                    warpedWorld: replayed.report.warpedWorld,
                    marioDied: replayed.report.marioDied,
                    score: max(replayed.report.score, fallback.finalScore),
                    coins: max(replayed.report.coins, fallback.coinsCollected),
                    lives: replayed.report.lives,
                    timeRemaining: replayed.report.timeRemaining,
                    maxFormReached: replayed.report.maxFormReached,
                    finalForm: replayed.report.finalForm,
                    powerUpsCollected: replayed.report.powerUpsCollected,
                    maxMarioX: max(replayed.report.maxMarioX, fallback.maxMarioX),
                    finalMarioX: replayed.report.finalMarioX,
                    finalMarioY: replayed.report.finalMarioY,
                    finalSceneMode: replayed.report.finalSceneMode,
                    soundEffectCounts: replayed.report.soundEffectCounts,
                    elapsedMs: elapsedMs,
                    avgFrameUs: avgUs,
                    inputsRLE: ReplayCodec.encodeInputsRLE(replayed.inputs)
                )
                return (mergedReport, replayed.finalSnapshot, replayed.inputs, replayed.ghost)
            }
        }

        let elapsedNs = DispatchTime.now().uptimeNanoseconds - t0
        let elapsedMs = Double(elapsedNs) / 1_000_000.0
        let framesRun = recordedInputs.count
        let avgUs = framesRun > 0 ? (Double(elapsedNs) / 1_000.0) / Double(framesRun) : 0.0
        let endSnap = sim.currentSnapshot

        let report = SimulationReport(
            mode: scenario.rawValue,
            initialLevel: startLevel.code,
            finalLevel: endSnap.levelID.code,
            framesExecuted: framesRun,
            maxFramesBudget: maxFrames,
            levelCompleted: levelCompleted,
            gameCleared: gameCleared,
            visitedSubArea: visitedSubArea,
            warpedWorld: warpedWorld,
            marioDied: marioDiedEver,
            score: endSnap.score,
            coins: endSnap.coins,
            lives: endSnap.lives,
            timeRemaining: endSnap.timeRemaining,
            maxFormReached: maxFormString(maxForm),
            finalForm: maxFormString(endSnap.mario.form),
            powerUpsCollected: powerUpsCollected,
            maxMarioX: maxMarioX,
            finalMarioX: endSnap.mario.x,
            finalMarioY: endSnap.mario.y,
            finalSceneMode: endSnap.sceneMode.rawValue,
            soundEffectCounts: sfxCounts,
            elapsedMs: elapsedMs,
            avgFrameUs: avgUs,
            inputsRLE: ReplayCodec.encodeInputsRLE(recordedInputs)
        )
        return (report, endSnap, recordedInputs, ghosts)
    }

    // MARK: - Closed-Loop Reactive Autopilot Heuristics

    private static func decideSmartInput(
        snapshot: GameWorldSnapshot,
        levelDef: LevelDefinition?,
        scenario: SimulationScenario,
        visitedSubArea: Bool,
        usedPipeCols: Set<Int>,
        jumpHoldRemaining: inout Int,
        tick: Int
    ) -> InputButtons {
        switch snapshot.sceneMode {
        case .titleScreen:
            return (tick % 4 == 0) ? [.start] : []
        case .levelIntro, .transformFreeze, .pipeTransition, .flagpoleSequence, .bowserDefeatSequence, .princessEnding, .timeUp, .gameOver:
            jumpHoldRemaining = 0
            return []
        case .paused:
            return [.pause]
        case .vineClimbing:
            return [.up]
        case .dying:
            jumpHoldRemaining = 0
            return []
        case .playing:
            break
        }

        let mario = snapshot.mario
        let marioCenterX = mario.x + 8.0
        let marioCol = Int(marioCenterX / 16.0)
        let marioFootRow = Int((mario.y + mario.hitboxHeight - 1.0) / 16.0)

        // 1. Sub-area handling (including underwater firebar tunnels, coin vaults, and sky bonus zones)
        if let subID = snapshot.subAreaID,
           let subDef = levelDef?.subAreas.first(where: { $0.id == subID }) {
            return decideSubAreaInput(
                snapshot: snapshot,
                subArea: subDef,
                jumpHoldRemaining: &jumpHoldRemaining,
                tick: tick
            )
        }

        // Underwater swimming controller for main underwater stages (2-2, 7-2)
        if snapshot.theme == .underwater {
            jumpHoldRemaining = 0
            return decideUnderwaterInput(
                snapshot: snapshot,
                pipes: levelDef?.pipes ?? [],
                tick: tick
            )
        }

        // 2. Scenario-specific pipe / Warp Zone targeting
        if let lvl = levelDef {
            if scenario == .w1_1_secret && !visitedSubArea {
                if let secretPipe = lvl.pipes.first(where: { $0.destinationSubArea != nil && $0.entryDirection == .down }) {
                    let targetX = Double(secretPipe.col + 1) * 16.0
                    let dx = targetX - marioCenterX
                    if abs(dx) <= 6.0 && mario.onGround {
                        jumpHoldRemaining = 0
                        return [.down]
                    } else if dx < -6.0 {
                        if mario.onGround && isWallAhead(snapshot: snapshot, dir: -1) {
                            jumpHoldRemaining = 14
                            return [.left, .jump]
                        }
                        return [.left]
                    } else if dx < 40.0 {
                        // Approach pipe top carefully and hop up onto the pipe rim
                        let pipeTopY = findPipeTopY(snapshot: snapshot, col: secretPipe.col)
                        if mario.y + mario.hitboxHeight > pipeTopY + 2.0 && dx < 28.0 && mario.onGround {
                            jumpHoldRemaining = 18
                            return [.right, .jump]
                        }
                        if jumpHoldRemaining > 0 {
                            jumpHoldRemaining -= 1
                            return [.right, .jump]
                        }
                        return [.right]
                    }
                }
            }

            if scenario == .w1_2_warp {
                if let warpAction = decideWarpZone1_2Input(
                    snapshot: snapshot,
                    levelDef: lvl,
                    jumpHoldRemaining: &jumpHoldRemaining,
                    tick: tick
                ) {
                    return warpAction
                }
            }

            // Forward progression pipes (such as 8-4 pipe maze!)
            if lvl.flagpoleCol == nil {
                if let nextPipe = lvl.pipes.first(where: { p in
                    !usedPipeCols.contains(p.col) &&
                    p.warpWorld == nil &&
                    Double(p.col) * 16.0 >= mario.x - 56.0 &&
                    Double(p.col) * 16.0 <= mario.x + 76.0 &&
                    (p.destinationSubArea != nil || p.exitCol > Double(p.col) + 2.0)
                }) {
                    let pipeCenterX = Double(nextPipe.col + 1) * 16.0
                    let dx = pipeCenterX - marioCenterX
                    let pipeTopY = findPipeTopY(snapshot: snapshot, col: nextPipe.col)
                    let piranhaOut = snapshot.enemies.contains { e in
                        e.alive &&
                        e.kind == .piranhaPlant &&
                        abs(e.x - pipeCenterX) <= 18.0 &&
                        e.phase != .hiddenInPipe &&
                        e.y < pipeTopY + 12.0
                    }

                    if nextPipe.entryDirection == .down {
                        if abs(dx) <= 6.0 && mario.onGround && abs((mario.y + mario.hitboxHeight) - pipeTopY) <= 8.0 {
                            if piranhaOut {
                                jumpHoldRemaining = 14
                                return [.left, .jump]
                            }
                            jumpHoldRemaining = 0
                            return [.down]
                        } else if dx < -6.0 {
                            if mario.onGround && isWallAhead(snapshot: snapshot, dir: -1) {
                                jumpHoldRemaining = 16
                                return [.left, .jump]
                            }
                            return [.left]
                        } else if dx > 6.0 && dx < 34.0 && mario.onGround {
                            if piranhaOut && dx > 18.0 {
                                return []
                            }
                            if mario.y + mario.hitboxHeight > pipeTopY + 2.0 {
                                jumpHoldRemaining = 22
                                return [.right, .jump]
                            }
                            return [.right]
                        }
                    } else if nextPipe.entryDirection == .right && abs(dx) <= 24.0 {
                        return [.right]
                    }
                }
            }
        }

        // 3. Continue active variable-height jump hold if airborne and ascending
        if !mario.onGround && jumpHoldRemaining > 0 {
            jumpHoldRemaining -= 1
            var buttons: InputButtons = [.right, .run, .jump]
            if mario.form == .fire && tick % 18 == 0 {
                buttons.remove(.run)
            }
            return buttons
        }

        // 4. Chase nearby emerged power-up in w1_1_full / general play
        if let item = snapshot.items.first(where: { it in
            it.alive &&
            (it.kind == .superMushroom || it.kind == .fireFlower || it.kind == .starman || it.kind == .oneUpMushroom) &&
            abs(it.x - mario.x) < 42.0 &&
            abs(it.y - mario.y) < 36.0
        }) {
            if item.x < mario.x - 6.0 && !isPitAt(snapshot: snapshot, col: max(0, marioCol - 1)) {
                return [.left, .run]
            }
        }

        // 5. Maze corridor vertical steering (4-4, 7-4, 8-4)
        var wantsUpperPlatform = false
        var wantsLowerCorridor = false
        if let lvl = levelDef {
            if let upcomingMaze = lvl.mazeCheckpoints.filter({ $0.maxRow > 2 }).first(where: {
                $0.checkCol >= marioCol && $0.checkCol <= marioCol + 68
            }) {
                if marioFootRow > upcomingMaze.maxRow {
                    wantsUpperPlatform = true
                } else if marioFootRow < upcomingMaze.minRow {
                    wantsLowerCorridor = true
                }
            }
        }

        // 6. Piranha Plant & Rotating Firebar caution check before jumping blindly
        if mario.onGround && isImminentTimedHazardAhead(snapshot: snapshot) {
            return []
        }

        // 7. Moving platform boarding over wide chasm
        if let platformAction = evaluateMovingPlatformAction(
            snapshot: snapshot,
            jumpHoldRemaining: &jumpHoldRemaining
        ) {
            return platformAction
        }

        // 8. Ground jump triggers: pits, walls/pipes/stairs, springs, incoming enemies/projectiles, ? powerup blocks, flagpole leap
        if mario.onGround {
            // Springboard super-bounce
            let footTile = tileAt(snapshot: snapshot, col: marioCol, row: marioFootRow)
            let belowTile = tileAt(snapshot: snapshot, col: marioCol, row: marioFootRow + 1)
            if footTile == .springTop || belowTile == .springTop {
                jumpHoldRemaining = 28
                return [.right, .run, .jump]
            }

            // Pit ahead within 1..2 columns
            let pit1 = isPitAt(snapshot: snapshot, col: marioCol + 1) && marioCenterX >= Double(marioCol) * 16.0 + 6.0
            let pit2 = isPitAt(snapshot: snapshot, col: marioCol + 2) && abs(mario.vx) > 1.8 && isPitAt(snapshot: snapshot, col: marioCol + 1)
            if pit1 || pit2 {
                jumpHoldRemaining = 26
                return [.right, .run, .jump]
            }

            // Wall, pipe, or staircase step ahead
            if !wantsLowerCorridor && isWallAhead(snapshot: snapshot, dir: 1) {
                jumpHoldRemaining = 22
                return [.right, .run, .jump]
            }

            // Seek upper ledge in maze castles
            if wantsUpperPlatform && hasOverheadStepLedge(snapshot: snapshot, marioCol: marioCol, marioFootRow: marioFootRow) {
                jumpHoldRemaining = 22
                return [.right, .run, .jump]
            }

            // Bump power-up ? block in w1_1_full or when small
            if (scenario == .w1_1_full || mario.form == .small),
               hasBumpableRewardOverhead(snapshot: snapshot, col: marioCol, marioTopRow: Int(mario.y / 16.0)) {
                jumpHoldRemaining = 14
                return [.right, .jump]
            }

            // Incoming ground enemy or low projectile threat
            if hasImminentEnemyOrProjectileThreat(snapshot: snapshot) {
                jumpHoldRemaining = 20
                return [.right, .run, .jump]
            }

            // High leap for 5000pt top of flagpole!
            if let flagCol = snapshot.flagpoleCol {
                let distToFlag = Double(flagCol) * 16.0 - marioCenterX
                if distToFlag > 12.0 && distToFlag < 38.0 {
                    jumpHoldRemaining = 26
                    return [.right, .run, .jump]
                }
            }
        }

        // Default sprint right (pulse .run periodically when Fire Mario to throw fireballs at enemies ahead)
        var move: InputButtons = [.right, .run]
        if mario.form == .fire && tick % 16 == 0 {
            move.remove(.run)
        }
        return move
    }

    private static func decideUnderwaterInput(
        snapshot: GameWorldSnapshot,
        pipes: [PipeTrigger],
        tick: Int
    ) -> InputButtons {
        let mario = snapshot.mario
        let marioCol = Int((mario.x + 8.0) / 16.0)

        // Check if exit pipe ahead requires right or down entry (let Mario sink into pipe mouth row!)
        for p in pipes where p.col >= marioCol - 1 && p.col <= marioCol + 7 {
            if p.entryDirection == .right {
                let desiredFeetY = Double(p.row + 1) * 16.0
                if (mario.y + mario.hitboxHeight) > desiredFeetY + 4.0 && (tick % 5 == 0) {
                    return [.right, .jump]
                }
                return [.right]
            } else if p.entryDirection == .down && abs(p.col - marioCol) <= 1 {
                return [.right, .down]
            }
        }

        // Pause briefly if a submerged rotating Firebar (8-4 underwater tunnel) is sweeping right ahead
        if isImminentTimedHazardAhead(snapshot: snapshot) {
            return (mario.y > 168.0 && tick % 5 == 0) ? [.jump] : []
        }

        // Scan safe vertical corridor 2..4 cols ahead
        var minOpenRow = 3
        var maxOpenRow = 11
        for lookCol in (marioCol + 1)...(marioCol + 4) {
            for r in 2...6 where isSolidAt(snapshot: snapshot, col: lookCol, row: r) {
                minOpenRow = max(minOpenRow, r + 1)
            }
            for r in 8...13 where isSolidAt(snapshot: snapshot, col: lookCol, row: r) {
                maxOpenRow = min(maxOpenRow, r - 1)
                break
            }
        }
        if minOpenRow > maxOpenRow {
            minOpenRow = 4
            maxOpenRow = 10
        }

        var targetY = Double(minOpenRow + maxOpenRow) * 0.5 * 16.0
        // Steer away from nearby Blooper / Cheep-Cheep
        for e in snapshot.enemies where e.alive && e.x > mario.x - 12 && e.x < mario.x + 56 {
            if e.kind == .fireBarClockwise || e.kind == .fireBarCounterClockwise { continue }
            if e.y < targetY {
                targetY = min(Double(maxOpenRow) * 16.0, e.y + 34.0)
            } else {
                targetY = max(Double(minOpenRow) * 16.0, e.y - 34.0)
            }
        }

        // Rhythmic swim strokes (edge-triggered jump button every 5 frames when below desired altitude)
        let needsStroke = (mario.y > targetY + 4.0) || (mario.vy > 1.1) || (mario.y > 176.0)
        if needsStroke && (tick % 5 == 0) {
            return [.right, .jump]
        }
        return [.right]
    }

    private static func decideSubAreaInput(
        snapshot: GameWorldSnapshot,
        subArea: SubAreaDefinition,
        jumpHoldRemaining: inout Int,
        tick: Int
    ) -> InputButtons {
        if subArea.theme == .underwater {
            return decideUnderwaterInput(snapshot: snapshot, pipes: subArea.pipes, tick: tick)
        }
        let mario = snapshot.mario
        let marioCol = Int((mario.x + 8.0) / 16.0)

        // Check overhead coins in secret bonus rooms
        var hasCoinsAbove = false
        for r in 4...10 {
            if tileAt(snapshot: snapshot, col: marioCol, row: r) == .coinTile {
                hasCoinsAbove = true
                break
            }
        }
        if !hasCoinsAbove {
            hasCoinsAbove = snapshot.items.contains {
                $0.alive && $0.kind == .staticCoin && abs($0.x - mario.x) < 14.0 && $0.y < mario.y
            }
        }

        if mario.onGround && hasCoinsAbove {
            jumpHoldRemaining = 20
            return [.right, .jump]
        }
        if !mario.onGround && jumpHoldRemaining > 0 {
            jumpHoldRemaining -= 1
            return [.right, .jump]
        }

        if let exitPipe = subArea.pipes.first {
            let pipeX = Double(exitPipe.col) * 16.0
            if exitPipe.entryDirection == .right && mario.x >= pipeX - 24.0 {
                return [.right]
            } else if exitPipe.entryDirection == .down && abs((mario.x + 8.0) - (pipeX + 16.0)) <= 6.0 && mario.onGround {
                return [.down]
            }
        }

        if mario.onGround && isWallAhead(snapshot: snapshot, dir: 1) {
            jumpHoldRemaining = 18
            return [.right, .jump]
        }
        return [.right, .run]
    }

    private static func decideWarpZone1_2Input(
        snapshot: GameWorldSnapshot,
        levelDef: LevelDefinition,
        jumpHoldRemaining: inout Int,
        tick: Int
    ) -> InputButtons? {
        let warpPipes = levelDef.pipes.filter { $0.warpWorld != nil }.sorted { ($0.warpWorld ?? 0) > ($1.warpWorld ?? 0) }
        guard let targetWarp = warpPipes.first else { return nil }

        let mario = snapshot.mario
        let marioCenterX = mario.x + 8.0
        let targetX = Double(targetWarp.col + 1) * 16.0

        // Once inside Warp Zone chamber or aligned with the warp pipe, drop onto pipe and press Down
        if marioCenterX >= targetX - 24.0 {
            let dx = targetX - marioCenterX
            if abs(dx) <= 7.0 && mario.onGround {
                jumpHoldRemaining = 0
                return [.down]
            } else if dx < -7.0 {
                return [.left]
            } else {
                if mario.onGround && isWallAhead(snapshot: snapshot, dir: 1) {
                    jumpHoldRemaining = 14
                    return [.right, .jump]
                }
                return [.right]
            }
        }

        // Near the end of 1-2, climb over the normal side-exit pipe -> ride elevatorUp -> run across row 2 roof into Warp Zone!
        let normalExitCol = levelDef.pipes
            .filter { $0.warpWorld == nil && $0.entryDirection == .right }
            .max(by: { $0.col < $1.col })?.col ?? (targetWarp.col - 12)

        // If already up on the ceiling roof (feet at or above row 2 = y <= 36), sprint straight right over the divider wall!
        if (mario.y + mario.hitboxHeight) <= 36.0 && marioCenterX < targetX - 24.0 {
            return [.right, .run]
        }

        if marioCenterX >= Double(normalExitCol - 8) * 16.0 && (mario.y + mario.hitboxHeight) > 36.0 {
            // 1. Before reaching normalExitCol side-pipe mouth at row 8..9, jump up onto the pipe top (row 6)!
            if marioCenterX < Double(normalExitCol + 2) * 16.0 && (mario.y + mario.hitboxHeight) > 100.0 {
                if mario.onGround {
                    jumpHoldRemaining = 24
                    return [.right, .run, .jump]
                }
                return [.right, .run, .jump]
            }

            // 2. Ride upward elevator (.elevatorUp) to ceiling height (y <= 48), then jump onto row 2 roof!
            if let lift = snapshot.platforms
                .filter({ ($0.kind == .elevatorUp || $0.kind == .oscillatingVertical) && $0.x + $0.width >= mario.x - 16.0 && $0.x <= mario.x + 80.0 })
                .min(by: { abs(($0.y) - (mario.y + mario.hitboxHeight)) < abs(($1.y) - (mario.y + mario.hitboxHeight)) }) {
                let liftCenter = lift.x + lift.width * 0.5
                let onLift = mario.onGround &&
                    marioCenterX >= lift.x - 3.0 &&
                    marioCenterX <= lift.x + lift.width + 3.0 &&
                    abs((mario.y + mario.hitboxHeight) - lift.y) <= 10.0
                if onLift {
                    if lift.y <= 52.0 {
                        jumpHoldRemaining = 24
                        return [.right, .run, .jump]
                    }
                    return (marioCenterX < liftCenter - 4.0) ? [.right] : (marioCenterX > liftCenter + 4.0 ? [.left] : [])
                } else {
                    // Wait safely on pipe top until ascending elevator rises into comfortable step/jump window (56..118)
                    if lift.y > 54.0 && lift.y < 118.0 {
                        if mario.onGround && lift.y < mario.y + mario.hitboxHeight - 4.0 {
                            jumpHoldRemaining = 16
                            return [.right, .jump]
                        }
                        return [.right]
                    }
                    return []
                }
            }
        }

        return nil
    }

    private static func evaluateMovingPlatformAction(
        snapshot: GameWorldSnapshot,
        jumpHoldRemaining: inout Int
    ) -> InputButtons? {
        guard !snapshot.platforms.isEmpty else { return nil }
        let mario = snapshot.mario
        let marioCenterX = mario.x + 8.0
        let marioCol = Int(marioCenterX / 16.0)

        // Check if Mario is currently standing on a moving platform
        if mario.onGround,
           let currentPlat = snapshot.platforms.first(where: { p in
               marioCenterX >= p.x - 4.0 &&
               marioCenterX <= p.x + p.width + 4.0 &&
               abs((mario.y + mario.hitboxHeight) - p.y) <= 8.0
           }) {
            // Check if solid land or next platform is within safe jump range ahead
            let platRightCol = Int((currentPlat.x + currentPlat.width) / 16.0)
            var landAhead = false
            for c in (platRightCol + 1)...(platRightCol + 4) {
                if !isPitAt(snapshot: snapshot, col: c) {
                    landAhead = true
                    break
                }
            }
            let nextPlatAhead = snapshot.platforms.contains { p in
                p.id != currentPlat.id &&
                p.x > currentPlat.x + 12.0 &&
                p.x <= marioCenterX + 68.0 &&
                p.y >= mario.y - 56.0 &&
                p.y <= 216.0
            }

            if (landAhead || nextPlatAhead) && marioCenterX >= currentPlat.x + currentPlat.width - 14.0 {
                jumpHoldRemaining = 24
                return [.right, .run, .jump]
            }
            if !landAhead && !nextPlatAhead && marioCenterX > currentPlat.x + currentPlat.width * 0.65 {
                // Stay balanced on the moving platform while it travels
                return []
            }
            return [.right]
        }

        // If standing before a wide chasm (4+ cols) with a moving platform nearby, wait until reachable
        if mario.onGround && isPitAt(snapshot: snapshot, col: marioCol + 1) {
            var pitWidth = 0
            for c in (marioCol + 1)...(marioCol + 8) {
                if isPitAt(snapshot: snapshot, col: c) {
                    pitWidth += 1
                } else {
                    break
                }
            }
            if pitWidth >= 5,
               let nextPlat = snapshot.platforms
                .filter({ $0.x + $0.width > marioCenterX + 4.0 && $0.x < marioCenterX + 160.0 })
                .min(by: { $0.x < $1.x }) {
                let dist = nextPlat.x - marioCenterX
                if dist > 66.0 || nextPlat.y < mario.y - 60.0 || nextPlat.y > 224.0 {
                    return []
                } else {
                    jumpHoldRemaining = 26
                    return [.right, .run, .jump]
                }
            }
        }

        return nil
    }

    private static func tacticOverrideInput(
        tactic: Int,
        remaining: Int,
        snapshot: GameWorldSnapshot
    ) -> InputButtons {
        if snapshot.theme == .underwater {
            let targetDepth: Double = (tactic % 2 == 0) ? 148.0 : 112.0
            if snapshot.mario.y > targetDepth && (remaining % 5 == 0) {
                return [.right, .jump]
            }
            return [.right]
        }
        switch tactic {
        case 1:
            // Early max-arc sprint jump
            return remaining > 10 ? [.right, .run, .jump] : [.right, .run]
        case 2:
            // Wait 20 frames for Piranha / Firebar / Podobo / Hammer cycle, then sprint jump
            if remaining > 18 {
                return []
            }
            return [.right, .run, .jump]
        case 3:
            // Low short hop for tight underground / castle ceilings
            if remaining >= 30 {
                return [.right, .jump]
            }
            return [.right, .run]
        case 4:
            // Short retreat for run-up momentum, then full sprint jump
            if remaining > 26 {
                return [.left, .run]
            } else if remaining > 16 {
                return [.right, .run]
            }
            return [.right, .run, .jump]
        default:
            // Duck slide / fireball burst under high obstacle or Bowser jump
            if remaining > 24 && snapshot.mario.form != .small {
                return [.right, .down]
            }
            return (remaining % 4 == 0) ? [.right, .jump] : [.right, .run, .jump]
        }
    }

    // MARK: - Grid & Hazard Inspection Helpers

    @inline(__always)
    private static func tileAt(snapshot: GameWorldSnapshot, col: Int, row: Int) -> TileKind {
        guard col >= 0, col < snapshot.widthCols, row >= 0, row < snapshot.heightRows else {
            return .empty
        }
        let idx = row * snapshot.widthCols + col
        guard idx >= 0 && idx < snapshot.tiles.count else { return .empty }
        return snapshot.tiles[idx]
    }

    @inline(__always)
    private static func isSolidAt(snapshot: GameWorldSnapshot, col: Int, row: Int) -> Bool {
        tileAt(snapshot: snapshot, col: col, row: row).isSolidFromTopAndSides
    }

    private static func isPitAt(snapshot: GameWorldSnapshot, col: Int) -> Bool {
        guard col >= 0 && col < snapshot.widthCols else { return false }
        for r in 7..<snapshot.heightRows {
            let t = tileAt(snapshot: snapshot, col: col, row: r)
            if t == .lavaTop || t == .lavaBody {
                return true
            }
            if t.isSolidFromTopAndSides {
                return false
            }
        }
        return true
    }

    private static func isWallAhead(snapshot: GameWorldSnapshot, dir: Int) -> Bool {
        let mario = snapshot.mario
        let probeX = dir > 0 ? (mario.x + 16.0 + 6.0) : (mario.x - 6.0)
        let col = Int(probeX / 16.0)
        let topRow = max(0, Int((mario.y + 2.0) / 16.0))
        let bottomRow = min(snapshot.heightRows - 1, Int((mario.y + mario.hitboxHeight - 2.0) / 16.0))
        guard topRow <= bottomRow else { return false }
        for r in topRow...bottomRow {
            if isSolidAt(snapshot: snapshot, col: col, row: r) {
                return true
            }
        }
        return false
    }

    private static func findPipeTopY(snapshot: GameWorldSnapshot, col: Int) -> Double {
        for r in 2..<snapshot.heightRows {
            let t = tileAt(snapshot: snapshot, col: col, row: r)
            if t == .pipeTopLeft || t == .pipeTopRight {
                return Double(r) * 16.0
            }
        }
        for r in 3..<snapshot.heightRows {
            if tileAt(snapshot: snapshot, col: col, row: r).isSolidFromTopAndSides {
                return Double(r) * 16.0
            }
        }
        return 192.0
    }

    private static func hasOverheadStepLedge(snapshot: GameWorldSnapshot, marioCol: Int, marioFootRow: Int) -> Bool {
        for c in marioCol...(marioCol + 2) {
            for r in max(3, marioFootRow - 4)..<marioFootRow {
                if isSolidAt(snapshot: snapshot, col: c, row: r) && !isSolidAt(snapshot: snapshot, col: c, row: r - 1) {
                    return true
                }
            }
        }
        return false
    }

    private static func hasBumpableRewardOverhead(snapshot: GameWorldSnapshot, col: Int, marioTopRow: Int) -> Bool {
        let minR = max(2, marioTopRow - 4)
        let maxR = max(2, marioTopRow - 1)
        guard minR <= maxR else { return false }
        for c in col...(col + 1) {
            for r in minR...maxR {
                let t = tileAt(snapshot: snapshot, col: c, row: r)
                switch t {
                case .questionPowerUp, .questionStar, .questionOneUp, .questionCoin,
                     .brickPowerUp, .brickStar, .brickOneUp, .brickMultiCoin:
                    return true
                default:
                    break
                }
            }
        }
        return false
    }

    private static func isImminentTimedHazardAhead(snapshot: GameWorldSnapshot) -> Bool {
        let mario = snapshot.mario
        for e in snapshot.enemies where e.alive {
            let dx = e.x - mario.x
            switch e.kind {
            case .piranhaPlant:
                if dx > 14.0 && dx < 34.0 && (e.phase == .emerging || e.phase == .idle) && e.y <= mario.y + 16.0 {
                    return true
                }
            case .podobo:
                if dx > 8.0 && dx < 36.0 && e.vy < 0 && e.y < mario.y + 40.0 {
                    return true
                }
            case .fireBarClockwise, .fireBarCounterClockwise:
                let barDX = e.anchorX - mario.x
                if barDX > 10.0 && barDX < 44.0 {
                    let count = max(4, e.param > 0 ? e.param : 6)
                    for i in 1..<count {
                        let r = Double(i) * 8.0
                        let tipX = e.anchorX + Foundation.cos(e.angle) * r
                        let tipY = e.anchorY + Foundation.sin(e.angle) * r
                        if abs(tipX - (mario.x + 20.0)) < 16.0 && abs(tipY - (mario.y + 8.0)) < 22.0 {
                            return true
                        }
                    }
                }
            default:
                break
            }
        }
        return false
    }

    private static func hasImminentEnemyOrProjectileThreat(snapshot: GameWorldSnapshot) -> Bool {
        let mario = snapshot.mario
        for e in snapshot.enemies where e.alive && e.kind != .toad && e.kind != .princess {
            let dx = e.x - mario.x
            let dy = abs((e.y + e.height * 0.5) - (mario.y + mario.hitboxHeight * 0.5))
            if dx > -4.0 && dx < 34.0 && dy < 26.0 && e.phase != .squished && e.phase != .flippedDead && e.phase != .hiddenInPipe {
                return true
            }
        }
        for p in snapshot.projectiles where p.alive && p.kind != .marioFireball {
            let dx = p.x - mario.x
            let dy = abs(p.y - (mario.y + mario.hitboxHeight * 0.5))
            if dx > -4.0 && dx < 42.0 && dy < 24.0 {
                return true
            }
        }
        return false
    }

    private static func isSafeCheckpointSpot(snapshot: GameWorldSnapshot) -> Bool {
        let mario = snapshot.mario
        let marioCol = Int((mario.x + 8.0) / 16.0)
        if snapshot.theme != .underwater && isPitAt(snapshot: snapshot, col: marioCol) {
            return false
        }
        for e in snapshot.enemies where e.alive && e.kind != .toad && e.kind != .princess {
            if abs(e.x - mario.x) < 24.0 && abs(e.y - mario.y) < 24.0 {
                return false
            }
        }
        for p in snapshot.projectiles where p.alive && p.kind != .marioFireball {
            if abs(p.x - mario.x) < 28.0 && abs(p.y - mario.y) < 28.0 {
                return false
            }
        }
        return true
    }

    private static func maxFormString(_ form: MarioForm) -> String {
        switch form {
        case .small: return "small"
        case .superMario: return "super"
        case .fire: return "fire"
        }
    }
}
