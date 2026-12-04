import Foundation

// MARK: - Lane L11: Deterministic Auto-Player & Closed-Loop 32-Stage Solver

public enum AutoPlayGoal: String, Sendable, Codable, CaseIterable {
    case clearLevel          // Fast stage clear (pits, pipes, lifts, enemies, flagpole or Bowser axe)
    case w1_1_landmarks      // World 1-1: col 21 power-up -> col 64 hidden 1-UP -> col 57 pipe -> col 163 exit -> col 198 flagpole
    case w1_2_warpZone       // World 1-2: ride end lift onto ceiling -> run right into WELCOME TO WARP ZONE! -> enter warp pipe
    case underwaterSwim      // Underwater (2-2 / 7-2 / 8-4 water): controlled pulse swimming avoiding coral, Bloopers & pits
    case castleMazeClear     // Castle mazes (4-4 / 7-4 / 8-4): navigate mazeCheckpoints & forward pipes, cut Bowser's axe
}

public struct AutoPlayReport: Sendable, Codable, Equatable {
    public let levelCode: String
    public let goal: AutoPlayGoal
    public let cleared: Bool
    public let framesUsed: Int
    public let finalScore: Int
    public let coinsCollected: Int
    public let maxMarioX: Double
    public let recordedInputs: [InputButtons]
    public let notes: [String]

    public init(
        levelCode: String,
        goal: AutoPlayGoal,
        cleared: Bool,
        framesUsed: Int,
        finalScore: Int,
        coinsCollected: Int,
        maxMarioX: Double,
        recordedInputs: [InputButtons],
        notes: [String]
    ) {
        self.levelCode = levelCode
        self.goal = goal
        self.cleared = cleared
        self.framesUsed = framesUsed
        self.finalScore = finalScore
        self.coinsCollected = coinsCollected
        self.maxMarioX = maxMarioX
        self.recordedInputs = recordedInputs
        self.notes = notes
    }
}

// MARK: - Internal Tactical & Search Structures

private struct TacticalContext {
    let levelDef: LevelDefinition?
    let lastInput: InputButtons
    let w1_1Phase: W11LandmarkPhase
    let leftCameraLocked: Bool
}

private enum W11LandmarkPhase: Sendable {
    case bumpPowerUpAt21
    case collectPowerUpAt21
    case bumpHiddenOneUpAt64
    case backtrackToPipe57
    case undergroundBonusRoom
    case sprintToFlagpole
}

private enum OverrideManeuver: Int, CaseIterable, Sendable {
    case immediateDashJump = 0
    case wait12ThenDashJump
    case wait24ThenDashJump
    case lateEdgeDashJump
    case backstepRunUpJump
    case doubleHopCadence
    case sprintLowUnderHazard
    case slowWalkHighJump
    case crouchSlideThenJump
    case wait36ThenDashJump
    case wait20ThenSprintLow
    case wait48ThenSprintLow

    func input(stepOffset: Int, snapshot: GameWorldSnapshot, lastInput: InputButtons) -> InputButtons {
        let theme = snapshot.theme
        if theme == .underwater {
            switch self {
            case .immediateDashJump, .backstepRunUpJump:
                return (stepOffset % 5 == 0 && !lastInput.contains(.jump)) ? [.right, .jump] : [.right]
            case .wait12ThenDashJump, .slowWalkHighJump:
                if stepOffset < 10 { return (stepOffset % 4 == 0 && !lastInput.contains(.jump)) ? [.jump] : [] }
                return (stepOffset % 6 == 0 && !lastInput.contains(.jump)) ? [.right, .jump] : [.right]
            case .sprintLowUnderHazard, .crouchSlideThenJump:
                return [.right]
            default:
                if stepOffset < 16 { return [] }
                return (stepOffset % 7 == 0 && !lastInput.contains(.jump)) ? [.right, .jump] : [.right]
            }
        }

        // Release .jump while descending airborne so landing on falling/narrow platforms always re-arms a crisp 0->1 jump edge!
        @inline(__always)
        func trimAirborneDescentJump(_ raw: InputButtons) -> InputButtons {
            if !snapshot.mario.onGround && snapshot.mario.vy >= 0.0 {
                return raw.subtracting(.jump)
            }
            return raw
        }

        switch self {
        case .immediateDashJump:
            if stepOffset == 0 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 26 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .wait12ThenDashJump:
            if stepOffset < 12 { return (snapshot.mario.vx > 0.25 && MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot)) ? [.left] : [] }
            if stepOffset == 12 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 38 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .wait24ThenDashJump:
            if stepOffset < 24 { return (snapshot.mario.vx > 0.25 && MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot)) ? [.left] : [] }
            if stepOffset == 24 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 50 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .lateEdgeDashJump:
            if stepOffset < 8 { return [.right, .run] }
            if stepOffset == 8 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 34 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .backstepRunUpJump:
            if stepOffset < 12 {
                // Guard against backing off a narrow island or pit under unlocked bidirectional camera!
                return MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot, allowStepDownRows: 0) ? [.left, .run] : []
            }
            if stepOffset < 24 { return [.right, .run] }
            if stepOffset == 24 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 50 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .doubleHopCadence:
            if stepOffset == 0 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 6 { return trimAirborneDescentJump([.right, .run, .jump]) }
            if stepOffset <= 18 { return [.right, .run] }
            if stepOffset <= 44 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .sprintLowUnderHazard:
            return [.right, .run]

        case .slowWalkHighJump:
            if stepOffset == 0 && lastInput.contains(.jump) { return [.right] }
            if stepOffset <= 26 { return trimAirborneDescentJump([.right, .jump]) }
            return [.right]

        case .crouchSlideThenJump:
            if stepOffset < 10 { return [.right, .run] }
            if stepOffset < 18 { return [.down] }
            if stepOffset == 18 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 42 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .wait36ThenDashJump:
            if stepOffset < 36 { return (snapshot.mario.vx > 0.25 && MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot)) ? [.left] : [] }
            if stepOffset == 36 && lastInput.contains(.jump) { return [.right, .run] }
            if stepOffset <= 62 { return trimAirborneDescentJump([.right, .run, .jump]) }
            return [.right, .run]

        case .wait20ThenSprintLow:
            if stepOffset < 20 { return (snapshot.mario.vx > 0.25 && MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot)) ? [.left] : [] }
            return [.right, .run]

        case .wait48ThenSprintLow:
            if stepOffset < 48 { return (snapshot.mario.vx > 0.25 && MarioAutoPlayer.canStepLeftSafely(snapshot: snapshot)) ? [.left] : [] }
            return [.right, .run]
        }
    }

    var durationFrames: Int {
        switch self {
        case .wait48ThenSprintLow: return 80
        case .wait36ThenDashJump: return 64
        case .wait20ThenSprintLow: return 52
        case .wait24ThenDashJump, .backstepRunUpJump: return 52
        case .doubleHopCadence, .crouchSlideThenJump: return 46
        case .wait12ThenDashJump: return 40
        default: return 32
        }
    }
}

private struct ReplayCheckpoint {
    let state: ExactSimulationSnapshot
    let lastInput: InputButtons
    let inputCount: Int
    let marioX: Double
    let subAreaID: Int?
    let failCount: Int
}

// MARK: - Public MarioAutoPlayer API

public enum MarioAutoPlayer {

    /// Stateless per-frame tactical decision engine based purely on `GameWorldSnapshot`.
    public static func decideNextInput(
        snapshot: GameWorldSnapshot,
        goal: AutoPlayGoal,
        frame: Int
    ) -> InputButtons {
        let inferredLast: InputButtons = []
        let pinnedLeft = (snapshot.cameraX > 1.0 && snapshot.mario.x <= snapshot.cameraX + 2.0)
        let w11Phase = inferStatelessW11Phase(snapshot: snapshot, goal: goal, leftCameraLocked: pinnedLeft)
        let ctx = TacticalContext(
            levelDef: nil,
            lastInput: inferredLast,
            w1_1Phase: w11Phase,
            leftCameraLocked: pinnedLeft
        )
        return decideWithContext(snapshot: snapshot, goal: goal, frame: frame, context: ctx, statelessEdgePulse: true)
    }

