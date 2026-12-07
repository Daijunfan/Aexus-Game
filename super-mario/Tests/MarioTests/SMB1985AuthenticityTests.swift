import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@Suite("SMB 1985 Disassembly Physics & Closed-Loop AutoPlayer Regression Suite")
struct SMB1985AuthenticityTests {

    // MARK: - 1. 1985 Subpixel Kinematics: Walk vs Sprint, Skid, Three-Tier Jump & Corner Correction

    @Test("1985 three-tier speed-dependent jump height, B-sprint acceleration, and skid turnaround")
    func verifyThreeTierJumpSprintAndSkid() {
        var flat = LevelBuilder(id: .w1_1, theme: .overworld, scenery: .hillsAndClouds, widthCols: 120)
        flat.fillGround()
        flat.addGoalFlagAndCastle(flagCol: 108, castleCol: 112)
        let map: [LevelID: LevelDefinition] = [.w1_1: flat.build()]

        // 1. Walk speed vs B-sprint speed & skid turnaround
        let simWalk = GameSimulation(levels: map, startingLevel: .w1_1)
        simWalk.warpToLevel(.w1_1)
        for _ in 0..<80 {
            simWalk.step(input: [.right])
        }
        let maxWalkVx = simWalk.currentSnapshot.mario.vx

        let simRun = GameSimulation(levels: map, startingLevel: .w1_1)
        simRun.warpToLevel(.w1_1)
        for _ in 0..<80 {
            simRun.step(input: [.right, .run])
        }
        let maxRunVx = simRun.currentSnapshot.mario.vx

        #expect(maxWalkVx > 1.4 && maxWalkVx < 1.7, "1985 walk cap should be ~1.5625 px/f (got \(maxWalkVx))")
        #expect(maxRunVx > 2.4 && maxRunVx < 2.7, "1985 B-sprint cap should be ~2.5625 px/f (got \(maxRunVx))")
        #expect(maxRunVx > maxWalkVx + 0.8)

        // Reverse direction at full sprint -> triggers classic skid pose & sound effect
        let skidOut = simRun.step(input: [.left, .run])
        #expect(simRun.currentSnapshot.mario.isSkidding == true)
        #expect(skidOut.soundEffects.contains(.skid))

        // 2. Standing held jump vs Full-dash held jump peak height
        let simStandJump = GameSimulation(levels: map, startingLevel: .w1_1)
        simStandJump.warpToLevel(.w1_1)
        var standPeakY = simStandJump.currentSnapshot.mario.y
        for f in 0..<45 {
            simStandJump.step(input: f < 28 ? [.jump] : [])
            standPeakY = min(standPeakY, simStandJump.currentSnapshot.mario.y)
        }

        let simDashJump = GameSimulation(levels: map, startingLevel: .w1_1)
        simDashJump.warpToLevel(.w1_1)
        for _ in 0..<65 {
            simDashJump.step(input: [.right, .run])
        }
        var dashPeakY = simDashJump.currentSnapshot.mario.y
        for f in 0..<45 {
            simDashJump.step(input: f < 28 ? [.right, .run, .jump] : [.right, .run])
            dashPeakY = min(dashPeakY, simDashJump.currentSnapshot.mario.y)
        }

        #expect(dashPeakY < standPeakY - 8.0, "Full B-dash jump (\(dashPeakY)) must reach higher than standing jump (\(standPeakY))")
    }

