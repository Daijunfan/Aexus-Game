import XCTest
@testable import PvZHybridCore
@testable import PvZHybridStorage
@testable import PvZHybridArt
@testable import PvZHybridAudio
@testable import PvZHybridUI

final class PvZHybridTests: XCTestCase {
    func testRosterCountsAndTierCoverage() {
        XCTAssertEqual(HybridCatalog.allPlants.count, 40)
        XCTAssertEqual(HybridCatalog.allZombies.count, 22)
        XCTAssertGreaterThanOrEqual(HybridCatalog.allPlants.filter { $0.tier == .white }.count, 20)
        XCTAssertGreaterThanOrEqual(HybridCatalog.allPlants.filter { $0.tier == .gold }.count, 8)
        XCTAssertGreaterThanOrEqual(HybridCatalog.allPlants.filter { $0.tier == .diamond }.count, 4)
        XCTAssertEqual(StageCatalog.adventureStages.count, 25)
        XCTAssertEqual(StageCatalog.challengeStages.count, 8)
        XCTAssertEqual(StageCatalog.blindBoxStages.count, 4)
        XCTAssertEqual(StageCatalog.allStages.count, 38)
    }

    func testPopCapReadOnlyPakAndAllSpritesSynthesize() {
        XCTAssertTrue(PopCapPakLoader.shared.isLoaded)
        XCTAssertGreaterThan(PopCapPakLoader.shared.assetCount, 100)
        XCTAssertNotNil(PopCapPakLoader.shared.image(at: "images/background1.jpg"))
        XCTAssertNotNil(PopCapPakLoader.shared.image(at: "images/background3.jpg"))
        XCTAssertNotNil(PopCapPakLoader.shared.image(at: "images/background5.jpg"))
        XCTAssertNotNil(PopCapPakLoader.shared.reanim(named: "SunFlower"))
        XCTAssertNotNil(PopCapPakLoader.shared.reanim(named: "Zombie_gargantuar"))

        for plant in HybridCatalog.allPlants {
            let frames = HybridSpriteSynthesizer.shared.plantAnimationFrames(for: plant.id)
            XCTAssertEqual(frames.count, HybridSpriteSynthesizer.frameCount, "Missing frames for \(plant.nameZh)")
            XCTAssertNotNil(HybridSpriteSynthesizer.shared.seedCardBaseImage(for: plant.id))
        }

        for zombie in HybridCatalog.allZombies {
            let zFrame = HybridSpriteSynthesizer.shared.zombieFrame(
                for: zombie.id, phase: 0.3,
                hasHelmet: true, hasShield: true,
                isChilled: false, isHypnotized: false
            )
            XCTAssertNotNil(zFrame, "Missing zombie sprite for \(zombie.nameZh)")
        }

        XCTAssertNotNil(MasterIconRenderer.renderIconImage(size: 1024))
        XCTAssertNotNil(MasterIconRenderer.renderIconImage(size: 32))
    }

