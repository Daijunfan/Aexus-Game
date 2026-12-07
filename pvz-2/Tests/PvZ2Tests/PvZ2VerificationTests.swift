import XCTest
@testable import PvZ2Core
@testable import PvZ2Storage
@testable import PvZ2Audio
@testable import PvZ2Renderer

final class PvZ2VerificationTests: XCTestCase {
    func testCampaignRosterAndPlantTiers() {
        XCTAssertEqual(EraID.allCases.count, 6)
        XCTAssertEqual(WorldCampaign.allStages.count, 36)
        XCTAssertEqual(WorldCampaign.allStages.filter(\.isBossStage).count, 6)
        XCTAssertGreaterThanOrEqual(PlantCatalog.all.count, 42)
        XCTAssertGreaterThanOrEqual(ZombieCatalog.all.count, 50)

        for spec in PlantCatalog.all {
            XCTAssertGreaterThan(spec.scaledHP(tier: 5), spec.scaledHP(tier: 1))
            XCTAssertGreaterThan(spec.autoPlantFoodChanceOnPlant(tier: 4), 0.25)
            XCTAssertGreaterThan(spec.autoPlantFoodChanceOnPlant(tier: 5), spec.autoPlantFoodChanceOnPlant(tier: 4))
        }
    }

    func testAncientEgyptRaSunStealAndExplorerExtinguish() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .ancientEgypt, stageNumber: 2, startImmediately: true)

        // Snow Pea extinguishes Explorer Zombie's torch!
        engine.seedSlots[0] = SeedSlotRuntime(plant: .snowPea, cooldownRemaining: 0, cooldownTotal: 1)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 1, row: 2))
        let expID = engine.spawnZombie(.explorerZombie, row: 2)
        if let idx = engine.zombies.firstIndex(where: { $0.id == expID }) {
            engine.zombies[idx].pos.x = PvZ2Constants.gridOriginX + 4.0 * PvZ2Constants.cellWidth
            XCTAssertTrue(engine.zombies[idx].hasTorchLit)
        }
        engine.stepTicks(240)
        if let idx = engine.zombies.firstIndex(where: { $0.id == expID }) {
            XCTAssertFalse(engine.zombies[idx].hasTorchLit, "Snow Pea must extinguish Explorer Zombie torch")
        }
    }

    func testPirateSeasPlankChasmDrowning() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.infinitePlantFood = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .pirateSeas, stageNumber: 1, startImmediately: true)

        // Row 0 cols 5..8 are open ocean water in Pirate Seas Day 1
        XCTAssertTrue(engine.isPirateWaterTile(col: 6, row: 0))
        XCTAssertFalse(engine.isPirateWaterTile(col: 6, row: 2))
        XCTAssertFalse(engine.plantSeed(slotIndex: 0, col: 6, row: 0), "Cannot plant in open Pirate ocean")

        let springSlot = engine.seedSlots.firstIndex(where: { $0.plant == .springBean })!
        XCTAssertTrue(engine.plantSeed(slotIndex: springSlot, col: 4, row: 0))
        let zid = engine.spawnZombie(.swashbuckler, row: 0)
        if let zIdx = engine.zombies.firstIndex(where: { $0.id == zid }) {
            engine.zombies[zIdx].isSwinging = false
            engine.zombies[zIdx].pos = Vec2(PvZ2Constants.gridOriginX + 4.5 * PvZ2Constants.cellWidth, GridCoord(col: 4, row: 0).center.y)
        }
        XCTAssertTrue(engine.feedPlantFoodAt(col: 4, row: 0))
        XCTAssertGreaterThanOrEqual(engine.metrics.drownedInPirateSea, 1)
    }

    func testWildWestMinecartSlideAndProspectorDynamite() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .wildWest, stageNumber: 1, startImmediately: true)

        let cart = engine.minecarts[0]
        XCTAssertTrue(engine.plantSeed(slotIndex: 1, col: cart.col, row: cart.snappedRow))
        XCTAssertTrue(engine.beginMinecartDrag(at: cart.worldCenter))
        engine.updateMinecartDrag(to: GridCoord(col: cart.col, row: 4).center)
        engine.endMinecartDrag()

        XCTAssertEqual(engine.minecarts[0].snappedRow, 4)
        XCTAssertEqual(engine.plants[0].row, 4)
        XCTAssertGreaterThanOrEqual(engine.metrics.minecartSlidesPerformed, 1)

        // Prospector jumps to col 0 and walks rightward!
        let pid = engine.spawnZombie(.prospectorZombie, row: 0)
        if let idx = engine.zombies.firstIndex(where: { $0.id == pid }) {
            engine.zombies[idx].pos.x = PvZ2Constants.gridOriginX + 6.0 * PvZ2Constants.cellWidth
            engine.zombies[idx].dynamiteTimer = 0.05
        }
        engine.stepTicks(30)
        if let idx = engine.zombies.firstIndex(where: { $0.id == pid }) {
            XCTAssertTrue(engine.zombies[idx].walkingRightward)
            XCTAssertLessThan(engine.zombies[idx].pos.x, PvZ2Constants.gridOriginX + 120)
        }
    }

    func testKongfuTaijiPlantFoodAndWeaponStandAndRadish() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .kongfuWorld, stageNumber: 1, startImmediately: true)

        let taiji = engine.taijiTiles[0].coord
        let radishIdx = engine.seedSlots.firstIndex(where: { $0.plant == .resistantRadish })!
        XCTAssertTrue(engine.plantSeed(slotIndex: radishIdx, col: taiji.col, row: taiji.row))
        _ = engine.spawnZombie(.qigongZombie, row: taiji.row)

        engine.stepTicks(120 * 13)
        XCTAssertGreaterThanOrEqual(engine.metrics.taijiPlantFoodsProduced, 1)
        XCTAssertGreaterThanOrEqual(engine.metrics.qigongPullsBlocked, 1)
    }

    func testFarFutureLinkedPowerTileCascadeAndEMPeach() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.infinitePlantFood = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .farFuture, stageNumber: 5, startImmediately: true)

        let laserSlot = engine.seedSlots.firstIndex(where: { $0.plant == .laserBean })!
        for r in 0..<5 {
            XCTAssertTrue(engine.plantSeed(slotIndex: laserSlot, col: 1, row: r))
            _ = engine.spawnZombie(.roboCone, row: r)
        }

        let defeatedBefore = engine.metrics.zombiesDefeated
        XCTAssertTrue(engine.feedPlantFoodAt(col: 1, row: 0))
        XCTAssertEqual(engine.metrics.powerTileCascadesTriggered, 1)
        XCTAssertGreaterThanOrEqual(engine.metrics.zombiesDefeated - defeatedBefore, 5, "All 5 linked Alpha-Green Laser Beans must fire hyper-lasers simultaneously!")
    }

    func testDarkAgesJesterReflectionAndWizardSheepRestore() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.infiniteCoins = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .darkAges, stageNumber: 3, startImmediately: true)

        engine.seedSlots[0] = SeedSlotRuntime(plant: .sunflower, cooldownRemaining: 0, cooldownTotal: 1)
        engine.seedSlots[1] = SeedSlotRuntime(plant: .peashooter, cooldownRemaining: 0, cooldownTotal: 1)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 0))
        XCTAssertTrue(engine.plantSeed(slotIndex: 1, col: 1, row: 1))
        let jid = engine.spawnZombie(.jesterZombie, row: 1)
        if let jIdx = engine.zombies.firstIndex(where: { $0.id == jid }) {
            engine.zombies[jIdx].pos.x = PvZ2Constants.gridOriginX + 3.2 * PvZ2Constants.cellWidth
        }

        let wid = engine.spawnZombie(.wizardZombie, row: 0)
        if let wIdx = engine.zombies.firstIndex(where: { $0.id == wid }) {
            engine.zombies[wIdx].specialTimer = 0.2
        }

        engine.stepTicks(240)
        XCTAssertGreaterThanOrEqual(engine.metrics.jesterProjectilesReflected, 1)
        XCTAssertGreaterThanOrEqual(engine.metrics.sheepCursesApplied, 1)
        XCTAssertTrue(engine.plants.contains(where: \.isSheep))

        // Tactical Cuke kills Wizard -> all Sheep immediately revert to normal plants!
        XCTAssertTrue(engine.activateTacticalPowerUp(.tacticalCuke))
        XCTAssertFalse(engine.plants.contains(where: \.isSheep))
        XCTAssertGreaterThanOrEqual(engine.metrics.sheepCursesRestored, 1)
    }

    func testZeroRestartLiveTrainerSQLiteAndSilentAudio() throws {
        let db = ProfileDatabase(path: ":memory:")
        let engine = GameEngine()
        engine.warpToStage(era: .ancientEgypt, stageNumber: 6, startImmediately: true)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 1))
        let pID = engine.plants[0].id

        // Toggle live cheats mid-Boss-battle without restarting!
        engine.trainer.infiniteSun = true
        engine.trainer.allPlantsMaxTier = true
        engine.trainer.invinciblePlants = true
        engine.trainer.oneHitKill = true
        engine.trainer.speedMultiplier = 3
        XCTAssertTrue(engine.plants.contains(where: { $0.id == pID }))
        XCTAssertGreaterThanOrEqual(engine.sun, 9990)

        // Defeat Sphinx-inator Boss and verify progression!
        for _ in 0..<240 {
            AutoPlayBot.act(on: engine)
            engine.stepFrame()
            if engine.screen == .victory { break }
        }
        XCTAssertEqual(engine.screen, .victory)
        XCTAssertTrue(engine.profile.unlockedEras.contains(.pirateSeas))

        db.saveProfile(engine.profile)
        db.recordStageClear(stageID: engine.stage.id, clearSeconds: engine.elapsedBattleTime)
        XCTAssertEqual(db.listStageClears().count, 1)
        XCTAssertTrue(db.loadProfile().unlockedEras.contains(.pirateSeas))

        // Verify silent DSP audio diagnostics
        let synth = EraAudioSynthesizer(headlessSilentMode: true)
        let diag = synth.renderOfflineDiagnostics()
        XCTAssertEqual(diag.themesVerified, 8)
        XCTAssertEqual(diag.clippedSamples, 0)

        // Verify @2x snapshot & 1024px icon generation
        let snapURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("test_pvz2_snap_\(UUID().uuidString).png")
        let iconURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("test_pvz2_icon_\(UUID().uuidString).png")
        defer {
            try? FileManager.default.removeItem(at: snapURL)
            try? FileManager.default.removeItem(at: iconURL)
        }
        let dims = try IconAndSnapshotRenderer.saveSnapshotPNG(engine: engine, to: snapURL, scale: 2)
        XCTAssertEqual(dims.width, 2880)
        XCTAssertEqual(dims.height, 1800)
        try IconAndSnapshotRenderer.renderAppIconPNG(size: 1024, to: iconURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: iconURL.path))
    }

    func testReversibleMaxTierToggleAndPlantFoodImmunity() {
        let engine = GameEngine()
        engine.warpToStage(era: .ancientEgypt, stageNumber: 1, startImmediately: true)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 2))
        XCTAssertEqual(engine.plants[0].tier, 1)
        let tier1HP = engine.plants[0].maxHP

        // Enable Max Tier 5 live -> active plant upgrades to Tier 5 without touching saved profile.plantTiers!
        engine.trainer.allPlantsMaxTier = true
        XCTAssertEqual(engine.plants[0].tier, 5)
        XCTAssertGreaterThan(engine.plants[0].maxHP, tier1HP * 2.0)
        XCTAssertEqual(engine.profile.plantTiers[.sunflower], 1, "Saved profile tier must remain unpolluted")

        // Disable Max Tier 5 live -> active plant cleanly reverts to Tier 1!
        engine.trainer.allPlantsMaxTier = false
        XCTAssertEqual(engine.plants[0].tier, 1)
        XCTAssertEqual(engine.plants[0].maxHP, tier1HP, accuracy: 0.01)

        // Feed Plant Food -> plant gains plantFoodTimer > 0 and rejects duplicate Plant Food feed!
        engine.plantFoodCount = 3
        XCTAssertTrue(engine.feedPlantFoodAt(col: 0, row: 2))
        XCTAssertEqual(engine.plantFoodCount, 2)
        XCTAssertFalse(engine.feedPlantFoodAt(col: 0, row: 2), "Must not swallow a second Plant Food while ultimate is active")
        XCTAssertEqual(engine.plantFoodCount, 2)
    }

    func testKongfuNunchakuDeflectsPeasButTakesLobbedMelonDamage() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .kongfuWorld, stageNumber: 2, startImmediately: true)

        engine.seedSlots[0] = SeedSlotRuntime(plant: .winterMelon, cooldownRemaining: 0, cooldownTotal: 1)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 1, row: 2))
        let nid = engine.spawnZombie(.drinkingMonk, row: 2)
        if let idx = engine.zombies.firstIndex(where: { $0.id == nid }) {
            engine.zombies[idx].pos.x = PvZ2Constants.gridOriginX + 4.5 * PvZ2Constants.cellWidth
        }
        let startHP = engine.zombies.first(where: { $0.id == nid })!.hp
        engine.stepTicks(240)
        let curHP = engine.zombies.first(where: { $0.id == nid })?.hp ?? 0
        XCTAssertLessThan(curHP, startHP, "Lobbed Winter Melon must bypass Nunchaku deflection and damage Nunchaku Monk")
    }

    func testTorchwoodPlantFoodBlueFlameSurvivesMaxTierToggle() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .wildWest, stageNumber: 3, startImmediately: true)

        engine.seedSlots[0] = SeedSlotRuntime(plant: .torchwood, cooldownRemaining: 0, cooldownTotal: 1)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 2, row: 2))
        XCTAssertEqual(engine.plants[0].torchFlameLevel, 1)

        // Feed Plant Food at Tier 1 -> permanently becomes Level 2 Blue Flame!
        engine.plantFoodCount = 2
        XCTAssertTrue(engine.feedPlantFoodAt(col: 2, row: 2))
        XCTAssertEqual(engine.plants[0].torchFlameLevel, 2)

        // Toggle Max Tier 5 ON -> upgrades to Level 3 Purple Plasma!
        engine.trainer.allPlantsMaxTier = true
        XCTAssertEqual(engine.plants[0].torchFlameLevel, 3)

        // Toggle Max Tier 5 OFF -> MUST preserve permanent Level 2 Plant Food Blue Flame!
        engine.trainer.allPlantsMaxTier = false
        XCTAssertEqual(engine.plants[0].torchFlameLevel, 2, "Disabling Max Tier 5 must never erase legitimate Plant Food Blue Flame")
    }

    func testInfiNutDownedHologramNeverResurrectsOnMaxTierToggle() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .farFuture, stageNumber: 1, startImmediately: true)

        let infiSlot = engine.seedSlots.firstIndex(where: { $0.plant == .infiNut })!
        XCTAssertTrue(engine.plantSeed(slotIndex: infiSlot, col: 3, row: 2))
        engine.plants[0].hp = 0 // Downed hologram rebuilding
        XCTAssertTrue(engine.plants[0].isHologramDown)

        // Rapidly toggle Max Tier 5 ON and OFF -> downed hologram must stay at 0 HP!
        engine.trainer.allPlantsMaxTier = true
        XCTAssertEqual(engine.plants[0].hp, 0)
        XCTAssertTrue(engine.plants[0].isHologramDown)
        engine.trainer.allPlantsMaxTier = false
        XCTAssertEqual(engine.plants[0].hp, 0)
    }

    func testJesterReflectsWhileSpinningButTakesHitsWhileBiting() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .darkAges, stageNumber: 2, startImmediately: true)

        engine.seedSlots[0] = SeedSlotRuntime(plant: .peashooter, cooldownRemaining: 0, cooldownTotal: 1)
        engine.seedSlots[1] = SeedSlotRuntime(plant: .wallNut, cooldownRemaining: 0, cooldownTotal: 1)
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 1))
        XCTAssertTrue(engine.plantSeed(slotIndex: 1, col: 3, row: 1))

        // Spawn Jester right on top of Wall-nut so Jester stops spinning to bite Wall-nut!
        let jid = engine.spawnZombie(.jesterZombie, row: 1)
        if let idx = engine.zombies.firstIndex(where: { $0.id == jid }) {
            engine.zombies[idx].pos.x = GridCoord(col: 3, row: 1).center.x + 12
        }
        let initialHP = engine.zombies.first(where: { $0.id == jid })!.hp
        engine.stepTicks(220)
        let afterHP = engine.zombies.first(where: { $0.id == jid })?.hp ?? 0
        XCTAssertLessThan(afterHP, initialHP, "Jester biting a Wall-nut stops spinning and must take normal Pea damage!")
    }

    func testSheepCannotBeShoveledAndMowerWizardExitRestoresSheep() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .darkAges, stageNumber: 3, startImmediately: true)

        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 2, row: 2))
        let wid = engine.spawnZombie(.wizardZombie, row: 0)
        if let idx = engine.zombies.firstIndex(where: { $0.id == wid }) {
            engine.zombies[idx].specialTimer = 0.01
            engine.zombies[idx].pos.x = PvZ2Constants.gridOriginX + 220
        }
        engine.stepTicks(4)
        XCTAssertTrue(engine.plants[0].isSheep)
        XCTAssertFalse(engine.digPlantAt(col: 2, row: 2), "Sheep plant must reject shovel digging!")

        // Trigger Row 0 Lawn Mower to run over Wizard -> Sheep must restore!
        engine.mowers[0].triggered = true
        engine.stepTicks(90)
        XCTAssertFalse(engine.plants[0].isSheep, "Lawn Mower killing Wizard must restore all cursed sheep!")
    }

    func testPowerTileCascadeSkipsSheepAndActiveUltimates() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.infinitePlantFood = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .farFuture, stageNumber: 1, startImmediately: true)

        let laserSlot = engine.seedSlots.firstIndex(where: { $0.plant == .laserBean })!
        XCTAssertTrue(engine.plantSeed(slotIndex: laserSlot, col: 1, row: 0))
        XCTAssertTrue(engine.plantSeed(slotIndex: laserSlot, col: 1, row: 2))
        // Curse (1,2) into a sheep
        engine.plants[1].cursedByWizardID = 999
        XCTAssertTrue(engine.feedPlantFoodAt(col: 1, row: 0))
        XCTAssertEqual(engine.plants[1].plantFoodTimer, 0, "Cursed sheep on linked Power Tile must not fire ultimate")
    }

    func testPureZeroCheatSinglePlayerStageClear() {
        let engine = GameEngine()
        XCTAssertFalse(engine.trainer.hasAnyActiveCheat, "Cold launch must have all cheats OFF and 1x speed")
        engine.prepareStage(WorldCampaign.stage(era: .ancientEgypt, number: 1), autoStartBattle: true)
        var ticks = 0
        while engine.screen == .battle && ticks < 120 * 180 {
            if ticks % 18 == 0 { AutoPlayBot.act(on: engine) }
            engine.stepFrame()
            ticks += 1
        }
        XCTAssertEqual(engine.screen, .victory, "Stage 1-1 must be cleanly winnable with zero cheats on default balance")
    }

    func testMultiWizardIndependentSheepIsolationAndWalCheckpoint() {
        let engine = GameEngine()
        engine.trainer.unlockAllWorlds = true
        engine.trainer.infiniteSun = true
        engine.trainer.noSeedCooldown = true
        engine.warpToStage(era: .darkAges, stageNumber: 4, startImmediately: true)

        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 0))
        XCTAssertTrue(engine.plantSeed(slotIndex: 0, col: 0, row: 4))
        let p0ID = engine.plants[0].id
        let p4ID = engine.plants[1].id

        let wizA = engine.spawnZombie(.wizardZombie, row: 0)
        let wizB = engine.spawnZombie(.wizardZombie, row: 4)
        // Bind p0 to wizA and p4 to wizB deterministically
        engine.plants[0].cursedByWizardID = wizA
        engine.plants[1].cursedByWizardID = wizB
        XCTAssertTrue(engine.plants.first(where: { $0.id == p0ID })!.isSheep)
        XCTAssertTrue(engine.plants.first(where: { $0.id == p4ID })!.isSheep)

        // Kill ONLY wizA via Row 0 Lawn Mower -> p0 MUST restore, while p4 cursed by wizB MUST stay a sheep!
        if let idxA = engine.zombies.firstIndex(where: { $0.id == wizA }) {
            engine.zombies[idxA].pos.x = PvZ2Constants.gridOriginX + 200
        }
        if let idxB = engine.zombies.firstIndex(where: { $0.id == wizB }) {
            engine.zombies[idxB].specialTimer = 999.0 // Hold wizB from casting again during 80 ticks
        }
        engine.mowers[0].triggered = true
        engine.stepTicks(80)

        XCTAssertFalse(engine.plants.first(where: { $0.id == p0ID })!.isSheep, "Killing Wizard A must restore Wizard A's cursed sheep")
        XCTAssertTrue(engine.plants.first(where: { $0.id == p4ID })!.isSheep, "Wizard B's cursed sheep must remain a sheep while Wizard B is alive")

        // Now kill wizB via Row 4 Lawn Mower -> p4 MUST restore too!
        if let idxB = engine.zombies.firstIndex(where: { $0.id == wizB }) {
            engine.zombies[idxB].pos.x = PvZ2Constants.gridOriginX + 200
        }
        engine.mowers[4].triggered = true
        engine.stepTicks(80)
        XCTAssertFalse(engine.plants.first(where: { $0.id == p4ID })!.isSheep, "Killing Wizard B must restore Wizard B's cursed sheep")

        // Verify SQLite WAL checkpointAndClose folds journal cleanly
        let tmpDB = "/tmp/pvz2_wal_check_\(UUID().uuidString).sqlite3"
        defer {
            try? FileManager.default.removeItem(atPath: tmpDB)
            try? FileManager.default.removeItem(atPath: tmpDB + "-wal")
            try? FileManager.default.removeItem(atPath: tmpDB + "-shm")
        }
        do {
            let db = ProfileDatabase(path: tmpDB)
            var prof = PlayerProfileState()
            prof.coins = 77777
            db.saveProfile(prof)
            db.checkpointAndClose()
            let walSize = (try? FileManager.default.attributesOfItem(atPath: tmpDB + "-wal")[.size] as? Int) ?? 0
            XCTAssertEqual(walSize, 0, "PRAGMA wal_checkpoint(TRUNCATE) must truncate -wal to 0 bytes on close")
        }
        let reopened = ProfileDatabase(path: tmpDB)
        XCTAssertEqual(reopened.loadProfile().coins, 77777)
        reopened.checkpointAndClose()
    }
}
