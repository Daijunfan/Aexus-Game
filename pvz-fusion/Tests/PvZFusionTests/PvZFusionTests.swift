import XCTest
@testable import FusionCore
@testable import FusionStorage
@testable import FusionAssets
@testable import FusionAudio
@testable import FusionUI

final class PvZFusionTests: XCTestCase {

    func testCatalogAndRecipeCompleteness() throws {
        XCTAssertEqual(PlantCatalog.allPlants.count, 112)
        XCTAssertEqual(FusionRegistry.uniqueFusionResultIds.count, 73)
        XCTAssertEqual(FusionRegistry.allRecipes.count, 111)
        XCTAssertEqual(PlantCatalog.ultimateFusions.count, 16)
        XCTAssertEqual(ZombieCatalog.allZombies.count, 23)
        XCTAssertEqual(LevelCatalog.allLevels.count, 50)

        let requiredIds = [
            "pea_sunflower", "cherry_shooter", "cherry_gatling", "sun_nut", "cherry_nut",
            "potato_nut", "ice_fume_shroom", "flame_fume_shroom", "hypno_nut", "sun_bomb",
            "bucket_nut", "football_tall_nut", "kelp_cattail",
            "ultimate_cherrizilla", "ultimate_obsidian_tall_nut", "ultimate_emerald_leaf",
            "ultimate_coblivion_cannon", "ultimate_icicle_gatling", "ultimate_solar_gatling",
            "ultimate_spikesidian"
        ]
        for rid in requiredIds {
            XCTAssertNotNil(PlantCatalog.spec(rid), "Missing required plant \(rid)")
            XCTAssertNotNil(MediaAtlas.shared.plantImage(rid), "Missing sprite for \(rid)")
        }
        for p in PlantCatalog.allPlants {
            XCTAssertNotNil(MediaAtlas.shared.plantImage(p.id), "Missing sprite for plant \(p.id)")
            XCTAssertNotNil(MediaAtlas.shared.plantImage(p.id, secondaryPose: true), "Missing pose 2 sprite for plant \(p.id)")
        }
        for z in ZombieCatalog.allZombies {
            XCTAssertNotNil(MediaAtlas.shared.zombieImage(z.id), "Missing sprite for zombie \(z.id)")
            XCTAssertNotNil(MediaAtlas.shared.zombieImage(z.id, secondaryPose: true), "Missing pose 2 sprite for zombie \(z.id)")
        }
    }

    func testWaterAndRoofFourLayerConsistency() throws {
        var god = TrainerState()
        god.enableGodSuite()
        let poolEng = BattleEngine(level: LevelCatalog.odysseyLevels[6], trainer: god)

        XCTAssertEqual(poolEng.plantCard("lily_pad", row: 2, col: 0), .planted(plantId: "lily_pad"))
        if case .failed = poolEng.plantCard("tangle_kelp", row: 2, col: 0) {
        } else {
            XCTFail("Tangle Kelp must not be planted on an empty Lily Pad")
        }
        XCTAssertEqual(poolEng.plantCard("sea_shroom", row: 2, col: 1), .planted(plantId: "sea_shroom"))
        if case .failed = poolEng.plantCard("pumpkin", row: 2, col: 1) {
        } else {
            XCTFail("Submerged Sea-shroom must not wear Pumpkin")
        }

        XCTAssertEqual(poolEng.plantCard("cattail", row: 2, col: 0), .fused(resultPlantId: "cattail", isUltimate: false))
        XCTAssertNil(poolEng.grid[2][0].carrier)
        XCTAssertEqual(poolEng.plantCard("tangle_kelp", row: 2, col: 0), .fused(resultPlantId: "kelp_cattail", isUltimate: false))
        XCTAssertNil(poolEng.grid[2][0].carrier)

        let roofEng = BattleEngine(level: LevelCatalog.adventureLevels[20], trainer: god)
        if case .failed = roofEng.plantCard("peashooter", row: 0, col: 5) {
        } else {
            XCTFail("Roof must require Flower Pot for Peashooter")
        }
        XCTAssertEqual(roofEng.plantCard("flower_pot", row: 0, col: 5), .planted(plantId: "flower_pot"))
        XCTAssertEqual(roofEng.plantCard("peashooter", row: 0, col: 5), .planted(plantId: "peashooter"))
        XCTAssertEqual(roofEng.plantCard("cherry_bomb", row: 0, col: 5), .fused(resultPlantId: "cherry_shooter", isUltimate: false))
        XCTAssertEqual(roofEng.grid[0][5].carrier?.specId, "flower_pot")
    }

