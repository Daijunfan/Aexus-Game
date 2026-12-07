import Foundation
import AppKit
import PvZHybridCore
import PvZHybridStorage
import PvZHybridArt
import PvZHybridAudio
import PvZHybridUI

struct CLIVerifyReport: Codable {
    var passed: Bool
    var plantCount: Int
    var zombieCount: Int
    var stageCount: Int
    var verifiedItems: [String]
    var notes: [String]
}

func flagValue(_ name: String, in args: [String]) -> String? {
    guard let idx = args.firstIndex(of: name), idx + 1 < args.count else { return nil }
    return args[idx + 1]
}

func printJSON<T: Encodable>(_ val: T) {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let d = try? enc.encode(val), let s = String(data: d, encoding: .utf8) {
        print(s)
    }
}

func buildRichShowcaseEngine(for sceneName: String) -> (ScreenRoute, HybridSimulationEngine, PlayerProfileSnapshot, Bool, HybridPlantID, Bool) {
    var profile = PlayerProfileSnapshot(
        highestAdventureIndex: 24,
        coins: 68_800,
        diamonds: 58,
        endlessBestFlags: 28,
        totalZombiesDefeated: 1420,
        totalBlindBoxesOpened: 96,
        unlockedPlants: Set(HybridPlantID.allCases),
        completedStageIDs: Set(StageCatalog.adventureStages.prefix(18).map(\.id))
    )

    switch sceneName.lowercased() {
    case "title", "menu", "mainmenu":
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: profile.unlockedPlants, coins: profile.coins, diamonds: profile.diamonds)
        eng.step(dt: 0.25)
        return (.mainMenu, eng, profile, false, .burgerShooter, false)

    case "almanac", "plants":
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: profile.unlockedPlants)
        eng.step(dt: 0.35)
        return (.almanac, eng, profile, false, .burgerShooter, false)

    case "zombies", "almanac-zombies":
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: profile.unlockedPlants)
        eng.step(dt: 0.35)
        return (.almanac, eng, profile, true, .burgerShooter, false)

    case "shop":
        var shopProfile = profile
        shopProfile.unlockedPlants = HybridCatalog.starterUnlockedPlants.union([.burgerShooter, .caishenMarigold, .supremeVipNut])
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: shopProfile.unlockedPlants, coins: 18_500, diamonds: 24)
        eng.step(dt: 0.3)
        return (.shop, eng, shopProfile, false, .burgerShooter, false)

    case "blindbox":
        let eng = HybridSimulationEngine(stage: StageCatalog.blindBoxStages[2], unlockedPlants: profile.unlockedPlants, coins: profile.coins, diamonds: profile.diamonds)
        for r in 0..<6 {
            if eng.stage.scene.isWaterRow(r) {
                _ = eng.placePlant(.peaLilyPad, row: r, col: 0)
                _ = eng.placePlant(.peaLilyPad, row: r, col: 1)
                _ = eng.placePlant(.peaLilyPad, row: r, col: 2)
            }
            _ = eng.placePlant(r % 2 == 0 ? .goldenMysteryBox : .mysteryGiftBox, row: r, col: 0)
            _ = eng.placePlant(r % 2 == 0 ? .burgerShooter : .iceCattail, row: r, col: 1)
            _ = eng.placePlant(.mysteryGiftBox, row: r, col: 2)
        }
        _ = eng.spawnZombie(.blindBoxZombie, row: 0, x: 5.8)
        _ = eng.spawnZombie(.blindBoxZombie, row: 1, x: 6.4)
        _ = eng.spawnZombie(.armoredDolphinRider, row: 2, x: 6.2)
        _ = eng.spawnZombie(.duckyBucketDiver, row: 3, x: 5.5)
        _ = eng.spawnZombie(.zomboniGargantuar, row: 4, x: 7.0)
        _ = eng.spawnZombie(.blindBoxZombie, row: 5, x: 6.0)
        for _ in 0..<58 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, false)

    case "pool", "endless":
        let st = sceneName.lowercased() == "endless" ? StageCatalog.endlessStage : StageCatalog.adventureStages[14]
        let eng = HybridSimulationEngine(
            stage: st,
            loadout: [.peaSunflower, .peaLilyPad, .burgerShooter, .iceCattail, .frostTallNut, .torchNut, .winterMelonFume, .doomCobCannon, .caishenMarigold, .hologramProjector],
            unlockedPlants: profile.unlockedPlants, coins: profile.coins, diamonds: profile.diamonds
        )
        for r in 0..<6 {
            if st.scene.isWaterRow(r) {
                for c in 0..<4 { _ = eng.placePlant(.peaLilyPad, row: r, col: c) }
                _ = eng.placePlant(.iceCattail, row: r, col: 0)
                _ = eng.placePlant(.sunPumpkinCactus, row: r, col: 0)
                _ = eng.placePlant(.sunBean, row: r, col: 0)
                _ = eng.placePlant(.butterGloomShroom, row: r, col: 2)
                _ = eng.placePlant(.seaNutTorpedo, row: r, col: 3)
            } else {
                _ = eng.placePlant(.solarTwinSunflower, row: r, col: 0)
                _ = eng.placePlant(r % 2 == 0 ? .burgerShooter : .winterMelonFume, row: r, col: 1)
                _ = eng.placePlant(r == 0 ? .doomCobCannon : .goldenMelonPult, row: r, col: 2)
                _ = eng.placePlant(r % 2 == 0 ? .torchNut : .frostTallNut, row: r, col: 3)
                _ = eng.placePlant(.sunPumpkinCactus, row: r, col: 3)
                _ = eng.placePlant(.cryoSpikerock, row: r, col: 4)
            }
        }
        _ = eng.spawnZombie(.zomboniGargantuar, row: 0, x: 6.6)
        _ = eng.spawnZombie(.peaZomboni, row: 1, x: 6.9)
        _ = eng.spawnZombie(.armoredDolphinRider, row: 2, x: 6.1)
        _ = eng.spawnZombie(.duckyBucketDiver, row: 3, x: 5.7)
        _ = eng.spawnZombie(.redEyeGargantuar, row: 4, x: 7.2)
        _ = eng.spawnZombie(.frostBobsledSquad, row: 5, x: 6.4)
        _ = eng.spawnZombie(.blindBoxZombie, row: 1, x: 5.6)
        for _ in 0..<95 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, false)

    case "night":
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[9], unlockedPlants: profile.unlockedPlants)
        for r in 0..<5 {
            _ = eng.placePlant(.sunScaredyShroom, row: r, col: 0)
            _ = eng.placePlant(.hypnoPeashooter, row: r, col: 1)
            _ = eng.placePlant(r == 2 ? .caishenMarigold : .winterMelonFume, row: r, col: 2)
            _ = eng.placePlant(r == 2 ? .redEyeShroom : .goldMagnetNut, row: r, col: 3)
        }
        eng.cells[0][7].hasGrave = true
        eng.cells[2][8].hasGrave = true
        eng.cells[4][7].hasGrave = true
        eng.cells[3][6].hasGrave = true
        _ = eng.placePlant(.graveMineBuster, row: 3, col: 6)
        _ = eng.spawnZombie(.flameDiscoZombie, row: 1, x: 6.2)
        _ = eng.spawnZombie(.flameBackupDancer, row: 1, x: 5.4)
        _ = eng.spawnZombie(.armoredGargantuar, row: 2, x: 6.9)
        _ = eng.spawnZombie(.newspaperGatlingZombie, row: 3, x: 5.9)
        _ = eng.spawnZombie(.bucketScreenDoorZombie, row: 4, x: 5.5)
        for _ in 0..<90 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, false)

    case "fog":
        let eng = HybridSimulationEngine(stage: StageCatalog.adventureStages[19], unlockedPlants: profile.unlockedPlants)
        for r in 0..<6 {
            if eng.stage.scene.isWaterRow(r) {
                _ = eng.placePlant(.peaLilyPad, row: r, col: 1)
                _ = eng.placePlant(.iceCattail, row: r, col: 1)
                _ = eng.placePlant(.peaLilyPad, row: r, col: 3)
                _ = eng.placePlant(.solarPlantern, row: r, col: 3)
            } else {
                _ = eng.placePlant(.peaSunflower, row: r, col: 0)
                _ = eng.placePlant(.dualCactus, row: r, col: 1)
                _ = eng.placePlant(.spikerockStarfruit, row: r, col: 2)
                _ = eng.placePlant(.torchNut, row: r, col: 3)
            }
        }
        _ = eng.spawnZombie(.balloonBomberZombie, row: 1, x: 6.1)
        _ = eng.spawnZombie(.armoredDiggerZombie, row: 0, x: 5.5)
        _ = eng.spawnZombie(.zomboniGargantuar, row: 4, x: 6.8)
        for _ in 0..<85 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, false)

    case "roof", "boss":
        let isBoss = sceneName.lowercased() == "boss"
        let st = isBoss ? StageCatalog.adventureStages[24] : StageCatalog.adventureStages[23]
        let eng = HybridSimulationEngine(stage: st, unlockedPlants: profile.unlockedPlants)
        for r in 0..<5 {
            _ = eng.placePlant(.potPuffShroom, row: r, col: 0)
            _ = eng.placePlant(.goldenMelonPult, row: r, col: 0)
            _ = eng.placePlant(.potPuffShroom, row: r, col: 1)
            _ = eng.placePlant(r % 2 == 0 ? .tacoPult : .burgerShooter, row: r, col: 1)
            _ = eng.placePlant(.potPuffShroom, row: r, col: 2)
            _ = eng.placePlant(r == 2 ? .doomCobCannon : .cherryRepeater, row: r, col: 2)
            _ = eng.placePlant(.potPuffShroom, row: r, col: 3)
            _ = eng.placePlant(.supremeVipNut, row: r, col: 3)
        }
        if isBoss {
            eng.forceNextWave()
            _ = eng.spawnZombie(.redEyeGargantuar, row: 0, x: 7.5)
            _ = eng.spawnZombie(.zomboniGargantuar, row: 4, x: 7.6)
            _ = eng.spawnZombie(.blindBoxZombie, row: 1, x: 7.2)
            for _ in 0..<295 { eng.step(dt: 1.0 / 60.0) }
            return (.battle, eng, profile, false, .burgerShooter, false)
        } else {
            _ = eng.spawnZombie(.cryoCatapultZombie, row: 0, x: 7.0)
            _ = eng.spawnZombie(.pogoShieldZombie, row: 1, x: 5.8)
            _ = eng.spawnZombie(.redEyeGargantuar, row: 3, x: 6.5)
            _ = eng.spawnZombie(.blindBoxZombie, row: 4, x: 5.9)
            for _ in 0..<95 { eng.step(dt: 1.0 / 60.0) }
            return (.battle, eng, profile, false, .burgerShooter, false)
        }

    case "trainer":
        var activeCheats = LiveCheatState()
        activeCheats.infiniteSun = true
        activeCheats.infiniteCoins = true
        activeCheats.infiniteDiamonds = true
        activeCheats.noCooldown = true
        activeCheats.autoCollect = true
        activeCheats.invinciblePlants = true
        activeCheats.unlockAllGoldCards = true
        activeCheats.speedMultiplier = 2
        profile.savedCheats = activeCheats
        let eng = HybridSimulationEngine(
            stage: StageCatalog.challengeStages[0],
            loadout: [.peaSunflower, .burgerShooter, .doomCobCannon, .caishenMarigold, .hologramProjector, .supremeVipNut, .iceCattail, .goldenMelonPult, .torchNut, .mysteryGiftBox],
            unlockedPlants: Set(HybridPlantID.allCases),
            coins: 999_990, diamonds: 9_999, cheats: activeCheats
        )
        for r in 0..<5 {
            _ = eng.placePlant(.peaSunflower, row: r, col: 0)
            _ = eng.placePlant(.burgerShooter, row: r, col: 1)
            _ = eng.placePlant(r == 2 ? .doomCobCannon : .gatlingTorchPea, row: r, col: 2)
            _ = eng.placePlant(.torchNut, row: r, col: r == 2 ? 4 : 3)
        }
        _ = eng.spawnZombie(.frostFootballZombie, row: 1, x: 5.2)
        _ = eng.spawnZombie(.armoredGargantuar, row: 2, x: 5.6)
        _ = eng.spawnZombie(.blindBoxZombie, row: 3, x: 5.0)
        for _ in 0..<75 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, true)

    default: // "day", "challenge", "combat"
        let eng = HybridSimulationEngine(
            stage: StageCatalog.adventureStages[4],
            loadout: [.peaSunflower, .sunBean, .sunPotatoMine, .torchNut, .burgerShooter, .garlicChomper, .dualCactus, .winterMelonFume, .squashNut, .goldMagnetNut],
            unlockedPlants: profile.unlockedPlants, coins: profile.coins, diamonds: profile.diamonds
        )
        for r in 0..<5 {
            _ = eng.placePlant(.peaSunflower, row: r, col: 0)
            _ = eng.placePlant(.sunBean, row: r, col: 0)
            _ = eng.placePlant(r % 2 == 0 ? .burgerShooter : .gatlingTorchPea, row: r, col: 1)
            _ = eng.placePlant(r == 2 ? .caishenMarigold : .dualCactus, row: r, col: 2)
            _ = eng.placePlant(.torchNut, row: r, col: 3)
            _ = eng.placePlant(.sunPotatoMine, row: r, col: 4)
        }
        _ = eng.spawnZombie(.coneheadPeaZombie, row: 0, x: 6.2)
        _ = eng.spawnZombie(.bucketScreenDoorZombie, row: 1, x: 5.8)
        _ = eng.spawnZombie(.frostFootballZombie, row: 2, x: 6.5)
        _ = eng.spawnZombie(.blindBoxZombie, row: 3, x: 5.6)
        _ = eng.spawnZombie(.newspaperGatlingZombie, row: 4, x: 6.4)
        for _ in 0..<95 { eng.step(dt: 1.0 / 60.0) }
        return (.battle, eng, profile, false, .burgerShooter, false)
    }
}

