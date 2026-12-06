import XCTest
@testable import FusionCore
@testable import FusionStorage
@testable import FusionAssets
@testable import FusionAudio
@testable import FusionUI

final class PvZFusionTests: XCTestCase {
    func testPlantAndRecipeCountsExceedRequirements() {
        XCTAssertGreaterThanOrEqual(PlantCatalog.fusionAndUltimateCount, 55, "Must implement at least 45+ fusion & ultimate plants")
        XCTAssertEqual(PlantCatalog.ultimateFusions.count, 16)
        XCTAssertGreaterThanOrEqual(FusionRegistry.allRecipes.count, 80)

        // Verify all key user-requested fusions exist
        let requiredIds = [
            "pea_sunflower", "cherry_shooter", "cherry_gatling", "sun_nut", "cherry_nut",
            "potato_nut", "ice_fume_shroom", "flame_fume_shroom", "hypno_nut", "sun_bomb",
            "bucket_nut", "football_tall_nut", "kelp_cattail",
            "ultimate_cherrizilla", "ultimate_obsidian_tall_nut", "ultimate_emerald_leaf",
            "ultimate_coblivion_cannon", "ultimate_cherry_gatling", "ultimate_icicle_gatling",
            "ultimate_solar_gatling", "ultimate_spikesidian"
        ]
        for rid in requiredIds {
            XCTAssertNotNil(PlantCatalog.byId[rid], "Missing required plant: \(rid)")
        }
    }

    func testRealTimeLawnStackingAndHoverAuraPreview() {
        let stage = ZombieAndStageCatalog.stagesById["ody_01"]!
        let trainer = TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true)
        let engine = BattleEngine(stage: stage, trainer: trainer)

        // 1. Plant Peashooter at (2, 2)
        engine.SelectAndForcePlant(plantId: "peashooter", row: 2, col: 2)
        XCTAssertEqual(engine.grid[2][2].mainPlantId, "peashooter")

        // 2. Select Cherry Bomb card and verify Green Tier-1 Fusion Aura Preview!
        if let cherryIdx = engine.deckIds.firstIndex(of: "cherry_bomb") {
            engine.selectedDeckIndex = cherryIdx
            let hover = engine.evaluateHoverAction(row: 2, col: 2)
            if case .fuse(let preview) = hover {
                XCTAssertEqual(preview.resultPlantId, "cherry_shooter")
                XCTAssertEqual(preview.aura, .emeraldFusion)
            } else {
                XCTFail("Expected emerald fusion preview when hovering Cherry Bomb over Peashooter")
            }
            XCTAssertTrue(engine.performActionAt(row: 2, col: 2))
            XCTAssertEqual(engine.grid[2][2].mainPlantId, "cherry_shooter")
        }

        // 3. Stack second Cherry Bomb -> Super Cherry Shooter
        engine.SelectAndForcePlant(plantId: "cherry_bomb", row: 2, col: 2)
        XCTAssertEqual(engine.grid[2][2].mainPlantId, "super_cherry_shooter")