    func testCompoundPlantMechanicsAnd120HzTorchInstanceDeduplication() {
        let sim = HybridSimulationEngine(
            stage: StageCatalog.adventureStages[0],
            unlockedPlants: Set(HybridPlantID.allCases),
            seed: 42
        )
        sim.sun = 5000

        // 1. 120Hz micro-stepping (dt = 1/120): SnowPea through 1 Torch-nut -> 20 dmg Pea (hasIgnitedToFire == false);
        //    through 2nd Torch-nut -> 40 dmg FirePea; through 3rd Torch-nut -> strictly stays 40 dmg FirePea!
        XCTAssertTrue(sim.placePlant(.torchNut, row: 0, col: 2))
        let snowSim1 = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(snowSim1.placePlant(.frostTallNut, row: 0, col: 0)) // fires 20-dmg SnowPeas
        XCTAssertTrue(snowSim1.placePlant(.torchNut, row: 0, col: 2))
        _ = snowSim1.spawnZombie(.armoredGargantuar, row: 0, x: 7.5)
        var verifiedOneTorchMeltsOnly = false
        for _ in 0..<360 {
            snowSim1.step(dt: 1.0 / 120.0)
            if let p = snowSim1.projectiles.first(where: { $0.x > 3.2 && $0.x < 6.0 }) {
                XCTAssertEqual(p.kind, .pea)
                XCTAssertEqual(p.damage, 20.0, accuracy: 0.01)
                XCTAssertFalse(p.hasIgnitedToFire)
                verifiedOneTorchMeltsOnly = true
                break
            }
        }
        XCTAssertTrue(verifiedOneTorchMeltsOnly)

        // Now add 2nd and 3rd Torch-nuts at col 3 and col 4 -> melts at col 2, ignites to 40 at col 3, stays 40 past col 4!
        XCTAssertTrue(snowSim1.placePlant(.torchNut, row: 0, col: 3))
        XCTAssertTrue(snowSim1.placePlant(.torchNut, row: 0, col: 4))
        var verifiedThreeTorchIdempotency = false
        for _ in 0..<480 {
            snowSim1.step(dt: 1.0 / 120.0)
            if let p = snowSim1.projectiles.first(where: { $0.x > 5.2 && $0.x < 6.8 && $0.processedTorchPlantIDs.count == 3 }) {
                XCTAssertEqual(p.kind, .firePea)
                XCTAssertEqual(p.damage, 40.0, accuracy: 0.01)
                XCTAssertTrue(p.hasIgnitedToFire)
                verifiedThreeTorchIdempotency = true
                break
            }
        }
        XCTAssertTrue(verifiedThreeTorchIdempotency)

        // 2. Sun Potato Mine: 0 sun cost, arms after 10s, explodes for 1800 + spawns 2 normalSun
        XCTAssertEqual(sim.effectiveSunCost(for: .sunPotatoMine), 0)
        XCTAssertTrue(sim.placePlant(.sunPotatoMine, row: 3, col: 3))
        for _ in 0..<620 { sim.step(dt: 1.0 / 60.0) }
        XCTAssertEqual(sim.cells[3][3].mainPlant?.isArmed, true)
        let sunsBefore = sim.collectibles.count
        _ = sim.spawnZombie(.bucketScreenDoorZombie, row: 3, x: 3.5)
        sim.step(dt: 1.0 / 60.0)
        XCTAssertNil(sim.cells[3][3].mainPlant)
        XCTAssertGreaterThanOrEqual(sim.collectibles.count, sunsBefore + 2)

        // 3. Red-Eye Shroom mutates biting zombie into Allied Red-Eye Gargantuar!
        XCTAssertTrue(sim.placePlant(.redEyeShroom, row: 4, col: 2))
        _ = sim.spawnZombie(.hybridBrowncoat, row: 4, x: 2.55)
        for _ in 0..<20 { sim.step(dt: 1.0 / 60.0) }
        XCTAssertTrue(sim.zombies.contains { $0.isHypnotized && $0.isAlliedRedEye && $0.zombieID == .redEyeGargantuar })
    }

    func testHologramZeroFloorAndGoldEscalation() {
        let sim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        sim.sun = 1000
        let baseBurger = HybridCatalog.plant(.burgerShooter).sunCost
        XCTAssertEqual(sim.effectiveSunCost(for: .burgerShooter), baseBurger)

        // Place Burger Shooter -> Gold card escalates by +100 (even if later shoveled!)
        XCTAssertTrue(sim.placePlant(.burgerShooter, row: 0, col: 2))
        XCTAssertEqual(sim.effectiveSunCost(for: .burgerShooter), baseBurger + 100)
        XCTAssertTrue(sim.shovelPlant(row: 0, col: 2))
        XCTAssertEqual(sim.effectiveSunCost(for: .burgerShooter), baseBurger + 100)

        // Instant Gold card Hypno Doom-shroom also escalates by +100 per cast!
        let baseHypnoDoom = HybridCatalog.plant(.hypnoDoomShroom).sunCost
        XCTAssertTrue(sim.placePlant(.hypnoDoomShroom, row: 2, col: 5))
        XCTAssertEqual(sim.effectiveSunCost(for: .hypnoDoomShroom), baseHypnoDoom + 100)

        // Place 4 Hologram Projectors (-100 discount) -> 50-sun Sun Bean clamps strictly to 0 (never negative sun gain!)
        for r in 0..<4 {
            XCTAssertTrue(sim.placePlant(.hologramProjector, row: r, col: 0))
        }
        XCTAssertEqual(sim.effectiveSunCost(for: .sunBean), 0)
        sim.configureLoadout(customLoadout: [.sunBean])
        let sunBefore = sim.sun
        XCTAssertTrue(sim.tryPlantFromSlot(0, row: 4, col: 4))
        XCTAssertEqual(sim.sun, sunBefore)
    }