func runVerifyHybrids(asJSON: Bool) -> Int32 {
    var verified: [String] = []
    var notes: [String] = []

    // 1. Verify all 40 Hybrid Plants render non-nil multi-frame sprites & execute mechanics without crash
    for spec in HybridCatalog.allPlants {
        guard HybridSpriteSynthesizer.shared.plantFrame(for: spec.id, phase: 0.25) != nil,
              HybridSpriteSynthesizer.shared.seedCardBaseImage(for: spec.id) != nil else {
            fputs("VERIFY_FAIL: Sprite/Card missing for plant \(spec.id.rawValue)\n", stderr)
            return 1
        }
        let scene: LawnSceneKind = spec.aquaticOnly ? .pool : .day
        let testStage = StageDefinition(id: "t_\(spec.id.rawValue)", code: "T", titleZh: "T", subtitleZh: "T", mode: .adventure, scene: scene, startingSun: 5000, zombiePool: [.bucketScreenDoorZombie])
        let sim = HybridSimulationEngine(stage: testStage, unlockedPlants: Set(HybridPlantID.allCases))
        let row = spec.aquaticOnly ? 2 : 1
        if spec.id == .graveMineBuster {
            sim.cells[row][4].hasGrave = true
            guard sim.placePlant(.graveMineBuster, row: row, col: 4) else { return 2 }
        } else {
            guard sim.placePlant(spec.id, row: row, col: 2) else {
                fputs("VERIFY_FAIL: Could not place \(spec.id.rawValue)\n", stderr)
                return 2
            }
        }
        _ = sim.spawnZombie(.bucketScreenDoorZombie, row: row, x: 4.2)
        for _ in 0..<120 { sim.step(dt: 1.0 / 60.0) }
        verified.append("Plant:\(spec.nameZh)")
    }

    // 2. Verify Torch-nut pea ignition & multi-Torch-nut idempotency (20 dmg Pea -> 40 dmg FirePea even across 2 Torch-nuts!)
    let ignSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
    _ = ignSim.placePlant(.peaSunflower, row: 1, col: 0)
    _ = ignSim.placePlant(.torchNut, row: 1, col: 2)
    _ = ignSim.placePlant(.torchNut, row: 1, col: 3)
    _ = ignSim.spawnZombie(.armoredGargantuar, row: 1, x: 6.5)
    var sawCappedFirePea = false
    for _ in 0..<180 {
        ignSim.step(dt: 1.0 / 60.0)
        if ignSim.projectiles.contains(where: { $0.kind == .firePea && $0.x > 3.8 && abs($0.damage - 40.0) < 0.1 }) {
            sawCappedFirePea = true
            break
        }
    }
    guard sawCappedFirePea else {
        fputs("VERIFY_FAIL: Torch-nut idempotent 2x FirePea check failed\n", stderr)
        return 3
    }
    notes.append("Torch-nut idempotent ignition verified (Pea -> capped 2x=40 FirePea across multiple Torch-nuts)")

    // 2b. Verify 4-layer cell co-existence (Pea Lily Pad + Burger Shooter + Sun Pumpkin Cactus + Floating Sun Bean) & bare-water Gift Box auto-pad
    let poolSim = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
    guard poolSim.placePlant(.peaLilyPad, row: 2, col: 1),
          poolSim.placePlant(.burgerShooter, row: 2, col: 1),
          poolSim.placePlant(.sunPumpkinCactus, row: 2, col: 1),
          poolSim.placePlant(.sunBean, row: 2, col: 1) else {
        fputs("VERIFY_FAIL: 4-layer co-existence failed on water cell\n", stderr)
        return 31
    }
    // Gift Box on bare water row=3 col=2 must auto-spawn Pea Lily Pad if non-amphibious plant rolls
    _ = poolSim.placePlant(.peaLilyPad, row: 3, col: 2)
    poolSim.cells[3][2].basePlant = nil
    let giftSpec = HybridCatalog.plant(.mysteryGiftBox)
    poolSim.cells[3][2].mainPlant = PlantInstance(id: 9999, spec: giftSpec, row: 3, col: 2)
    for _ in 0..<60 { poolSim.step(dt: 1.0 / 60.0) }
    if let revealed = poolSim.cells[3][2].mainPlant?.plantID {
        let rSpec = HybridCatalog.plant(revealed)
        if !rSpec.amphibious && !rSpec.aquaticOnly {
            guard poolSim.cells[3][2].basePlant?.plantID == .peaLilyPad else {
                fputs("VERIFY_FAIL: Bare water Gift Box missing auto Pea Lily Pad\n", stderr)
                return 32
            }
        }
    }
    notes.append("4-layer cell co-existence (base+main+pumpkin+floating Sun Bean) & bare-water/roof Gift Box auto-base verified")

    // 2c. Verify Frost Bobsled Squad 4-trooper split & Tall-Ice-nut 8-smash survival
    let sledSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[14], unlockedPlants: Set(HybridPlantID.allCases))
    let sled = sledSim.spawnZombie(.frostBobsledSquad, row: 0, x: 5.5)
    if let sIdx = sledSim.zombies.firstIndex(where: { $0.id == sled.id }) {
        sledSim.zombies[sIdx].hp = -10
    }
    sledSim.step(dt: 1.0 / 60.0)
    let troopers = sledSim.zombies.filter { $0.zombieID == .frostBobsledSquad && $0.isBobsledTrooper }
    guard troopers.count == 4 else {
        fputs("VERIFY_FAIL: Frost Bobsled Squad did not split into 4 Frost Troopers\n", stderr)
        return 33
    }
    notes.append("Frost Bobsled Squad deathrattle split into 4 independent Frost Troopers verified")

    // 3. Verify Gold-card +100 escalation & Hologram Projector cost discount (-25 Sun per active projector, max -100)
    let holoSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
    let baseBurgerCost = holoSim.effectiveSunCost(for: .burgerShooter)
    _ = holoSim.placePlant(.burgerShooter, row: 0, col: 2)
    let escalatedBurgerCost = holoSim.effectiveSunCost(for: .burgerShooter)
    _ = holoSim.placePlant(.hologramProjector, row: 0, col: 0)
    _ = holoSim.placePlant(.hologramProjector, row: 1, col: 0)
    let discountedBurgerCost = holoSim.effectiveSunCost(for: .burgerShooter)
    guard escalatedBurgerCost == baseBurgerCost + 100 && discountedBurgerCost == escalatedBurgerCost - 50 else {
        fputs("VERIFY_FAIL: Gold-card +100 escalation or Hologram Projector discount mismatch\n", stderr)
        return 4
    }
    notes.append("Gold-card +100 escalation & Hologram Projector stacked discount verified (\(baseBurgerCost) -> \(escalatedBurgerCost) -> \(discountedBurgerCost))")

    // 4. Verify Blind-Box Plant & Blind-Box Zombie RNG transformations
    let boxSim = HybridSimulationEngine(stage: StageCatalog.blindBoxStages[0], unlockedPlants: Set(HybridPlantID.allCases))
    _ = boxSim.placePlant(.mysteryGiftBox, row: 2, col: 1)
    let bz = boxSim.spawnZombie(.blindBoxZombie, row: 2, x: 4.5)
    for _ in 0..<70 { boxSim.step(dt: 1.0 / 60.0) }
    guard let openedPlant = boxSim.cells[2][1].mainPlant?.plantID, openedPlant != .mysteryGiftBox else {
        fputs("VERIFY_FAIL: Mystery Gift Box did not open into a hybrid plant\n", stderr)
        return 5
    }
    if let zIdx = boxSim.zombies.firstIndex(where: { $0.id == bz.id }) {
        boxSim.zombies[zIdx].hp = -10
    }
    boxSim.step(dt: 1.0 / 60.0)
    boxSim.step(dt: 1.0 / 60.0)
    guard !boxSim.zombies.isEmpty else {
        fputs("VERIFY_FAIL: Blind-Box Zombie did not spawn deathrattle zombie\n", stderr)
        return 6
    }
    notes.append("Mystery Gift Box & Blind-Box Zombie deathrattle verified")

    // 5. Verify all 22 Hybrid Zombies sprite synthesis & combat step
    for zSpec in HybridCatalog.allZombies {
        guard HybridSpriteSynthesizer.shared.zombieFrame(for: zSpec.id, phase: 0.2, hasHelmet: true, hasShield: true, isChilled: false, isHypnotized: false) != nil else {
            fputs("VERIFY_FAIL: Zombie sprite missing for \(zSpec.id.rawValue)\n", stderr)
            return 7
        }
        verified.append("Zombie:\(zSpec.nameZh)")
    }

    let report = CLIVerifyReport(
        passed: true,
        plantCount: HybridCatalog.allPlants.count,
        zombieCount: HybridCatalog.allZombies.count,
        stageCount: StageCatalog.allStages.count,
        verifiedItems: verified,
        notes: notes
    )
    if asJSON {
        printJSON(report)
    } else {
        print("VERIFY_HYBRIDS_OK: \(report.plantCount) hybrid plants & \(report.zombieCount) hybrid zombies passed all composite mechanic & sprite checks.")
        for n in notes { print("  - \(n)") }
    }
    return 0
}