        // 4. Build Cherry Gatling at (2, 3) and fuse via Fusion Glove into ★究极樱桃机枪★!
        engine.SelectAndForcePlant(plantId: "cherry_gatling", row: 2, col: 3)
        engine.isGloveSelected = true
        XCTAssertTrue(engine.performActionAt(row: 2, col: 3)) // pick up cherry_gatling
        let ultHover = engine.evaluateHoverAction(row: 2, col: 2)
        if case .fuse(let preview) = ultHover {
            XCTAssertEqual(preview.resultPlantId, "ultimate_cherry_gatling")
            XCTAssertEqual(preview.aura, .goldenUltimate)
        } else {
            XCTFail("Expected golden ultimate fusion preview when hovering Glove-lifted Cherry Gatling over Super Cherry Shooter")
        }
        XCTAssertTrue(engine.performActionAt(row: 2, col: 2))
        XCTAssertEqual(engine.grid[2][2].mainPlantId, "ultimate_cherry_gatling")
        XCTAssertNil(engine.grid[2][3].mainPlantId)
    }

    func testCherrizillaLifestealAndObsidianDamageSharing() {
        let stage = ZombieAndStageCatalog.stagesById["ody_11"]!
        let trainer = TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true)
        let engine = BattleEngine(stage: stage, trainer: trainer)
        engine.selectModifier("ULT_OBSIDIAN_IMMORTAL")
        engine.selectModifier("ULT_CHERRIZILLA_FEAST")

        engine.SelectAndForcePlant(plantId: "ultimate_obsidian_tall_nut", row: 0, col: 4)
        engine.SelectAndForcePlant(plantId: "ultimate_obsidian_tall_nut", row: 4, col: 4)
        XCTAssertEqual(engine.grid[0][4].mainMaxHP, 96_000)

        engine.SelectAndForcePlant(plantId: "ultimate_cherrizilla", row: 1, col: 4)
        engine.grid_testDamageMain(row: 1, col: 4, setHP: 4000)

        engine.spawnZombie(specId: "obsidian_gargantuar", row: 0, x: 4.2)
        engine.spawnZombie(specId: "buckethead_zombie", row: 1, x: 4.8)

        for _ in 0..<180 {
            engine.step(dt: 1.0 / 60.0)
        }

        // Both Obsidian Tall-nuts share damage evenly!
        XCTAssertEqual(engine.grid[0][4].mainHP, engine.grid[4][4].mainHP, accuracy: 1.0)
        // Cherrizilla healed via lifesteal!
        XCTAssertGreaterThan(engine.grid[1][4].mainHP, 4000)
    }

    func testLiveZeroRestartTrainerAndSQLitePersistence() {
        let db = FusionSaveStore(inMemory: true)
        let engine = BattleEngine(stage: ZombieAndStageCatalog.stagesById["adv_3_2"]!)
        engine.onRecipeDiscovered = { db.recordDiscoveredPlant($0) }

        engine.SelectAndForcePlant(plantId: "cattail", row: 2, col: 2)
        engine.SelectAndForcePlant(plantId: "tangle_kelp", row: 2, col: 2)
        XCTAssertEqual(engine.grid[2][2].mainPlantId, "kelp_cattail")
        XCTAssertTrue(db.loadSnapshot().discoveredPlantIds.contains("kelp_cattail"))

        engine.step(dt: 1.0)
        let ticksBefore = engine.tickCount
        engine.trainer.infiniteSun = true
        engine.trainer.infiniteCoins = true
        engine.trainer.infiniteDiamonds = true
        engine.trainer.gameSpeedMultiplier = 3
        XCTAssertEqual(engine.tickCount, ticksBefore, "Toggling cheats must never reset battle tickCount")
        XCTAssertGreaterThanOrEqual(engine.sun, 9990)
        XCTAssertGreaterThanOrEqual(engine.coins, 999_990)
        XCTAssertGreaterThanOrEqual(engine.diamonds, 9_999)
    }

    @MainActor
    func testAlmanacTreeAndOffscreen2xRender() {
        let summary = FusionRegistry.buildEvolutionSummary(for: "ultimate_obsidian_tall_nut")
        XCTAssertNotNil(summary)
        XCTAssertEqual(summary?.upstreamTree.parents.count, 2)

        let bmp = OffscreenSnapshotRenderer.renderScene(named: "almanac_tree", scale: 2)
        XCTAssertNotNil(bmp)
        XCTAssertEqual(bmp?.pixelsWide, 2280)
        XCTAssertEqual(bmp?.pixelsHigh, 1480)

        // Verify 1024x680 minimum window size layout has ZERO overlap between 12 deck cards, tools,right cluster, and bottom bar!
        let minStage = ZombieAndStageCatalog.stagesById["ody_12"]!
        let minEng = BattleEngine(stage: minStage)
        let minView = LawnBattleView(frame: NSRect(x: 0, y: 0, width: 1024, height: 680), engine: minEng)
        _ = OffscreenSnapshotRenderer.renderView(minView, scale: 1)
        XCTAssertLessThan(minView.gloveRect.maxX, minView.almanacBtnRect.minX, "12-card deck + tools must never overlap right-hand HUD at 1024px width")
        XCTAssertLessThanOrEqual(minView.playfieldRect.maxY, 680 - 40, "Playfield must never overflow bottom status bar at 680px height")
    }

    func testHypnotizedCombatPogoVaultAndIZombieMode() {
        // 1. Hypnotized zombie killing an earlier-index enemy zombie while dying itself (index-shift regression test)
        let stage = ZombieAndStageCatalog.stagesById["adv_2_3"]!
        let engine = BattleEngine(stage: stage)
        engine.spawnZombie(specId: "imp", row: 2, x: 4.0, hypnotized: false)
        engine.spawnZombie(specId: "normal_zombie", row: 2, x: 4.1, hypnotized: true)
        for _ in 0..<240 {
            engine.step(dt: 1.0 / 60.0)
        }
        XCTAssertEqual(engine.outcome, .ongoing)

        // 2. Pogo Zombie hops over Peashooter but gets stopped & knocked off pogo by Obsidian Tall-nut
        let roofStage = ZombieAndStageCatalog.stagesById["adv_5_2"]!
        let roofEng = BattleEngine(stage: roofStage, trainer: TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true))
        roofEng.SelectAndForcePlant(plantId: "flower_pot", row: 1, col: 4)
        roofEng.SelectAndForcePlant(plantId: "peashooter", row: 1, col: 4)
        roofEng.SelectAndForcePlant(plantId: "flower_pot", row: 1, col: 2)
        roofEng.SelectAndForcePlant(plantId: "ultimate_obsidian_tall_nut", row: 1, col: 2)
        roofEng.spawnZombie(specId: "pogo_zombie", row: 1, x: 4.8)
        for _ in 0..<260 {
            roofEng.step(dt: 1.0 / 60.0)
        }
        XCTAssertEqual(roofEng.grid[1][4].mainPlantId, "peashooter", "Pogo should hop over standard Peashooter")
        if let pogo = roofEng.zombies.first(where: { $0.specId == "pogo_zombie" }) {
            XCTAssertEqual(pogo.armorHP, 0, "Obsidian Tall-nut should knock Pogo off its pogo stick")
            XCTAssertGreaterThanOrEqual(pogo.x, 1.9, "Obsidian Tall-nut must block Pogo from passing col 2")
        }

        // 3. I, Zombie mode right-side deployment & Brain capture victory
        let izStage = ZombieAndStageCatalog.stagesById["iz_01"]!
        let izEng = BattleEngine(stage: izStage, trainer: TrainerState(infiniteSun: true))
        izEng.selectedDeckIndex = 0
        XCTAssertEqual(izEng.evaluateHoverAction(row: 0, col: 2), .none, "Cannot deploy zombies left of red line (col < 5)")
        for r in 0..<izStage.scene.rowCount {
            izEng.spawnZombie(specId: "obsidian_gargantuar", row: r, x: 5.2)
        }
        for _ in 0..<1800 {
            izEng.step(dt: 1.0 / 60.0)
            if izEng.outcome == .victory { break }
        }
        XCTAssertEqual(izEng.outcome, .victory, "Eating all 5 brains in I, Zombie must trigger victory")
    }

    func testAllPuzzleRiddlesSolvableAndTrainerSupplyDropPreservesBattle() {
        // 1. puz_01: 500 sun -> fuse chompzilla + cherry_bomb -> ultimate_cherrizilla without cheats!
        let p1 = BattleEngine(stage: ZombieAndStageCatalog.stagesById["puz_01"]!)
        p1.selectedDeckIndex = p1.deckIds.firstIndex(of: "cherry_bomb")
        XCTAssertTrue(p1.performActionAt(row: 2, col: 4))
        XCTAssertEqual(p1.grid[2][4].mainPlantId, "ultimate_cherrizilla")
        XCTAssertGreaterThanOrEqual(p1.sun, 350)

        // 2. puz_02: 450 sun -> fuse glacier_tall_nut + jalapeno -> ultimate_obsidian_tall_nut & glove super_cherry_shooter + cherry_gatling -> ultimate_cherry_gatling!
        let p2 = BattleEngine(stage: ZombieAndStageCatalog.stagesById["puz_02"]!)
        p2.selectedDeckIndex = p2.deckIds.firstIndex(of: "jalapeno")
        XCTAssertTrue(p2.performActionAt(row: 2, col: 5))
        XCTAssertEqual(p2.grid[2][5].mainPlantId, "ultimate_obsidian_tall_nut")
        p2.selectedDeckIndex = nil
        p2.isGloveSelected = true
        XCTAssertTrue(p2.performActionAt(row: 2, col: 1))
        XCTAssertTrue(p2.performActionAt(row: 1, col: 1))
        XCTAssertEqual(p2.grid[1][1].mainPlantId, "ultimate_cherry_gatling")

        // 3. puz_03: 550 sun -> cryo_cob_cannon + doom_shroom -> ultimate_coblivion_cannon, cattail + tangle_kelp -> kelp_cattail, gold_leaf + blover -> ultimate_emerald_leaf!
        let p3 = BattleEngine(stage: ZombieAndStageCatalog.stagesById["puz_03"]!)
        p3.selectedDeckIndex = p3.deckIds.firstIndex(of: "doom_shroom")
        XCTAssertTrue(p3.performActionAt(row: 4, col: 1))
        XCTAssertEqual(p3.grid[4][1].mainPlantId, "ultimate_coblivion_cannon")
        p3.selectedDeckIndex = p3.deckIds.firstIndex(of: "tangle_kelp")
        XCTAssertTrue(p3.performActionAt(row: 2, col: 3))
        XCTAssertEqual(p3.grid[2][3].mainPlantId, "kelp_cattail")
        p3.selectedDeckIndex = p3.deckIds.firstIndex(of: "blover")
        XCTAssertTrue(p3.performActionAt(row: 0, col: 2))
        XCTAssertEqual(p3.grid[0][2].mainPlantId, "ultimate_emerald_leaf")

        // 4. puz_04: 400 sun -> magnet_starfruit + plantern -> ultimate_magnetar, ice_fume_shroom + doom_shroom -> ultimate_oblivion_shroom, ultimate_icicle_gatling + sunflower -> ultimate_solar_gatling!
        let p4 = BattleEngine(stage: ZombieAndStageCatalog.stagesById["puz_04"]!)
        p4.selectedDeckIndex = p4.deckIds.firstIndex(of: "plantern")
        XCTAssertTrue(p4.performActionAt(row: 1, col: 2))
        XCTAssertEqual(p4.grid[1][2].mainPlantId, "ultimate_magnetar")
        p4.selectedDeckIndex = p4.deckIds.firstIndex(of: "doom_shroom")
        XCTAssertTrue(p4.performActionAt(row: 2, col: 3))
        XCTAssertEqual(p4.grid[2][3].mainPlantId, "ultimate_oblivion_shroom")
        p4.selectedDeckIndex = p4.deckIds.firstIndex(of: "sunflower")
        XCTAssertTrue(p4.performActionAt(row: 0, col: 1))
        XCTAssertEqual(p4.grid[0][1].mainPlantId, "ultimate_solar_gatling")

        // 5. Verify spawnCatalystSupplyDrop NEVER resets tickCount or lawn plants!
        p4.step(dt: 0.5)
        let ticksBeforeDrop = p4.tickCount
        p4.spawnCatalystSupplyDrop()
        XCTAssertEqual(p4.tickCount, ticksBeforeDrop)
        XCTAssertEqual(p4.grid[1][2].mainPlantId, "ultimate_magnetar")
        XCTAssertTrue(p4.deckIds.contains("iron_bucket"))
    }

    func testSQLiteDiskFileRoundTripAndAll116RecipesIntegrity() {
        for r in FusionRegistry.allRecipes {
            XCTAssertNotNil(PlantCatalog.byId[r.firstId], "Invalid firstId \(r.firstId)")
            XCTAssertNotNil(PlantCatalog.byId[r.secondId], "Invalid secondId \(r.secondId)")
            XCTAssertNotNil(PlantCatalog.byId[r.resultId], "Invalid resultId \(r.resultId)")
        }

        let tmpDB = "/tmp/pvz_fusion_test_\(UUID().uuidString).sqlite3"
        defer {
            try? FileManager.default.removeItem(atPath: tmpDB)
            try? FileManager.default.removeItem(atPath: tmpDB + "-wal")
            try? FileManager.default.removeItem(atPath: tmpDB + "-shm")
        }
        do {
            let store1 = FusionSaveStore(customPath: tmpDB)
            store1.recordDiscoveredPlant("ultimate_obsidian_tall_nut")
            store1.recordStageCompleted("ody_12", flags: 4)
            store1.saveCurrencyAndStage(coins: 88_888, diamonds: 99, lastStageId: "ody_12", endlessFlags: 42)
        }
        let store2 = FusionSaveStore(customPath: tmpDB)
        let snap = store2.loadSnapshot()
        XCTAssertEqual(snap.coins, 88_888)
        XCTAssertEqual(snap.diamonds, 99)
        XCTAssertEqual(snap.highestEndlessFlags, 42)
        XCTAssertEqual(snap.lastStageId, "ody_12")
        XCTAssertTrue(snap.completedStageIds.contains("ody_12"))
        XCTAssertTrue(snap.discoveredPlantIds.contains("ultimate_obsidian_tall_nut"))
    }

    func testAllDualPoseSpritesAndAll47StageFeaturedFusionsReachable() {
        guard let mediaRoot = FusionMediaStore.shared.mediaRootURL else {
            XCTFail("Missing FusionMedia root directory")
            return
        }
        for p in PlantCatalog.allPlants {
            XCTAssertTrue(FileManager.default.fileExists(atPath: mediaRoot.appendingPathComponent("plants/\(p.id).png").path), "Missing plant sprite \(p.id).png")
            XCTAssertTrue(FileManager.default.fileExists(atPath: mediaRoot.appendingPathComponent("plants/\(p.id)_2.png").path), "Missing plant pose2 \(p.id)_2.png")
        }
        for z in ZombieAndStageCatalog.allZombies {
            XCTAssertTrue(FileManager.default.fileExists(atPath: mediaRoot.appendingPathComponent("zombies/\(z.id).png").path), "Missing zombie sprite \(z.id).png")
            XCTAssertTrue(FileManager.default.fileExists(atPath: mediaRoot.appendingPathComponent("zombies/\(z.id)_2.png").path), "Missing zombie pose2 \(z.id)_2.png")
        }

        // Verify every stage's featuredFusionIds can be genuinely synthesized from its presetDeck + preplacedPlants + zombie metal drops!
        for st in ZombieAndStageCatalog.allStages where !st.featuredFusionIds.isEmpty {
            var reachable = Set(st.presetDeck)
            for pre in st.preplacedPlants {
                reachable.insert(pre.mainPlantId)
                if let cid = pre.carrierId { reachable.insert(cid) }
                if let sid = pre.shellId { reachable.insert(sid) }
            }
            if st.zombiePool.contains(where: { $0.contains("bucket") || $0.contains("screen_door") || $0.contains("obsidian") }) {
                reachable.insert("iron_bucket")
            }
            if st.zombiePool.contains(where: { $0.contains("football") || $0.contains("obsidian") }) {
                reachable.insert("football_helmet")
            }
            var changed = true
            while changed {
                changed = false
                for r in FusionRegistry.allRecipes {
                    if reachable.contains(r.firstId) && reachable.contains(r.secondId) && !reachable.contains(r.resultId) {
                        reachable.insert(r.resultId)
                        changed = true
                    }
                }
            }
            for feat in st.featuredFusionIds {
                XCTAssertTrue(reachable.contains(feat), "Stage \(st.id) featured fusion \(feat) is unreachable from deck!")
            }
        }
    }
}