    @Test("Hidden 1-UP one-way collision rule, 10-coin brick multi-hit, and upward corner correction")
    func verifyHiddenBlocksMultiCoinAndCornerCorrection() {
        var b = LevelBuilder(id: .w1_1, theme: .overworld, scenery: .none, widthCols: 64, startCol: 4.0, startRow: 12.0)
        b.fillGround()
        // Place hidden 1-UP at col 8, row 9
        b.set(.hiddenOneUp, col: 8, row: 9)
        // Place 10-coin brick at col 14, row 9
        b.set(.brickMultiCoin, col: 14, row: 9)
        // Place solid brick at col 20, row 9 (for upward corner-clip test on its left outer 3px edge)
        b.set(.hardBlock, col: 20, row: 9)
        b.addGoalFlagAndCastle(flagCol: 52, castleCol: 56)
        let map: [LevelID: LevelDefinition] = [.w1_1: b.build()]

        // A. Hidden block is non-solid when falling from above
        let simFall = GameSimulation(levels: map, startingLevel: .w1_1)
        simFall.warpToLevel(.w1_1)
        var fallState = simFall.exportSavedState()
        fallState.mario.x = 8.0 * 16.0
        fallState.mario.y = 6.0 * 16.0
        fallState.mario.vy = 2.0
        fallState.mario.onGround = false
        simFall.restoreState(fallState)
        for _ in 0..<45 {
            simFall.step(input: [])
        }
        // Mario must fall straight through row 9 onto ground row 12 (y = 192), leaving hiddenOneUp intact
        #expect(abs(simFall.currentSnapshot.mario.y - 192.0) < 1.0)
        #expect(simFall.currentSnapshot.tiles[9 * 64 + 8] == .hiddenOneUp)

        // B. Hidden block triggers when bumped from below (vy < 0)
        let simBump = GameSimulation(levels: map, startingLevel: .w1_1)
        simBump.warpToLevel(.w1_1)
        var bumpState = simBump.exportSavedState()
        bumpState.mario.x = 8.0 * 16.0
        bumpState.mario.y = 192.0
        bumpState.mario.onGround = true
        simBump.restoreState(bumpState)
        for f in 0..<28 {
            simBump.step(input: f < 20 ? [.jump] : [])
        }
        #expect(simBump.currentSnapshot.tiles[9 * 64 + 8] == .usedBlock)
        #expect(simBump.currentSnapshot.items.contains { $0.kind == .oneUpMushroom } || simBump.currentSnapshot.lives > 3)

        // C. 10-Coin Brick yields multiple coins across consecutive upward hits before exhausting
        var coinState = simBump.exportSavedState()
        coinState.mario.x = 14.0 * 16.0
        coinState.mario.y = 192.0
        coinState.mario.vy = 0
        coinState.mario.onGround = true
        coinState.coins = 0
        simBump.restoreState(coinState)
        for hit in 0..<4 {
            for f in 0..<34 {
                let holdJump = (f >= 1 && f <= 16)
                simBump.step(input: holdJump ? [.jump] : [])
            }
            if hit == 0 {
                #expect(simBump.currentSnapshot.tiles[9 * 64 + 14] == .brickMultiCoin, "10-coin brick should remain active after first hit")
            }
        }
        #expect(simBump.currentSnapshot.coins >= 3, "Repeatedly bumping 10-coin brick should award multiple coins")

        // D. Upward Corner Correction: clipping outer 2.5px of hardBlock at col 20 (x = 320) nudges Mario left into open shaft col 19
        var clipState = simBump.exportSavedState()
        // Mario right hitbox edge is x + 14.0; setting x = 308.5 puts right edge at 322.5 (2.5px overlap into col 20 = 320..336)
        clipState.mario.x = 308.5
        clipState.mario.y = 192.0
        clipState.mario.vx = 0
        clipState.mario.vy = 0
        clipState.mario.onGround = true
        simBump.restoreState(clipState)
        var minClipY = 192.0
        for f in 0..<28 {
            simBump.step(input: f < 24 ? [.jump] : [])
            minClipY = min(minClipY, simBump.currentSnapshot.mario.y)
        }
        #expect(minClipY < 156.0, "Corner correction should nudge Mario past outer block corner above row 9 bottom (y=160), got \(minClipY)")
    }