    func testGloveSelfGuardAnd3StackUltimateMerge() throws {
        var god = TrainerState()
        god.enableGodSuite()
        let eng = BattleEngine(level: LevelCatalog.odysseyLevels[6], trainer: god)

        XCTAssertEqual(eng.plantCard("peashooter", row: 0, col: 1), .planted(plantId: "peashooter"))
        XCTAssertEqual(eng.previewGloveMove(fromRow: 0, fromCol: 1, toRow: 0, toCol: 1), .gloveReturnOrigin)
        if case .failed = eng.moveOrFuseWithGlove(fromRow: 0, fromCol: 1, toRow: 0, toCol: 1) {
        } else {
            XCTFail("Glove self-drop must cancel without fusing into Repeater")
        }
        XCTAssertEqual(eng.grid[0][1].mainPlant?.specId, "peashooter")

        _ = eng.plantCard("ultimate_solar_gatling", row: 1, col: 1, freePlacement: true)
        _ = eng.plantCard("ultimate_solar_gatling", row: 1, col: 2, freePlacement: true)
        _ = eng.plantCard("ultimate_solar_gatling", row: 1, col: 3, freePlacement: true)
        XCTAssertEqual(eng.moveOrFuseWithGlove(fromRow: 1, fromCol: 2, toRow: 1, toCol: 1), .stacked(plantId: "ultimate_solar_gatling", count: 2))
        XCTAssertNil(eng.grid[1][2].mainPlant)
        XCTAssertEqual(eng.moveOrFuseWithGlove(fromRow: 1, fromCol: 3, toRow: 1, toCol: 1), .stacked(plantId: "ultimate_solar_gatling", count: 3))
        XCTAssertEqual(eng.grid[1][1].mainPlant?.stackCount, 3)

        _ = eng.plantCard("kelp_cattail", row: 2, col: 3, freePlacement: true)
        if case .invalidTerrain = eng.previewGloveMove(fromRow: 2, fromCol: 3, toRow: 0, toCol: 3) {
        } else {
            XCTFail("Aquatic plant must not move onto dry land")
        }
    }

    func testBidirectionalCarrierShellStackAndGloveFusion() throws {
        var god = TrainerState()
        god.enableGodSuite()
        let eng = BattleEngine(level: LevelCatalog.odysseyLevels[6], trainer: god)

        XCTAssertEqual(eng.plantCard("peashooter", row: 0, col: 1), .planted(plantId: "peashooter"))
        XCTAssertEqual(eng.plantCard("sunflower", row: 0, col: 1), .fused(resultPlantId: "pea_sunflower", isUltimate: false))
        XCTAssertEqual(eng.plantCard("sunflower", row: 1, col: 1), .planted(plantId: "sunflower"))
        XCTAssertEqual(eng.plantCard("peashooter", row: 1, col: 1), .fused(resultPlantId: "pea_sunflower", isUltimate: false))

        XCTAssertEqual(eng.plantCard("lily_pad", row: 2, col: 2), .planted(plantId: "lily_pad"))
        XCTAssertEqual(eng.plantCard("peashooter", row: 2, col: 2), .planted(plantId: "peashooter"))
        XCTAssertEqual(eng.plantCard("cherry_bomb", row: 2, col: 2), .fused(resultPlantId: "cherry_shooter", isUltimate: false))
        XCTAssertEqual(eng.grid[2][2].carrier?.specId, "lily_pad")

        XCTAssertEqual(eng.plantCard("pumpkin", row: 0, col: 1), .planted(plantId: "pumpkin"))
        XCTAssertEqual(eng.plantCard("magnet_shroom", row: 0, col: 1), .fused(resultPlantId: "laser_pumpkin", isUltimate: false))
        XCTAssertEqual(eng.grid[0][1].mainPlant?.specId, "pea_sunflower")
        XCTAssertEqual(eng.grid[0][1].shell?.specId, "laser_pumpkin")

        XCTAssertEqual(eng.plantCard("puff_shroom", row: 4, col: 2), .planted(plantId: "puff_shroom"))
        XCTAssertEqual(eng.plantCard("puff_shroom", row: 4, col: 2), .stacked(plantId: "puff_shroom", count: 2))
        XCTAssertEqual(eng.plantCard("puff_shroom", row: 4, col: 2), .stacked(plantId: "puff_shroom", count: 3))
        XCTAssertEqual(eng.plantCard("gatling_pea", row: 4, col: 2), .fused(resultPlantId: "gatling_puff", isUltimate: false))
        XCTAssertEqual(eng.plantCard("ice_shroom", row: 4, col: 2), .fused(resultPlantId: "ultimate_icicle_gatling", isUltimate: true))
        XCTAssertEqual(eng.grid[4][2].mainPlant?.stackCount, 3)

        let advEng = BattleEngine(level: LevelCatalog.adventureLevels[0])
        advEng.sun = 5000
        _ = advEng.plantCard("glacier_tall_nut", row: 2, col: 3, freePlacement: true)
        if case .lockedUltimate = advEng.previewPlacement(cardOrPlantId: "flame_tall_nut", row: 2, col: 3) {
        } else {
            XCTFail("Expected lockedUltimate in Adventure 1-1 when cheat is OFF")
        }
        advEng.trainer.unlockAllUltimateRecipes = true
        XCTAssertEqual(advEng.plantCard("flame_tall_nut", row: 2, col: 3, freePlacement: true),
                       .fused(resultPlantId: "ultimate_obsidian_tall_nut", isUltimate: true))
    }