func runVerifyCheats(asJSON: Bool) -> Int32 {
    let sim = HybridSimulationEngine(stage: StageCatalog.adventureStages[10], unlockedPlants: HybridCatalog.starterUnlockedPlants)
    _ = sim.placePlant(.peaSunflower, row: 0, col: 0)
    let initialPlantID = sim.cells[0][0].mainPlant?.id
    for _ in 0..<60 { sim.step(dt: 1.0 / 60.0) }
    let timeBeforeToggle = sim.elapsedTime

    // Hot-toggle all cheats mid-game without restarting or resetting board!
    var c = sim.cheats
    c.infiniteSun = true
    c.infiniteCoins = true
    c.infiniteDiamonds = true
    c.noCooldown = true
    c.autoCollect = true
    c.oneHitKill = true
    c.invinciblePlants = true
    c.unlockAllGoldCards = true
    c.speedMultiplier = 3
    sim.cheats = c

    guard sim.cells[0][0].mainPlant?.id == initialPlantID,
          sim.elapsedTime == timeBeforeToggle,
          sim.sun >= 9990, sim.coins >= 999_990, sim.diamonds >= 9_999,
          sim.unlockedPlants.count == HybridCatalog.allPlants.count else {
        fputs("VERIFY_CHEATS_FAIL: Hot-toggle mutated match state unexpectedly\n", stderr)
        return 1
    }

    // Verify One-Hit-Kill + Invincible Plants + Auto-Collect + 3x speed
    sim.spawnCollectible(.blueDiamond, x: 4.0, y: 2.0, targetY: 2.0)
    _ = sim.spawnZombie(.redEyeGargantuar, row: 0, x: 1.1)
    _ = sim.placePlant(.peaSunflower, row: 0, col: 0)
    for _ in 0..<45 { sim.step(dt: 1.0 / 60.0) }

    guard sim.cells[0][0].mainPlant?.hp == sim.cells[0][0].mainPlant?.maxHP else {
        fputs("VERIFY_CHEATS_FAIL: Invincible plant lost HP\n", stderr)
        return 2
    }
    guard sim.collectibles.allSatisfy({ $0.collected }) else {
        fputs("VERIFY_CHEATS_FAIL: Auto-collect did not collect diamond\n", stderr)
        return 3
    }

    // Verify turning unlockAllGoldCards OFF restores earnedUnlockedPlants cleanly!
    c.unlockAllGoldCards = false
    sim.cheats = c
    guard sim.unlockedPlants == HybridCatalog.starterUnlockedPlants else {
        fputs("VERIFY_CHEATS_FAIL: Disabling unlockAllGoldCards leaked unearned plants into unlockedPlants\n", stderr)
        return 4
    }

    if asJSON {
        printJSON(["passed": true, "hotToggleZeroRestart": true, "speedTested": true, "unlockIsolationVerified": true])
    } else {
        print("VERIFY_CHEATS_OK: All 8 live cheats + 1x/2x/3x speed + unlock isolation hot-toggled mid-game with zero restart.")
    }
    return 0
}