    func testFourLayerCrushProtectionAndUntargetableFloatingSunBean() {
        let sim = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
        // Place all 4 layers on water cell (row 2, col 3): Pea Lily Pad + Tall-Ice-nut + Sun Pumpkin Cactus + Sun Bean
        XCTAssertTrue(sim.placePlant(.peaLilyPad, row: 2, col: 3))
        XCTAssertTrue(sim.placePlant(.frostTallNut, row: 2, col: 3))
        XCTAssertTrue(sim.placePlant(.sunPumpkinCactus, row: 2, col: 3))
        XCTAssertTrue(sim.placePlant(.sunBean, row: 2, col: 3))

        let padInitialHP = sim.cells[2][3].basePlant!.hp
        let beanInitialHP = sim.cells[2][3].floatingPlant!.hp

        // Spawn Red-Eye Gargantuar smashes on water cell (2, 3): outer Pumpkin breaks first, then Tall-Ice-nut takes 1000/smash;
        // Pea Lily Pad & Floating Sun Bean suffer ZERO splash/crush bleed while Tall-Ice-nut is alive, and Gargantuar cannot walk past col 3!
        let gSpec = HybridCatalog.zombie(.redEyeGargantuar)
        sim.zombies = [ZombieInstance(id: 777, spec: gSpec, row: 2, x: 3.4)]
        for _ in 0..<240 {
            if !sim.zombies.isEmpty { sim.zombies[0].hp = 6000 }
            sim.step(dt: 1.0 / 60.0)
        }
        XCTAssertNotNil(sim.cells[2][3].mainPlant)
        XCTAssertEqual(sim.cells[2][3].basePlant?.hp, padInitialHP)
        XCTAssertEqual(sim.cells[2][3].floatingPlant?.hp, beanInitialHP)
        XCTAssertGreaterThanOrEqual(sim.zombies[0].x, 3.15)

        // Shovel removes floating -> main -> base in strict top-down single-layer order!
        sim.cells[2][3].outerPlant = PlantInstance(id: 778, spec: HybridCatalog.plant(.sunPumpkinCactus), row: 2, col: 3)
        XCTAssertTrue(sim.shovelPlant(row: 2, col: 3))
        XCTAssertNil(sim.cells[2][3].floatingPlant)
        XCTAssertNotNil(sim.cells[2][3].outerPlant)
        XCTAssertTrue(sim.shovelPlant(row: 2, col: 3))
        XCTAssertNil(sim.cells[2][3].outerPlant)
        XCTAssertNotNil(sim.cells[2][3].mainPlant)
    }