    func testUltimateCombatMechanicsAndQuench96000() throws {
        var god = TrainerState()
        god.unlockAllUltimateRecipes = true
        god.infiniteSun = true
        god.noCooldown = true
        let eng = BattleEngine(level: LevelCatalog.odysseyLevels[0], trainer: god)

        _ = eng.plantCard("ultimate_obsidian_tall_nut", row: 0, col: 5, freePlacement: true)
        _ = eng.plantCard("ultimate_obsidian_tall_nut", row: 2, col: 5, freePlacement: true)
        _ = eng.plantCard("ultimate_obsidian_tall_nut", row: 4, col: 5, freePlacement: true)
        XCTAssertEqual(eng.grid[0][5].mainPlant?.maxHP, 32_000)

        eng.damageCellPlants(row: 0, col: 5, rawDamage: 10_000, isCrush: true, isCherryShot: false, attackerZombieIndex: nil)
        let hp0 = eng.grid[0][5].mainPlant!.hp
        let hp2 = eng.grid[2][5].mainPlant!.hp
        let hp4 = eng.grid[4][5].mainPlant!.hp
        XCTAssertEqual((32_000 - hp0) + (32_000 - hp2) + (32_000 - hp4), 200)

        _ = eng.plantCard("ice_shroom", row: 0, col: 5)
        _ = eng.plantCard("jalapeno", row: 0, col: 5)
        XCTAssertEqual(eng.grid[0][5].mainPlant?.maxHP, 96_000)
        eng.toggleOdysseyBuff("buff_obsidian_immortal")
        XCTAssertEqual(eng.grid[0][5].mainPlant?.maxHP, 96_000)
        eng.toggleOdysseyBuff("buff_obsidian_immortal")
        XCTAssertEqual(eng.grid[0][5].mainPlant?.maxHP, 96_000, "Quenched 96,000 HP cap must survive toggling buff_obsidian_immortal off")

        _ = eng.plantCard("pumpkin", row: 0, col: 5)
        eng.damageCellPlants(row: 0, col: 5, rawDamage: 1800, isCrush: true, isCherryShot: false, attackerZombieIndex: nil)
        XCTAssertNotNil(eng.grid[0][5].shell, "Outer Pumpkin over Obsidian Tall-nut must survive Zomboni crush")

        _ = eng.plantCard("ultimate_cherrizilla", row: 1, col: 4, freePlacement: true)
        eng.damageCellPlants(row: 1, col: 4, rawDamage: 99_999, isCrush: true, isCherryShot: false, attackerZombieIndex: nil)
        XCTAssertEqual(eng.grid[1][4].mainPlant?.hp, 1)
        XCTAssertGreaterThan(eng.grid[1][4].mainPlant?.berserkRemaining ?? 0, 4.5)
        _ = eng.plantCard("cherry_bomb", row: 1, col: 4)
        XCTAssertGreaterThanOrEqual(eng.grid[1][4].mainPlant?.hp ?? 0, 2001)

        _ = eng.plantCard("ultimate_spikesidian", row: 3, col: 6, freePlacement: true)
        let initialSpikeHP = eng.grid[3][6].mainPlant!.hp
        for i in 0..<20 {
            _ = eng.forceSpawnZombie(i.isMultiple(of: 2) ? "zomboni" : "catapult_zombie", row: 3, xCol: 6.0)
            eng.stepTicks(20)
        }
        XCTAssertEqual(eng.grid[3][6].mainPlant?.hp, initialSpikeHP)

        _ = eng.plantCard("ultimate_coblivion_cannon", row: 4, col: 0, freePlacement: true)
        XCTAssertTrue(eng.fireCobManual(fromRow: 4, fromCol: 0, targetRow: 2, targetCol: 6))
        XCTAssertGreaterThan(eng.grid[1][5].radiationTimer, 5.0)
        XCTAssertGreaterThan(eng.grid[3][7].radiationTimer, 5.0)
        for k in 0..<8 {
            _ = eng.forceSpawnZombie("buckethead_zombie", row: 1 + (k % 3), xCol: 5.8 + Double(k) * 0.1)
        }
        eng.trainer.oneHitKill = true
        eng.stepTicks(30)
        eng.trainer.oneHitKill = false
    }