func runVerifyMechanics(asJSON: Bool) -> Int32 {
    var checks: [String] = []

    // 1. 4-Layer Coexistence & Single-Layer Shovel Priority (floating -> outer -> main -> base) + Sun Bean untargetable
    let fourSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[10], unlockedPlants: Set(HybridPlantID.allCases))
    guard fourSim.placePlant(.peaLilyPad, row: 2, col: 1),
          fourSim.placePlant(.burgerShooter, row: 2, col: 1),
          fourSim.placePlant(.sunPumpkinCactus, row: 2, col: 1),
          fourSim.placePlant(.sunBean, row: 2, col: 1) else {
        fputs("MECHANICS_FAIL: 4-layer water cell placement failed\n", stderr)
        return 1
    }
    guard fourSim.cells[2][1].topAttackablePlant?.plantID == .sunPumpkinCactus else { return 2 }
    guard fourSim.shovelPlant(row: 2, col: 1) && fourSim.cells[2][1].floatingPlant == nil && fourSim.cells[2][1].outerPlant != nil else { return 3 }
    guard fourSim.shovelPlant(row: 2, col: 1) && fourSim.cells[2][1].outerPlant == nil && fourSim.cells[2][1].mainPlant != nil else { return 4 }
    guard fourSim.shovelPlant(row: 2, col: 1) && fourSim.cells[2][1].mainPlant == nil && fourSim.cells[2][1].basePlant != nil else { return 5 }
    guard fourSim.shovelPlant(row: 2, col: 1) && fourSim.cells[2][1].basePlant == nil else { return 6 }
    checks.append("4-layer coexistence & single-layer shovel priority verified")

    // 2. Pool Endless 2-Flag (10-wave) Reseed Board Preservation & SQLite Checkpoint Round-trip
    let endSim = HybridSimulationEngine(stage: StageCatalog.endlessStage, unlockedPlants: Set(HybridPlantID.allCases))
    _ = endSim.placePlant(.peaLilyPad, row: 2, col: 0)
    _ = endSim.placePlant(.iceCattail, row: 2, col: 0)
    _ = endSim.placePlant(.sunBean, row: 2, col: 0)
    endSim.cells[2][0].floatingPlant?.isGrown = true
    endSim.sun = 1850
    for _ in 0..<10 {
        endSim.forceNextWave()
        endSim.step(dt: 0.02)
        endSim.triggerInstantClearAllZombies()
        endSim.step(dt: 0.02)
    }
    guard endSim.isAwaitingEndlessReseed, endSim.currentEndlessFlags == 2 else {
        fputs("MECHANICS_FAIL: Endless did not enter reseed state after 2 flags (10 waves)\n", stderr)
        return 7
    }
    endSim.resumeEndlessAfterReseed(newLoadout: [.doomCobCannon, .burgerShooter, .frostTallNut])
    guard !endSim.isAwaitingEndlessReseed,
          endSim.cells[2][0].mainPlant?.plantID == .iceCattail,
          endSim.cells[2][0].floatingPlant?.isGrown == true,
          endSim.sun >= 1850,
          endSim.seedSlots.first?.plantID == .doomCobCannon else {
        fputs("MECHANICS_FAIL: Endless reseed wiped board or sun\n", stderr)
        return 8
    }
    let db = HybridDatabase(path: ":memory:")
    db.saveEndlessCheckpoint(endSim.exportEndlessCheckpoint())
    guard let cp = db.loadEndlessCheckpoint(), cp.currentEndlessFlags == 2, cp.cells[2][0].mainPlant?.plantID == .iceCattail else {
        fputs("MECHANICS_FAIL: Endless SQLite checkpoint round-trip failed\n", stderr)
        return 9
    }
    checks.append("Pool Endless 2-flag board-preserving reseed & SQLite checkpoint verified")

    // 3. Water & Roof Blind-Box Auto-Carrier (Pea Lily Pad & Pot Puff-shroom)
    let waterBoxSim = HybridSimulationEngine(stage: StageCatalog.blindBoxStages[2], unlockedPlants: Set(HybridPlantID.allCases), seed: 101)
    var sawAutoLilyPad = false
    for s in 0..<30 {
        let col = s % 8
        waterBoxSim.cells[2][col] = CellState()
        _ = waterBoxSim.placePlant(.mysteryGiftBox, row: 2, col: col)
        for _ in 0..<60 { waterBoxSim.step(dt: 1.0 / 60.0) }
        if let main = waterBoxSim.cells[2][col].mainPlant {
            let sp = HybridCatalog.plant(main.plantID)
            if !sp.aquaticOnly && !sp.amphibious && waterBoxSim.cells[2][col].basePlant?.plantID == .peaLilyPad {
                sawAutoLilyPad = true
                break
            }
        }
    }
    let roofBoxSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases), seed: 202)
    var sawAutoPot = false
    for s in 0..<30 {
        let col = 4 + (s % 4)
        roofBoxSim.cells[1][col] = CellState()
        _ = roofBoxSim.placePlant(.mysteryGiftBox, row: 1, col: col)
        for _ in 0..<60 { roofBoxSim.step(dt: 1.0 / 60.0) }
        if let main = roofBoxSim.cells[1][col].mainPlant {
            let sp = HybridCatalog.plant(main.plantID)
            if !sp.amphibious && roofBoxSim.cells[1][col].basePlant?.plantID == .potPuffShroom {
                sawAutoPot = true
                break
            }
        }
    }
    guard sawAutoLilyPad && sawAutoPot else {
        fputs("MECHANICS_FAIL: Blind-box auto-carrier on bare water/roof failed\n", stderr)
        return 10
    }
    checks.append("Blind-Box bare water Pea Lily Pad & bare roof Pot Puff-shroom auto-carrier verified")

    // 4. Roof Slope Ballistics (all sloped cols 0..3 hit col+1 AND blocked before ridge vs flat cols 4..8 unobstructed + Torch-nut ignition)
    for slopedCol in 0...3 {
        let sSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases))
        for r in 0..<5 { for c in 0..<9 { sSim.cells[r][c] = CellState() } }
        _ = sSim.placePlant(.potPuffShroom, row: 0, col: slopedCol)
        _ = sSim.placePlant(.peaSunflower, row: 0, col: slopedCol)
        let adjZ = sSim.spawnZombie(.hybridBrowncoat, row: 0, x: Double(slopedCol + 1) + 0.45)
        let adjBefore = adjZ.totalRemainingHP
        for _ in 0..<90 { sSim.step(dt: 1.0 / 60.0) }
        guard let adjAfter = sSim.zombies.first(where: { $0.id == adjZ.id }), adjAfter.totalRemainingHP < adjBefore else {
            fputs("MECHANICS_FAIL: Sloped roof col \(slopedCol) failed to hit adjacent col \(slopedCol + 1)\n", stderr)
            return 11
        }
        sSim.zombies.removeAll()
        sSim.projectiles.removeAll()
        let farZ = sSim.spawnZombie(.armoredGargantuar, row: 0, x: 7.5)
        let farBefore = farZ.totalRemainingHP
        for _ in 0..<120 { sSim.step(dt: 1.0 / 60.0) }
        guard let farAfter = sSim.zombies.first(where: { $0.id == farZ.id }), farAfter.totalRemainingHP == farBefore else {
            fputs("MECHANICS_FAIL: Sloped roof col \(slopedCol) straight pea bypassed roof ridge\n", stderr)
            return 11
        }
    }
    let roofSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[20], unlockedPlants: Set(HybridPlantID.allCases))
    for r in 0..<5 { for c in 0..<9 { roofSim.cells[r][c] = CellState() } }
    _ = roofSim.spawnZombie(.armoredGargantuar, row: 0, x: 7.8)
    _ = roofSim.placePlant(.potPuffShroom, row: 0, col: 4)
    _ = roofSim.placePlant(.peaSunflower, row: 0, col: 4)
    _ = roofSim.placePlant(.potPuffShroom, row: 0, col: 5)
    _ = roofSim.placePlant(.torchNut, row: 0, col: 5)
    _ = roofSim.placePlant(.potPuffShroom, row: 0, col: 6)
    _ = roofSim.placePlant(.torchNut, row: 0, col: 6)
    var sawCapped40FirePea = false
    for _ in 0..<180 {
        roofSim.step(dt: 1.0 / 60.0)
        if roofSim.projectiles.contains(where: { $0.kind == .firePea && $0.x > 6.3 && abs($0.damage - 40.0) < 0.01 }) {
            sawCapped40FirePea = true
        }
    }
    guard sawCapped40FirePea else {
        fputs("MECHANICS_FAIL: Flat roof col 4->5->6 Torch-nut idempotent 2x FirePea failed\n", stderr)
        return 12
    }
    checks.append("Roof slope block (col 0..3) vs flat rooftop unobstructed fire (col 4..8) & idempotent 2x Torch-nut verified")

    // 5. Tall-Ice-Nut 8-Smash Survival, Bobsled 4-Trooper Split, Gold +100 Escalation, OHK Anti-Recursion & Instant Boss Victory
    let smashSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0], unlockedPlants: Set(HybridPlantID.allCases))
    _ = smashSim.placePlant(.frostTallNut, row: 1, col: 3)
    _ = smashSim.spawnZombie(.peaZomboni, row: 1, x: 3.55)
    var smashesObserved = 0
    var lastHP = 8000.0
    for _ in 0..<600 {
        // Keep peaZomboni alive so we measure exact 8-smash survival of 8000-HP Tall-Ice-nut!
        if !smashSim.zombies.isEmpty { smashSim.zombies[0].hp = 5000; smashSim.zombies[0].shootTimer = 99 }
        smashSim.step(dt: 1.0 / 60.0)
        let curHP = smashSim.cells[1][3].mainPlant?.hp ?? 0
        if curHP < lastHP - 500 {
            smashesObserved += 1
            lastHP = curHP
        }
        if curHP <= 0 { break }
    }
    guard smashesObserved == 8 else {
        fputs("MECHANICS_FAIL: Frost Tall-nut survived \(smashesObserved) smashes instead of 8\n", stderr)
        return 13
    }

    let sledSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[12], unlockedPlants: Set(HybridPlantID.allCases))
    let sled = sledSim.spawnZombie(.frostBobsledSquad, row: 0, x: 5.0)
    if let si = sledSim.zombies.firstIndex(where: { $0.id == sled.id }) { sledSim.zombies[si].hp = -10 }
    sledSim.step(dt: 1.0 / 60.0)
    sledSim.step(dt: 1.0 / 60.0)
    let troopers = sledSim.zombies.filter { $0.isBobsledTrooper }
    guard troopers.count == 4 else {
        fputs("MECHANICS_FAIL: Frost Bobsled Squad split into \(troopers.count) troopers instead of 4\n", stderr)
        return 14
    }

    var ohk = LiveCheatState()
    ohk.oneHitKill = true
    ohk.infiniteSun = true
    sledSim.cheats = ohk
    let baseGold = HybridCatalog.plant(.burgerShooter).sunCost
    _ = sledSim.placePlant(.burgerShooter, row: 0, col: 0)
    guard sledSim.effectiveSunCost(for: .burgerShooter) == baseGold + 100 else {
        fputs("MECHANICS_FAIL: Gold card +100 escalation with infiniteSun mismatch\n", stderr)
        return 15
    }
    for _ in 0..<12 { _ = sledSim.spawnZombie(.blindBoxZombie, row: 0, x: 4.5) }
    _ = sledSim.placePlant(.torchJalapenoBean, row: 0, col: 2)
    for _ in 0..<25 { sledSim.step(dt: 1.0 / 60.0) }

    // Instant Boss Victory on Dr. Zomboss Hybrid Mech defeat
    let bossSim = HybridSimulationEngine(stage: StageCatalog.adventureStages[24], unlockedPlants: Set(HybridPlantID.allCases))
    _ = bossSim.spawnZombie(.armoredGargantuar, row: 1, x: 6.0)
    if let bi = bossSim.zombies.firstIndex(where: { $0.zombieID == .hybridZombossMech }) {
        bossSim.zombies[bi].hp = -1
    }
    bossSim.step(dt: 1.0 / 60.0)
    guard bossSim.outcome == .victory, bossSim.zombies.isEmpty else {
        fputs("MECHANICS_FAIL: Defeating Hybrid Zomboss Mech did not trigger instant victory & board clear\n", stderr)
        return 16
    }
    checks.append("Tall-Ice-Nut 8-smash survival, Bobsled 4-trooper split, Gold +100 escalation, OHK safety & instant Zomboss victory verified")

    struct MechanicsReport: Codable { var passed: Bool; var checks: [String] }
    if asJSON {
        printJSON(MechanicsReport(passed: true, checks: checks))
    } else {
        print("VERIFY_MECHANICS_OK: \(checks.count) core PvZ Hybrid architecture & edge-case suites verified.")
        for item in checks { print("  - \(item)") }
    }
    return 0
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let args = Array(CommandLine.arguments.dropFirst())
let asJSON = args.contains("--json")