    @Test("Castle maze checkpoint loop-back vs correct corridor passage and timer-digit fireworks")
    func verifyCastleMazeLoopAndFlagpoleFireworks() {
        // 1. Maze loop-back vs correct corridor
        var maze = LevelBuilder(id: .w4_4, theme: .castle, scenery: .castleInterior, widthCols: 100)
        maze.fillGround()
        // Upper corridor at row 6 across cols 20..40
        maze.fillRect(.castleBrick, colRange: 20...40, rowRange: 7...7)
        maze.mazeCheckpoints = [
            MazeCheckpoint(checkCol: 35, minRow: 4, maxRow: 6, loopBackCol: 15)
        ]
        maze.addBowserArena(bridgeStartCol: 72, worldNumber: 4)
        let mazeMap: [LevelID: LevelDefinition] = [.w4_4: maze.build()]

        // Wrong path (ground row 12 at checkCol 35) -> loops back near col 15!
        let simWrong = GameSimulation(levels: mazeMap, startingLevel: .w4_4)
        simWrong.warpToLevel(.w4_4)
        var wrongState = simWrong.exportSavedState()
        wrongState.mario.x = 33.0 * 16.0
        wrongState.mario.y = 192.0
        wrongState.mario.onGround = true
        simWrong.restoreState(wrongState)
        for _ in 0..<30 {
            simWrong.step(input: [.right, .run])
        }
        #expect(simWrong.currentSnapshot.mario.x < 25.0 * 16.0, "Wrong corridor at maze checkpoint must seamlessly loop Mario back")

        // Correct path (upper corridor row 6 at checkCol 35) -> advances past col 35 without looping!
        let simRight = GameSimulation(levels: mazeMap, startingLevel: .w4_4)
        simRight.warpToLevel(.w4_4)
        var rightState = simRight.exportSavedState()
        rightState.mario.x = 33.0 * 16.0
        rightState.mario.y = 6.0 * 16.0
        rightState.mario.onGround = true
        simRight.restoreState(rightState)
        for _ in 0..<48 {
            simRight.step(input: [.right, .run])
        }
        #expect(simRight.currentSnapshot.mario.x > 36.0 * 16.0, "Correct corridor row must pass maze checkpoint without looping")

        // 2. Flagpole fireworks when timer ends in 6
        var goalStage = LevelBuilder(id: .w1_1, theme: .overworld, scenery: .hillsAndClouds, widthCols: 60)
        goalStage.fillGround()
        goalStage.addGoalFlagAndCastle(flagCol: 30, castleCol: 34)
        let goalMap: [LevelID: LevelDefinition] = [.w1_1: goalStage.build(), .w1_2: goalStage.build()]

        let simFireworks = GameSimulation(levels: goalMap, startingLevel: .w1_1)
        simFireworks.warpToLevel(.w1_1)
        var fwState = simFireworks.exportSavedState()
        fwState.timeRemaining = 26 // Ends in 6 -> 6 fireworks!
        fwState.mario.x = 29.0 * 16.0
        fwState.mario.y = 80.0
        fwState.mario.vx = 2.0
        fwState.mario.onGround = false
        simFireworks.restoreState(fwState)

        var fireworkSFXCount = 0
        var completed = false
        for _ in 0..<500 {
            let out = simFireworks.step(input: [.right])
            fireworkSFXCount += out.soundEffects.filter { $0 == .firework }.count
            if out.levelCompleted {
                completed = true
                break
            }
        }
        #expect(completed, "Flagpole sequence should complete and advance stage")
        #expect(fireworkSFXCount == 6, "Timer ending in 6 at flagpole grab must launch 6 fireworks (got \(fireworkSFXCount))")
    }

    // MARK: - 2. MarioAutoPlayer Stateless Tactical Decisions & Closed-Loop Campaign Clears

    @Test("MarioAutoPlayer stateless decideNextInput responds accurately across scene modes and hazards")
    func verifyAutoPlayerStatelessDecisions() {
        var b = LevelBuilder(id: .w1_1, theme: .overworld, scenery: .hillsAndClouds, widthCols: 64)
        b.fillGround()
        b.cutPit(cols: 12...14)
        b.addGoalFlagAndCastle(flagCol: 50, castleCol: 54)
        let map: [LevelID: LevelDefinition] = [.w1_1: b.build()]

        let sim = GameSimulation(levels: map, startingLevel: .w1_1)
        // Title screen -> pulses .start on frame 0
        let titleBtn = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: 0)
        #expect(titleBtn.contains(.start))

        sim.warpToLevel(.w1_1)
        var pitEdge = sim.exportSavedState()
        pitEdge.mario.x = 11.2 * 16.0
        pitEdge.mario.y = 192.0
        pitEdge.mario.vx = 2.2
        pitEdge.mario.onGround = true
        sim.restoreState(pitEdge)

        let jumpBtn = MarioAutoPlayer.decideNextInput(snapshot: sim.currentSnapshot, goal: .clearLevel, frame: 4)
        #expect(jumpBtn.contains(.jump) && jumpBtn.contains(.right), "AutoPlayer must trigger jump right before a bottomless pit")

        // Underwater pulse stroke check
        var water = LevelBuilder(id: .w2_2, theme: .underwater, scenery: .underwaterCoral, widthCols: 64)
        water.fillGround()
        water.addGoalFlagAndCastle(flagCol: 50, castleCol: 54)
        let waterSim = GameSimulation(levels: [.w2_2: water.build()], startingLevel: .w2_2)
        waterSim.warpToLevel(.w2_2)
        var deepState = waterSim.exportSavedState()
        deepState.mario.x = 64.0
        deepState.mario.y = 180.0
        deepState.mario.vy = 0.8
        deepState.mario.onGround = false
        waterSim.restoreState(deepState)