    /// Deterministic closed-loop solver over `GameSimulation` with lookahead rollout & prefix-replay backtracking.
    public static func runClosedLoop(
        levels: [LevelID: LevelDefinition],
        level: LevelID,
        goal: AutoPlayGoal = .clearLevel,
        maxFrames: Int = 9000
    ) -> AutoPlayReport {
        let frameLimit = max(1, maxFrames)
        let sim = GameSimulation(levels: levels, startingLevel: level, topScore: 0)
        sim.warpToLevel(level, preserveForm: false)
        if sim.currentSnapshot.sceneMode == .titleScreen {
            sim.startNewGame(from: level, twoPlayer: false)
        }

        let targetLevelDef = levels[level]
        var recordedInputs: [InputButtons] = []
        recordedInputs.reserveCapacity(min(frameLimit, 4096))

        var checkpoints: [ReplayCheckpoint] = [
            ReplayCheckpoint(
                state: sim.saveExactSnapshot(),
                lastInput: [],
                inputCount: 0,
                marioX: sim.currentSnapshot.mario.x,
                subAreaID: sim.currentSnapshot.subAreaID,
                failCount: 0
            )
        ]

        var notes: [String] = []
        var maxMarioX: Double = sim.currentSnapshot.mario.x
        var bestProgressX: Double = sim.currentSnapshot.mario.x
        var prevMainMarioX: Double = sim.currentSnapshot.mario.x
        var framesSinceProgress: Int = 0
        var lastSubAreaID: Int? = sim.currentSnapshot.subAreaID
        var lastInput: InputButtons = []

        // World 1-1 landmark state machine tracking
        var w11Bumped21 = false
        var w11CollectedPowerUp = false
        var w11Bumped64 = false
        var w11EnteredBonusRoom = false
        var w11ExitedAt163 = false

        // Active override maneuver after rollback
        var activeManeuver: OverrideManeuver? = nil
        var maneuverStep: Int = 0
        var rollbacksUsed: Int = 0
        let maxRollbacks: Int = 280
        var totalSimSteps: Int = 0
        let maxTotalSimSteps: Int = max(frameLimit * 48, 480_000)

        var cleared = false
        var victoryLatched = false

        while recordedInputs.count < frameLimit && totalSimSteps < maxTotalSimSteps {
            let snap = sim.currentSnapshot
            let currentFrame = recordedInputs.count

            // Track maximum X reached on the target level's main map
            if snap.levelID == level && snap.subAreaID == nil {
                if snap.mario.x > maxMarioX {
                    maxMarioX = snap.mario.x
                }
            }

            // Detect warp completion (e.g. World 1-2 Warp Zone jumping to World 4-1 / 3-1 / 2-1, or next stage transition)
            if snap.levelID != level {
                cleared = true
                notes.append("Transitioned to WORLD \(snap.levelID.code) at frame \(currentFrame)")
                break
            }

            // Update World 1-1 landmark milestones
            if level == .w1_1 && goal == .w1_1_landmarks {
                if snap.subAreaID == nil {
                    if !w11Bumped21 && snap.tiles.indices.contains(9 * snap.widthCols + 21) &&
                       snap.tiles[9 * snap.widthCols + 21] == .usedBlock {
                        w11Bumped21 = true
                        notes.append("Bumped col 21 power-up block at frame \(currentFrame)")
                    }
                    if w11Bumped21 && !w11CollectedPowerUp && snap.mario.form != .small {
                        w11CollectedPowerUp = true
                        notes.append("Collected Super Mushroom -> \(snap.mario.form.rawValue) at frame \(currentFrame)")
                    }
                    if !w11Bumped64 {
                        let anyHiddenLeft = (7...10).contains { r in
                            let idx = r * snap.widthCols + 64
                            return snap.tiles.indices.contains(idx) && snap.tiles[idx] == .hiddenOneUp
                        }
                        if !anyHiddenLeft {
                            w11Bumped64 = true
                            notes.append("Triggered col 64 hidden 1-UP block at frame \(currentFrame)")
                        }
                    }
                    if w11EnteredBonusRoom && !w11ExitedAt163 && snap.mario.x >= 160.0 * 16.0 {
                        w11ExitedAt163 = true
                        notes.append("Emerged from bonus exit pipe near col \(Int(snap.mario.x / 16.0)) at frame \(currentFrame)")
                    }
                } else if !w11EnteredBonusRoom {
                    w11EnteredBonusRoom = true
                    notes.append("Entered col 57 underground secret coin room at frame \(currentFrame)")
                }
            }

            // Latch stage victory sequences (flagpole grab or Bowser axe touch)
            if !victoryLatched &&
               (snap.sceneMode == .flagpoleSequence ||
                snap.sceneMode == .bowserDefeatSequence ||
                snap.sceneMode == .princessEnding) {
                victoryLatched = true
                notes.append("Entered \(snap.sceneMode.rawValue) at frame \(currentFrame) (x=\(Int(snap.mario.x)))")
            }

            // Check failure conditions (death, game over, maze loop-back, or prolonged stall)
            let isDeadOrFailed = (snap.sceneMode == .dying || snap.sceneMode == .gameOver || snap.sceneMode == .timeUp)
            let loopedBackwardInMaze = !victoryLatched &&
                snap.sceneMode == .playing &&
                snap.subAreaID == nil &&
                lastSubAreaID == nil &&
                (prevMainMarioX - snap.mario.x > 160.0)

            if snap.subAreaID == nil {
                prevMainMarioX = snap.mario.x
            }

            if snap.subAreaID != lastSubAreaID {
                lastSubAreaID = snap.subAreaID
                bestProgressX = snap.mario.x
                prevMainMarioX = snap.mario.x
                framesSinceProgress = 0
                checkpoints.append(
                    ReplayCheckpoint(
                        state: sim.saveExactSnapshot(),
                        lastInput: lastInput,
                        inputCount: recordedInputs.count,
                        marioX: snap.mario.x,
                        subAreaID: snap.subAreaID,
                        failCount: 0
                    )
                )
            } else if snap.sceneMode == .playing {
                let advancingBacktrackW11 = (level == .w1_1 && goal == .w1_1_landmarks && w11Bumped64 && !w11EnteredBonusRoom)
                if advancingBacktrackW11 {
                    framesSinceProgress = 0
                } else if snap.mario.x > bestProgressX + 6.0 {
                    bestProgressX = snap.mario.x
                    framesSinceProgress = 0
                } else {
                    framesSinceProgress += 1
                }
            }

            let isStalled = !victoryLatched && snap.sceneMode == .playing && framesSinceProgress >= 165

            if (isDeadOrFailed || loopedBackwardInMaze || isStalled) && rollbacksUsed < maxRollbacks {
                rollbacksUsed += 1
                let c = Int(floor((snap.mario.x + 8.0) / 16.0))
                let r = Int(floor((snap.mario.y + snap.mario.hitboxHeight - 1.0) / 16.0))
                if (rollbacksUsed <= 3 || c >= 140 || snap.subAreaID != nil) && notes.count < 16 {
                    notes.append("rb#\(rollbacksUsed) f=\(currentFrame) col=\(c) row=\(r) sub=\(snap.subAreaID ?? -1) dead=\(isDeadOrFailed) loop=\(loopedBackwardInMaze) stall=\(isStalled)")
                }

                // Select rollback checkpoint with sufficient run-up before the hazard
                while checkpoints.count > 1 {
                    let top = checkpoints[checkpoints.count - 1]
                    let tooClose = (recordedInputs.count - top.inputCount) < 28
                    let exhausted = top.failCount >= OverrideManeuver.allCases.count
                    if tooClose || exhausted {
                        checkpoints.removeLast()
                    } else {
                        break
                    }
                }

                let chosenIdx = checkpoints.count - 1
                let cp = checkpoints[chosenIdx]
                checkpoints[chosenIdx] = ReplayCheckpoint(
                    state: cp.state,
                    lastInput: cp.lastInput,
                    inputCount: cp.inputCount,
                    marioX: cp.marioX,
                    subAreaID: cp.subAreaID,
                    failCount: cp.failCount + 1
                )

                if cp.inputCount < recordedInputs.count {
                    recordedInputs.removeSubrange(cp.inputCount...)
                }
                sim.restoreExactSnapshot(cp.state)
                lastInput = cp.lastInput

                let restoredSnap = sim.currentSnapshot
                bestProgressX = restoredSnap.mario.x
                prevMainMarioX = restoredSnap.mario.x
                lastSubAreaID = restoredSnap.subAreaID
                framesSinceProgress = 0
                victoryLatched = false

                // Evaluate candidate maneuvers on a 48-frame lookahead probe to pick the highest-scoring trajectory
                let picked = pickBestManeuver(
                    levels: levels,
                    level: level,
                    levelDef: targetLevelDef,
                    goal: goal,
                    prefixState: sim.saveExactSnapshot(),
                    lastInput: lastInput,
                    attemptOffset: cp.failCount,
                    stepBudgetCounter: &totalSimSteps
                )
                activeManeuver = picked
                maneuverStep = 0
                continue
            }

            // Record periodic safe checkpoints during normal play (only when aligned with required maze corridor if inside a castle maze)
            let onValidMazeCorridor: Bool = {
                guard snap.subAreaID == nil, let def = targetLevelDef, !def.mazeCheckpoints.isEmpty else { return true }
                let mCol = Int(floor((snap.mario.x + 8.0) / 16.0))
                guard let cp = def.mazeCheckpoints.filter({ $0.maxRow > 2 }).sorted(by: { $0.checkCol < $1.checkCol }).first(where: { $0.checkCol >= mCol && ($0.checkCol - mCol) <= 48 }) else {
                    return true
                }
                let fRow = Int(floor((snap.mario.y + snap.mario.hitboxHeight - 2.0) / 16.0))
                return (cp.minRow...cp.maxRow).contains(fRow)
            }()
            if !victoryLatched,
               onValidMazeCorridor,
               snap.sceneMode == .playing,
               (snap.mario.onGround || snap.theme == .underwater),
               let lastCP = checkpoints.last {
                if (recordedInputs.count - lastCP.inputCount) >= 50 &&
                   (snap.mario.x >= lastCP.marioX + 24.0 || snap.subAreaID != lastCP.subAreaID) {
                    checkpoints.append(
                        ReplayCheckpoint(
                            state: sim.saveExactSnapshot(),
                            lastInput: lastInput,
                            inputCount: recordedInputs.count,
                            marioX: snap.mario.x,
                            subAreaID: snap.subAreaID,
                            failCount: 0
                        )
                    )
                    if checkpoints.count > 24 {
                        checkpoints.removeFirst()
                    }
                }
            }

            // Compute next frame input (either active override maneuver or full tactical policy)
            let nextBtn: InputButtons
            if let maneuver = activeManeuver {
                nextBtn = maneuver.input(stepOffset: maneuverStep, snapshot: snap, lastInput: lastInput)
                maneuverStep += 1
                if maneuverStep >= maneuver.durationFrames {
                    activeManeuver = nil
                }
            } else {
                let w11Phase = resolveW11Phase(
                    snap: snap,
                    goal: goal,
                    bumped21: w11Bumped21,
                    collectedPowerUp: w11CollectedPowerUp,
                    bumped64: w11Bumped64,
                    enteredBonus: w11EnteredBonusRoom,
                    leftCameraLocked: sim.classicOneWayCamera
                )
                let ctx = TacticalContext(
                    levelDef: levels[snap.levelID],
                    lastInput: lastInput,
                    w1_1Phase: w11Phase,
                    leftCameraLocked: sim.classicOneWayCamera
                )
                nextBtn = decideWithContext(
                    snapshot: snap,
                    goal: goal,
                    frame: currentFrame,
                    context: ctx,
                    statelessEdgePulse: false
                )
            }

            let out = sim.step(input: nextBtn)
            recordedInputs.append(nextBtn)
            lastInput = nextBtn
            totalSimSteps += 1

            if sim.currentSnapshot.levelID == level && sim.currentSnapshot.subAreaID == nil {
                if sim.currentSnapshot.mario.x > maxMarioX {
                    maxMarioX = sim.currentSnapshot.mario.x
                }
            }

            if out.levelCompleted || out.gameCleared {
                cleared = true
                notes.append("Completed stage \(level.code) in \(recordedInputs.count) frames (score=\(sim.currentSnapshot.score))")
                break
            }

            if sim.currentSnapshot.levelID != level {
                cleared = true
                notes.append("Warped/advanced from \(level.code) to \(sim.currentSnapshot.levelID.code) in \(recordedInputs.count) frames")
                break
            }
        }

        // If frame budget expired right inside flagpole/Bowser ending cutscene, still recognize stage victory
        if !cleared && victoryLatched {
            cleared = true
            notes.append("Reached victory sequence prior to frame cap (\(recordedInputs.count) frames)")
        }

        if rollbacksUsed > 0 {
            notes.append("Used \(rollbacksUsed) deterministic lookahead rollback(s)")
        }

        let finalSnap = sim.currentSnapshot
        return AutoPlayReport(
            levelCode: level.code,
            goal: goal,
            cleared: cleared,
            framesUsed: recordedInputs.count,
            finalScore: finalSnap.score,
            coinsCollected: finalSnap.coins,
            maxMarioX: maxMarioX,
            recordedInputs: recordedInputs,
            notes: notes
        )
    }

    // MARK: - Lookahead Rollout Evaluator

    private static func pickBestManeuver(
        levels: [LevelID: LevelDefinition],
        level: LevelID,
        levelDef: LevelDefinition?,
        goal: AutoPlayGoal,
        prefixState: ExactSimulationSnapshot,
        lastInput: InputButtons,
        attemptOffset: Int,
        stepBudgetCounter: inout Int
    ) -> OverrideManeuver {
        let all = OverrideManeuver.allCases
        let baseSnap = prefixState.currentSnapshot
        let probe = GameSimulation(levels: levels, startingLevel: level, topScore: baseSnap.topScore)

        var scoredCandidates: [(candidate: OverrideManeuver, score: Double)] = []
        scoredCandidates.reserveCapacity(all.count)

        // Evaluate all diverse candidates on an 84-frame lookahead and rank descending so each retry explores a distinct maneuver
        for idx in 0..<all.count {
            let candidate = all[idx]
            probe.restoreExactSnapshot(prefixState)
            var prevBtn = lastInput
            var survived = true
            var hitVictory = false
            var victoryStep = 84
            var loopedBack = false
            var maxProbeX = baseSnap.mario.x
            let horizon = max(candidate.durationFrames + 32, 84)

            for step in 0..<horizon {
                let ps = probe.currentSnapshot
                if ps.levelID != level ||
                   ps.sceneMode == .flagpoleSequence ||
                   ps.sceneMode == .bowserDefeatSequence ||
                   ps.sceneMode == .princessEnding {
                    hitVictory = true
                    victoryStep = step
                    break
                }
                if ps.sceneMode == .dying || ps.sceneMode == .gameOver || ps.sceneMode == .timeUp {
                    survived = false
                    break
                }

                let btn: InputButtons
                if step < candidate.durationFrames {
                    btn = candidate.input(stepOffset: step, snapshot: ps, lastInput: prevBtn)
                } else {
                    let ctx = TacticalContext(
                        levelDef: levelDef,
                        lastInput: prevBtn,
                        w1_1Phase: .sprintToFlagpole,
                        leftCameraLocked: probe.classicOneWayCamera
                    )
                    btn = decideWithContext(snapshot: ps, goal: goal, frame: ps.frameIndex, context: ctx, statelessEdgePulse: false)
                }

                let out = probe.step(input: btn)
                prevBtn = btn
                stepBudgetCounter += 1

                if probe.currentSnapshot.subAreaID == baseSnap.subAreaID {
                    maxProbeX = max(maxProbeX, probe.currentSnapshot.mario.x)
                    if baseSnap.mario.x - probe.currentSnapshot.mario.x > 72.0 {
                        loopedBack = true
                        break
                    }
                }
                if out.levelCompleted || out.gameCleared {
                    hitVictory = true
                    victoryStep = step
                    break
                }
            }

            let endSnap = probe.currentSnapshot
            var score = (endSnap.mario.x - baseSnap.mario.x) * 2.0 + (maxProbeX - baseSnap.mario.x)
            if hitVictory { score += 50_000.0 + Double(max(0, 84 - victoryStep)) * 120.0 }
            if !survived { score -= 25_000.0 }
            if loopedBack { score -= 32_000.0 }
            if endSnap.subAreaID != baseSnap.subAreaID { score += 2_500.0 }

            // Reward alignment with upcoming castle maze corridor row (skipping maxRow <= 2 unconditional pipe sentinels)
            if let def = levelDef, endSnap.subAreaID == nil, !def.mazeCheckpoints.isEmpty {
                let mCol = Int(floor((endSnap.mario.x + 8.0) / 16.0))
                if let nextCP = def.mazeCheckpoints.filter({ $0.maxRow > 2 }).sorted(by: { $0.checkCol < $1.checkCol }).first(where: { $0.checkCol >= mCol }) {
                    let feetRow = Int(floor((endSnap.mario.y + endSnap.mario.hitboxHeight - 2.0) / 16.0))
                    if (nextCP.minRow...nextCP.maxRow).contains(feetRow) {
                        score += 480.0
                    } else {
                        let targetMidRow = Double(nextCP.minRow + nextCP.maxRow) * 0.5
                        score -= abs(Double(feetRow) - targetMidRow) * 52.0
                    }
                }
            }

            scoredCandidates.append((candidate, score))
        }

        scoredCandidates.sort { $0.score > $1.score }
        let pickRank = max(0, attemptOffset - 1) % max(1, scoredCandidates.count)
        return scoredCandidates[pickRank].candidate
    }

