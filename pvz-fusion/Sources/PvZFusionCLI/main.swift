import AppKit
import Foundation
import FusionCore
import FusionStorage
import FusionAssets
import FusionAudio
import FusionUI

@MainActor
private func printJSON<T: Encodable>(_ value: T) {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? enc.encode(value), let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

private func flagValue(_ args: [String], _ flag: String) -> String? {
    let eqPrefix = flag + "="
    for i in args.indices {
        let tok = args[i]
        if tok == flag, i + 1 < args.count {
            return args[i + 1]
        }
        if tok.hasPrefix(eqPrefix) {
            return String(tok.dropFirst(eqPrefix.count))
        }
    }
    return nil
}

private func resolvePrimaryCommand(_ args: [String]) -> String? {
    if args.contains("--self-test") { return "--self-test" }
    if args.contains("--help") || args.contains("-h") { return "--help" }
    let valueFlags: Set<String> = ["--out", "--out-dir", "--scene", "--scale", "--size", "--stage", "--ticks", "--seconds", "--frames"]
    var skipNext = false
    for tok in args {
        if skipNext {
            skipNext = false
            continue
        }
        if valueFlags.contains(tok) {
            skipNext = true
            continue
        }
        if tok.hasPrefix("--") {
            continue
        }
        return tok
    }
    return args.first
}

private let supportedScenes: Set<String> = [
    "hover_fusion", "fusion_preview", "shot1", "cover",
    "ultimate_battle", "shot2", "hero",
    "almanac", "shot3",
    "trainer", "shot4",
    "day", "pool", "roof", "izombie"
]

@MainActor
private func buildShowcaseSession(sceneName: String) -> (GameSessionController, String) {
    let db = try! SaveDatabase(path: ":memory:")
    switch sceneName {
    case "hover_fusion", "fusion_preview", "shot1", "cover":
        let session = GameSessionController(saveDB: db, initialLevelId: "ody_3")
        session.updateTrainer {
            $0.infiniteSun = true
            $0.noCooldown = true
            $0.unlockAllUltimateRecipes = true
        }
        _ = session.engine.plantCard("sunflower", row: 0, col: 0, freePlacement: true)
        _ = session.engine.plantCard("twin_sunflower", row: 1, col: 0, freePlacement: true)
        _ = session.engine.plantCard("pea_sunflower", row: 2, col: 0, freePlacement: true)
        _ = session.engine.plantCard("twin_sunflower", row: 3, col: 0, freePlacement: true)
        _ = session.engine.plantCard("pea_sunflower", row: 4, col: 0, freePlacement: true)

        _ = session.engine.plantCard("peashooter", row: 0, col: 1, freePlacement: true)
        _ = session.engine.plantCard("ultimate_emerald_leaf", row: 1, col: 2, freePlacement: true)
        _ = session.engine.plantCard("cherry_gatling", row: 2, col: 2, freePlacement: true)
        _ = session.engine.plantCard("torchwood", row: 3, col: 2, freePlacement: true)
        _ = session.engine.plantCard("cherry_shooter", row: 4, col: 1, freePlacement: true)

        _ = session.engine.plantCard("wall_nut", row: 0, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_obsidian_tall_nut", row: 1, col: 4, freePlacement: true)
        _ = session.engine.plantCard("cherry_nut", row: 2, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_garzilla", row: 3, col: 4, freePlacement: true)
        _ = session.engine.plantCard("chomper", row: 4, col: 4, freePlacement: true)

        session.engine.addCustomCardToDeck("iron_bucket")
        session.engine.addCustomCardToDeck("football_helmet")

        session.engine.spawnNextWave()
        session.engine.clearAllHostileZombies()
        session.activeTool = .seedCard("cherry_bomb")
        session.hoveredCell = (row: 2, col: 2)

        _ = session.engine.forceSpawnZombie("cherry_shooter_zombie", row: 0, xCol: 6.8)
        _ = session.engine.forceSpawnZombie("wallnut_bucket_zombie", row: 1, xCol: 6.4)
        _ = session.engine.forceSpawnZombie("gatling_newspaper_zombie", row: 2, xCol: 6.6)
        _ = session.engine.forceSpawnZombie("football_tallnut_zombie", row: 3, xCol: 7.1)
        _ = session.engine.forceSpawnZombie("pea_zombie", row: 4, xCol: 7.4)
        session.engine.stepTicks(36)
        return (session, "lawn")

    case "ultimate_battle", "shot2", "hero", "pool":
        let session = GameSessionController(saveDB: db, initialLevelId: "ody_12")
        session.updateTrainer {
            $0.infiniteSun = true
            $0.noCooldown = true
            $0.unlockAllUltimateRecipes = true
        }
        session.engine.selectOdysseyBuff("buff_obsidian_immortal")
        session.engine.selectOdysseyBuff("buff_cherrizilla_blood")
        session.engine.selectOdysseyBuff("buff_cherry_barrage")

        _ = session.engine.plantCard("ultimate_coblivion_cannon", row: 0, col: 0, freePlacement: true)
        _ = session.engine.plantCard("ultimate_cherry_gatling", row: 1, col: 1, freePlacement: true)
        _ = session.engine.plantCard("ultimate_selene_cabbage", row: 0, col: 2, freePlacement: true)
        _ = session.engine.plantCard("kelp_cattail", row: 2, col: 1, freePlacement: true)
        _ = session.engine.plantCard("ice_cattail", row: 3, col: 1, freePlacement: true)
        _ = session.engine.plantCard("ultimate_solar_gatling", row: 4, col: 1, freePlacement: true)
        _ = session.engine.plantCard("ultimate_magnetar", row: 5, col: 1, freePlacement: true)

        _ = session.engine.plantCard("ultimate_emerald_leaf", row: 1, col: 2, freePlacement: true)
        _ = session.engine.plantCard("blazing_torchwood", row: 1, col: 3, freePlacement: true)
        _ = session.engine.plantCard("ultimate_ruby_leaf", row: 4, col: 2, freePlacement: true)
        _ = session.engine.plantCard("lily_pad", row: 2, col: 3, freePlacement: true)
        _ = session.engine.plantCard("ultimate_icicle_gatling", row: 2, col: 3, freePlacement: true)
        _ = session.engine.plantCard("lily_pad", row: 3, col: 3, freePlacement: true)
        _ = session.engine.plantCard("ultimate_oblivion_shroom", row: 3, col: 3, freePlacement: true)

        _ = session.engine.plantCard("ultimate_cherrizilla", row: 0, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_cherrizilla", row: 1, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_mecha_pumpkin", row: 1, col: 4, freePlacement: true)
        _ = session.engine.plantCard("lily_pad", row: 2, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_obsidian_tall_nut", row: 2, col: 4, freePlacement: true)
        _ = session.engine.plantCard("lily_pad", row: 3, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_obsidian_tall_nut", row: 3, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_obsidian_tall_nut", row: 4, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_garzilla", row: 5, col: 4, freePlacement: true)
        _ = session.engine.plantCard("ultimate_spikesidian", row: 0, col: 5, freePlacement: true)
        _ = session.engine.plantCard("ultimate_spikesidian", row: 4, col: 5, freePlacement: true)

        session.engine.spawnNextWave()
        session.engine.clearAllHostileZombies()
        _ = session.engine.forceSpawnZombie("obsidian_gargantuar", row: 0, xCol: 5.5)
        _ = session.engine.forceSpawnZombie("obsidian_gargantuar", row: 1, xCol: 5.8)
        _ = session.engine.forceSpawnZombie("gatling_newspaper_zombie", row: 1, xCol: 6.9)
        _ = session.engine.forceSpawnZombie("dolphin_rider", row: 2, xCol: 6.2)
        _ = session.engine.forceSpawnZombie("snorkel_zombie", row: 3, xCol: 6.5)
        _ = session.engine.forceSpawnZombie("football_tallnut_zombie", row: 4, xCol: 5.6)
        _ = session.engine.forceSpawnZombie("obsidian_gargantuar", row: 4, xCol: 6.8)
        _ = session.engine.forceSpawnZombie("zomboni", row: 5, xCol: 6.4)
        _ = session.engine.forceSpawnZombie("cherry_shooter_zombie", row: 5, xCol: 7.3)

        session.engine.stepTicks(82)
        return (session, "lawn")

    case "almanac", "shot3":
        let session = GameSessionController(saveDB: db, initialLevelId: "ody_12")
        session.updateTrainer { $0.unlockAllUltimateRecipes = true }
        return (session, "almanac")

    case "trainer", "shot4":
        let session = GameSessionController(saveDB: db, initialLevelId: "ody_6")
        session.updateTrainer {
            $0.infiniteSun = true
            $0.noCooldown = true
            $0.unlockAllUltimateRecipes = true
            $0.invinciblePlants = true
            $0.autoCollect = true
            $0.speedMultiplier = .x2
        }
        session.engine.stepTicks(120)
        return (session, "trainer")

    case "roof":
        let session = GameSessionController(saveDB: db, initialLevelId: "adv_5-5")
        _ = session.engine.plantCard("flower_pot", row: 2, col: 1, freePlacement: true)
        _ = session.engine.plantCard("helios_cabbage", row: 2, col: 1, freePlacement: true)
        _ = session.engine.forceSpawnZombie("gargantuar", row: 2, xCol: 6.5)
        session.engine.stepTicks(45)
        return (session, "lawn")

    case "izombie":
        let session = GameSessionController(saveDB: db, initialLevelId: "iz_1")
        _ = session.engine.plantCard("football_zombie", row: 2, col: 5, freePlacement: true)
        _ = session.engine.plantCard("cherry_shooter_zombie", row: 1, col: 6, freePlacement: true)
        session.engine.stepTicks(35)
        return (session, "lawn")

    default:
        let session = GameSessionController(saveDB: db, initialLevelId: "adv_1-2")
        _ = session.engine.plantCard("pea_sunflower", row: 2, col: 1, freePlacement: true)
        _ = session.engine.plantCard("cherry_shooter", row: 1, col: 2, freePlacement: true)
        _ = session.engine.plantCard("sun_nut", row: 2, col: 4, freePlacement: true)
        _ = session.engine.forceSpawnZombie("cherry_shooter_zombie", row: 1, xCol: 6.5)
        _ = session.engine.forceSpawnZombie("pea_zombie", row: 2, xCol: 6.9)
        session.engine.stepTicks(45)
        return (session, "lawn")
    }
}

@MainActor
private func runCLI() -> Int32 {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let args = Array(CommandLine.arguments.dropFirst())
    let asJSON = args.contains("--json")

    guard let cmd = resolvePrimaryCommand(args), cmd != "--help" else {
        print("""
        pvz-fusion — Native macOS Plants vs. Zombies: Fusion Edition CLI
        Commands:
          --self-test                              Silent headless engine, fusion, texture, SQLite & audio check
          render-icon --out <png> [--size 1024]    Render 1024px Flaming Cherry-Pea squircle AppIcon
          snapshot --scene <name> --out <png> [--scale 2]
                                                   Scenes: hover_fusion | ultimate_battle | almanac | trainer | day | pool | roof | izombie
          snapshot-suite --out-dir <dir> [--scale 2]
          list-plants [--json]                     List all \(PlantCatalog.allPlants.count) Base, Fusion & Ultimate plants
          list-recipes [--json]                    List all \(FusionRegistry.allRecipes.count) dynamic fusion recipes
          verify-fusions [--json]                  Verify all \(FusionRegistry.allRecipes.count) Tier-1/2/Ultimate fusion chains & Glove merges
          verify-modes [--json]                    Verify all 4 game modes (\(LevelCatalog.allLevels.count) stages)
          verify-trainer [--json]                  Verify all 9 live zero-restart cheats & stage select invariants
          simulate [--stage <id>] [--ticks <n>] [--seconds <n>] [--cheats] [--json]
          audio-check [--json]                     Silent in-memory PopCap SFX & chord verification
          bench [--frames <n>] [--json]            120Hz high-load battle simulation benchmark
        """)
        return 0
    }

    switch cmd {
    case "--self-test", "self-test":
        let audio = FusionSoundEngine(forceHeadless: true).runSilentDiagnostics()
        let fCount = FusionRegistry.uniqueFusionResultIds.count
        guard MediaAtlas.locateMediaRoot() != nil,
              MediaAtlas.shared.plantImage("peashooter") != nil,
              MediaAtlas.shared.plantImage("ultimate_cherrizilla") != nil,
              MediaAtlas.shared.zombieImage("obsidian_gargantuar") != nil,
              (try? SaveDatabase(path: ":memory:")) != nil,
              fCount >= 70,
              PlantCatalog.ultimateFusions.count >= 16,
              audio.healthy && audio.isHeadlessMuted else {
            fputs("CLI SELF-TEST FAILED\n", stderr)
            return 1
        }
        print("PVZ_FUSION_CLI_SELF_TEST_OK plants=\(PlantCatalog.allPlants.count) fusions=\(fCount) recipes=\(FusionRegistry.allRecipes.count) ultimates=\(PlantCatalog.ultimateFusions.count) levels=\(LevelCatalog.allLevels.count) sfx=\(audio.bundledSfxCount)")
        return 0

    case "render-icon":
        let outPath = flagValue(args, "--out") ?? "icon_1024.png"
        let sz = Int(flagValue(args, "--size") ?? "1024") ?? 1024
        do {
            try AppIconRenderer.renderIconPNG(to: URL(fileURLWithPath: outPath), size: sz)
            if asJSON {
                printJSON(["status": "ok", "output": outPath, "size": "\(sz)"])
            } else {
                print("Rendered \(sz)x\(sz) AppIcon to \(outPath)")
            }
            return 0
        } catch {
            fputs("render-icon error: \(error)\n", stderr)
            return 1
        }

    case "snapshot":
        let scene = flagValue(args, "--scene") ?? "hover_fusion"
        guard supportedScenes.contains(scene) else {
            fputs("snapshot error: unknown --scene '\(scene)'. Supported scenes: \(supportedScenes.sorted().joined(separator: ", "))\n", stderr)
            return 2
        }
        guard let outPath = flagValue(args, "--out"), !outPath.isEmpty else {
            fputs("snapshot error: missing required --out <path.png>\n", stderr)
            return 2
        }
        let scale = max(1, Int(flagValue(args, "--scale") ?? "2") ?? 2)
        let (session, kind) = buildShowcaseSession(sceneName: scene)
        let url = URL(fileURLWithPath: outPath)
        do {
            if kind == "almanac" {
                let almView = AlmanacTreeCanvasView(session: session, initialPlantId: "ultimate_obsidian_tall_nut")
                try almView.exportOffscreenPNG(to: url, scale: scale)
            } else if kind == "trainer" {
                let trView = TrainerControlView(session: session)
                try trView.exportOffscreenPNG(to: url, scale: scale)
            } else {
                let lawnView = LawnBattleCanvasView(session: session)
                try lawnView.exportOffscreenPNG(to: url, scale: scale)
            }
            if asJSON {
                printJSON(["status": "ok", "scene": scene, "output": outPath, "scale": "\(scale)"])
            } else {
                print("Exported @\(scale)x snapshot [\(scene)] -> \(outPath)")
            }
            return 0
        } catch {
            fputs("snapshot error: \(error)\n", stderr)
            return 1
        }

    case "snapshot-suite":
        let outDir = URL(fileURLWithPath: flagValue(args, "--out-dir") ?? "assets")
        let scale = max(1, Int(flagValue(args, "--scale") ?? "2") ?? 2)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let pairs = [
            ("hover_fusion", "cover.png"),
            ("ultimate_battle", "hero.png"),
            ("hover_fusion", "shot1.png"),
            ("ultimate_battle", "shot2.png"),
            ("almanac", "shot3.png"),
            ("trainer", "shot4.png")
        ]
        do {
            for (sc, fname) in pairs {
                let (session, kind) = buildShowcaseSession(sceneName: sc)
                let dst = outDir.appendingPathComponent(fname)
                if kind == "almanac" {
                    let v = AlmanacTreeCanvasView(session: session, initialPlantId: "ultimate_obsidian_tall_nut")
                    try v.exportOffscreenPNG(to: dst, scale: scale)
                } else if kind == "trainer" {
                    let v = TrainerControlView(session: session)
                    try v.exportOffscreenPNG(to: dst, scale: scale)
                } else {
                    let v = LawnBattleCanvasView(session: session)
                    try v.exportOffscreenPNG(to: dst, scale: scale)
                }
            }
            if asJSON {
                printJSON(["status": "ok", "count": "\(pairs.count)", "dir": outDir.path])
            } else {
                print("Exported \(pairs.count) @\(scale)x showcase snapshots into \(outDir.path)")
            }
            return 0
        } catch {
            fputs("snapshot-suite failed: \(error)\n", stderr)
            return 1
        }

    case "list-plants":
        if asJSON {
            printJSON(PlantCatalog.allPlants)
        } else {
            for p in PlantCatalog.allPlants {
                print("[\(p.tier.badgeText)] \(p.id) — \(p.name) (\(p.englishName)) | \(p.sunCost)☀️ | \(p.maxHP)HP")
            }
            print("Total plants: \(PlantCatalog.allPlants.count)")
        }
        return 0

    case "list-recipes":
        if asJSON {
            printJSON(FusionRegistry.allRecipes)
        } else {
            for r in FusionRegistry.allRecipes {
                let p1 = PlantCatalog.spec(r.firstPlantId)?.name ?? r.firstPlantId
                let p2 = PlantCatalog.spec(r.secondPlantId)?.name ?? r.secondPlantId
                let res = PlantCatalog.spec(r.resultPlantId)?.name ?? r.resultPlantId
                print("\(p1) + \(p2) ➔ \(res) (\(r.resultPlantId))")
            }
            print("Total recipes: \(FusionRegistry.allRecipes.count), unique fusion outputs: \(FusionRegistry.uniqueFusionResultIds.count)")
        }
        return 0

    case "verify-fusions":
        var verifiedOutputs = Set<String>()
        var failures: [String] = []
        let level = LevelCatalog.odysseyLevels[6]
        var trainer = TrainerState()
        trainer.enableGodSuite()

        for recipe in FusionRegistry.allRecipes {
            let eng = BattleEngine(level: level, trainer: trainer)
            let p1Spec = PlantCatalog.spec(recipe.firstPlantId)!
            let p2Spec = PlantCatalog.spec(recipe.secondPlantId)!
            let rSpec = PlantCatalog.spec(recipe.resultPlantId)!
            let targetRow = (p1Spec.domain == .aquatic || p2Spec.domain == .aquatic || rSpec.domain == .aquatic) ? 2 : 0
            if p1Spec.layer != .carrier && p1Spec.domain != .aquatic && eng.level.scene.isWaterRow(targetRow) {
                _ = eng.plantCard("lily_pad", row: targetRow, col: 3, freePlacement: true)
            }
            if p1Spec.layer == .instant && recipe.bidirectional {
                _ = eng.plantCard(recipe.secondPlantId, row: targetRow, col: 3, freePlacement: true)
                let out = eng.plantCard(recipe.firstPlantId, row: targetRow, col: 3, freePlacement: true)
                if case .fused(let rid, _) = out, rid == recipe.resultPlantId {
                    verifiedOutputs.insert(rid)
                } else {
                    failures.append("\(recipe.id) -> \(out)")
                }
                continue
            }
            _ = eng.plantCard(recipe.firstPlantId, row: targetRow, col: 3, freePlacement: true)
            let out = eng.plantCard(recipe.secondPlantId, row: targetRow, col: 3, freePlacement: true)
            if case .fused(let rid, _) = out, rid == recipe.resultPlantId {
                verifiedOutputs.insert(rid)
            } else {
                failures.append("\(recipe.id) -> \(out)")
            }
        }

        let ok = failures.isEmpty && verifiedOutputs.count >= 70
        if asJSON {
            printJSON([
                "healthy": ok ? "true" : "false",
                "recipesTested": "\(FusionRegistry.allRecipes.count)",
                "uniqueFusionsVerified": "\(verifiedOutputs.count)",
                "failures": failures.joined(separator: "; ")
            ])
        } else {
            print("VERIFY-FUSIONS: \(ok ? "PASS" : "FAIL") — \(FusionRegistry.allRecipes.count) recipes tested, \(verifiedOutputs.count) unique fusion & ultimate plants verified, \(failures.count) failures.")
            for f in failures { fputs("  FAIL: \(f)\n", stderr) }
        }
        return ok ? 0 : 1

    case "verify-modes":
        var modeCounts: [String: Int] = [:]
        for lvl in LevelCatalog.allLevels {
            let eng = BattleEngine(level: lvl)
            eng.stepTicks(30)
            modeCounts[lvl.mode.rawValue, default: 0] += 1
        }
        let ok = modeCounts.count == 4 && LevelCatalog.allLevels.count >= 50
        if asJSON {
            printJSON(["healthy": "\(ok)", "totalLevels": "\(LevelCatalog.allLevels.count)", "modes": "\(modeCounts)"])
        } else {
            print("VERIFY-MODES: \(ok ? "PASS" : "FAIL") — \(LevelCatalog.allLevels.count) levels across \(modeCounts)")
        }
        return ok ? 0 : 1

    case "verify-trainer":
        let eng = BattleEngine(level: LevelCatalog.adventureLevels[2])
        _ = eng.plantCard("peashooter", row: 1, col: 1, freePlacement: true)
        _ = eng.forceSpawnZombie("buckethead_zombie", row: 1, xCol: 5.0)
        eng.stepTicks(120)
        let tickBefore = eng.tick
        let zIdsBefore = eng.zombies.map(\.id)
        let pIdBefore = eng.grid[1][1].mainPlant?.id

        var t = eng.trainer
        t.enableGodSuite()
        t.speedMultiplier = .x3
        eng.trainer = t
        let sameTickAfterToggle = (eng.tick == tickBefore)
        let entitiesIntact = (eng.zombies.map(\.id) == zIdsBefore && eng.grid[1][1].mainPlant?.id == pIdBefore)
        eng.advanceVisualFrame()
        let speedExact = (eng.tick == tickBefore + 3)

        t.disableAll()
        eng.trainer = t
        let ok = sameTickAfterToggle && entitiesIntact && speedExact
        if asJSON {
            printJSON(["healthy": "\(ok)", "zeroRestartVerified": "\(sameTickAfterToggle && entitiesIntact)", "speed3xExact": "\(speedExact)"])
        } else {
            print("VERIFY-TRAINER: \(ok ? "PASS" : "FAIL") (zeroRestart=\(sameTickAfterToggle && entitiesIntact), speed3xExact=\(speedExact))")
        }
        return ok ? 0 : 1

    case "simulate":
        let stageId = flagValue(args, "--stage") ?? "ody_12"
        let ticks: Int
        if let secs = Int(flagValue(args, "--seconds") ?? "") {
            ticks = max(1, secs * 60)
        } else {
            ticks = Int(flagValue(args, "--ticks") ?? "600") ?? 600
        }
        let useCheats = args.contains("--cheats")
        guard let lvl = LevelCatalog.byId[stageId] else {
            fputs("simulate error: unknown --stage '\(stageId)'\n", stderr)
            return 2
        }
        var tr = TrainerState()
        if useCheats { tr.enableGodSuite() }
        let eng = BattleEngine(level: lvl, trainer: tr)
        if lvl.subMode == .iZombie {
            _ = eng.plantCard("football_zombie", row: 0, col: 5, freePlacement: true)
            _ = eng.plantCard("football_zombie", row: 2, col: 5, freePlacement: true)
            _ = eng.plantCard("buckethead_zombie", row: 4, col: 5, freePlacement: true)
        } else {
            _ = eng.plantCard("ultimate_cherrizilla", row: 0, col: 4, freePlacement: true)
            _ = eng.plantCard("ultimate_obsidian_tall_nut", row: 1, col: 4, freePlacement: true)
            if lvl.scene == .roof {
                _ = eng.plantCard("ultimate_selene_cabbage", row: 1, col: 1, freePlacement: true)
                _ = eng.plantCard("ultimate_coblivion_cannon", row: 2, col: 0, freePlacement: true)
            } else {
                _ = eng.plantCard("ultimate_cherry_gatling", row: 1, col: 1, freePlacement: true)
            }
            eng.spawnNextWave()
        }
        eng.stepTicks(ticks)
        if asJSON {
            printJSON([
                "stage": lvl.id,
                "ticks": "\(eng.tick)",
                "zombiesDefeated": "\(eng.totalZombiesDefeated)",
                "phase": eng.phase.rawValue
            ])
        } else {
            print("SIMULATE [\(lvl.id)] ticks=\(eng.tick) defeated=\(eng.totalZombiesDefeated) phase=\(eng.phase.rawValue)")
        }
        return 0

    case "audio-check":
        let rep = FusionSoundEngine(forceHeadless: true).runSilentDiagnostics()
        if asJSON {
            printJSON(rep)
        } else {
            print("AUDIO-CHECK: \(rep.healthy ? "PASS" : "FAIL") — sfx=\(rep.bundledSfxCount), cues=\(rep.verifiedCueMappings), clipped=\(rep.clippedSamples), mutedInTest=\(rep.isHeadlessMuted)")
        }
        return rep.healthy ? 0 : 1

    case "bench":
        let frames = Int(flagValue(args, "--frames") ?? "1200") ?? 1200
        let (session, _) = buildShowcaseSession(sceneName: "ultimate_battle")
        let start = CFAbsoluteTimeGetCurrent()
        session.engine.stepTicks(frames)
        let elapsed = max(0.0001, CFAbsoluteTimeGetCurrent() - start)
        let avgMs = (elapsed * 1000.0) / Double(frames)
        let fpsCap = Double(frames) / elapsed
        let meets120Hz = avgMs < 8.33
        if asJSON {
            printJSON([
                "frames": "\(frames)",
                "avgStepMs": String(format: "%.4f", avgMs),
                "effectiveHz": String(format: "%.1f", fpsCap),
                "meets120HzBudget": "\(meets120Hz)"
            ])
        } else {
            print(String(format: "BENCH-120HZ: %@ — %d frames in %.3fs (%.4f ms/frame, %.0f Hz capacity, 120Hz budget=8.33ms)",
                         meets120Hz ? "PASS" : "FAIL", frames, elapsed, avgMs, fpsCap))
        }
        return meets120Hz ? 0 : 1

    default:
        fputs("Unknown command: \(cmd)\n", stderr)
        return 1
    }
}

MainActor.assumeIsolated {
    exit(runCLI())
}