    func testLiveTrainerAnd12SlotDeckInvariants() throws {
        let eng = BattleEngine(level: LevelCatalog.adventureLevels[4])
        _ = eng.plantCard("peashooter", row: 2, col: 1, freePlacement: true)
        _ = eng.forceSpawnZombie("football_zombie", row: 2, xCol: 6.2)
        eng.spawnDrop(kind: .sun, value: 50, row: 1, xCol: 3.0)
        eng.stepTicks(180)

        let tickSnapshot = eng.tick
        let plantUUID = eng.grid[2][1].mainPlant?.id
        let zombieUUIDs = eng.zombies.map(\.id)

        var tr = eng.trainer
        tr.enableGodSuite()
        tr.speedMultiplier = .x3
        eng.trainer = tr

        XCTAssertEqual(eng.tick, tickSnapshot)
        XCTAssertEqual(eng.grid[2][1].mainPlant?.id, plantUUID)
        XCTAssertEqual(eng.zombies.map(\.id), zombieUUIDs)

        for extra in ["cactus", "starfruit", "pumpkin", "garlic", "umbrella_leaf", "cabbage_pult", "kernel_pult", "melon_pult", "plantern"] {
            _ = eng.addCustomCardToDeck(extra)
        }
        XCTAssertEqual(eng.seedDeck.count, 12)
        XCTAssertTrue(eng.addCustomCardToDeck("iron_bucket"))
        XCTAssertTrue(eng.addCustomCardToDeck("football_helmet"))
        XCTAssertTrue(eng.seedDeck.contains("iron_bucket"), "12-slot dual grant must preserve iron_bucket")
        XCTAssertTrue(eng.seedDeck.contains("football_helmet"), "12-slot dual grant must preserve football_helmet")
        XCTAssertEqual(eng.seedDeck.count, 12)

        _ = eng.toggleCardInDeck("iron_bucket")
        XCTAssertFalse(eng.seedDeck.contains("iron_bucket"))
        _ = eng.toggleCardInDeck("iron_bucket")
        XCTAssertTrue(eng.seedDeck.contains("iron_bucket"))
        eng.toggleOdysseyBuff("buff_obsidian_immortal")
        XCTAssertTrue(eng.activeOdysseyBuffs.contains("buff_obsidian_immortal"))
        eng.toggleOdysseyBuff("buff_obsidian_immortal")
        XCTAssertFalse(eng.activeOdysseyBuffs.contains("buff_obsidian_immortal"))

        let izDeckEng = BattleEngine(level: LevelCatalog.puzzleLevels[6])
        XCTAssertFalse(izDeckEng.addCustomCardToDeck("iron_bucket"))

        eng.advanceVisualFrame()
        XCTAssertEqual(eng.tick, tickSnapshot + 3)
    }