    // MARK: - Core Tactical Policy Engine

    private static func decideWithContext(
        snapshot: GameWorldSnapshot,
        goal: AutoPlayGoal,
        frame: Int,
        context: TacticalContext,
        statelessEdgePulse: Bool
    ) -> InputButtons {
        switch snapshot.sceneMode {
        case .titleScreen:
            return (frame % 4 == 0) ? [.start] : []
        case .paused:
            return (frame % 4 == 0) ? [.pause] : []
        case .vineClimbing:
            return [.up]
        case .levelIntro, .transformFreeze, .pipeTransition,
             .flagpoleSequence, .bowserDefeatSequence, .princessEnding,
             .dying, .timeUp, .gameOver:
            return []
        case .playing:
            break
        }

        // Helper ensuring clean 0 -> 1 rising edge on .jump when Mario is grounded
        func emitJump(_ base: InputButtons) -> InputButtons {
            if snapshot.mario.onGround {
                if context.lastInput.contains(.jump) {
                    return base.subtracting(.jump)
                }
                if statelessEdgePulse && (frame % 10 == 9) {
                    return base.subtracting(.jump)
                }
            }
            return base.union(.jump)
        }

        // 1. Specialized World 1-1 Landmarks Mode
        if goal == .w1_1_landmarks && snapshot.levelID == .w1_1 {
            if let special = decideW11Landmarks(
                snapshot: snapshot,
                frame: frame,
                phase: context.w1_1Phase,
                emitJump: emitJump
            ) {
                return special
            }
        }

        // 2. Specialized World 1-2 Warp Zone Ceiling Run Mode
        if goal == .w1_2_warpZone && snapshot.levelID == .w1_2 {
            if let warpBtn = decideW12WarpZone(
                snapshot: snapshot,
                frame: frame,
                levelDef: context.levelDef,
                emitJump: emitJump
            ) {
                return warpBtn
            }
        }

        // 3. Sub-Area Bonus / Pipe Exit Handling
        if snapshot.subAreaID != nil {
            if let subBtn = decideSubAreaNavigation(
                snapshot: snapshot,
                frame: frame,
                levelDef: context.levelDef,
                goal: goal,
                lastInput: context.lastInput,
                emitJump: emitJump
            ) {
                return subBtn
            }
        }

        // 4. Underwater Swimming Controller (2-2, 7-2, 8-4 underwater room, or explicit .underwaterSwim)
        if snapshot.theme == .underwater {
            return decideUnderwaterSwim(
                snapshot: snapshot,
                frame: frame,
                levelDef: context.levelDef,
                lastInput: context.lastInput,
                statelessEdgePulse: statelessEdgePulse
            )
        }

        // 5. Mandatory Forward Pipe Entry (e.g. 8-4 pipe maze, or stages requiring pipe exit)
        if let pipeBtn = decideMandatoryPipeEntry(
            snapshot: snapshot,
            levelDef: context.levelDef,
            goal: goal,
            leftCameraLocked: context.leftCameraLocked,
            emitJump: emitJump
        ) {
            return pipeBtn
        }

        // 6. Standard Overworld / Athletic / Underground / Castle Tactical Controller
        return decideGroundAndCastleNavigation(
            snapshot: snapshot,
            goal: goal,
            frame: frame,
            context: context,
            emitJump: emitJump
        )
    }

    // MARK: - World 1-1 Landmark State Machine

    private static func inferStatelessW11Phase(
        snapshot: GameWorldSnapshot,
        goal: AutoPlayGoal,
        leftCameraLocked: Bool
    ) -> W11LandmarkPhase {
        guard goal == .w1_1_landmarks && snapshot.levelID == .w1_1 else {
            return .sprintToFlagpole
        }
        if snapshot.subAreaID != nil {
            return .undergroundBonusRoom
        }
        if snapshot.mario.x >= 140.0 * 16.0 {
            return .sprintToFlagpole
        }
        let col21Idx = 9 * snapshot.widthCols + 21
        let bumped21 = snapshot.tiles.indices.contains(col21Idx) && snapshot.tiles[col21Idx] == .usedBlock
        if !bumped21 && snapshot.mario.x < 24.0 * 16.0 {
            return .bumpPowerUpAt21
        }
        if bumped21 && snapshot.mario.form == .small && snapshot.items.contains(where: { $0.alive && $0.kind == .superMushroom }) {
            return .collectPowerUpAt21
        }
        let hasHidden64 = (7...10).contains { r in
            let idx = r * snapshot.widthCols + 64
            return snapshot.tiles.indices.contains(idx) && snapshot.tiles[idx] == .hiddenOneUp
        }
        if hasHidden64 && snapshot.mario.x < 68.0 * 16.0 {
            return .bumpHiddenOneUpAt64
        }
        if !hasHidden64 && snapshot.mario.x <= 72.0 * 16.0 && (!leftCameraLocked || (57.0 * 16.0 + 16.0) >= snapshot.cameraX) {
            return .backtrackToPipe57
        }
        return .sprintToFlagpole
    }

    private static func resolveW11Phase(
        snap: GameWorldSnapshot,
        goal: AutoPlayGoal,
        bumped21: Bool,
        collectedPowerUp: Bool,
        bumped64: Bool,
        enteredBonus: Bool,
        leftCameraLocked: Bool
    ) -> W11LandmarkPhase {
        guard goal == .w1_1_landmarks && snap.levelID == .w1_1 else {
            return .sprintToFlagpole
        }
        if snap.subAreaID != nil {
            return .undergroundBonusRoom
        }
        if enteredBonus || snap.mario.x >= 76.0 * 16.0 {
            return .sprintToFlagpole
        }
        if !bumped21 && snap.mario.x < 25.0 * 16.0 {
            return .bumpPowerUpAt21
        }
        if bumped21 && !collectedPowerUp &&
           snap.items.contains(where: { $0.alive && ($0.kind == .superMushroom || $0.kind == .fireFlower) && abs($0.x - snap.mario.x) < 96.0 }) {
            return .collectPowerUpAt21
        }
        if !bumped64 {
            return .bumpHiddenOneUpAt64
        }
        // Under default smooth bidirectional camera, col 57 pipe is always reachable; under classicOneWayCamera, guard cameraX <= 932
        if !leftCameraLocked || snap.cameraX <= 932.0 {
            return .backtrackToPipe57
        }
        return .sprintToFlagpole
    }

    private static func decideW11Landmarks(
        snapshot: GameWorldSnapshot,
        frame: Int,
        phase: W11LandmarkPhase,
        emitJump: (InputButtons) -> InputButtons
    ) -> InputButtons? {
        let mario = snapshot.mario
        let feetY = mario.y + mario.hitboxHeight

        switch phase {
        case .bumpPowerUpAt21:
            let targetX = 21.0 * 16.0
            // Dodge or hop first Goomba near col 19..22 while approaching col 21
            if let threat = snapshot.enemies.first(where: {
                $0.alive && $0.phase != .squished && $0.phase != .flippedDead &&
                ($0.x - mario.x) > -6.0 && ($0.x - mario.x) < 24.0 &&
                abs(($0.y + $0.height) - feetY) <= 18.0
            }) {
                if mario.onGround && threat.x > mario.x {
                    return emitJump([.right])
                }
            }
            if mario.x < targetX - 6.0 {
                if !mario.onGround && mario.vy < 0 { return [.right, .jump] }
                return [.right]
            } else if mario.x > targetX + 8.0 {
                return [.left]
            } else {
                if mario.onGround {
                    return emitJump([])
                }
                return (mario.vy < 0) ? [.jump] : []
            }

        case .collectPowerUpAt21:
            if let shroom = snapshot.items.first(where: { $0.alive && ($0.kind == .superMushroom || $0.kind == .fireFlower) }) {
                if shroom.emerging {
                    return (mario.x < shroom.x + 12.0) ? [.right] : []
                }
                if shroom.x > mario.x + 6.0 {
                    return mario.onGround && isSolidWallAhead(snapshot: snapshot, dir: 1)
                        ? emitJump([.right, .run])
                        : [.right, .run]
                } else if shroom.x < mario.x - 6.0 && canStepLeftSafely(snapshot: snapshot) {
                    return [.left, .run]
                }
                return []
            }
            return nil

        case .bumpHiddenOneUpAt64:
            let targetX = 63.5 * 16.0 // 1016.0 (mario.x + 13.5 = 1029.5 -> hits col 64!)
            if mario.x < targetX - 36.0 {
                // Normal obstacle jumping over pipes at cols 28, 38, 46, 57
                return nil
            }
            if mario.x < targetX - 2.0 {
                // Controlled walk onto col 63.5 without overshooting past 1024
                if mario.onGround && isSolidWallAhead(snapshot: snapshot, dir: 1) {
                    return emitJump([.right])
                }
                if !mario.onGround && mario.vy < 0 {
                    return [.right, .jump]
                }
                return (mario.vx > 1.0) ? [] : [.right]
            } else if mario.x > targetX + 8.0 {
                return canStepLeftSafely(snapshot: snapshot) ? [.left] : emitJump([.left, .run])
            } else {
                if mario.onGround {
                    if abs(mario.vx) > 0.25 {
                        return []
                    }
                    return emitJump([])
                }
                return (mario.vy < 0) ? [.jump] : []
            }

        case .backtrackToPipe57:
            let pipeLeftX = 57.0 * 16.0 // 912.0
            let pipeTopY = 9.0 * 16.0   // 144.0
            let pipeCenterMarioX = pipeLeftX + 8.0 // 920.0
            let marioCenterX = mario.x + 8.0
            let footRow = max(0, min(snapshot.heightRows - 1, Int(floor((feetY - 1.0) / 16.0))))
            let leftFootCol = max(0, Int(floor(mario.x / 16.0)))

            // Check if already standing on top of col 57..58 pipe!
            if mario.onGround &&
               abs(feetY - pipeTopY) <= 6.0 &&
               marioCenterX >= pipeLeftX + 4.0 &&
               marioCenterX <= pipeLeftX + 28.0 {
                if abs(mario.vx) > 1.1 {
                    return brakeInPlaceSafely(snapshot: snapshot)
                }
                return [.down]
            }

            // Collect 1-UP mushroom if it popped right next to us (without crossing col 68 pit!)
            if let oneUp = snapshot.items.first(where: { $0.alive && $0.kind == .oneUpMushroom && !$0.emerging }),
               oneUp.x <= 66.0 * 16.0 && oneUp.x >= snapshot.cameraX + 4.0 && abs(oneUp.x - mario.x) < 28.0 {
                return (oneUp.x >= mario.x) ? [.right] : (canStepLeftSafely(snapshot: snapshot) ? [.left] : [])
            }

            // Guard against left-side pit (e.g. if Mario crossed cols 69..70 pit and is jumping back left)
            if mario.onGround && leftFootCol > 1 && isPitAt(snapshot: snapshot, col: leftFootCol - 1, belowRow: footRow + 1) {
                return emitJump([.left, .run])
            }

            // Controlled walk/jump onto pipe 57..58 (right wall at 944) without .run overshoot!
            if mario.x > 942.0 && mario.x < 970.0 {
                if mario.onGround {
                    return emitJump([.left])
                }
                return (mario.vy < 0 && feetY > pipeTopY - 8.0) ? [.left, .jump] : [.left]
            }

            if !mario.onGround {
                let dirBtn: InputButtons = (mario.x > pipeCenterMarioX + 5.0) ? [.left] : (mario.x < pipeCenterMarioX - 5.0 ? [.right] : [])
                return (mario.vy < 0 && feetY > pipeTopY - 8.0) ? dirBtn.union(.jump) : dirBtn
            }

            if mario.x > pipeCenterMarioX + 6.0 {
                if isSolidWallAhead(snapshot: snapshot, dir: -1) {
                    return emitJump([.left])
                }
                return (mario.x > pipeLeftX + 60.0) ? [.left, .run] : [.left]
            } else if mario.x < pipeCenterMarioX - 6.0 {
                if isSolidWallAhead(snapshot: snapshot, dir: 1) && feetY > pipeTopY + 2.0 {
                    return emitJump([.right])
                }
                return [.right]
            } else {
                return [.down]
            }

        case .undergroundBonusRoom:
            // Run right through underground coin room & push into right side-pipe mouth
            let col = Int(floor((mario.x + 8.0) / 16.0))
            let hasOverheadCoins = (4...9).contains { r in
                tileAt(snapshot, col: col + 1, row: r) == .coinTile
            }
            if mario.onGround && col < 11 && (isSolidWallAhead(snapshot: snapshot, dir: 1) || hasOverheadCoins) {
                return emitJump([.right, .run])
            }
            if !mario.onGround && mario.vy < 0 {
                return [.right, .run, .jump]
            }
            return [.right, .run]

        case .sprintToFlagpole:
            return nil
        }
    }