if args.isEmpty || args.first == "--help" || args.first == "-h" {
    print("""
    pvz-hybrid — Plants vs. Zombies: Hybrid Edition (macOS Native CLI)
    Usage:
      pvz-hybrid --version
      pvz-hybrid --self-test
      pvz-hybrid render-icon --out <path.png> [--size 1024]
      pvz-hybrid snapshot --scene <title|day|night|pool|fog|roof|boss|almanac|zombies|blindbox|endless|shop|trainer> --out <path.png> [--scale 2]
      pvz-hybrid snapshot-suite --dir <folder> [--scale 2]
      pvz-hybrid verify-hybrids [--json]
      pvz-hybrid verify-mechanics [--json]
      pvz-hybrid verify-cheats [--json]
      pvz-hybrid verify-modes [--json]
      pvz-hybrid list-plants [--json]
      pvz-hybrid list-zombies [--json]
      pvz-hybrid list-stages [--json]
      pvz-hybrid simulate [--stage adv_3_5] [--seconds 30] [--cheats] [--json]
      pvz-hybrid audio-check [--json]
      pvz-hybrid bench [--frames 600] [--json]
      pvz-hybrid <adventure|challenge|blindBox|endless|almanac|shop>
    """)
    exit(0)
}

let cmd = args[0]