extension CellActionPreview: Equatable {
    public static func == (lhs: CellActionPreview, rhs: CellActionPreview) -> Bool {
        switch (lhs, rhs) {
        case (.none, .none): return true
        case (.fuse(let a), .fuse(let b)): return a == b
        case (.plantNew(let p1, let r1, let c1), .plantNew(let p2, let r2, let c2)): return p1 == p2 && r1 == r2 && c1 == c2
        case (.placeShell(let s1, let r1, let c1), .placeShell(let s2, let r2, let c2)): return s1 == s2 && r1 == r2 && c1 == c2
        case (.deployZombie(let z1, let r1, let c1), .deployZombie(let z2, let r2, let c2)): return z1 == z2 && r1 == r2 && c1 == c2
        case (.removeWithShovel(let r1, let c1), .removeWithShovel(let r2, let c2)): return r1 == r2 && c1 == c2
        case (.moveGlovePlant(let p1, let fr1, let fc1, let tr1, let tc1), .moveGlovePlant(let p2, let fr2, let fc2, let tr2, let tc2)):
            return p1 == p2 && fr1 == fr2 && fc1 == fc2 && tr1 == tr2 && tc1 == tc2
        default: return false
        }
    }
}

extension BattleEngine {
    func grid_testDamageMain(row: Int, col: Int, setHP: Double) {
        // Controlled via public step/action; adjust by spawning zombie or helper
        var copy = grid[row][col]
        copy.mainHP = setHP
        _setCellForTest(row: row, col: col, cell: copy)
    }
}