    // MARK: - World 1-2 Ceiling Warp Zone Controller

    private static func decideW12WarpZone(
        snapshot: GameWorldSnapshot,
        frame: Int,
        levelDef: LevelDefinition?,
        emitJump: (InputButtons) -> InputButtons
    ) -> InputButtons? {
        let mario = snapshot.mario
        let feetY = mario.y + mario.hitboxHeight
        let marioCenterX = mario.x + 8.0

        // Locate Warp Zone pipes (warpWorld != nil) from LevelDefinition or banners
        let activePipes: [PipeTrigger]
        if let subID = snapshot.subAreaID,
           let sub = levelDef?.subAreas.first(where: { $0.id == subID }) {
            activePipes = sub.pipes
        } else {
            activePipes = levelDef?.pipes ?? []
        }

        let warpPipes = activePipes.filter { $0.warpWorld != nil }.sorted { $0.col < $1.col }

        if let firstWarp = warpPipes.first {
            let firstWarpLeftX = Double(firstWarp.col * 16)

            // 1. Running along the ceiling roof (rows 0..3, feetY <= 64): keep sprinting right until dropping down the roof shaft (e.g. w0+11..w0+13)!
            if feetY <= 64.0 {
                if mario.onGround {
                    let lookCol = Int(floor((mario.x + 18.0) / 16.0))
                    let footRow = Int(floor((feetY + 1.0) / 16.0))
                    // Jump over any small pre-chamber gaps in the ceiling before the Warp Zone roof
                    if lookCol < firstWarp.col - 2 && !tileAt(snapshot, col: lookCol, row: footRow).isSolidFromTopAndSides {
                        return emitJump([.right, .run])
                    }
                    return [.right, .run]
                }
                return (mario.vy < 0) ? [.right, .run, .jump] : [.right, .run]
            }

            // 2. Dropped inside the Warp Zone chamber (feetY > 64): pick the nearest warp pipe and climb/enter it cleanly!
            if marioCenterX >= firstWarpLeftX - 16.0,
               let targetWarp = warpPipes.min(by: { abs(Double($0.col * 16 + 16) - marioCenterX) < abs(Double($1.col * 16 + 16) - marioCenterX) }) {
                let warpLeftX = Double(targetWarp.col * 16)
                let warpTopY = Double(targetWarp.row * 16)

                if mario.onGround &&
                   abs(feetY - warpTopY) <= 6.0 &&
                   marioCenterX >= warpLeftX + 4.0 &&
                   marioCenterX <= warpLeftX + 28.0 {
                    if abs(mario.vx) > 1.0 {
                        return brakeInPlaceSafely(snapshot: snapshot)
                    }
                    return [.down]
                }
                if !mario.onGround {
                    let dirBtn: InputButtons = (marioCenterX > warpLeftX + 20.0) ? [.left] : (marioCenterX < warpLeftX + 12.0 ? [.right] : [])
                    return (mario.vy < 0 && feetY > warpTopY - 8.0) ? dirBtn.union(.jump) : dirBtn
                }
                if marioCenterX < warpLeftX + 10.0 {
                    if isSolidWallAhead(snapshot: snapshot, dir: 1) && feetY > warpTopY + 4.0 {
                        return emitJump([.right])
                    }
                    return [.right]
                } else if marioCenterX > warpLeftX + 22.0 {
                    if (isSolidWallAhead(snapshot: snapshot, dir: -1) || (marioCenterX <= warpLeftX + 46.0)) && feetY > warpTopY + 4.0 {
                        return emitJump([.left])
                    }
                    return [.left]
                } else {
                    return [.down]
                }
            }

            // Jump cleanly OVER the normal col 166 side-pipe exit so Mario is not sucked to the surface flagpole before reaching the Warp Zone!
            if let sideExit = activePipes.first(where: { $0.warpWorld == nil && $0.entryDirection == .right && $0.col < firstWarp.col }) {
                let sideX = Double(sideExit.col * 16)
                if mario.x >= sideX - 52.0 && mario.x <= sideX + 8.0 && feetY > Double(sideExit.row * 16) {
                    if mario.onGround {
                        return emitJump([.right, .run])
                    }
                    return (mario.vy < 0) ? [.right, .run, .jump] : [.right, .run]
                }
            }

            // Look for any vertical/oscillating lift Mario is currently standing on near the end of 1-2 to reach the ceiling roof!
            if let lift = snapshot.platforms.first(where: {
                ($0.kind == .elevatorUp || $0.kind == .elevatorDown || $0.kind == .oscillatingVertical) &&
                $0.x >= Double(max(70, firstWarp.col - 65) * 16) &&
                $0.x <= Double(firstWarp.col * 16) &&
                mario.onGround &&
                (mario.x + 13.5) > $0.x &&
                (mario.x + 2.5) < ($0.x + $0.width) &&
                abs(feetY - $0.y) <= 4.5
            }) {
                // Wait centered on the lift until high enough (feetY <= 84) to leap onto the ceiling roof (rows 1..4)
                let roofBaseCol = Int(floor((lift.x + lift.width) / 16.0))
                let hasCeilingRoofAhead = (0...5).contains { dc in
                    (1...4).contains { r in
                        tileAt(snapshot, col: roofBaseCol + dc, row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: roofBaseCol + dc, row: max(0, r - 1)).isSolidFromTopAndSides
                    }
                }
                if feetY <= 84.0 && hasCeilingRoofAhead {
                    return emitJump([.right, .run])
                }
                // If this is a downward lift sinking near the bottom and another lift or ground is ahead, jump off before pit death!
                if lift.vy > 0 && feetY >= 176.0 {
                    return emitJump([.right, .run])
                }
                let liftCenter = lift.x + lift.width * 0.5 - 8.0
                if mario.x < liftCenter - 4.0 { return [.right] }
                if mario.x > liftCenter + 4.0 { return [.left] }
                return []
            }
        }

        return nil
    }

    // MARK: - Sub-Area Navigation

    private static func decideSubAreaNavigation(
        snapshot: GameWorldSnapshot,
        frame: Int,
        levelDef: LevelDefinition?,
        goal: AutoPlayGoal,
        lastInput: InputButtons,
        emitJump: (InputButtons) -> InputButtons
    ) -> InputButtons? {
        guard let subID = snapshot.subAreaID else { return nil }
        if snapshot.theme == .underwater {
            return nil // Handled by underwater controller
        }

        let sub = levelDef?.subAreas.first(where: { $0.id == subID })
        let subPipes = sub?.pipes ?? []

        // If sub-area has a vertical Warp/exit pipe, steer onto it and press .down
        if let downPipe = subPipes.first(where: { $0.entryDirection == .down }) {
            let pipeLeftX = Double(downPipe.col * 16)
            let pipeTopY = Double(downPipe.row * 16)
            let feetY = snapshot.mario.y + snapshot.mario.hitboxHeight
            let centerX = snapshot.mario.x + 8.0

            if snapshot.mario.onGround &&
               abs(feetY - pipeTopY) <= 6.0 &&
               centerX >= pipeLeftX + 3.0 &&
               centerX <= pipeLeftX + 29.0 {
                return [.down]
            }
            if centerX < pipeLeftX + 12.0 {
                if snapshot.mario.onGround && isSolidWallAhead(snapshot: snapshot, dir: 1) {
                    return emitJump([.right, .run])
                }
                return (!snapshot.mario.onGround && snapshot.mario.vy < 0) ? [.right, .run, .jump] : [.right, .run]
            } else if centerX > pipeLeftX + 20.0 {
                return [.left]
            }
            return [.down]
        }

        // If sub-area has a right-entering side pipe, run right and step down onto the floor in front of pipe mouth
        if let rightPipe = subPipes.first(where: { $0.entryDirection == .right }) {
            let mouthX = Double(rightPipe.col * 16)
            let pipeBottomY = Double((rightPipe.row + 2) * 16)
            let feetY = snapshot.mario.y + snapshot.mario.hitboxHeight

            if snapshot.mario.x + 14.0 >= mouthX - 10.0 && abs(feetY - pipeBottomY) <= 10.0 {
                return [.right]
            }
            if snapshot.mario.onGround && isSolidWallAhead(snapshot: snapshot, dir: 1) && snapshot.mario.x + 20.0 < mouthX {
                return emitJump([.right, .run])
            }
            if !snapshot.mario.onGround && snapshot.mario.vy < 0 {
                return [.right, .run, .jump]
            }
            return [.right, .run]
        }

        return nil
    }

    // MARK: - Underwater Swim Controller