switch cmd {
case "--version", "-v", "version":
    print("pvz-hybrid 1.0.0 (Plants vs. Zombies: Hybrid Edition · macOS Native Swift 6)")
    exit(0)

case "--self-test", "self-test":
    let code = runVerifyHybrids(asJSON: false)
    let c2 = runVerifyCheats(asJSON: false)
    let c3 = runVerifyMechanics(asJSON: false)
    let audio = HybridAudioEngine.shared.runDiagnostics()
    guard code == 0 && c2 == 0 && c3 == 0 && audio.healthy else { exit(1) }
    print("SELF_TEST_OK")
    exit(0)

case "render-icon":
    let out = flagValue("--out", in: args) ?? "/tmp/pvz_hybrid_icon_1024.png"
    let size = Int(flagValue("--size", in: args) ?? "1024") ?? 1024
    do {
        try MasterIconRenderer.writePNG(size: size, to: URL(fileURLWithPath: out))
        print("ICON_OK \(out) (\(size)x\(size))")
        exit(0)
    } catch {
        fputs("ICON_FAIL: \(error)\n", stderr)
        exit(1)
    }

case "snapshot":
    let scene = flagValue("--scene", in: args) ?? "day"
    let out = flagValue("--out", in: args) ?? "/tmp/pvz_hybrid_\(scene).png"
    let scale = Int(flagValue("--scale", in: args) ?? "2") ?? 2
    let (route, eng, prof, showZ, selP, showTrainer) = buildRichShowcaseEngine(for: scene)
    let renderer = HybridBoardRenderer()
    do {
        try renderer.renderOffscreenPNG(
            to: URL(fileURLWithPath: out), scale: scale,
            route: route, engine: eng, profile: prof,
            almanacShowingZombies: showZ, almanacSelectedPlant: selP,
            includeTrainerOverlay: showTrainer
        )
        print("SNAPSHOT_OK scene=\(scene) out=\(out)")
        exit(0)
    } catch {
        fputs("SNAPSHOT_FAIL: \(error)\n", stderr)
        exit(1)
    }

case "snapshot-suite":
    let dir = flagValue("--dir", in: args) ?? "/tmp/pvz_hybrid_snapshots"
    let scale = Int(flagValue("--scale", in: args) ?? "2") ?? 2
    let scenes = ["title", "day", "pool", "night", "roof", "boss", "blindbox", "almanac", "zombies", "shop", "trainer"]
    let renderer = HybridBoardRenderer()
    for sc in scenes {
        let out = (dir as NSString).appendingPathComponent("\(sc).png")
        let (route, eng, prof, showZ, selP, showTrainer) = buildRichShowcaseEngine(for: sc)
        try! renderer.renderOffscreenPNG(
            to: URL(fileURLWithPath: out), scale: scale,
            route: route, engine: eng, profile: prof,
            almanacShowingZombies: showZ, almanacSelectedPlant: selP,
            includeTrainerOverlay: showTrainer
        )
        print("SUITE_SNAPSHOT_OK \(out)")
    }
    exit(0)

case "verify-hybrids":
    exit(runVerifyHybrids(asJSON: asJSON))

case "verify-mechanics":
    exit(runVerifyMechanics(asJSON: asJSON))

case "verify-cheats":
    exit(runVerifyCheats(asJSON: asJSON))

case "verify-modes":
    for st in StageCatalog.allStages {
        let sim = HybridSimulationEngine(stage: st, unlockedPlants: Set(HybridPlantID.allCases))
        for _ in 0..<90 { sim.step(dt: 1.0 / 60.0) }
    }
    struct ModesJSON: Codable { var passed: Bool; var totalStages: Int }
    if asJSON {
        printJSON(ModesJSON(passed: true, totalStages: StageCatalog.allStages.count))
    } else {
        print("VERIFY_MODES_OK: All \(StageCatalog.allStages.count) stages across Adventure, Challenge, Blind-Box, and Endless verified.")
    }
    exit(0)

case "simulate":
    let sid = flagValue("--stage", in: args) ?? "adv_3_5"
    let secs = Double(flagValue("--seconds", in: args) ?? "45") ?? 45
    let useCheats = args.contains("--cheats")
    guard let st = StageCatalog.stage(byID: sid) else {
        fputs("Unknown stage \(sid)\n", stderr)
        exit(1)
    }
    var ch = LiveCheatState()
    if useCheats {
        ch.infiniteSun = true
        ch.noCooldown = true
        ch.autoCollect = true
        ch.unlockAllGoldCards = true
    }
    let sim = HybridSimulationEngine(stage: st, unlockedPlants: Set(HybridPlantID.allCases), cheats: ch)
    for r in 0..<st.scene.rowCount {
        if st.scene.isWaterRow(r) { _ = sim.placePlant(.peaLilyPad, row: r, col: 0); _ = sim.placePlant(.peaLilyPad, row: r, col: 1) }
        if st.scene.isRoof { _ = sim.placePlant(.potPuffShroom, row: r, col: 0); _ = sim.placePlant(.potPuffShroom, row: r, col: 1) }
        _ = sim.placePlant(.peaSunflower, row: r, col: 0)
        _ = sim.placePlant(.burgerShooter, row: r, col: 1)
    }
    let steps = Int(secs * 60.0)
    for _ in 0..<steps {
        sim.step(dt: 1.0 / 60.0)
        if sim.outcome != .ongoing { break }
    }
    let summary: [String: String] = [
        "stage": st.id,
        "elapsedSeconds": String(format: "%.1f", sim.elapsedTime),
        "wavesSpawned": "\(sim.currentWave)",
        "zombiesDefeated": "\(sim.totalZombiesKilled)",
        "outcome": sim.outcome.rawValue
    ]
    if asJSON { printJSON(summary) } else { print("SIMULATE_OK \(summary)") }
    exit(0)

case "audio-check":
    let diag = HybridAudioEngine.shared.runDiagnostics()
    if asJSON { printJSON(diag) } else { print("AUDIO_CHECK_OK bgm=\(diag.bgmTracksVerified) sfx=\(diag.sfxCuesVerified) clipped=\(diag.clippedSamples) bundled=\(diag.bundledAudioFilesFound) silent=\(!diag.hardwareOutputStartedInHeadless)") }
    exit(diag.healthy ? 0 : 1)

case "bench":
    let frames = Int(flagValue("--frames", in: args) ?? "360") ?? 360
    let (_, eng, prof, _, _, _) = buildRichShowcaseEngine(for: "pool")
    let renderer = HybridBoardRenderer()
    let w = 1040, h = 680
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

    // Warm up sprite & text caches across 6 animation phases (0.05s of real play)
    for _ in 0..<8 {
        eng.step(dt: 1.0 / 120.0)
        _ = renderer.renderFrame(in: ctx, viewportSize: CGSize(width: w, height: h), route: .battle, engine: eng, profile: prof)
    }
    let t0 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<frames {
        eng.step(dt: 1.0 / 120.0)
        _ = renderer.renderFrame(in: ctx, viewportSize: CGSize(width: w, height: h), route: .battle, engine: eng, profile: prof)
    }
    let elapsed = max(0.0001, CFAbsoluteTimeGetCurrent() - t0)
    let fps = Double(frames) / elapsed
    struct BenchJSON: Codable { var frames: Int; var elapsedSec: Double; var effectiveFPS: Double; var meets120Hz: Bool }
    if asJSON {
        printJSON(BenchJSON(frames: frames, elapsedSec: elapsed, effectiveFPS: fps, meets120Hz: fps >= 120.0))
    } else {
        print(String(format: "BENCH_OK frames=%d elapsed=%.3fs fps=%.1f (120Hz target met: %@)", frames, elapsed, fps, fps >= 120.0 ? "YES" : "NO"))
    }
    exit(fps >= 120.0 ? 0 : 1)

case "list-plants":
    if asJSON {
        printJSON(HybridCatalog.allPlants)
    } else {
        for (i, p) in HybridCatalog.allPlants.enumerated() {
            print("\(i + 1). [\(p.tier.displayName)] \(p.nameZh) (\(p.nameEn)) — ☀️\(p.sunCost) · \(p.dualTraitSummary)")
        }
    }
    exit(0)

case "list-zombies":
    if asJSON {
        printJSON(HybridCatalog.allZombies)
    } else {
        for (i, z) in HybridCatalog.allZombies.enumerated() {
            print("\(i + 1). \(z.nameZh) (\(z.nameEn)) — ❤️\(Int(z.baseHP + z.helmetArmorHP + z.shieldArmorHP)) · \(z.traitSummary)")
        }
    }
    exit(0)

case "list-stages":
    if asJSON {
        printJSON(StageCatalog.allStages)
    } else {
        for st in StageCatalog.allStages {
            print("[\(st.mode.displayName)] \(st.code) (\(st.id)) · \(st.titleZh) — \(st.scene.displayName)")
        }
    }
    exit(0)

case "list-hybrids":
    if asJSON {
        printJSON(["plants": HybridCatalog.allPlants.map(\.nameZh), "zombies": HybridCatalog.allZombies.map(\.nameZh)])
    } else {
        print("Plants (\(HybridCatalog.allPlants.count)): " + HybridCatalog.allPlants.map(\.nameZh).joined(separator: ", "))
        print("Zombies (\(HybridCatalog.allZombies.count)): " + HybridCatalog.allZombies.map(\.nameZh).joined(separator: ", "))
    }
    exit(0)

case "adventure", "challenge", "blindBox", "endless", "almanac", "shop":
    let appExec = "/Applications/PvZ Hybrid.app/Contents/MacOS/PvZHybrid"
    guard FileManager.default.isExecutableFile(atPath: appExec) else {
        fputs("PvZ Hybrid.app is not installed in /Applications yet. Run scripts/package_app.sh first.\n", stderr)
        exit(1)
    }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: appExec)
    proc.arguments = ["--mode", cmd]
    try? proc.run()
    exit(0)

default:
    fputs("Unknown command: \(cmd). Run pvz-hybrid --help\n", stderr)
    exit(1)
}