    func testRoofSlopeAndIZombieHypnoGuard() throws {
        let roofEng = BattleEngine(level: LevelCatalog.adventureLevels[20])
        _ = roofEng.plantCard("peashooter", row: 0, col: 1, freePlacement: true)
        _ = roofEng.plantCard("cabbage_pult", row: 1, col: 1, freePlacement: true)
        let zStraight = roofEng.forceSpawnZombie("conehead_zombie", row: 0, xCol: 7.2)!
        let zLobbed = roofEng.forceSpawnZombie("conehead_zombie", row: 1, xCol: 7.2)!
        roofEng.stepTicks(220)
        let afterStraight = roofEng.zombies.first(where: { $0.id == zStraight.id })!
        let afterLobbed = roofEng.zombies.first(where: { $0.id == zLobbed.id })!
        XCTAssertEqual(afterStraight.totalRemainingHP, zStraight.totalRemainingHP)
        XCTAssertLessThan(afterLobbed.totalRemainingHP, zLobbed.totalRemainingHP)

        let izEng = BattleEngine(level: LevelCatalog.puzzleLevels[6])
        if case .failed = izEng.shovelCell(row: 0, col: 0) {
        } else {
            XCTFail("I, Zombie must block shoveling enemy preset plants")
        }
        let sunBefore = izEng.sun
        _ = izEng.plantCard("football_zombie", row: 4, col: 4, freePlacement: true)
        izEng.stepTicks(500)
        XCTAssertGreaterThan(izEng.sun, sunBefore)

        let iz2 = BattleEngine(level: LevelCatalog.puzzleLevels[7])
        iz2.sun = 0
        iz2.stepTicks(5)
        XCTAssertEqual(iz2.phase, .defeat, "Zero sun and zero friendly zombies must trigger I, Zombie defeat")
    }

    func testSQLitePersistenceAnd120HzBudget() throws {
        let tmpDB = FileManager.default.temporaryDirectory.appendingPathComponent("pvzf_test_\(UUID().uuidString).sqlite3")
        defer { try? FileManager.default.removeItem(at: tmpDB) }

        do {
            let db = try SaveDatabase(path: tmpDB.path)
            var prof = db.loadProfile()
            prof.coins = 88_888
            prof.diamonds = 777
            prof.discoveredRecipes.insert("ultimate_cherrizilla")
            prof.completedLevels.insert("ody_12")
            db.saveProfile(prof)
            db.logStageJump("ody_12")
        }
        let reopened = try SaveDatabase(path: tmpDB.path)
        let loaded = reopened.loadProfile()
        XCTAssertEqual(loaded.coins, 88_888)
        XCTAssertEqual(loaded.diamonds, 777)
        XCTAssertTrue(loaded.discoveredRecipes.contains("ultimate_cherrizilla"))
        XCTAssertTrue(loaded.completedLevels.contains("ody_12"))
        XCTAssertEqual(reopened.recentStageJumps().first, "ody_12")

        var god = TrainerState()
        god.unlockAllUltimateRecipes = true
        let stress = BattleEngine(level: LevelCatalog.odysseyLevels[11], trainer: god)
        for r in 0..<6 {
            if stress.level.scene.isWaterRow(r) {
                _ = stress.plantCard("lily_pad", row: r, col: 1, freePlacement: true)
                _ = stress.plantCard("lily_pad", row: r, col: 4, freePlacement: true)
            }
            _ = stress.plantCard("ultimate_cherry_gatling", row: r, col: 1, freePlacement: true)
            _ = stress.plantCard("ultimate_obsidian_tall_nut", row: r, col: 4, freePlacement: true)
            _ = stress.forceSpawnZombie("obsidian_gargantuar", row: r, xCol: 6.0)
            _ = stress.forceSpawnZombie("gatling_newspaper_zombie", row: r, xCol: 7.0)
        }
        let t0 = CFAbsoluteTimeGetCurrent()
        stress.stepTicks(600)
        let avgMs = ((CFAbsoluteTimeGetCurrent() - t0) * 1000.0) / 600.0
        XCTAssertLessThan(avgMs, 8.33)
    }
}