    private static func decideUnderwaterSwim(
        snapshot: GameWorldSnapshot,
        frame: Int,
        levelDef: LevelDefinition?,
        lastInput: InputButtons,
        statelessEdgePulse: Bool
    ) -> InputButtons {
        let mario = snapshot.mario
        let marioCol = Int(floor((mario.x + 8.0) / 16.0))
        let feetY = mario.y + mario.hitboxHeight

        // Check if an underwater exit pipe (.right or .down) is ahead
        let activePipes: [PipeTrigger]
        if let subID = snapshot.subAreaID,
           let sub = levelDef?.subAreas.first(where: { $0.id == subID }) {
            activePipes = sub.pipes
        } else {
            activePipes = levelDef?.pipes ?? []
        }

        var desiredY: Double = 104.0 // Comfortable mid-water depth

        let nearbyLowRightExitPipe = activePipes.contains {
            $0.entryDirection == .right &&
            Double($0.col * 16) >= mario.x - 16.0 &&
            Double($0.col * 16) <= mario.x + 128.0 &&
            $0.row >= 10
        }

        if let exitPipe = activePipes.first(where: { Double($0.col * 16) >= mario.x - 16.0 && Double($0.col * 16) <= mario.x + 128.0 }) {
            if exitPipe.entryDirection == .right {
                // Find actual solid floor row right in front of the side-pipe mouth (handles both topRow and bottomRow trigger conventions)
                var approachFloorRow = min(snapshot.heightRows - 1, exitPipe.row + 2)
                for r in max(2, exitPipe.row)...min(snapshot.heightRows - 1, exitPipe.row + 3) {
                    if tileAt(snapshot, col: max(0, exitPipe.col - 1), row: r).isSolidFromTopAndSides {
                        approachFloorRow = r
                        break
                    }
                }
                let targetFeetY = Double(approachFloorRow * 16)
                desiredY = targetFeetY - mario.hitboxHeight - 2.0
                let mouthX = Double(exitPipe.col * 16)
                let pipeTopY = Double(exitPipe.row * 16)
                let pipeBottomY = Double((exitPipe.row + 2) * 16)
                if abs((mario.x + 14.0) - mouthX) <= 10.0 &&
                   mario.onGround &&
                   feetY >= pipeTopY + 8.0 &&
                   feetY <= pipeBottomY + 8.0 {
                    return [.right]
                }
            } else if exitPipe.entryDirection == .down {
                let pipeLeftX = Double(exitPipe.col * 16)
                let pipeTopY = Double(exitPipe.row * 16)
                desiredY = pipeTopY - mario.hitboxHeight - 4.0
                if mario.onGround &&
                   abs(feetY - pipeTopY) <= 6.0 &&
                   (mario.x + 8.0) >= pipeLeftX + 3.0 &&
                   (mario.x + 8.0) <= pipeLeftX + 29.0 {
                    return [.down]
                }
            }
        } else {
            // Compute safest vertical channel over the next 4 columns (distinguishing true top-connected ceilings from tall stairs/walls!)
            var ceilingLimitY: Double = 36.0
            var floorLimitY: Double = 176.0

            for dc in 0...4 {
                let c = min(snapshot.widthCols - 1, marioCol + dc)
                // Only count rows connected to top ceiling (row 2..3) or having open water at row 7..8 as ceiling;
                // tall staircases (e.g. post-pipe surface island rows 5..12 with open rows 2..4 above) are floors to swim OVER!
                let hasOpenAboveRow5 = !tileAt(snapshot, col: c, row: 2).isSolidFromTopAndSides &&
                                       !tileAt(snapshot, col: c, row: 3).isSolidFromTopAndSides &&
                                       !tileAt(snapshot, col: c, row: 4).isSolidFromTopAndSides
                if hasOpenAboveRow5 {
                    for r in 5..<snapshot.heightRows where tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides {
                        floorLimitY = min(floorLimitY, Double(r * 16) - mario.hitboxHeight - 8.0)
                        break
                    }
                } else {
                    for r in 0...6 where tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides {
                        if !tileAt(snapshot, col: c, row: min(snapshot.heightRows - 1, r + 2)).isSolidFromTopAndSides || r <= 4 {
                            ceilingLimitY = max(ceilingLimitY, Double((r + 1) * 16) + 6.0)
                        }
                    }
                    var hasFloor = false
                    for r in 8..<snapshot.heightRows where tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides {
                        floorLimitY = min(floorLimitY, Double(r * 16) - mario.hitboxHeight - 10.0)
                        hasFloor = true
                        break
                    }
                    if !hasFloor {
                        floorLimitY = min(floorLimitY, 128.0)
                    }
                }
            }

            if ceilingLimitY < floorLimitY {
                desiredY = 0.45 * ceilingLimitY + 0.55 * floorLimitY
            } else {
                desiredY = max(36.0, ceilingLimitY)
            }

            // Adjust desiredY to dodge nearby Bloopers, Cheep-Cheeps & underwater Fire-Bars
            for enemy in snapshot.enemies where enemy.alive {
                let dx = enemy.x - mario.x
                guard dx > -14.0 && dx < 64.0 else { continue }

                if enemy.kind == .fireBarClockwise || enemy.kind == .fireBarCounterClockwise {
                    if enemy.anchorY < 120.0 {
                        desiredY = min(176.0, max(desiredY, enemy.anchorY + 44.0))
                    } else {
                        desiredY = max(38.0, min(desiredY, enemy.anchorY - 48.0))
                    }
                } else {
                    let enemyMidY = enemy.y + enemy.height * 0.5
                    let marioMidY = mario.y + mario.hitboxHeight * 0.5
                    if abs(enemyMidY - marioMidY) < 28.0 {
                        if enemyMidY < 112.0 && desiredY + 32.0 <= floorLimitY + 12.0 {
                            desiredY += 28.0
                        } else {
                            desiredY = max(36.0, desiredY - 28.0)
                        }
                    }
                }
            }
        }

        var pauseHorizontalForFirebar = false
        for bar in snapshot.enemies where bar.alive && (bar.kind == .fireBarClockwise || bar.kind == .fireBarCounterClockwise) {
            let pivotX = (Int(bar.anchorX.rounded()) % 16 == 0) ? (bar.anchorX + 8.0) : bar.anchorX
            let pivotY = (Int(bar.anchorY.rounded()) % 16 == 0) ? (bar.anchorY + 8.0) : bar.anchorY
            let dxAnchor = pivotX - (mario.x + 8.0)
            let count = bar.param > 0 ? min(16, bar.param) : 6
            if dxAnchor > 4.0 && dxAnchor < Double(count * 8) + 22.0 {
                let omega = (bar.kind == .fireBarClockwise) ? 0.045 : -0.045
                for dt in [0.0, 4.0, 8.0, 13.0] {
                    let ang = bar.angle + omega * dt
                    let predX = mario.x + 1.0 * dt
                    for seg in 1..<count {
                        let r = Double(seg * 8)
                        let bx = pivotX + cos(ang) * r
                        let by = pivotY + sin(ang) * r
                        if bx >= predX - 4.0 && bx <= predX + 20.0 &&
                           by >= mario.y - 8.0 && by <= feetY + 8.0 {
                            pauseHorizontalForFirebar = true
                            break
                        }
                    }
                    if pauseHorizontalForFirebar { break }
                }
            }
            if pauseHorizontalForFirebar { break }
        }

        var buttons: InputButtons = pauseHorizontalForFirebar ? [] : [.right]

        // Fire Mario shoots Bloopers / Cheep-Cheeps underwater
        if mario.form == .fire && (frame % 18 == 0) && !lastInput.contains(.run) {
            let hasTarget = snapshot.enemies.contains {
                $0.alive && ($0.x - mario.x) > 8.0 && ($0.x - mario.x) < 130.0
            }
            if hasTarget {
                buttons.insert(.run)
            }
        }

        // Pulse .jump with clean rising edges when below target swim depth or sinking fast (allowing deep dive into low side-pipe funnels!)
        let needsStroke = (mario.y > desiredY + 3.0 && mario.vy > -0.6) ||
                          (!nearbyLowRightExitPipe && mario.y > 172.0) ||
                          (!nearbyLowRightExitPipe && mario.onGround && isSolidWallAhead(snapshot: snapshot, dir: 1))

        if needsStroke && !lastInput.contains(.jump) && !(statelessEdgePulse && frame % 2 == 1) {
            buttons.insert(.jump)
        }

        return buttons
    }

    // MARK: - Mandatory Forward Pipe Routing (8-4 & Underground/Underwater Exit Pipes)