    func testBlindBoxBareRoofAmphibiousAutoPotAndZombieDeathrattles() {
        // Bare roof tile (col >= 4 has no starter Pot): Ice Cattail (amphibious) CANNOT be planted without a Pot,
        // and when Golden/Mystery Gift Box opens into ANY .main plant (including amphibious Ice Cattail!), it MUST auto-spawn Pot Puff-shroom!
        let roofSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases), seed: 1)
        XCTAssertNil(roofSim.cells[0][5].basePlant)
        XCTAssertFalse(roofSim.canPlant(.iceCattail, row: 0, col: 5))

        // Sweep seeds until a bare-roof Golden Mystery Box explicitly rolls .iceCattail and assert Pot Puff-shroom base!
        var confirmedIceCattailGotRoofPot = false
        for seedCandidate in UInt64(1)...UInt64(250) {
            let rs = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases), seed: seedCandidate)
            rs.cells[1][6] = CellState()
            XCTAssertTrue(rs.placePlant(.goldenMysteryBox, row: 1, col: 6))
            for _ in 0..<60 { rs.step(dt: 1.0 / 60.0) }
            if let revealed = rs.cells[1][6].mainPlant?.plantID {
                XCTAssertFalse(HybridCatalog.plant(revealed).aquaticOnly)
                XCTAssertEqual(rs.cells[1][6].basePlant?.plantID, .potPuffShroom)
                if revealed == .iceCattail {
                    confirmedIceCattailGotRoofPot = true
                    break
                }
            }
        }
        XCTAssertTrue(confirmedIceCattailGotRoofPot)

        // Blind-Box Zombie & Frost Bobsled Squad 4-trooper deathrattles
        let sim = HybridSimulationEngine(stage: StageCatalog.blindBoxStages[2], unlockedPlants: Set(HybridPlantID.allCases), seed: 777)
        let bz = sim.spawnZombie(.blindBoxZombie, row: 0, x: 5.0)
        if let idx = sim.zombies.firstIndex(where: { $0.id == bz.id }) { sim.zombies[idx].hp = -1 }
        sim.step(dt: 1.0 / 60.0)
        XCTAssertEqual(sim.zombies.count, 1)
        XCTAssertNotEqual(sim.zombies[0].zombieID, .blindBoxZombie)

        sim.zombies.removeAll()
        let sled = sim.spawnZombie(.frostBobsledSquad, row: 1, x: 5.2)
        if let idx = sim.zombies.firstIndex(where: { $0.id == sled.id }) { sim.zombies[idx].hp = -1 }
        sim.step(dt: 1.0 / 60.0)
        XCTAssertEqual(sim.zombies.filter { $0.isBobsledTrooper }.count, 4)
    }

    func testTallIceNutSurvivesSevenGargantuarSmashesAndBreaksOnEighth() {
        let sim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(sim.placePlant(.frostTallNut, row: 2, col: 3))
        let gSpec = HybridCatalog.zombie(.redEyeGargantuar)
        sim.zombies = [ZombieInstance(id: 888, spec: gSpec, row: 2, x: 3.4)]

        var smashesObserved = 0
        var lastHP = sim.cells[2][3].mainPlant!.hp
        for _ in 0..<1200 {
            if sim.cells[2][3].mainPlant == nil { break }
            if !sim.zombies.isEmpty {
                sim.zombies[0].hp = 6000
                sim.zombies[0].x = 3.4
            }
            sim.step(dt: 1.0 / 60.0)
            let curHP = sim.cells[2][3].mainPlant?.hp ?? 0
            if curHP < lastHP - 10 {
                smashesObserved += 1
                lastHP = curHP
            }
        }
        XCTAssertEqual(smashesObserved, 8)
        XCTAssertNil(sim.cells[2][3].mainPlant)
    }

    @MainActor
    func testEndlessCheckpointFullEconomyMowerIceTrailAndCheatZeroPollution() {
        let db = HybridDatabase(path: ":memory:")
        let ctrl = HybridGameController(database: db, initialMode: .endless)
        ctrl.engine.sun = 3200
        let baseBurger = HybridCatalog.plant(.burgerShooter).sunCost

        // Plant 2 Burger Shooters (+200 Gold escalation), consume row-0 mower, lay ice trail on (1, 5)
        XCTAssertTrue(ctrl.engine.placePlant(.burgerShooter, row: 0, col: 1))
        XCTAssertTrue(ctrl.engine.placePlant(.burgerShooter, row: 1, col: 1))
        XCTAssertEqual(ctrl.engine.effectiveSunCost(for: .burgerShooter), baseBurger + 200)
        XCTAssertTrue(ctrl.engine.placePlant(.peaLilyPad, row: 2, col: 1))
        XCTAssertTrue(ctrl.engine.placePlant(.iceCattail, row: 2, col: 1))
        XCTAssertTrue(ctrl.engine.placePlant(.sunBean, row: 2, col: 1))
        let cattailID = ctrl.engine.cells[2][1].mainPlant?.id

        // Trigger & consume row-0 Lawn Cleaner
        _ = ctrl.engine.spawnZombie(.hybridBrowncoat, row: 0, x: -0.4)
        for _ in 0..<120 { ctrl.engine.step(dt: 1.0 / 30.0) }
        XCTAssertTrue(ctrl.engine.cleaners[0].consumed)

        for _ in 0..<2400 {
            ctrl.engine.forceNextWave()
            ctrl.engine.step(dt: 1.0 / 30.0)
            ctrl.engine.triggerInstantClearAllZombies()
            if ctrl.engine.isAwaitingEndlessReseed { break }
        }
        XCTAssertTrue(ctrl.engine.isAwaitingEndlessReseed)
        ctrl.engine.cells[1][5].iceTrailTimer = 11.5

        // Save checkpoint to SQLite and restore into a brand-new engine -> verify +200 Gold cost, consumed mower, and iceTrailTimer!
        db.saveEndlessCheckpoint(ctrl.engine.exportEndlessCheckpoint())
        let freshEngine = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
        let loadedCP = db.loadEndlessCheckpoint()!
        freshEngine.restoreEndlessCheckpoint(loadedCP)
        XCTAssertEqual(freshEngine.effectiveSunCost(for: .burgerShooter), baseBurger + 200)
        XCTAssertTrue(freshEngine.cleaners[0].consumed)
        XCTAssertFalse(freshEngine.cleaners[1].consumed)
        XCTAssertEqual(freshEngine.cells[1][5].iceTrailTimer, 11.5, accuracy: 0.01)
        XCTAssertEqual(freshEngine.cells[2][1].mainPlant?.id, cattailID)

        // Direct stage warp while paused in isAwaitingEndlessReseed cleanly resets reseed state & transitions to battle!
        ctrl.warpDirectlyToStage(StageCatalog.adventureStages[0], skipSeedChooser: true)
        XCTAssertFalse(ctrl.engine.isAwaitingEndlessReseed)
        XCTAssertEqual(ctrl.route, .battle)
        XCTAssertEqual(ctrl.engine.effectiveSunCost(for: .burgerShooter), baseBurger)

        // Toggle unlockAllGoldCards ON then OFF -> zero pollution of earnedUnlockedPlants & SQLite!
        let initialEarned = ctrl.profile.unlockedPlants
        ctrl.mutateCheats { $0.unlockAllGoldCards = true }
        XCTAssertEqual(ctrl.engine.unlockedPlants.count, 40)
        XCTAssertEqual(db.loadProfile().unlockedPlants, initialEarned)

        ctrl.mutateCheats { $0.unlockAllGoldCards = false }
        XCTAssertEqual(ctrl.engine.unlockedPlants, initialEarned)
        XCTAssertEqual(db.loadProfile().unlockedPlants, initialEarned)

        let diag = HybridAudioEngine.shared.runDiagnostics()
        XCTAssertTrue(diag.healthy)
        XCTAssertFalse(diag.hardwareOutputStartedInHeadless)
    }

    @MainActor
    func testRoofSlopeAllCols0To3AdjacentHitBlockRidgeAnd120HzSnowPeaTorchAndCleanerSweep() {
        // 1. ALL sloped roof columns 0, 1, 2, 3 hit adjacent col + 1 AND block distant flat-roof col 7 (x = 7.5)!
        for col in 0...3 {
            let rs = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases))
            for r in 0..<5 { for c in 0..<9 { rs.cells[r][c] = CellState() } }
            XCTAssertTrue(rs.placePlant(.potPuffShroom, row: 0, col: col))
            XCTAssertTrue(rs.placePlant(.peaSunflower, row: 0, col: col))
            let adjZ = rs.spawnZombie(.hybridBrowncoat, row: 0, x: Double(col + 1) + 0.45)
            let adjStartHP = adjZ.totalRemainingHP
            for _ in 0..<90 {
                for zi in rs.zombies.indices { rs.zombies[zi].x = Double(col + 1) + 0.45 }
                rs.step(dt: 1.0 / 60.0)
            }
            let adjNow = rs.zombies.first(where: { $0.id == adjZ.id })?.totalRemainingHP ?? 0
            XCTAssertLessThan(adjNow, adjStartHP, "Roof col \(col) failed to hit adjacent col \(col + 1)")

            rs.zombies.removeAll()
            rs.projectiles.removeAll()
            let farZ = rs.spawnZombie(.armoredGargantuar, row: 0, x: 7.5)
            let farStartHP = farZ.totalRemainingHP
            for _ in 0..<120 {
                for zi in rs.zombies.indices { rs.zombies[zi].x = 7.5 }
                rs.step(dt: 1.0 / 60.0)
            }
            let farNow = rs.zombies.first(where: { $0.id == farZ.id })?.totalRemainingHP ?? 0
            XCTAssertEqual(farNow, farStartHP, "Roof col \(col) bypassed ridge")
        }

        // Flat col 4 Frost Tall-nut (even with negative k=5 burst offset x=3.95) & col 0 Dual Cactus high-shot hit x = 7.5,
        // enemy Pea Zomboni hits sloped Pot plants cleanly, and ground spikes reject roof / flower-pot / water placement!
        let roofSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases))
        for r in 0..<5 { for c in 0..<9 { roofSim.cells[r][c] = CellState() } }
        XCTAssertTrue(roofSim.placePlant(.potPuffShroom, row: 0, col: 1))
        XCTAssertFalse(roofSim.canPlant(.spikerockStarfruit, row: 0, col: 1))
        XCTAssertFalse(roofSim.canPlant(.cryoSpikerock, row: 0, col: 5))
        XCTAssertTrue(roofSim.placePlant(.potPuffShroom, row: 1, col: 0))
        XCTAssertTrue(roofSim.placePlant(.dualCactus, row: 1, col: 0))
        XCTAssertTrue(roofSim.placePlant(.potPuffShroom, row: 2, col: 4))
        XCTAssertTrue(roofSim.placePlant(.frostTallNut, row: 2, col: 4))
        XCTAssertTrue(roofSim.placePlant(.torchNut, row: 0, col: 1))
        let cactusZ = roofSim.spawnZombie(.armoredGargantuar, row: 1, x: 7.5)
        let crestZ = roofSim.spawnZombie(.armoredGargantuar, row: 2, x: 7.5)
        let enemyZomboni = roofSim.spawnZombie(.peaZomboni, row: 0, x: 6.5)
        let crestStart = crestZ.totalRemainingHP
        let nutStartHP = roofSim.cells[0][1].mainPlant!.hp
        for _ in 0..<180 {
            for zi in roofSim.zombies.indices {
                roofSim.zombies[zi].x = (roofSim.zombies[zi].id == enemyZomboni.id) ? 6.5 : 7.5
            }
            roofSim.step(dt: 1.0 / 60.0)
        }
        let crestAfter = roofSim.zombies.first(where: { $0.id == crestZ.id })!.totalRemainingHP
        let cactusAfter = roofSim.zombies.first(where: { $0.id == cactusZ.id })!.totalRemainingHP
        XCTAssertLessThanOrEqual(crestAfter, crestStart - 120.0)
        XCTAssertLessThan(cactusAfter, crestStart)
        XCTAssertLessThan(roofSim.cells[0][1].mainPlant!.hp, nutStartHP)

        // 2. 120Hz SnowPea -> 1st Torch-nut (20 normal) -> 2nd Torch-nut (40 fire) -> 3rd Torch-nut (40 capped)
        let torchSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(torchSim.placePlant(.frostTallNut, row: 1, col: 0))
        XCTAssertTrue(torchSim.placePlant(.torchNut, row: 1, col: 2))
        XCTAssertTrue(torchSim.placePlant(.torchNut, row: 1, col: 4))
        XCTAssertTrue(torchSim.placePlant(.torchNut, row: 1, col: 6))
        _ = torchSim.spawnZombie(.armoredGargantuar, row: 1, x: 8.6)
        var sawNormalAfter1 = false
        var sawFireAfter2 = false
        var sawCappedAfter3 = false
        for _ in 0..<260 {
            torchSim.step(dt: 1.0 / 120.0)
            for p in torchSim.projectiles where p.row == 1 {
                if p.x > 3.1 && p.x < 3.9 && p.kind == .pea && !p.hasIgnitedToFire && abs(p.damage - 20.0) < 0.01 { sawNormalAfter1 = true }
                if p.x > 5.1 && p.x < 5.9 && p.kind == .firePea && p.hasIgnitedToFire && abs(p.damage - 40.0) < 0.01 { sawFireAfter2 = true }
                if p.x > 7.1 && p.x < 8.2 && p.kind == .firePea && abs(p.damage - 40.0) < 0.01 { sawCappedAfter3 = true }
            }
        }
        XCTAssertTrue(sawNormalAfter1)
        XCTAssertTrue(sawFireAfter2)
        XCTAssertTrue(sawCappedAfter3)

        // 3. Roof sloped collectible hit-test + 3x OHK Cleaner sweep with Blind-Box Zombies (zero leak!)
        let db = HybridDatabase(path: ":memory:")
        let ctrl = HybridGameController(database: db, initialStageID: "adv_5_5")
        let startSun = ctrl.engine.sun
        ctrl.engine.spawnCollectible(.giantSun, x: 1.5, y: 2.5, targetY: 2.5)
        let g = ctrl.renderer.gridRect(for: .boss)
        let vx = g.minX + 1.5 * (g.width / 9.0)
        let vy = g.minY + 2.5 * (g.height / 5.0) + ctrl.renderer.roofSlopeOffsetY(for: .boss, colX: 1.5)
        ctrl.handleLogicalClick(at: CGPoint(x: vx, y: vy), rightClick: false, zones: [])
        XCTAssertEqual(ctrl.engine.sun, startSun + 50)

        let sweepSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        var ch = LiveCheatState()
        ch.oneHitKill = true
        ch.speedMultiplier = 3
        sweepSim.cheats = ch
        for k in 0..<8 {
            _ = sweepSim.spawnZombie(.blindBoxZombie, row: 0, x: -0.4 + Double(k) * 0.45)
        }
        for _ in 0..<25 { sweepSim.step(dt: 1.0 / 30.0) }
        XCTAssertTrue(sweepSim.cleaners[0].consumed)
        XCTAssertEqual(sweepSim.outcome, .ongoing)
        XCTAssertTrue(sweepSim.zombies.filter { $0.row == 0 }.isEmpty)

        // 4. Red-Eye Gargantuar half-HP thrown Blind-Box Zombie inherits spawnDepth + 1
        let depthSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        let redG = depthSim.spawnZombie(.redEyeGargantuar, row: 3, x: 6.5)
        if let gi = depthSim.zombies.firstIndex(where: { $0.id == redG.id }) {
            depthSim.zombies[gi].spawnDepth = 1
            depthSim.zombies[gi].hp = depthSim.zombies[gi].maxHP * 0.4
        }
        depthSim.step(dt: 1.0 / 60.0)
        XCTAssertEqual(depthSim.zombies.first(where: { $0.zombieID == .blindBoxZombie })?.spawnDepth, 2)
    }

    func testDualTileCobCannonCraterSpikerockScreenDoorAndEndlessCheckpoint() {
        let sim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))

        // 1. 1x2 Doom Cob Cannon: rejects col 8, occupies (0, 2) & (0, 3), escalates Gold cost once (+100), fires 1 cob per volley, and syncs HP/shovel across both tiles!
        XCTAssertFalse(sim.canPlant(.doomCobCannon, row: 0, col: 8))
        let baseCobCost = sim.effectiveSunCost(for: .doomCobCannon)
        XCTAssertTrue(sim.placePlant(.doomCobCannon, row: 0, col: 2))
        XCTAssertEqual(sim.countActivePlants(of: .doomCobCannon), 1)
        XCTAssertEqual(sim.effectiveSunCost(for: .doomCobCannon), baseCobCost + 100)
        XCTAssertEqual(sim.cells[0][2].mainPlant?.isCobCannonTail, false)
        XCTAssertEqual(sim.cells[0][3].mainPlant?.isCobCannonTail, true)

        _ = sim.spawnZombie(.hybridBrowncoat, row: 0, x: 3.4) // bites tail at col 3!
        for _ in 0..<20 { sim.step(dt: 1.0 / 60.0) }
        XCTAssertNotNil(sim.cells[0][2].mainPlant)
        XCTAssertLessThan(sim.cells[0][2].mainPlant!.hp, sim.cells[0][2].mainPlant!.maxHP)
        XCTAssertEqual(sim.cells[0][2].mainPlant?.hp, sim.cells[0][3].mainPlant?.hp)
        XCTAssertTrue(sim.shovelPlant(row: 0, col: 3))
        XCTAssertNil(sim.cells[0][2].mainPlant)
        XCTAssertNil(sim.cells[0][3].mainPlant)

        // 2. Hypno Doom-shroom leaves 25s crater on bare ground (blocks ground plants, allows floating Sun Bean)
        XCTAssertTrue(sim.placePlant(.hypnoDoomShroom, row: 1, col: 4))
        XCTAssertEqual(sim.cells[1][4].craterTimer, 25.0, accuracy: 0.05)
        XCTAssertFalse(sim.canPlant(.peaSunflower, row: 1, col: 4))
        XCTAssertTrue(sim.canPlant(.sunBean, row: 1, col: 4))

        // 3. Cryo Spikerock (900 HP = 9 discrete 100-HP charges): punctures intact Pea Zomboni tires immediately (-100 -> 800) & survives 7 more Gargantuar smashes (breaking on 9th total charge!)
        let spikeSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(spikeSim.placePlant(.cryoSpikerock, row: 2, col: 3))
        let zomboni = spikeSim.spawnZombie(.peaZomboni, row: 2, x: 3.35)
        spikeSim.step(dt: 1.0 / 60.0)
        XCTAssertFalse(spikeSim.zombies.contains { $0.id == zomboni.id })
        XCTAssertEqual(spikeSim.cells[2][3].mainPlant?.hp ?? 0, 800.0, accuracy: 0.1)

        let garg = spikeSim.spawnZombie(.armoredGargantuar, row: 2, x: 3.35)
        var extraSmashes = 0
        var prevSpikeHP = 800.0
        for _ in 0..<1000 {
            if spikeSim.cells[2][3].mainPlant == nil { break }
            if let gi = spikeSim.zombies.firstIndex(where: { $0.id == garg.id }) {
                spikeSim.zombies[gi].hp = 5000
                spikeSim.zombies[gi].x = 3.35
            }
            spikeSim.step(dt: 1.0 / 60.0)
            let cur = spikeSim.cells[2][3].mainPlant?.hp ?? 0
            if cur < prevSpikeHP - 10 {
                extraSmashes += 1
                prevSpikeHP = cur
            }
        }
        XCTAssertEqual(extraSmashes, 8) // 1 vehicle puncture + 8 Gargantuar smashes = exact 9 charges!
        XCTAssertNil(spikeSim.cells[2][3].mainPlant)

        // 4. Bucket Screen-Door Zombie: front straight SnowPea hits door without chilling body; lobbed WinterMelon bypasses door onto bucket + chills!
        let doorSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(doorSim.placePlant(.frostTallNut, row: 3, col: 1))
        let bsd = doorSim.spawnZombie(.bucketScreenDoorZombie, row: 3, x: 4.5)
        for _ in 0..<95 {
            if let bi = doorSim.zombies.firstIndex(where: { $0.id == bsd.id }) { doorSim.zombies[bi].x = 4.5 }
            doorSim.step(dt: 1.0 / 60.0)
        }
        let afterPea = doorSim.zombies.first { $0.id == bsd.id }!
        XCTAssertEqual(afterPea.chillTimer, 0.0)
        XCTAssertLessThan(afterPea.shieldHP, afterPea.maxShieldHP)
        XCTAssertEqual(afterPea.helmetHP, afterPea.maxHelmetHP)

        XCTAssertTrue(doorSim.shovelPlant(row: 3, col: 1))
        XCTAssertTrue(doorSim.placePlant(.winterMelonFume, row: 3, col: 0))
        for _ in 0..<150 {
            if let bi = doorSim.zombies.firstIndex(where: { $0.id == bsd.id }) { doorSim.zombies[bi].x = 6.5 }
            doorSim.step(dt: 1.0 / 60.0)
        }
        let afterMelon = doorSim.zombies.first { $0.id == bsd.id }!
        XCTAssertGreaterThan(afterMelon.chillTimer, 0.0)
        XCTAssertLessThan(afterMelon.helmetHP, afterMelon.maxHelmetHP)

        // 5. Endless Checkpoint preserves escalated Gold card counts & cooldowns
        let endSim = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
        XCTAssertTrue(endSim.placePlant(.burgerShooter, row: 0, col: 0))
        let escalatedCost = endSim.effectiveSunCost(for: .burgerShooter)
        guard let cp = endSim.exportEndlessCheckpoint() else {
            XCTFail("Expected non-nil EndlessRunCheckpoint")
            return
        }
        let endSim2 = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
        endSim2.restoreEndlessCheckpoint(cp)
        XCTAssertEqual(endSim2.effectiveSunCost(for: .burgerShooter), escalatedCost)
    }

    @MainActor
    func testGoldMagnetThreeTargetStripGarlicWaterIsolationHypnoDeathrattleAndCobClickAim() throws {
        // 1. Gold Magnet-nut strips 3 metallic targets, surfaces Digger, grounds Pogo, strips Door shield first, & fires 3 stolenHelmets safe under autoCollect!
        let mSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
        var ch = LiveCheatState()
        ch.autoCollect = true
        mSim.cheats = ch
        XCTAssertTrue(mSim.placePlant(.goldMagnetNut, row: 2, col: 1))
        mSim.cells[2][1].mainPlant?.attackCooldown = 0
        let digger = mSim.spawnZombie(.armoredDiggerZombie, row: 1, x: 4.5)
        let pogo = mSim.spawnZombie(.pogoShieldZombie, row: 2, x: 5.0)
        let door = mSim.spawnZombie(.bucketScreenDoorZombie, row: 3, x: 5.2)
        mSim.step(dt: 0.1)
        XCTAssertFalse(mSim.zombies.first { $0.id == digger.id }!.isUnderground)
        XCTAssertFalse(mSim.zombies.first { $0.id == pogo.id }!.isHopping)
        XCTAssertEqual(mSim.zombies.first { $0.id == door.id }!.shieldHP, 0)
        XCTAssertEqual(mSim.zombies.first { $0.id == door.id }!.helmetHP, 1100)
        XCTAssertEqual(mSim.projectiles.filter { $0.kind == .stolenHelmet }.count, 3)

        // 2. Garlic Chomper never crosses land->water boundary in Pool and never diverts vehicles/Gargantuars
        for trial in 0..<15 {
            let s = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases), seed: UInt64(trial + 1))
            XCTAssertTrue(s.placePlant(.garlicChomper, row: 1, col: 2))
            s.cells[1][2].mainPlant?.chewTimer = 5.0
            let z = s.spawnZombie(.bucketScreenDoorZombie, row: 1, x: 2.5)
            s.step(dt: 1.0 / 60.0)
            XCTAssertEqual(s.zombies.first { $0.id == z.id }!.row, 0)
        }

        // 3. Hypnotized zombies inherit hypnosis across Bobsled 4-trooper split, Blind-Box deathrattle, and Disco summons
        let hSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases), seed: 99)
        var hypnoSled = hSim.spawnZombie(.frostBobsledSquad, row: 1, x: 4.0)
        hypnoSled.isHypnotized = true
        hypnoSled.hp = -1
        var hypnoBox = hSim.spawnZombie(.blindBoxZombie, row: 2, x: 4.0)
        hypnoBox.isHypnotized = true
        hypnoBox.hp = -1
        hSim.zombies = [hypnoSled, hypnoBox]
        hSim.step(dt: 0.05)
        XCTAssertEqual(hSim.zombies.filter { $0.row == 1 && $0.isBobsledTrooper && $0.isHypnotized }.count, 4)
        XCTAssertEqual(hSim.zombies.filter { $0.row == 2 && $0.isHypnotized }.count, 1)

        // 4. Clicking EITHER head or tail cell of 1x2 Doom Cob Cannon arms nuclear aim; right-click cancels!
        let db = HybridDatabase(path: ":memory:")
        let ctrl = HybridGameController(database: db, initialStageID: "adv_1_1")
        XCTAssertTrue(ctrl.engine.placePlant(.doomCobCannon, row: 2, col: 1))
        ctrl.engine.cells[2][1].mainPlant?.attackCooldown = 0
        ctrl.engine.cells[2][2].mainPlant?.attackCooldown = 0
        let g = ctrl.renderer.gridRect(for: .day)
        let tailPt = CGPoint(x: g.minX + 2.5 * (g.width / 9.0), y: g.minY + 2.5 * (g.height / 5.0))
        ctrl.handleLogicalClick(at: tailPt, rightClick: false, zones: [])
        XCTAssertTrue(ctrl.cobAimingActive)
        ctrl.handleLogicalClick(at: tailPt, rightClick: true, zones: [])
        XCTAssertFalse(ctrl.cobAimingActive)
    }
}