        let swimBtn = MarioAutoPlayer.decideNextInput(snapshot: waterSim.currentSnapshot, goal: .underwaterSwim, frame: 2)
        #expect(swimBtn.contains(.jump) && swimBtn.contains(.right), "Underwater AutoPlayer must stroke upward when sinking low")
    }

    @Test("MarioAutoPlayer closed-loop clears World 1-1 speedrun, World 1-1 landmarks, Underwater, and Castle Maze")
    func verifyAutoPlayerClosedLoopClearsAndDeterministicReplay() {
        let levels = MarioLevelRegistry.levelMap()

        // 1. World 1-1 standard speedrun clear + deterministic input replay verification
        let rep11 = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w1_1, goal: .clearLevel, maxFrames: 6000)
        #expect(rep11.cleared, "MarioAutoPlayer must clear World 1-1 (.clearLevel), notes=\(rep11.notes)")
        #expect(rep11.framesUsed == rep11.recordedInputs.count)
        #expect(rep11.framesUsed > 100)
        #expect(rep11.finalScore > 0)

        // Replay recordedInputs from frame 0 on a brand-new GameSimulation to prove 100% deterministic replayability!
        let replaySim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        replaySim.warpToLevel(.w1_1, preserveForm: false)
        var replayCleared = false
        for btn in rep11.recordedInputs {
            let out = replaySim.step(input: btn)
            if out.levelCompleted || out.gameCleared ||
               replaySim.currentSnapshot.levelID != .w1_1 ||
               replaySim.currentSnapshot.sceneMode == .flagpoleSequence {
                replayCleared = true
            }
        }
        #expect(replayCleared, "Recorded inputs from MarioAutoPlayer must deterministically clear World 1-1 on a fresh simulation")

        // 2. World 1-1 full landmarks route (col 21 power-up -> col 64 hidden 1-UP -> col 57 secret room -> flagpole)
        let repLandmarks = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w1_1, goal: .w1_1_landmarks, maxFrames: 7500)
        #expect(repLandmarks.cleared, "MarioAutoPlayer must clear World 1-1 (.w1_1_landmarks), notes=\(repLandmarks.notes)")
        #expect(repLandmarks.coinsCollected > 0 || repLandmarks.finalScore >= 1000)

        // 3. World 1-4 Bowser Castle clear
        let rep14 = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w1_4, goal: .clearLevel, maxFrames: 7500)
        #expect(rep14.cleared, "MarioAutoPlayer must clear World 1-4 Bowser Castle, notes=\(rep14.notes)")

        // 4. World 2-2 Underwater swim clear
        let rep22 = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w2_2, goal: .underwaterSwim, maxFrames: 8500)
        #expect(rep22.cleared, "MarioAutoPlayer must clear World 2-2 Underwater stage, notes=\(rep22.notes)")

        // 5. World 4-4 Castle Maze clear
        let rep44 = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w4_4, goal: .castleMazeClear, maxFrames: 9000)
        #expect(rep44.cleared, "MarioAutoPlayer must solve World 4-4 Castle Maze, notes=\(rep44.notes)")

        // 6. World 8-4 Final Pipe/Water/Bowser Castle clear + fresh zero-death replay determinism
        let rep84 = MarioAutoPlayer.runClosedLoop(levels: levels, level: .w8_4, goal: .castleMazeClear, maxFrames: 14000)
        #expect(rep84.cleared, "MarioAutoPlayer must solve World 8-4 Final Castle, maxX=\(rep84.maxMarioX), notes=\(rep84.notes)")
        let replay84Sim = GameSimulation(levels: levels, startingLevel: .w8_4, topScore: 0)
        replay84Sim.warpToLevel(.w8_4, preserveForm: false)
        var replay84Cleared = false
        var replay84Died = false
        var replay84VisitedWater = false
        for btn in rep84.recordedInputs {
            let out = replay84Sim.step(input: btn)
            if replay84Sim.currentSnapshot.subAreaID != nil { replay84VisitedWater = true }
            if replay84Sim.currentSnapshot.sceneMode == .dying { replay84Died = true }
            if out.levelCompleted || out.gameCleared || replay84Sim.currentSnapshot.sceneMode == .princessEnding {
                replay84Cleared = true
            }
        }
        #expect(replay84Cleared && replay84VisitedWater && !replay84Died, "World 8-4 recordedInputs must replay deterministically with 0 deaths through underwater subArea 0 to Princess Peach")
    }
}