    private static func decideMandatoryPipeEntry(
        snapshot: GameWorldSnapshot,
        levelDef: LevelDefinition?,
        goal: AutoPlayGoal,
        leftCameraLocked: Bool,
        emitJump: (InputButtons) -> InputButtons
    ) -> InputButtons? {
        guard snapshot.subAreaID == nil, let def = levelDef else { return nil }
        if goal == .w1_2_warpZone && snapshot.levelID == .w1_2 { return nil }
        if goal == .w1_1_landmarks && snapshot.levelID == .w1_1 { return nil }

        let mario = snapshot.mario
        let marioCol = Int(floor((mario.x + 8.0) / 16.0))
        let feetY = mario.y + mario.hitboxHeight
        let centerX = mario.x + 8.0

        // Determine if this stage REQUIRES taking a pipe to advance (e.g. 8-4, underground/underwater surface exit side-pipe, or full-height wall ahead)
        let hasMainGoal = (def.flagpoleCol != nil) || (def.axeCol != nil && snapshot.levelID != .w8_4)
        let wallBlockingMain = hasFullHeightWallAhead(snapshot: snapshot, fromCol: marioCol + 1, toCol: min(snapshot.widthCols - 1, marioCol + 36))
        let hasNearbySurfaceExitSidePipe = def.pipes.contains {
            $0.warpWorld == nil &&
            $0.entryDirection == .right &&
            $0.destinationSubArea == nil &&
            $0.col >= marioCol - 2 &&
            $0.col <= marioCol + 8 &&
            $0.exitCol > Double($0.col) + 4.0
        }

        guard !hasMainGoal || wallBlockingMain || hasNearbySurfaceExitSidePipe || snapshot.levelID == .w8_4 else { return nil }

        // Under bidirectional camera (!leftCameraLocked), allow smooth leftward backtracking up to 18 cols to recover overshot mandatory pipes!
        let lookbackCols = (snapshot.levelID == .w8_4) ? 18 : 10
        let forwardPipes = def.pipes.filter { pipe in
            guard pipe.warpWorld == nil else { return false }
            if leftCameraLocked {
                guard Double(pipe.col * 16) >= snapshot.cameraX + 6.0 else { return false }
            }
            guard pipe.col >= marioCol - lookbackCols && pipe.col <= marioCol + 28 else { return false }
            if pipe.exitLevel != nil && pipe.exitLevel != snapshot.levelID {
                return true
            }
            if let subID = pipe.destinationSubArea,
               let sub = def.subAreas.first(where: { $0.id == subID }) {
                // Only treat subArea pipes as mandatory when blocked by wall/8-4/missing goal (avoid entering optional 1-2/4-2/8-1 coin rooms unnecessarily)
                guard !hasMainGoal || wallBlockingMain || snapshot.levelID == .w8_4 else { return false }
                if sub.pipes.contains(where: { $0.exitCol > Double(pipe.col) + 2.0 || $0.exitLevel != nil }) {
                    return true
                }
                if !hasMainGoal { return true }
                return false
            }
            return pipe.exitCol > Double(pipe.col) + 2.0
        }.sorted { $0.col < $1.col }

        let fallbackWarpPipes: [PipeTrigger] = {
            guard forwardPipes.isEmpty && wallBlockingMain else { return [] }
            return def.pipes.filter {
                $0.warpWorld != nil &&
                $0.entryDirection == .down &&
                (!leftCameraLocked || Double($0.col * 16) >= snapshot.cameraX + 6.0) &&
                $0.col >= marioCol - 14 &&
                $0.col <= marioCol + 24
            }.sorted { ($0.warpWorld ?? 99) < ($1.warpWorld ?? 99) }
        }()

        guard let targetPipe = forwardPipes.first ?? fallbackWarpPipes.first else { return nil }

        switch targetPipe.entryDirection {
        case .down:
            var pipeLeftCol = targetPipe.col
            if tileAt(snapshot, col: targetPipe.col, row: targetPipe.row) == .pipeTopRight {
                pipeLeftCol -= 1
            }
            let pipeLeftX = Double(pipeLeftCol * 16)
            let pipeTopY = Double(targetPipe.row * 16)

            let piranhaOut = snapshot.enemies.contains(where: {
                $0.alive && $0.kind == .piranhaPlant &&
                abs($0.x - (pipeLeftX + 8.0)) <= 22.0 &&
                $0.phase != .hiddenInPipe &&
                $0.y < pipeTopY - 1.0
            })

            if mario.onGround &&
               abs(feetY - pipeTopY) <= 6.0 &&
               centerX >= pipeLeftX + 3.0 &&
               centerX <= pipeLeftX + 29.0 {
                if piranhaOut {
                    return emitJump([.left])
                }
                if abs(mario.vx) > 1.1 {
                    return brakeInPlaceSafely(snapshot: snapshot)
                }
                return [.down]
            }

            // If this is an elevated pipe sitting on a deck (feetY > pipeTopY + 68, e.g. 8-4 cols 90 & 162),
            // back out safely if Mario walked underneath the supporting deck overhang!
            let footRow = max(0, min(snapshot.heightRows - 1, Int(floor((feetY - 1.0) / 16.0))))
            let underOverhang = (targetPipe.row + 1 ..< max(targetPipe.row + 1, footRow)).contains { r in
                tileAt(snapshot, col: marioCol, row: r).isSolidFromTopAndSides
            }
            if underOverhang && feetY > pipeTopY + 16.0 {
                if centerX > pipeLeftX + 16.0 {
                    // Under right half of deck: step right to reach right-side return stone (e.g. 8-4 col 95 / col 166)
                    if isPitAt(snapshot: snapshot, col: min(snapshot.widthCols - 1, marioCol + 1), belowRow: footRow + 1) {
                        return mario.onGround ? emitJump([.left, .run]) : [.left]
                    }
                    return [.right, .run]
                }
                if isPitAt(snapshot: snapshot, col: max(0, marioCol - 1), belowRow: footRow + 1) {
                    return mario.onGround ? emitJump([.right, .run]) : [.right]
                }
                return [.left, .run]
            }

            // Only intercept once within 6.5 tiles of the target pipe so normal pit/lava jumping handles approach
            guard centerX >= pipeLeftX - 104.0 else { return nil }

            // Elevated deck pipe (> 4 tiles above Mario's current floor) when approaching from the LEFT:
            if centerX <= pipeLeftX + 16.0 && feetY > pipeTopY + 68.0 {
                let minReachableRow = max(targetPipe.row + 2, footRow - 2)
                let hasStepAhead = (minReachableRow <= footRow - 1) && (1...2).contains { dc in
                    (minReachableRow...(footRow - 1)).contains { r in
                        let k = tileAt(snapshot, col: marioCol + dc, row: r)
                        return k.isSolidFromTopAndSides && !tileAt(snapshot, col: marioCol + dc, row: max(0, r - 1)).isSolidFromTopAndSides
                    }
                }
                if !hasStepAhead && centerX > pipeLeftX - 96.0 && mario.onGround &&
                   canStepLeftSafely(snapshot: snapshot, allowStepDownRows: 2) {
                    if isSolidWallAhead(snapshot: snapshot, dir: -1) {
                        return emitJump([.left, .run])
                    }
                    return [.left, .run]
                }
                if mario.onGround && (hasStepAhead || isPitAt(snapshot: snapshot, col: marioCol + 1, belowRow: footRow + 1)) {
                    return emitJump([.right, .run])
                }
                if !mario.onGround {
                    let overStepBlock = (minReachableRow <= footRow) && (minReachableRow...footRow).contains { r in
                        tileAt(snapshot, col: marioCol, row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: marioCol, row: max(0, r - 1)).isSolidFromTopAndSides &&
                        Double(r * 16) >= feetY - 2.0
                    }
                    if overStepBlock && mario.vy >= -0.4 {
                        return (mario.vx > 0.6) ? [.left] : []
                    }
                    if mario.vy < 0 {
                        return [.right, .run, .jump]
                    }
                    return [.right]
                }
                return [.right, .run]
            }

            // Once on the pipe's approach tier, wait safely with velocity-damped braking if Piranha Plant is emerged!
            if piranhaOut && mario.onGround {
                let waitMinDist: Double = (footRow <= 10) ? 88.0 : 48.0
                if centerX >= pipeLeftX - waitMinDist && centerX <= pipeLeftX - 18.0 {
                    return brakeInPlaceSafely(snapshot: snapshot)
                }
                if centerX > pipeLeftX - 18.0 && centerX < pipeLeftX + 4.0 {
                    return canStepLeftSafely(snapshot: snapshot, allowStepDownRows: 1) ? [.left] : []
                }
                if centerX > pipeLeftX + 32.0 && centerX < pipeLeftX + 76.0 {
                    return (mario.vx < -0.25) ? [.right] : []
                }
            }

            if centerX < pipeLeftX + 10.0 {
                let distToPipeLeft = pipeLeftX - centerX
                let frontCol = Int(floor((mario.x + 15.0) / 16.0))
                let elevatedLedgeDrops = (footRow <= 10) &&
                    !tileAt(snapshot, col: frontCol, row: min(snapshot.heightRows - 1, footRow + 1)).isSolidFromTopAndSides
                let stepUpWithin2Cols = (1...2).contains { dc in
                    ((targetPipe.row)...max(targetPipe.row, footRow)).contains { r in
                        tileAt(snapshot, col: marioCol + dc, row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: marioCol + dc, row: max(0, r - 1)).isSolidFromTopAndSides &&
                        Double(r * 16) < feetY - 2.0
                    }
                }
                if mario.onGround && (distToPipeLeft <= 44.0 || elevatedLedgeDrops || stepUpWithin2Cols) &&
                   (feetY > pipeTopY + 2.0 || elevatedLedgeDrops || isPitAt(snapshot: snapshot, col: Int(floor((mario.x + 20.0) / 16.0)), belowRow: Int(floor(feetY / 16.0)))) {
                    return emitJump([.right, .run])
                }
                if !mario.onGround {
                    if mario.vy < 0 {
                        return [.right, .run, .jump]
                    }
                    // Brake horizontal speed once descending near the pipe top so we land cleanly on its 32px rim
                    if centerX >= pipeLeftX - 2.0 && mario.vx > 1.1 {
                        return []
                    }
                    return [.right]
                }
                return [.right, .run]
            } else if centerX > pipeLeftX + 26.0 {
                // Smooth leftward backtrack onto overshot mandatory pipe (including climbing right-side return steps!)
                let leftFootCol = max(0, Int(floor(mario.x / 16.0)))
                if mario.onGround && leftFootCol > 1 && isPitAt(snapshot: snapshot, col: leftFootCol - 1, belowRow: footRow + 1) {
                    return emitJump([.left, .run])
                }
                let stepUpLeftWithin2Cols = (1...2).contains { dc in
                    let lc = max(0, marioCol - dc)
                    return ((targetPipe.row)...max(targetPipe.row, footRow)).contains { r in
                        tileAt(snapshot, col: lc, row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: lc, row: max(0, r - 1)).isSolidFromTopAndSides &&
                        Double(r * 16) < feetY - 2.0
                    }
                }
                let nearPipeRightWall = (centerX <= pipeLeftX + 54.0)
                if mario.onGround && (stepUpLeftWithin2Cols || isSolidWallAhead(snapshot: snapshot, dir: -1) || (nearPipeRightWall && feetY > pipeTopY + 2.0)) {
                    return nearPipeRightWall ? emitJump([.left]) : emitJump([.left, .run])
                }
                if !mario.onGround {
                    let airLeft: InputButtons = nearPipeRightWall ? [.left] : [.left, .run]
                    if mario.vy < 0 && feetY > pipeTopY - 8.0 {
                        return airLeft.union(.jump)
                    }
                    if centerX <= pipeLeftX + 30.0 && mario.vx < -1.0 {
                        return []
                    }
                    return [.left]
                }
                return nearPipeRightWall ? [.left] : [.left, .run]
            } else {
                if mario.onGround {
                    return [.down]
                }
                // Airborne directly above pipe rim: damp horizontal velocity so Mario lands squarely on the pipe!
                if mario.vx > 0.45 { return [.left] }
                if mario.vx < -0.45 { return [.right] }
                return []
            }

        case .right:
            let mouthX = Double(targetPipe.col * 16)
            let pipeTopY = Double(targetPipe.row * 16)
            let pipeBottomY = Double((targetPipe.row + 2) * 16)
            guard mario.x + 14.0 >= mouthX - 76.0 else { return nil }
            if feetY >= pipeTopY + 6.0 && feetY <= pipeBottomY + 10.0 {
                let closeEnemyAhead = snapshot.enemies.contains {
                    $0.alive && $0.phase != .squished && $0.phase != .flippedDead &&
                    ($0.x - mario.x) > -4.0 && ($0.x - mario.x) < 22.0 &&
                    abs(($0.y + $0.height) - feetY) <= 12.0
                }
                if closeEnemyAhead && mario.onGround && (mario.x + 14.0) < mouthX - 24.0 {
                    return emitJump([.right])
                }
                // Walk straight right into the side-pipe mouth without jumping over it!
                return [.right]
            }
            return nil

        case .up, .none:
            return nil
        }
    }

    // MARK: - Main Overworld / Athletic / Castle Tactical Controller

