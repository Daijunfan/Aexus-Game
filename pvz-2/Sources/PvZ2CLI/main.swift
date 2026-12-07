import AppKit
import Foundation
import PvZ2Audio
import PvZ2Core
import PvZ2Renderer
import PvZ2Storage

// Enforce headless prohibited activation policy so CLI NEVER pops up a Dock icon or window!
NSApplication.shared.setActivationPolicy(.prohibited)

struct CLIArgs {
    let subcommand: String
    let flags: Set<String>
    let options: [String: String]

    init(_ raw: [String]) {
        let tail = Array(raw.dropFirst())
        self.subcommand = tail.first(where: { !$0.hasPrefix("-") }) ?? "help"
        var fl: Set<String> = []
        var opts: [String: String] = [:]
        var i = 0
        while i < tail.count {
            let tok = tail[i]
            if tok.hasPrefix("--") {
                let key = String(tok.dropFirst(2))
                if i + 1 < tail.count && !tail[i + 1].hasPrefix("--") {
                    opts[key] = tail[i + 1]
                    i += 2
                    continue
                } else {
                    fl.insert(key)
                }
            }
            i += 1
        }
        self.flags = fl
        self.options = opts
    }
}

func printJSON<T: Encodable>(_ value: T) {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? enc.encode(value), let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

func makeShowcaseEngine(scene: String) -> (engine: GameEngine, trainerOverlay: Bool) {
    let engine = GameEngine(seed: 0x2026_1206_5056_5A32)
    engine.trainer.unlockAllWorlds = true
    engine.applyImmediateTrainerSync()

    switch scene {
    case "world-map":
        engine.openWorldMap(era: .farFuture)
        engine.profile.clearedStageIDs = ["ancient_egypt-1", "ancient_egypt-2", "ancient_egypt-6", "pirate_seas-1", "wild_west-1", "kongfu_world-1"]
        return (engine, false)

    case "almanac":
        engine.openWorldMap(era: .ancientEgypt)
        engine.showingAlmanacLab = true
        engine.inspectedPlant = .laserBean
        engine.profile.plantTiers[.laserBean] = 5
        engine.profile.plantTiers[.snapdragon] = 4
        engine.profile.plantTiers[.winterMelon] = 5
        engine.profile.plantTiers[.coconutCannon] = 3
        return (engine, false)

    case "seed-select":
        engine.prepareStage(WorldCampaign.stage(era: .kongfuWorld, number: 6), autoStartBattle: false)
        return (engine, false)

    case "egypt":
        engine.warpToStage(era: .ancientEgypt, stageNumber: 3, startImmediately: true)
        engine.sun = 450
        populateBattleScene(engine, steps: 520)
        return (engine, false)

    case "pirate":
        engine.warpToStage(era: .pirateSeas, stageNumber: 4, startImmediately: true)
        engine.sun = 650
        populateBattleScene(engine, steps: 560)
        return (engine, false)

    case "wild-west":
        engine.warpToStage(era: .wildWest, stageNumber: 4, startImmediately: true)
        engine.sun = 750
        populateBattleScene(engine, steps: 560)
        if let firstCart = engine.minecarts.first {
            _ = engine.slideMinecart(id: firstCart.id, toRow: 1)
        }
        return (engine, false)

    case "kongfu":
        engine.warpToStage(era: .kongfuWorld, stageNumber: 4, startImmediately: true)
        engine.sun = 750
        populateBattleScene(engine, steps: 600)
        return (engine, false)

    case "far-future":
        engine.warpToStage(era: .farFuture, stageNumber: 5, startImmediately: true)
        engine.sun = 950
        engine.plantFoodCount = 4
        populateBattleScene(engine, steps: 480)
        // Trigger synchronized 5-row Alpha Green Power Tile Laser Cascade right before snapshot!
        if let tiled = engine.plants.first(where: { engine.powerTiles[GridCoord(col: $0.col, row: $0.row)] == .alphaGreen }) {
            _ = engine.feedPlantFoodAt(col: tiled.col, row: tiled.row)
        }
        engine.stepTicks(10)
        return (engine, false)

    case "dark-ages":
        engine.warpToStage(era: .darkAges, stageNumber: 4, startImmediately: true)
        engine.sun = 600
        populateBattleScene(engine, steps: 560)
        return (engine, false)

    case "boss":
        engine.warpToStage(era: .darkAges, stageNumber: 6, startImmediately: true)
        engine.sun = 900
        engine.trainer.allPlantsMaxTier = true
        populateBattleScene(engine, steps: 520)
        if let p = engine.plants.first {
            _ = engine.feedPlantFoodAt(col: p.col, row: p.row)
        }
        engine.stepTicks(8)
        return (engine, false)

    case "plant-food-cuke":
        engine.warpToStage(era: .ancientEgypt, stageNumber: 6, startImmediately: true)
        engine.trainer.infiniteCoins = true
        engine.sun = 900
        populateBattleScene(engine, steps: 460)
        _ = engine.activateTacticalPowerUp(.tacticalCuke)
        engine.stepTicks(12)
        return (engine, false)

    case "trainer":
        engine.warpToStage(era: .wildWest, stageNumber: 6, startImmediately: true)
        engine.trainer.infiniteSun = true
        engine.trainer.infiniteCoins = true
        engine.trainer.infinitePlantFood = true
        engine.trainer.noSeedCooldown = true
        engine.trainer.allPlantsMaxTier = true
        engine.trainer.speedMultiplier = 2
        populateBattleScene(engine, steps: 420)
        return (engine, true)

    default:
        engine.openWorldMap(era: .ancientEgypt)
        return (engine, false)
    }
}

func populateBattleScene(_ engine: GameEngine, steps: Int) {
    for i in 0..<steps {
        if i % 24 == 0 {
            AutoPlayBot.act(on: engine)
        }
        engine.stepTicks(1)
    }
}

func runCampaignVerification() -> [String: Any] {
    // 1. Structural count checks
    let stageCount = WorldCampaign.allStages.count
    let plantCount = PlantCatalog.all.count
    let zombieCount = ZombieCatalog.all.count
    let bossStages = WorldCampaign.allStages.filter(\.isBossStage).count

    // 2. Wild West Minecart Drag & Dodge verification
    let ww = GameEngine()
    ww.trainer.unlockAllWorlds = true
    ww.trainer.infiniteSun = true
    ww.trainer.noSeedCooldown = true
    ww.warpToStage(era: .wildWest, stageNumber: 1, startImmediately: true)
    let cart0 = ww.minecarts[0]
    _ = ww.plantSeed(slotIndex: 1, col: cart0.col, row: cart0.snappedRow)
    _ = ww.slideMinecart(id: cart0.id, toRow: 4)
    let movedPlantRow = ww.plants.first(where: { $0.minecartID == cart0.id })?.row ?? -1

    // 3. Far Future Power Tile Cascade verification
    let ff = GameEngine()
    ff.trainer.unlockAllWorlds = true
    ff.trainer.infiniteSun = true
    ff.trainer.infinitePlantFood = true
    ff.trainer.noSeedCooldown = true
    ff.warpToStage(era: .farFuture, stageNumber: 5, startImmediately: true)
    let laserIdx = ff.seedSlots.firstIndex(where: { $0.plant == .laserBean }) ?? 1
    for r in 0..<5 {
        _ = ff.plantSeed(slotIndex: laserIdx, col: 1, row: r)
    }
    _ = ff.spawnZombie(.roboCone, row: 0)
    _ = ff.spawnZombie(.shieldZombie, row: 2)
    _ = ff.spawnZombie(.mechaFootball, row: 4)
    _ = ff.feedPlantFoodAt(col: 1, row: 2)
    let cascades = ff.metrics.powerTileCascadesTriggered

    // 4. Kongfu Taiji Tile auto-Plant-Food + Resistant Radish Qigong Block verification
    let kf = GameEngine()
    kf.trainer.unlockAllWorlds = true
    kf.trainer.infiniteSun = true
    kf.trainer.noSeedCooldown = true
    kf.warpToStage(era: .kongfuWorld, stageNumber: 1, startImmediately: true)
    let radishSlot = kf.seedSlots.firstIndex(where: { $0.plant == .resistantRadish }) ?? 0
    let taiji = kf.taijiTiles[0].coord
    _ = kf.plantSeed(slotIndex: radishSlot, col: taiji.col, row: taiji.row)
    _ = kf.spawnZombie(.qigongZombie, row: taiji.row)
    kf.stepTicks(120 * 14)
    let taijiProduced = kf.metrics.taijiPlantFoodsProduced
    let qigongBlocked = kf.metrics.qigongPullsBlocked

    // 5. Pirate Seas Spring Bean Water Drown verification
    let ps = GameEngine()
    ps.trainer.unlockAllWorlds = true
    ps.trainer.infiniteSun = true
    ps.trainer.infinitePlantFood = true
    ps.trainer.noSeedCooldown = true
    ps.warpToStage(era: .pirateSeas, stageNumber: 1, startImmediately: true)
    let springSlot = ps.seedSlots.firstIndex(where: { $0.plant == .springBean }) ?? 0
    _ = ps.plantSeed(slotIndex: springSlot, col: 4, row: 0) // row 0 is open sea on cols 5..8!
    let zid = ps.spawnZombie(.pirateBasic, row: 0)
    if let zIdx = ps.zombies.firstIndex(where: { $0.id == zid }) {
        ps.zombies[zIdx].row = 0
        ps.zombies[zIdx].pos = Vec2(PvZ2Constants.gridOriginX + 4.4 * PvZ2Constants.cellWidth, GridCoord(col: 4, row: 0).center.y)
    }
    _ = ps.feedPlantFoodAt(col: 4, row: 0)
    let drowned = ps.metrics.drownedInPirateSea

    // 6. Dark Ages Jester Reflection + Wizard Sheep Curse & Restore verification
    let da = GameEngine()
    da.trainer.unlockAllWorlds = true
    da.trainer.infiniteSun = true
    da.trainer.noSeedCooldown = true
    da.warpToStage(era: .darkAges, stageNumber: 3, startImmediately: true)
    // Plant a decoy Sunflower at (0,0) for Wizard's sheep spell, and Peashooter at (1,1) facing Jester at col 3!
    da.seedSlots[0] = SeedSlotRuntime(plant: .sunflower, cooldownRemaining: 0, cooldownTotal: 1)
    da.seedSlots[1] = SeedSlotRuntime(plant: .peashooter, cooldownRemaining: 0, cooldownTotal: 1)
    _ = da.plantSeed(slotIndex: 0, col: 0, row: 0)
    _ = da.plantSeed(slotIndex: 1, col: 1, row: 1)
    let jid = da.spawnZombie(.jesterZombie, row: 1)
    if let jIdx = da.zombies.firstIndex(where: { $0.id == jid }) {
        da.zombies[jIdx].pos.x = PvZ2Constants.gridOriginX + 3.2 * PvZ2Constants.cellWidth
    }
    let wid = da.spawnZombie(.wizardZombie, row: 0)
    if let wIdx = da.zombies.firstIndex(where: { $0.id == wid }) {
        da.zombies[wIdx].specialTimer = 0.2
    }
    da.stepTicks(260)
    let reflected = da.metrics.jesterProjectilesReflected
    let sheepApplied = da.metrics.sheepCursesApplied
    // Now kill Wizard with Tactical Cuke and verify Sheep restores!
    da.trainer.infiniteCoins = true
    _ = da.activateTacticalPowerUp(.tacticalCuke)
    let sheepRestored = da.metrics.sheepCursesRestored

    let allPass = (
        stageCount == 36 &&
        bossStages == 6 &&
        plantCount == 42 &&
        movedPlantRow == 4 &&
        cascades >= 1 &&
        taijiProduced >= 1 &&
        qigongBlocked >= 1 &&
        drowned >= 1 &&
        reflected >= 1 &&
        sheepApplied >= 1 &&
        sheepRestored >= 1
    )

    return [
        "passed": allPass,
        "eras": EraID.allCases.count,
        "stages": stageCount,
        "bossStages": bossStages,
        "plants": plantCount,
        "zombies": zombieCount,
        "minecartMovedPlantRow": movedPlantRow,
        "powerTileCascades": cascades,
        "taijiPlantFoodsProduced": taijiProduced,
        "qigongBlocked": qigongBlocked,
        "pirateSeaDrowned": drowned,
        "jesterReflected": reflected,
        "wizardSheepApplied": sheepApplied,
        "wizardSheepRestored": sheepRestored
    ]
}

let cli = CLIArgs(CommandLine.arguments)
let wantJSON = cli.flags.contains("json")

switch cli.subcommand {
case "list-worlds":
    let items = WorldCampaign.allStages.map { st in
        [
            "id": st.id,
            "era": st.era.chineseTitle,
            "stage": "\(st.stageNumber)",
            "title": st.title,
            "boss": st.bossID?.rawValue ?? "none"
        ]
    }
    if wantJSON {
        printJSON(items)
    } else {
        for st in WorldCampaign.allStages {
            print("\(st.id.padding(toLength: 18, withPad: " ", startingAt: 0)) | \(st.era.chineseTitle) 第\(st.stageNumber)关 | \(st.title)")
        }
    }

case "list-plants":
    let items = PlantCatalog.all.map { p in
        [
            "id": p.id.rawValue,
            "name": p.chineseName,
            "era": p.unlockEra.chineseTitle,
            "sunCost": "\(p.sunCost)",
            "plantFood": p.plantFoodSummary,
            "tier5": p.tier5UltimateTrait
        ]
    }
    if wantJSON {
        printJSON(items)
    } else {
        print("Total PvZ 2 Plants: \(PlantCatalog.all.count)")
        for p in PlantCatalog.all {
            print("- \(p.chineseName) (\(p.englishName), \(p.sunCost)阳): 大招=\(p.plantFoodSummary) | 5阶=\(p.tier5UltimateTrait)")
        }
    }

case "verify-campaign":
    let report = runCampaignVerification()
    let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
    print(String(data: data, encoding: .utf8)!)
    if (report["passed"] as? Bool) != true { exit(1) }

case "verify-trainer":
    let engine = GameEngine()
    engine.warpToStage(era: .ancientEgypt, stageNumber: 2, startImmediately: true)
    _ = engine.plantSeed(slotIndex: 0, col: 0, row: 2)
    let plantedID = engine.plants[0].id
    let savedTick = { engine.stepTicks(60); return engine.tickCount }()

    // Hot-toggle all cheats mid-battle WITHOUT restarting!
    engine.trainer.infiniteSun = true
    engine.trainer.infiniteCoins = true
    engine.trainer.infiniteGems = true
    engine.trainer.infinitePlantFood = true
    engine.trainer.noSeedCooldown = true
    engine.trainer.unlockAllWorlds = true
    engine.trainer.allPlantsMaxTier = true
    engine.trainer.invinciblePlants = true
    engine.trainer.oneHitKill = true
    engine.trainer.speedMultiplier = 3

    let samePlantStillAlive = engine.plants.contains(where: { $0.id == plantedID })
    let upgradedHP = engine.plants.first(where: { $0.id == plantedID })?.maxHP ?? 0
    engine.stepFrame()
    let deltaTicks = engine.tickCount - savedTick // Must advance 3 ticks on 3x speed!

    // Hot-disable all cheats without restarting!
    engine.trainer.disableAll()
    let stillInSameBattle = (engine.screen == .battle && engine.plants.contains(where: { $0.id == plantedID }))

    let ok = samePlantStillAlive && upgradedHP > 350 && deltaTicks == 3 && stillInSameBattle
    let out: [String: Any] = [
        "passed": ok,
        "zeroRestartPreservedEntity": samePlantStillAlive,
        "liveTier5MaxHP": upgradedHP,
        "speed3xTicksPerFrame": deltaTicks,
        "hotDisablePreservedBattle": stillInSameBattle
    ]
    let data = try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
    print(String(data: data, encoding: .utf8)!)
    if !ok { exit(1) }

case "simulate":
    let useCheats = cli.flags.contains("cheats")
    let allEras = cli.flags.contains("all-eras")
    let all36 = cli.flags.contains("all-36")
    var stagesToRun: [StageDefinition] = []
    if all36 {
        stagesToRun = WorldCampaign.allStages
    } else if allEras {
        // Simulate Day 1 + Day 6 Boss of every single Era (12 stages covering all 6 Eras & all 6 Bosses!)
        for era in EraID.allCases {
            stagesToRun.append(WorldCampaign.stage(era: era, number: 1))
            stagesToRun.append(WorldCampaign.stage(era: era, number: 6))
        }
    } else {
        let eraStr = cli.options["era"] ?? "ancient_egypt"
        let era = EraID(rawValue: eraStr) ?? .ancientEgypt
        let num = Int(cli.options["stage"] ?? "1") ?? 1
        stagesToRun = [WorldCampaign.stage(era: era, number: num)]
    }

    var results: [[String: Any]] = []
    for st in stagesToRun {
        var prof = PlayerProfileState()
        // Unlock plants belonging up to this Era as a legitimate single-player campaign progression!
        for pSpec in PlantCatalog.all where pSpec.unlockEra.index <= st.era.index {
            prof.unlockedPlants.insert(pSpec.id)
            prof.plantTiers[pSpec.id] = min(3, 1 + st.era.index / 2)
        }
        let g = GameEngine(profile: prof)
        if useCheats {
            g.trainer.infiniteSun = true
            g.trainer.infinitePlantFood = true
            g.trainer.noSeedCooldown = true
            g.trainer.allPlantsMaxTier = true
            g.trainer.oneHitKill = true
        }
        g.prepareStage(st, autoStartBattle: true)
        var ticks = 0
        while g.screen == .battle && ticks < 120 * 240 {
            if ticks % 18 == 0 {
                AutoPlayBot.act(on: g)
            }
            g.stepTicks(1)
            ticks += 1
        }
        results.append([
            "stage": st.id,
            "outcome": g.screen.rawValue,
            "seconds": Double(ticks) / 120.0,
            "zombiesDefeated": g.metrics.zombiesDefeated,
            "plantFoodUsed": g.metrics.plantFoodUsed
        ])
    }
    let allWon = results.allSatisfy { ($0["outcome"] as? String) == "victory" }
    let payload: [String: Any] = ["allVictory": allWon, "runs": results]
    let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    print(String(data: data, encoding: .utf8)!)
    if !allWon { exit(1) }

case "snapshot":
    let scene = cli.options["scene"] ?? "world-map"
    let outPath = cli.options["out"] ?? "/tmp/pvz2_snapshot.png"
    let scale = Int(cli.options["scale"] ?? "2") ?? 2

    if scene == "all" {
        let dir = URL(fileURLWithPath: outPath, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let scenes = [
            "world-map", "almanac", "seed-select",
            "egypt", "pirate", "wild-west", "kongfu", "far-future", "dark-ages",
            "boss", "plant-food-cuke", "trainer"
        ]
        for sc in scenes {
            let (eng, overlay) = makeShowcaseEngine(scene: sc)
            let fileURL = dir.appendingPathComponent("\(sc).png")
            let dims = try IconAndSnapshotRenderer.saveSnapshotPNG(engine: eng, to: fileURL, scale: scale, showTrainerCardPreview: overlay)
            print("Saved \(fileURL.path) (\(dims.width)x\(dims.height))")
        }
    } else {
        let (eng, overlay) = makeShowcaseEngine(scene: scene)
        let dims = try IconAndSnapshotRenderer.saveSnapshotPNG(engine: eng, to: URL(fileURLWithPath: outPath), scale: scale, showTrainerCardPreview: overlay)
        if wantJSON {
            printJSON(["path": outPath, "scene": scene, "width": "(dims.width)", "height": "(dims.height)"])
        } else {
            print("Saved \(outPath) (\(dims.width)x\(dims.height))")
        }
    }

case "render-icon":
    let outPath = cli.options["out"] ?? "/tmp/pvz2_icon.png"
    let size = Int(cli.options["size"] ?? "1024") ?? 1024
    try IconAndSnapshotRenderer.renderAppIconPNG(size: size, to: URL(fileURLWithPath: outPath))
    if wantJSON {
        printJSON(["path": outPath, "size": "(size)"])
    } else {
        print("Rendered \(size)x\(size) AppIcon -> \(outPath)")
    }

case "audio-check":
    let synth = EraAudioSynthesizer(headlessSilentMode: true)
    let report = synth.renderOfflineDiagnostics()
    printJSON(report)
    if report.themesVerified < 8 || report.clippedSamples > 0 { exit(1) }

case "bench":
    let simFrames = Int(cli.options["frames"] ?? "2400") ?? 2400
    let renderFrames = Int(cli.options["render-frames"] ?? "60") ?? 60

    let (eng, _) = makeShowcaseEngine(scene: "far-future")
    let t0 = CFAbsoluteTimeGetCurrent()
    for i in 0..<simFrames {
        if i % 30 == 0 { AutoPlayBot.act(on: eng) }
        eng.stepTicks(1)
    }
    let simSec = max(0.0001, CFAbsoluteTimeGetCurrent() - t0)
    let simHz = Double(simFrames) / simSec

    let w = 2880, h = 1800
    let rowBytes = ((w * 4) + 63) & ~63
    let bmp = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: rowBytes, space: ArtPalette.srgb, bitmapInfo: bmp)!
    // Warm 1 frame to populate static stage backdrop & glyph stamps just like live gameplay
    WorldAndBattleRenderer.render(ctx: ctx, engine: eng, pixelWidth: w, pixelHeight: h)
    let t1 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<renderFrames {
        WorldAndBattleRenderer.render(ctx: ctx, engine: eng, pixelWidth: w, pixelHeight: h)
    }
    let renSec = max(0.0001, CFAbsoluteTimeGetCurrent() - t1)
    let renFPS = Double(renderFrames) / renSec

    // Also measure peak stress scene: Far Future 5-row Power Tile Laser Cascade + Zombot Tomorrow-tron Boss!
    let (peakEng, _) = makeShowcaseEngine(scene: "far-future")
    if let bossID = WorldCampaign.stage(era: .farFuture, number: 6).bossID {
        _ = peakEng.spawnZombie(bossID, row: 2)
    }
    WorldAndBattleRenderer.render(ctx: ctx, engine: peakEng, pixelWidth: w, pixelHeight: h)
    let t2 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<renderFrames {
        WorldAndBattleRenderer.render(ctx: ctx, engine: peakEng, pixelWidth: w, pixelHeight: h)
    }
    let peakSec = max(0.0001, CFAbsoluteTimeGetCurrent() - t2)
    let peakFPS = Double(renderFrames) / peakSec

    let benchOut: [String: Any] = [
        "simulationFrames": simFrames,
        "simulationHz": round(simHz * 10) / 10,
        "retina2xRenderFrames": renderFrames,
        "retina2xRenderFPS": round(renFPS * 10) / 10,
        "peakCascadeBossRetina2xFPS": round(peakFPS * 10) / 10,
        "meets120HzSimBudget": simHz >= 1200.0
    ]
    let data = try JSONSerialization.data(withJSONObject: benchOut, options: [.prettyPrinted, .sortedKeys])
    print(String(data: data, encoding: .utf8)!)

case "status":
    let db = ProfileDatabase()
    let prof = db.loadProfile()
    let clears = db.listStageClears()
    let out: [String: Any] = [
        "dbPath": db.dbPath,
        "coins": prof.coins,
        "gems": prof.gems,
        "unlockedEras": prof.unlockedEras.count,
        "unlockedPlants": prof.unlockedPlants.count,
        "clearedStages": clears.count
    ]
    let data = try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
    print(String(data: data, encoding: .utf8)!)

default:
    print("""
    pvz2 — Plants vs. Zombies 2: It's About Time (macOS Native HD CLI)
    Commands:
      pvz2 list-worlds [--json]
      pvz2 list-plants [--json]
      pvz2 verify-campaign [--json]
      pvz2 verify-trainer [--json]
      pvz2 simulate [--era <id> --stage <1..6> | --all-eras] [--cheats] [--json]
      pvz2 snapshot --scene <world-map|almanac|seed-select|egypt|pirate|wild-west|kongfu|far-future|dark-ages|boss|plant-food-cuke|trainer|all> --out <path> [--scale 2]
      pvz2 render-icon --out <path.png> [--size 1024]
      pvz2 audio-check [--json]
      pvz2 bench [--frames 2400] [--render-frames 60] [--json]
      pvz2 status [--json]
    """)
}
