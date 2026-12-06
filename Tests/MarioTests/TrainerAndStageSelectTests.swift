import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@Suite("Super Mario Bros. (1985) Live Trainer & 32-Stage Select Tests")
struct TrainerAndStageSelectTests {

    @Test("Default TrainerConfig is 100% disabled for authentic 1985 gameplay")
    func verifyAuthentic1985Defaults() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        #expect(!sim.trainerConfig.hasAnyActive)
        #expect(sim.trainerConfig.activeCount == 0)
        #expect(!sim.trainerConfig.infiniteLives)
        #expect(!sim.trainerConfig.keepBestPowerUp)
        #expect(!sim.trainerConfig.starmanInvincible)
        #expect(!sim.trainerConfig.continuousJump)
        #expect(!sim.trainerConfig.freezeTimer)
        #expect(sim.currentSnapshot.overlayMode == .none)
    }

    @Test("1. Infinite Lives prevents life loss on pit fall & death, and restores normal loss when disabled")
    func verifyInfiniteLivesToggleAndRecovery() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        let enabled = sim.toggleInfiniteLives()
        #expect(enabled == true)
        #expect(sim.currentSnapshot.lives >= 99)

        // Drop Mario into the World 1-1 pit
        var pitState = sim.exportSavedState()
        pitState.mario.x = 70.0 * 16.0
        pitState.mario.y = 252.0
        pitState.mario.onGround = false
        sim.restoreState(pitState)

        for _ in 0..<480 {
            _ = sim.step(input: [])
            if sim.currentSnapshot.sceneMode == .playing && sim.currentSnapshot.mario.y < 220.0 {
                break
            }
        }
        #expect(sim.currentSnapshot.lives >= 99, "Infinite Lives must keep lives >= 99 after pit respawn")
        #expect(sim.currentSnapshot.sceneMode != .gameOver)

        // Disable Infinite Lives and verify normal life decrement resumes immediately
        let nowEnabled = sim.toggleInfiniteLives()
        #expect(nowEnabled == false)

        var normalPitState = sim.exportSavedState()
        normalPitState.lives = 3
        normalPitState.mario.x = 70.0 * 16.0
        normalPitState.mario.y = 252.0
        normalPitState.mario.onGround = false
        sim.restoreState(normalPitState)

        for _ in 0..<480 {
            _ = sim.step(input: [])
            if sim.currentSnapshot.sceneMode == .playing && sim.currentSnapshot.mario.y < 220.0 {
                break
            }
        }
        #expect(sim.currentSnapshot.lives == 2, "Disabling Infinite Lives must restore normal life decrement (3 -> 2)")
    }

    @Test("2. Keep Best Power-Up upgrades to Fire safely under ceilings, prevents downgrade on hit, and restores on disable")
    func verifyKeepBestPowerUpAndCeilingSafety() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        // Place Small Mario directly underneath brick at col 20, row 9 (pixels y = 144..160)
        var ceilingState = sim.exportSavedState()
        ceilingState.mario.form = .small
        ceilingState.mario.x = 20.0 * 16.0
        ceilingState.mario.y = 10.0 * 16.0
        ceilingState.mario.onGround = false
        sim.restoreState(ceilingState)

        let fireOn = sim.toggleKeepBestPowerUp()
        #expect(fireOn == true)
        #expect(sim.currentSnapshot.mario.form == .fire)
        #expect(sim.currentSnapshot.mario.y >= 10.0 * 16.0 - 0.5, "Upgrading under a solid brick must not clip Mario into the ceiling")

        // Collide with an active Goomba -> must remain Fire Mario and stay alive
        var hitState = sim.exportSavedState()
        hitState.mario.x = 8.0 * 16.0
        hitState.mario.y = 11.0 * 16.0
        hitState.mario.onGround = true
        hitState.mario.invincibleTimer = 0
        hitState.mario.starTimer = 0
        hitState.enemies = [
            EnemyEntity(id: 8001, kind: .goomba, phase: .walking, x: 8.0 * 16.0 + 2.0, y: 12.0 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true)
        ]
        sim.restoreState(hitState)

        for _ in 0..<10 {
            _ = sim.step(input: [])
        }
        #expect(sim.currentSnapshot.mario.form == .fire)
        #expect(sim.currentSnapshot.sceneMode == .playing)

        // Disable Keep Best Power-Up -> enemy hit must now downgrade Mario normally
        let fireOff = sim.toggleKeepBestPowerUp()
        #expect(fireOff == false)

        var downgradeState = sim.exportSavedState()
        downgradeState.mario.form = .fire
        downgradeState.mario.x = 8.0 * 16.0
        downgradeState.mario.y = 11.0 * 16.0
        downgradeState.mario.onGround = true
        downgradeState.mario.invincibleTimer = 0
        downgradeState.mario.starTimer = 0
        downgradeState.enemies = [
            EnemyEntity(id: 8002, kind: .goomba, phase: .walking, x: 8.0 * 16.0 + 2.0, y: 12.0 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true)
        ]
        sim.restoreState(downgradeState)

        for _ in 0..<45 {
            _ = sim.step(input: [])
        }
        #expect(sim.currentSnapshot.mario.form != .fire, "Disabling Keep Best Power-Up must restore normal damage downgrade")
    }

    @Test("3. Starman Invincible defeats Goomba, Koopa, Firebar, and Bowser with zero damage and reverts BGM cleanly on disable")
    func verifyStarmanInvincibleCombatAndBGMTransition() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_4, topScore: 0)
        sim.jumpToStage(.w1_4, preserveTrainer: false, skipIntro: true)

        let starOn = sim.toggleStarmanInvincible()
        #expect(starOn == true)
        #expect(sim.currentSnapshot.mario.starTimer > 0)
        #expect(sim.currentActiveAudioTrack() == .starman)

        var combatState = sim.exportSavedState()
        let baseX = combatState.mario.x
        let baseY = combatState.mario.y
        combatState.mario.onGround = true
        combatState.enemies = [
            EnemyEntity(id: 8101, kind: .goomba, phase: .walking, x: baseX + 2.0, y: baseY, vx: -0.5, vy: 0, activated: true, alive: true),
            EnemyEntity(id: 8102, kind: .koopaGreen, phase: .walking, x: baseX + 2.0, y: baseY - 8.0, vx: -0.5, vy: 0, activated: true, alive: true),
            EnemyEntity(id: 8103, kind: .fireBarClockwise, phase: .idle, x: baseX + 2.0, y: baseY, anchorX: baseX + 2.0, anchorY: baseY, angle: 0, param: 6, activated: true, alive: true),
            EnemyEntity(id: 8104, kind: .bowser, phase: .walking, x: baseX + 2.0, y: baseY - 16.0, vx: -0.3, vy: 0, hp: 5, activated: true, alive: true)
        ]
        sim.restoreState(combatState)

        var lastOutput = SimulationStepOutput(activeTrack: .none)
        for _ in 0..<8 {
            lastOutput = sim.step(input: [])
        }
        #expect(lastOutput.activeTrack == .starman)
        #expect(sim.currentSnapshot.sceneMode == .playing)
        let activeHostiles = sim.currentSnapshot.enemies.filter { $0.alive && $0.phase != .flippedDead }
        #expect(activeHostiles.isEmpty, "Starman Invincible must defeat Goomba, Koopa, Firebar, and Bowser on contact")

        // Disable Starman -> starTimer immediately clears and BGM reverts to .castle
        let starOff = sim.toggleStarmanInvincible()
        #expect(starOff == false)
        #expect(sim.currentSnapshot.mario.starTimer == 0)
        let afterOffOutput = sim.step(input: [])
        #expect(afterOffOutput.activeTrack == .castle, "Disabling Starman in World 1-4 must revert immediately to castle BGM")

        // Verify normal enemy collision hurts Small Mario again when Starman is off
        var normalHit = sim.exportSavedState()
        normalHit.mario.form = .small
        normalHit.mario.x = baseX
        normalHit.mario.y = baseY
        normalHit.mario.onGround = true
        normalHit.mario.invincibleTimer = 0
        normalHit.mario.starTimer = 0
        normalHit.enemies = [
            EnemyEntity(id: 8105, kind: .goomba, phase: .walking, x: baseX + 2.0, y: baseY, vx: -0.5, vy: 0, activated: true, alive: true)
        ]
        sim.restoreState(normalHit)
        for _ in 0..<6 {
            _ = sim.step(input: [])
        }
        #expect(sim.currentSnapshot.sceneMode == .dying, "With Starman off, Small Mario colliding with Goomba must enter dying state")
    }

    @Test("4. Continuous Jump enables repeated mid-air jumps and restores single jump when disabled")
    func verifyContinuousJumpMidAirClimbAndDisable() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        let groundY = sim.currentSnapshot.mario.y
        let jumpOn = sim.toggleContinuousJump()
        #expect(jumpOn == true)

        var minY = groundY
        var airJumpsTriggered = 0
        for frame in 0..<90 {
            let pressJump = (frame % 12) < 3
            let airborneBefore = !sim.currentSnapshot.mario.onGround
            let vyBefore = sim.currentSnapshot.mario.vy
            _ = sim.step(input: pressJump ? [.jump] : [])
            if airborneBefore && (frame % 12 == 0) && sim.currentSnapshot.mario.vy < vyBefore {
                airJumpsTriggered += 1
            }
            minY = min(minY, sim.currentSnapshot.mario.y)
        }
        #expect(airJumpsTriggered >= 2, "Continuous Jump must trigger multiple edge-triggered mid-air jumps")
        #expect((groundY - minY) > 90.0, "Continuous Jump must climb significantly higher than a single NES jump")

        // Disable Continuous Jump and verify mid-air press no longer grants upward velocity
        let jumpOff = sim.toggleContinuousJump()
        #expect(jumpOff == false)

        sim.jumpToStage(.w1_1, preserveTrainer: true, skipIntro: true)
        _ = sim.step(input: [.jump])
        for _ in 0..<18 {
            _ = sim.step(input: [])
        }
        #expect(!sim.currentSnapshot.mario.onGround)
        let vyBeforeTap = sim.currentSnapshot.mario.vy
        _ = sim.step(input: [.jump])
        let vyAfterTap = sim.currentSnapshot.mario.vy
        #expect(vyAfterTap >= vyBeforeTap - 0.01, "Disabling Continuous Jump must block mid-air upward impulses")
    }

    @Test("5. Freeze Timer halts countdown and hurry-up, and resumes countdown when disabled")
    func verifyFreezeTimerToggle() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        let initialTime = sim.currentSnapshot.timeRemaining
        _ = sim.toggleFreezeTimer()
        for _ in 0..<96 {
            _ = sim.step(input: [])
        }
        #expect(sim.currentSnapshot.timeRemaining == initialTime)
        #expect(!sim.currentSnapshot.hurryUp)

        _ = sim.toggleFreezeTimer()
        for _ in 0..<72 {
            _ = sim.step(input: [])
        }
        #expect(sim.currentSnapshot.timeRemaining < initialTime)
    }

    @Test("6. All 32 stages (1-1 through 8-4) load via jumpToStage, advance cleanly, and preserve active cheats")
    func verifyAll32StageSelectAndCatalog() {
        let catalog = MarioLevelRegistry.stageCatalogEntries
        #expect(catalog.count == 32)
        #expect(catalog.first?.levelID == .w1_1)
        #expect(catalog.last?.levelID == .w8_4)
        #expect(LevelID.w1_1.previous == nil)
        #expect(LevelID.w8_4.previous == .w8_3)

        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        let activeCheats = TrainerConfig(
            infiniteLives: true,
            keepBestPowerUp: true,
            starmanInvincible: false,
            continuousJump: true,
            freezeTimer: true
        )
        sim.setTrainerConfig(activeCheats)

        for entry in catalog {
            sim.jumpToStage(entry.levelID, preserveTrainer: true, skipIntro: true)
            for _ in 0..<30 {
                _ = sim.step(input: [])
            }
            let snap = sim.currentSnapshot
            #expect(snap.levelID == entry.levelID)
            #expect(snap.subAreaID == nil)
            #expect(snap.trainerConfig == activeCheats)
            #expect(snap.mario.form == .fire)
            #expect(snap.lives >= 99)
            #expect(snap.sceneMode != .gameOver)
        }
    }

    @Test("7. Runtime hot-toggling cheats never restarts the level or resets Mario coordinates")
    func verifyHotToggleZeroRestart() {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        for _ in 0..<50 {
            _ = sim.step(input: [.right, .run])
        }
        let xBefore = sim.currentSnapshot.mario.x
        let frameBefore = sim.currentSnapshot.frameIndex
        let levelBefore = sim.currentSnapshot.levelID
        #expect(xBefore > 80.0)

        _ = sim.toggleInfiniteLives()
        _ = sim.toggleKeepBestPowerUp()
        _ = sim.toggleStarmanInvincible()
        _ = sim.toggleContinuousJump()
        _ = sim.toggleFreezeTimer()

        #expect(sim.currentSnapshot.levelID == levelBefore)
        #expect(sim.currentSnapshot.frameIndex == frameBefore)
        #expect(abs(sim.currentSnapshot.mario.x - xBefore) < 0.001)
        #expect(sim.trainerConfig.activeCount == 5)

        sim.disableAllCheats()
        #expect(!sim.trainerConfig.hasAnyActive)
        #expect(sim.currentSnapshot.levelID == levelBefore)
        #expect(sim.currentSnapshot.frameIndex == frameBefore)
        #expect(abs(sim.currentSnapshot.mario.x - xBefore) < 0.001)
    }

    @Test("8. SQLite persists trainer preferences and 32-stage jump history cleanly")
    func verifySQLiteTrainerPreferencesAndStageHistory() throws {
        let db = try MarioDatabase(databasePath: ":memory:")
        #expect(db.loadTrainerPreferences() == nil)

        var cfg = TrainerConfig()
        cfg.infiniteLives = true
        cfg.starmanInvincible = true
        let record = TrainerPreferencesRecord(
            lastSelectedStageCode: LevelID.w8_4.code,
            lastTrainerConfig: cfg,
            showHUDIndicator: true
        )
        try db.saveTrainerPreferences(record)
        let loaded = db.loadTrainerPreferences()
        #expect(loaded?.lastSelectedLevelID == .w8_4)
        #expect(loaded?.lastTrainerConfig == cfg)

        try db.recordStageJump(levelID: .w1_2, source: "test")
        try db.recordStageJump(levelID: .w8_4, source: "test")
        let history = db.recentStageJumps(limit: 5)
        #expect(history.count == 2)
        #expect(history.first?.levelID == .w8_4)
        #expect(history.last?.levelID == .w1_2)
    }
}