    private static func decideGroundAndCastleNavigation(
        snapshot: GameWorldSnapshot,
        goal: AutoPlayGoal,
        frame: Int,
        context: TacticalContext,
        emitJump: (InputButtons) -> InputButtons
    ) -> InputButtons {
        let mario = snapshot.mario
        let feetY = mario.y + mario.hitboxHeight
        let marioCol = Int(floor((mario.x + 8.0) / 16.0))
        let footRow = max(0, min(snapshot.heightRows - 1, Int(floor((feetY - 1.0) / 16.0))))
        let invincible = mario.starTimer > 20

        // 1. Check Castle Maze Desired Row Band (4-4, 7-4; skip maxRow <= 2 unconditional pipe-loop sentinels in 8-4)
        var desiredMazeRows: ClosedRange<Int>? = nil
        if let def = context.levelDef, snapshot.subAreaID == nil, !def.mazeCheckpoints.isEmpty {
            if let nextCP = def.mazeCheckpoints
                .filter({ $0.maxRow > 2 })
                .sorted(by: { $0.checkCol < $1.checkCol })
                .first(where: { $0.checkCol >= marioCol && ($0.checkCol - marioCol) <= 68 }) {
                desiredMazeRows = nextCP.minRow...nextCP.maxRow
            }
        }

        // 2. Check Springboard under or immediately ahead of Mario
        let onOrAboveSpring = (footRow..<(min(snapshot.heightRows, footRow + 3))).contains { r in
            tileAt(snapshot, col: marioCol, row: r) == .springTop ||
            tileAt(snapshot, col: marioCol + 1, row: r) == .springTop
        }
        if onOrAboveSpring && !mario.onGround {
            // Keep .jump held while landing on .springTop to trigger springHighLaunchVy (-8.8)!
            return [.right, .run, .jump]
        }

        // 3. Airborne Trajectory Control
        if !mario.onGround {
            // If descending directly onto an upper maze stepping stone (higher than floor row 13), damp excessive sprint speed so we don't slide off!
            if let band = desiredMazeRows, band.upperBound <= 8, footRow > band.upperBound, mario.vy > 0.4 {
                let centerCol = Int(floor((mario.x + 8.0) / 16.0))
                let overElevatedStep = ((band.lowerBound + 1)...min(11, footRow + 1)).contains { r in
                    tileAt(snapshot, col: centerCol, row: r).isSolidFromTopAndSides &&
                    !tileAt(snapshot, col: centerCol, row: max(0, r - 1)).isSolidFromTopAndSides &&
                    Double(r * 16) >= feetY - 2.0 &&
                    Double(r * 16) <= feetY + 20.0
                }
                if overElevatedStep && mario.vx > 1.2 {
                    return []
                }
            }

            var airBtns: InputButtons = [.right, .run]
            if let band = desiredMazeRows, footRow < band.lowerBound {
                airBtns = [.right] // Controlled walk speed when seeking a drop-down shaft into a lower maze corridor
            }

            // Steer safely toward solid landing if descending near a pit edge
            if mario.vy > 0 {
                let landingCol = Int(floor((mario.x + mario.vx * 5.0 + 8.0) / 16.0))
                if isPitAt(snapshot: snapshot, col: landingCol, belowRow: max(0, footRow)) &&
                   !hasPlatformUnder(snapshot: snapshot, x: mario.x + 8.0, minY: feetY - 4.0) {
                    // Check whether solid landing is closer ahead or behind
                    let solidAhead = (1...4).contains { dc in
                        !isPitAt(snapshot: snapshot, col: landingCol + dc, belowRow: max(0, footRow))
                    }
                    if !solidAhead && !isPitAt(snapshot: snapshot, col: max(0, landingCol - 1), belowRow: max(0, footRow)) {
                        airBtns = [.left]
                    }
                }
                return airBtns // Release .jump while falling so landing resets jump edge cleanly!
            } else {
                // Rising (vy < 0): hold .jump unless maze requires staying in a lower corridor and we already cleared local gap
                if let band = desiredMazeRows, footRow < band.lowerBound {
                    return airBtns
                }
                airBtns.insert(.jump)
                return airBtns
            }
        }

        // --- Grounded Decision Logic ---

        // 4. Moving Platform Awareness (waiting on ledge for distant lift, or riding lift across wide abyss)
        if let standingLift = snapshot.platforms.first(where: {
            (mario.x + 13.5) > $0.x && (mario.x + 2.5) < ($0.x + $0.width) && abs(feetY - $0.y) <= 4.0
        }) {
            if standingLift.kind == .falling || standingLift.kind == .balanceLift {
                // Jump forward quickly off falling/balance lifts once near right half of lift
                if mario.x + 8.0 >= standingLift.x + standingLift.width * 0.45 {
                    return emitJump([.right, .run])
                }
                return [.right, .run]
            }

            // On elevator / horizontal / cloud lift over a pit: check if landing or next lift is within safe jump range
            let rightEdgeCol = Int(floor((standingLift.x + standingLift.width) / 16.0))
            let canJumpToLand = !isPitAt(snapshot: snapshot, col: rightEdgeCol + 1, belowRow: max(2, footRow - 2)) ||
                (mario.vx >= 1.5 && !isPitAt(snapshot: snapshot, col: rightEdgeCol + 2, belowRow: max(2, footRow - 2)))
            let canJumpToNextLift = snapshot.platforms.contains { other in
                other.id != standingLift.id &&
                other.x > standingLift.x + 8.0 &&
                other.x <= standingLift.x + standingLift.width + 52.0 &&
                other.y >= feetY - 56.0 &&
                other.y <= 216.0
            }

            if !canJumpToLand && !canJumpToNextLift && standingLift.kind != .oscillatingVertical {
                // Ride near the left-center of the platform so we have run-up space once land comes within 2 tiles!
                let targetX = standingLift.x + standingLift.width * 0.35 - 6.0
                if mario.x < targetX - 4.0 { return [.right] }
                if mario.x > targetX + 4.0 { return [.left] }
                return []
            } else if canJumpToLand || canJumpToNextLift {
                // Accelerate across the platform and launch from its right third!
                if mario.x + 8.0 < standingLift.x + standingLift.width * 0.68 {
                    return [.right, .run]
                }
                return emitJump([.right, .run])
            }
        }

        // 5. Pit & Lava Gap Lookahead (scan 1..4 columns ahead)
        let frontFootCol = Int(floor((mario.x + 13.5) / 16.0))
        let pitInCol1 = isPitAt(snapshot: snapshot, col: frontFootCol + 1, belowRow: footRow + 1)
        let pitInCol2 = isPitAt(snapshot: snapshot, col: frontFootCol + 2, belowRow: footRow + 1)
        let wideAbyssInCol2 = pitInCol2 && isPitAt(snapshot: snapshot, col: frontFootCol + 5, belowRow: max(2, footRow - 2))

        if pitInCol1 || wideAbyssInCol2 || (pitInCol2 && mario.vx >= 1.8) {
            // Measure pit width in columns
            let pitStart = pitInCol1 ? (frontFootCol + 1) : (frontFootCol + 2)
            var pitWidth = 0
            while pitStart + pitWidth < snapshot.widthCols &&
                  pitWidth < 12 &&
                  isPitAt(snapshot: snapshot, col: pitStart + pitWidth, belowRow: max(2, footRow - 2)) {
                pitWidth += 1
            }

            // If wide abyss (> 5 tiles) has a moving platform that is currently out of reach, wait safely on ledge!
            if pitWidth >= 5 {
                let pitLeftPx = Double(pitStart * 16)
                let pitRightPx = Double((pitStart + pitWidth) * 16)
                let liftsInAbyss = snapshot.platforms.filter { $0.x + $0.width > pitLeftPx && $0.x < pitRightPx }
                if !liftsInAbyss.isEmpty {
                    let reachableNow = liftsInAbyss.contains { lift in
                        let dx = lift.x - (mario.x + 14.0)
                        let maxJumpDX: Double = (mario.vx >= 1.4) ? 46.0 : 24.0
                        return dx >= -6.0 && dx <= maxJumpDX && lift.vx <= 0.25 && lift.y >= feetY - 56.0 && lift.y <= 212.0
                    }
                    if !reachableNow {
                        // Brake safely before pit edge without drifting backward off narrow islands!
                        return brakeInPlaceSafely(snapshot: snapshot)
                    }
                }
            }

            let distToPitEdge = Double(pitStart * 16) - (mario.x + 14.0)
            let triggerEdgeDist: Double = (pitWidth >= 3) ? 10.0 : 18.0
            if distToPitEdge <= triggerEdgeDist {
                return emitJump([.right, .run])
            }
        }

        // 6. Castle Maze Upper Corridor Climb & Lower Shaft Drop (4-4, 7-4)
        if let band = desiredMazeRows {
            let topMarioRow = max(3, Int(floor((mario.y + 1.0) / 16.0)))

            // Case A: Maze requires a LOWER corridor (e.g. 4-4 Section 2 rows 11..12) while Mario is currently higher up:
            // walk calmly at normal speed so Mario drops cleanly down the next shaft (cols 102..105 / 112..115) without jumping over it!
            if footRow < band.lowerBound {
                if !pitInCol1 {
                    return [.right]
                }
            }

            // Case B: Mario is ALREADY in or near an upper corridor (band.upperBound <= 8):
            if band.upperBound <= 8 && footRow <= 11 {
                let nextLedgeCol = Int(floor((mario.x + 15.0) / 16.0))
                let floorContinuesAtTier = tileAt(snapshot, col: nextLedgeCol, row: min(snapshot.heightRows - 1, footRow + 1)).isSolidFromTopAndSides
                if !floorContinuesAtTier {
                    let reachableHighAhead = (1...5).contains { dc in
                        let c = nextLedgeCol + dc
                        return (band.lowerBound...min(snapshot.heightRows - 2, footRow + 2)).contains { r in
                            tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides &&
                            !tileAt(snapshot, col: c, row: max(0, r - 1)).isSolidFromTopAndSides
                        }
                    }
                    let headClear = !tileAt(snapshot, col: marioCol, row: max(0, topMarioRow - 1)).isSolidFromTopAndSides
                    if reachableHighAhead && headClear {
                        return emitJump([.right, .run])
                    } else if footRow <= band.upperBound {
                        return (mario.vx > 1.35) ? [] : [.right]
                    }
                }
            }

            // Case C: Mario is BELOW the required upper corridor (footRow > band.upperBound):
            if footRow > band.upperBound {
                let minStepR = max(band.lowerBound + 1, footRow - 3)
                let hasReachableStep = (minStepR <= footRow) && (1...3).contains { dc in
                    let c = marioCol + dc
                    return (minStepR...footRow).contains { r in
                        tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: c, row: max(0, r - 1)).isSolidFromTopAndSides
                    }
                }
                let overheadClear = !((max(3, topMarioRow - 3))..<max(3, topMarioRow)).contains { r in
                    tileAt(snapshot, col: marioCol, row: r).isSolidFromTopAndSides
                }
                if hasReachableStep && overheadClear {
                    return emitJump([.right, .run])
                }

                let minCheckR = min(topMarioRow, band.upperBound + 1)
                let maxCheckR = max(minCheckR, topMarioRow - 1)
                let underOrEnteringOverhang = (0...2).contains { dc in
                    (minCheckR...maxCheckR).contains { r in
                        tileAt(snapshot, col: min(snapshot.widthCols - 1, marioCol + dc), row: r).isSolidFromTopAndSides
                    }
                }
                if underOrEnteringOverhang && canStepLeftSafely(snapshot: snapshot, allowStepDownRows: 2) {
                    let stepImmediatelyLeft = (minStepR <= footRow) && (minStepR...footRow).contains { r in
                        tileAt(snapshot, col: max(0, marioCol - 1), row: r).isSolidFromTopAndSides &&
                        !tileAt(snapshot, col: max(0, marioCol - 1), row: max(0, r - 1)).isSolidFromTopAndSides
                    }
                    if isSolidWallAhead(snapshot: snapshot, dir: -1) || stepImmediatelyLeft {
                        return emitJump([.left, .run])
                    }
                    return [.left, .run]
                }
            }
        }

        // 7. Bowser Bridge & Axe Tactical Duel
        if !invincible,
           let bowser = snapshot.enemies.first(where: { $0.alive && $0.kind == .bowser && ($0.x - mario.x) > -16.0 && ($0.x - mario.x) < 96.0 }) {
            let dx = bowser.x - mario.x
            // If Bowser jumped high above Mario's head, sprint straight underneath him to the axe!
            if bowser.y + bowser.height <= feetY - 18.0 {
                return (mario.form != .small && bowser.y + bowser.height <= feetY - 16.0 && bowser.y + bowser.height > mario.y)
                    ? [.right, .run, .down]
                    : [.right, .run]
            }
            // Otherwise dash-jump high over Bowser when within 52px
            if dx <= 54.0 {
                return emitJump([.right, .run])
            }
        }

        // 8. Hazard Avoidance: Piranha Plants, Rotating Fire-Bars, Podoboos, Projectiles & Ground Enemies
        if !invincible {
            // Check rotating Fire-Bar sweeping across path immediately ahead
            for bar in snapshot.enemies where bar.alive && (bar.kind == .fireBarClockwise || bar.kind == .fireBarCounterClockwise) {
                let pivotX = bar.anchorX + 8.0
                let pivotY = bar.anchorY + 8.0
                let barLenPx = Double(max(6, bar.param > 0 ? bar.param : 6)) * 8.0
                let dxAnchor = pivotX - (mario.x + 8.0)
                if dxAnchor > -20.0 && dxAnchor < barLenPx + 34.0 {
                    let omega = (bar.kind == .fireBarClockwise) ? 0.045 : -0.045
                    var dangerAhead = false
                    let ballCount = max(6, bar.param > 0 ? bar.param : 6)
                    for dt in [0.0, 5.0, 10.0, 15.0] {
                        let predAngle = bar.angle + omega * dt
                        let predMarioX = mario.x + max(1.6, mario.vx) * dt
                        for b in 1..<ballCount {
                            let r = Double(b) * 8.0
                            let bx = pivotX + cos(predAngle) * r
                            let by = pivotY + sin(predAngle) * r
                            if bx >= predMarioX - 4.0 && bx <= predMarioX + 20.0 &&
                               by >= mario.y - 10.0 && by <= feetY + 6.0 {
                                dangerAhead = true
                                break
                            }
                        }
                        if dangerAhead { break }
                    }
                    if dangerAhead && dxAnchor > 8.0 {
                        if pivotY >= feetY - 22.0 && dxAnchor < 28.0 {
                            return emitJump([.right, .run])
                        }
                        return brakeInPlaceSafely(snapshot: snapshot)
                    }
                }
            }

            // Check incoming Hammers & Bowser Flames (distinguish high arcing hammers to sprint under vs low incoming hits!)
            for proj in snapshot.projectiles where proj.alive && proj.kind != .marioFireball {
                let dx = proj.x - mario.x
                if proj.kind == .bowserFlame {
                    if dx > -4.0 && dx < 48.0 {
                        let predY = proj.y + proj.vy * 6.0
                        if predY + 8.0 >= mario.y && predY <= feetY {
                            if predY < feetY - 14.0 && mario.form != .small {
                                return [.down]
                            }
                            return emitJump([.right, .run])
                        }
                    }
                } else {
                    // Parabolic hammer: evaluate 4..8 frames ahead with gravity so Mario runs under high arcs instead of jumping into them
                    if dx > -4.0 && dx < 52.0 {
                        var hitsLowBody = false
                        for dt in [3.0, 6.0, 9.0] {
                            let predX = proj.x + proj.vx * dt
                            let predY = proj.y + proj.vy * dt + 0.5 * 0.25 * dt * dt
                            let predMarioX = mario.x + max(1.5, mario.vx) * dt
                            if abs(predX - (predMarioX + 6.0)) <= 14.0 &&
                               predY + 8.0 >= mario.y + 2.0 &&
                               predY <= feetY + 2.0 {
                                hitsLowBody = true
                                break
                            }
                        }
                        if hitsLowBody {
                            if proj.y < mario.y - 14.0 && proj.vy < 0.8 {
                                // High arc still above head -> sprint underneath!
                                return [.right, .run]
                            }
                            return emitJump([.right, .run])
                        }
                    }
                }
            }

            // Check Piranha Plant emerged on a pipe immediately ahead
            if let piranha = snapshot.enemies.first(where: {
                $0.alive && $0.kind == .piranhaPlant &&
                $0.phase != .hiddenInPipe &&
                ($0.x - mario.x) > 8.0 && ($0.x - mario.x) < 38.0 &&
                ($0.y + $0.height) >= feetY - 48.0
            }) {
                // If pipe + Piranha is too tall to clear cleanly, wait 28px away until it retracts
                if piranha.y < feetY - 66.0 {
                    return brakeInPlaceSafely(snapshot: snapshot)
                }
                return emitJump([.right, .run])
            }

            // Check Ground / Low-Flying Enemies (Goomba, Koopa, Buzzy, Spiny, Bullet Bill, Hammer Bro, Podoboo)
            for enemy in snapshot.enemies where enemy.alive &&
                enemy.phase != .squished &&
                enemy.phase != .flippedDead &&
                enemy.kind != .toad &&
                enemy.kind != .princess &&
                enemy.kind != .fireBarClockwise &&
                enemy.kind != .fireBarCounterClockwise {

                let dx = enemy.x - mario.x
                let relSpeed = mario.vx - enemy.vx
                let triggerDist = max(24.0, min(48.0, relSpeed * 11.0 + 18.0))
                if dx > -6.0 && dx < triggerDist {
                    if enemy.kind == .bulletBill {
                        // Bullet Bills fly strictly horizontally: never jump UP into a high Bullet Bill passing above Mario's head!
                        if enemy.y + enemy.height <= mario.y + 1.0 {
                            continue
                        }
                        if mario.form != .small && enemy.y + enemy.height <= feetY - 16.0 && abs(mario.vx) > 1.0 {
                            return [.down]
                        }
                        if enemy.y <= feetY + 4.0 {
                            return emitJump([.right, .run])
                        }
                    } else {
                        let verticalOverlap = (enemy.y + enemy.height) >= (mario.y - 8.0) && enemy.y <= (feetY + 8.0)
                        if verticalOverlap {
                            return emitJump([.right, .run])
                        }
                    }
                }
            }
        }

        // 9. Solid Wall / Pipe / Stair / Cannon Obstacle Ahead
        if isSolidWallAhead(snapshot: snapshot, dir: 1) {
            // Check low-gap crouch-slide opportunity for Super/Fire Mario (solid at head row, open at foot row!)
            if mario.form != .small && !mario.isCrouching {
                let nextCol = Int(floor((mario.x + 18.0) / 16.0))
                let headRow = max(0, footRow - 1)
                if tileAt(snapshot, col: nextCol, row: headRow).isSolidFromTopAndSides &&
                   !tileAt(snapshot, col: nextCol, row: footRow).isSolidFromTopAndSides &&
                   abs(mario.vx) > 1.0 {
                    return [.down]
                }
            }
            return emitJump([.right, .run])
        }

        // Check taller wall/pipe 1.5 tiles ahead so Mario initiates dash jump before losing horizontal speed against the wall!
        let lookAheadCol = Int(floor((mario.x + 28.0) / 16.0))
        if lookAheadCol < snapshot.widthCols &&
           tileAt(snapshot, col: lookAheadCol, row: footRow).isSolidFromTopAndSides {
            if let band = desiredMazeRows, footRow < band.lowerBound {
                // Avoid jumping higher if maze needs lower path
            } else {
                return emitJump([.right, .run])
            }
        }

        // 10. End-of-Stage High Flagpole Jump for 5000 pts!
        if let flagCol = snapshot.flagpoleCol {
            let distToPole = Double(flagCol * 16) - mario.x
            if distToPole > 8.0 && distToPole <= 44.0 {
                return emitJump([.right, .run])
            }
        }

        // 11. Beneficial Power-Up Opportunistic Grab
        if let item = snapshot.items.first(where: {
            $0.alive && !$0.emerging &&
            ($0.kind == .superMushroom || $0.kind == .fireFlower || $0.kind == .starman || $0.kind == .oneUpMushroom) &&
            abs($0.x - mario.x) < 32.0 &&
            abs($0.y - mario.y) < 40.0
        }) {
            if item.x < mario.x - 4.0 && item.x > snapshot.cameraX + 8.0 && canStepLeftSafely(snapshot: snapshot) {
                return [.left, .run]
            }
            if item.y < mario.y - 10.0 {
                return emitJump([.right, .run])
            }
        }

        // 12. Default Full-Speed Sprint (pulsing .run every 16 frames when Fire Mario has enemies ahead to throw fireballs!)
        if mario.form == .fire &&
           context.lastInput.contains(.run) &&
           (frame % 16 == 0) &&
           snapshot.enemies.contains(where: { $0.alive && ($0.x - mario.x) > 12.0 && ($0.x - mario.x) < 150.0 }) {
            return [.right] // Releases .run for 1 tick (sprintMomentumFrames keeps full speed!) so next tick triggers fireball!
        }

        return [.right, .run]
    }

    // MARK: - Grid, Left-Pit Guard & Braking Helpers

    fileprivate static func canStepLeftSafely(
        snapshot: GameWorldSnapshot,
        allowStepDownRows: Int = 1
    ) -> Bool {
        let mario = snapshot.mario
        guard mario.x > 6.0 else { return false }
        let leftFootCol = max(0, Int(floor((mario.x + 2.0) / 16.0)))
        guard leftFootCol > 0 else { return false }
        let feetY = mario.y + mario.hitboxHeight
        let footRow = max(0, min(snapshot.heightRows - 1, Int(floor((feetY - 1.0) / 16.0))))

        let checkCol = leftFootCol - 1
        if isPitAt(snapshot: snapshot, col: checkCol, belowRow: footRow + 1) {
            return false
        }

        if mario.onGround {
            let maxSupportRow = min(snapshot.heightRows - 1, footRow + 1 + max(0, allowStepDownRows))
            var hasNearbyFloor = false
            if footRow + 1 <= maxSupportRow {
                for r in (footRow + 1)...maxSupportRow {
                    if tileAt(snapshot, col: checkCol, row: r).isSolidFromTopAndSides {
                        hasNearbyFloor = true
                        break
                    }
                }
            }
            if !hasNearbyFloor && !hasPlatformUnder(snapshot: snapshot, x: Double(checkCol * 16) + 8.0, minY: feetY - 4.0) {
                if (mario.x + 2.0) - Double(leftFootCol * 16) < 8.0 {
                    return false
                }
            }
        }
        return true
    }

    fileprivate static func brakeInPlaceSafely(snapshot: GameWorldSnapshot) -> InputButtons {
        if snapshot.mario.vx > 0.22 {
            return canStepLeftSafely(snapshot: snapshot, allowStepDownRows: 0) ? [.left] : []
        }
        if snapshot.mario.vx < -0.22 {
            let rightCol = Int(floor((snapshot.mario.x + 15.0) / 16.0))
            let footRow = max(0, min(snapshot.heightRows - 1, Int(floor((snapshot.mario.y + snapshot.mario.hitboxHeight - 1.0) / 16.0))))
            return !isPitAt(snapshot: snapshot, col: rightCol, belowRow: footRow + 1) ? [.right] : []
        }
        return []
    }

    @inline(__always)
    private static func tileAt(_ snapshot: GameWorldSnapshot, col: Int, row: Int) -> TileKind {
        guard col >= 0, col < snapshot.widthCols, row >= 0, row < snapshot.heightRows else {
            return .empty
        }
        let idx = row * snapshot.widthCols + col
        guard idx >= 0 && idx < snapshot.tiles.count else { return .empty }
        return snapshot.tiles[idx]
    }

    private static func isPitAt(snapshot: GameWorldSnapshot, col: Int, belowRow: Int) -> Bool {
        guard col >= 0 && col < snapshot.widthCols else { return false }
        let startR = max(0, min(snapshot.heightRows - 1, belowRow))
        for r in startR..<snapshot.heightRows {
            let t = tileAt(snapshot, col: col, row: r)
            if t == .lavaTop || t == .lavaBody {
                return true
            }
            if t.isSolidFromTopAndSides {
                return false
            }
        }
        return true
    }

    private static func hasPlatformUnder(snapshot: GameWorldSnapshot, x: Double, minY: Double) -> Bool {
        snapshot.platforms.contains { plat in
            x >= plat.x - 4.0 && x <= plat.x + plat.width + 4.0 && plat.y >= minY && plat.y <= 228.0
        }
    }

    private static func isSolidWallAhead(snapshot: GameWorldSnapshot, dir: Int) -> Bool {
        let mario = snapshot.mario
        let probeX = (dir >= 0) ? (mario.x + 16.5) : (mario.x - 1.5)
        let col = Int(floor(probeX / 16.0))
        guard col >= 0 && col < snapshot.widthCols else { return true }

        let topRow = max(0, Int(floor((mario.y + 2.0) / 16.0)))
        let botRow = min(snapshot.heightRows - 1, Int(floor((mario.y + mario.hitboxHeight - 2.0) / 16.0)))
        guard topRow <= botRow else { return false }

        for r in topRow...botRow {
            let kind = tileAt(snapshot, col: col, row: r)
            if kind == .springTop || kind == .springBottom { continue }
            if kind.isSolidFromTopAndSides {
                return true
            }
        }
        return false
    }

    private static func hasFullHeightWallAhead(snapshot: GameWorldSnapshot, fromCol: Int, toCol: Int) -> Bool {
        guard fromCol <= toCol else { return false }
        for c in max(0, fromCol)...min(snapshot.widthCols - 1, toCol) {
            var openGap = false
            for r in 2..<(snapshot.heightRows - 2) {
                if !tileAt(snapshot, col: c, row: r).isSolidFromTopAndSides {
                    openGap = true
                    break
                }
            }
            if !openGap {
                return true
            }
        }
        return false
    }
}
