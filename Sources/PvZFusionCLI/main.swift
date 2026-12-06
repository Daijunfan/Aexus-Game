import AppKit
import Foundation
import FusionCore
import FusionStorage
import FusionAssets
import FusionAudio
import FusionUI

@MainActor
private func runCLI() -> Int32 {
    setenv("PVZ_FUSION_MUTE", "1", 1)
    setenv("PVZ_FUSION_HEADLESS", "1", 1)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)

    let args = Array(CommandLine.arguments.dropFirst())
    let useJSON = args.contains("--json")

    func flagValue(_ name: String) -> String? {
        for (idx, tok) in args.enumerated() {
            if tok == name && idx + 1 < args.count {
                return args[idx + 1]
            }
            if tok.hasPrefix(name + "=") {
                return String(tok.dropFirst(name.count + 1))
            }
        }
        return nil
    }

    let cmd = args.first ?? "--help"

    switch cmd {
    case "--self-test", "self-test":
        let fusionCount = PlantCatalog.fusionAndUltimateCount
        let recipeCount = FusionRegistry.allRecipes.count
        let stageCount = ZombieAndStageCatalog.allStages.count
        let audio = FusionSoundEngine(forceHeadlessMute: true).runDiagnostics()
        let hasMedia = FusionMediaStore.shared.mediaRootURL != nil
        let ok = hasMedia && fusionCount >= 45 && recipeCount >= 60 && stageCount >= 40 && audio.isMutedForHeadlessOrTest && audio.peakAmplitudeWithinBounds
        if useJSON {
            printJSON([
                "status": ok ? "ok" : "error",
                "totalPlants": PlantCatalog.allPlants.count,
                "fusionAndUltimatePlants": fusionCount,
                "totalRecipes": recipeCount,
                "totalStages": stageCount,
                "audioMuted": audio.isMutedForHeadlessOrTest
            ])
        } else {
            print("PVZ_FUSION_CLI_SELF_TEST_OK plants=\(PlantCatalog.allPlants.count) fusions=\(fusionCount) recipes=\(recipeCount) stages=\(stageCount)")
        }
        return ok ? 0 : 1

    case "list-plants":
        if useJSON {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? enc.encode(PlantCatalog.allPlants), let s = String(data: data, encoding: .utf8) {
                print(s)
            }
        } else {
            print("Total Plants: \(PlantCatalog.allPlants.count) (Fusion & Ultimate: \(PlantCatalog.fusionAndUltimateCount))")
            for p in PlantCatalog.allPlants {
                print("[\(p.tier.badgeCN)] \(p.id) — \(p.nameCN) (\(p.nameEN)) | ☀️\(p.sunCost) | HP \(p.maxHP) | DMG \(p.damage)")
            }
        }
        return 0

    case "list-recipes":
        if useJSON {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? enc.encode(FusionRegistry.allRecipes), let s = String(data: data, encoding: .utf8) {
                print(s)
            }
        } else {
            print("Total Dynamic Lawn Fusion Recipes: \(FusionRegistry.allRecipes.count)")
            for r in FusionRegistry.allRecipes {
                let n1 = PlantCatalog.byId[r.firstId]?.nameCN ?? r.firstId
                let n2 = PlantCatalog.byId[r.secondId]?.nameCN ?? r.secondId
                let nr = PlantCatalog.byId[r.resultId]?.nameCN ?? r.resultId
                print("  \(n1) + \(n2) ➔ \(nr) [layer=\(r.targetLayer.rawValue), odyssey=\(r.requiresOdyssey)]")
            }
        }
        return 0

    case "verify-fusions":
        let fusionSpecs = PlantCatalog.tier1And2Fusions + PlantCatalog.ultimateFusions
        var verifiedCount = 0
        var failures: [String] = []

        for fSpec in fusionSpecs {
            let incoming = FusionRegistry.recipesProducing(fSpec.id)
            if incoming.isEmpty {
                failures.append("\(fSpec.id): missing incoming recipe")
                continue
            }
            let primary = incoming[0]
            let isPool = PlantCatalog.byId[fSpec.id]?.placement == .aquaticOnly || primary.firstId == "lily_pad" || primary.firstId == "cattail"
            let stage = isPool ? ZombieAndStageCatalog.stagesById["ody_07"]! : ZombieAndStageCatalog.stagesById["ody_01"]!
            let trainer = TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true)
            let eng = BattleEngine(stage: stage, trainer: trainer)
            let targetRow = isPool ? 2 : 1

            if primary.targetLayer == .pumpkinShell {
                eng.SelectAndForcePlant(plantId: "peashooter", row: targetRow, col: 3)
                eng.SelectAndForcePlant(plantId: primary.firstId, row: targetRow, col: 3)
                eng.SelectAndForcePlant(plantId: primary.secondId, row: targetRow, col: 3)
                if eng.grid[targetRow][3].shellId == fSpec.id {
                    verifiedCount += 1
                } else {
                    failures.append("\(fSpec.id): shell fusion produced \(String(describing: eng.grid[targetRow][3].shellId))")
                }
            } else {
                if isPool && primary.firstId != "lily_pad" && PlantCatalog.byId[primary.firstId]?.placement != .aquaticOnly {
                    eng.SelectAndForcePlant(plantId: "lily_pad", row: targetRow, col: 3)
                }
                eng.SelectAndForcePlant(plantId: primary.firstId, row: targetRow, col: 3)
                eng.SelectAndForcePlant(plantId: primary.secondId, row: targetRow, col: 3)
                if fSpec.id == "sun_bomb" {
                    // sun_bomb detonates immediately on fusion and increments totalFusionsPerformed
                    if eng.totalFusionsPerformed >= 1 && eng.discoveredPlantIds.contains("sun_bomb") {
                        verifiedCount += 1
                    } else {
                        failures.append("sun_bomb: did not trigger immediate solar detonation")
                    }
                } else if eng.grid[targetRow][3].mainPlantId == fSpec.id {
                    verifiedCount += 1
                } else {
                    failures.append("\(fSpec.id): expected \(fSpec.id), got \(String(describing: eng.grid[targetRow][3].mainPlantId))")
                }
            }
        }

        let ok = failures.isEmpty && verifiedCount == fusionSpecs.count
        if useJSON {
            printJSON(["ok": ok, "verifiedFusions": verifiedCount, "expectedFusions": fusionSpecs.count, "failures": failures])
        } else {
            print("VERIFY-FUSIONS: \(verifiedCount)/\(fusionSpecs.count) dynamic lawn fusions verified (\(failures.count) failures)")
            for f in failures { print("  FAIL: \(f)") }
        }
        return ok ? 0 : 1

    case "verify-modes":
        var modeCounts: [String: Int] = [:]
        var ok = true
        for st in ZombieAndStageCatalog.allStages {
            modeCounts[st.mode.rawValue, default: 0] += 1
            let eng = BattleEngine(stage: st)
            eng.step(dt: 1.0)
            if eng.grid.count != st.scene.rowCount || eng.grid[0].count != 9 {
                ok = false
            }
        }
        if useJSON {
            printJSON(["ok": ok, "totalStages": ZombieAndStageCatalog.allStages.count, "byMode": modeCounts])
        } else {
            print("VERIFY-MODES: \(ZombieAndStageCatalog.allStages.count)/\(ZombieAndStageCatalog.allStages.count) stages verified -> \(modeCounts)")
        }
        return ok ? 0 : 1

    case "verify-trainer":
        let eng = BattleEngine(stage: ZombieAndStageCatalog.stagesById["adv_1_3"]!)
        eng.SelectAndForcePlant(plantId: "pea_sunflower", row: 2, col: 1)
        eng.spawnZombie(specId: "buckethead_zombie", row: 2, x: 5.5)
        for _ in 0..<15 { eng.step(dt: 1.0 / 60.0) }
        let tickBefore = eng.tickCount
        let plantBefore = eng.grid[2][1].mainPlantId
        let zombieCountBefore = eng.zombies.count

        // Hot-enable all cheats mid-battle!
        eng.trainer = TrainerState(
            infiniteSun: true, infiniteCoins: true, infiniteDiamonds: true,
            noCooldown: true, unlockAllUltimateRecipes: true,
            invinciblePlants: true, oneHitKill: true, autoCollect: true,
            gameSpeedMultiplier: 3
        )
        let preservedWithoutRestart = (eng.tickCount == tickBefore)
            && (eng.grid[2][1].mainPlantId == plantBefore)
            && (eng.zombies.count == zombieCountBefore)
            && eng.sun >= 9990 && eng.coins >= 999_990 && eng.diamonds >= 9_999

        for _ in 0..<45 { eng.step(dt: 1.0 / 60.0) }
        let oneHitKilled = eng.totalZombiesDefeated >= 1

        // Hot-disable cheats without restart
        let tickMid = eng.tickCount
        eng.trainer.resetAll()
        let disabledCleanly = (eng.tickCount == tickMid) && !eng.trainer.hasAnyActiveCheat
        let allOK = preservedWithoutRestart && oneHitKilled && disabledCleanly

        if useJSON {
            printJSON(["ok": allOK, "preservedWithoutRestart": preservedWithoutRestart, "oneHitKilled": oneHitKilled, "disabledCleanly": disabledCleanly])
        } else {
            print("VERIFY-TRAINER: ok=\(allOK) preservedWithoutRestart=\(preservedWithoutRestart) oneHitKilled=\(oneHitKilled)")
        }
        return allOK ? 0 : 1

    case "simulate":
        let stageId = flagValue("--stage") ?? "ody_11"
        let secs = Double(flagValue("--seconds") ?? "25") ?? 25.0
        let useCheats = args.contains("--cheats")
        guard let st = ZombieAndStageCatalog.stagesById[stageId] else {
            fputs("Unknown stage: \(stageId)\n", stderr)
            return 1
        }
        let tr = useCheats ? TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true, invinciblePlants: false, autoCollect: true, gameSpeedMultiplier: 2) : TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true)
        let eng = BattleEngine(stage: st, trainer: tr)
        if !eng.pendingModifierChoices.isEmpty {
            eng.selectModifier(eng.pendingModifierChoices[0].id)
        }
        for r in 0..<st.scene.rowCount {
            let carrier: String? = st.scene.isWaterRow(r) ? "lily_pad" : (st.scene.requiresFlowerPot ? "flower_pot" : nil)
            if let carrier { eng.SelectAndForcePlant(plantId: carrier, row: r, col: 1); eng.SelectAndForcePlant(plantId: carrier, row: r, col: 4) }
            eng.SelectAndForcePlant(plantId: "ultimate_cherry_gatling", row: r, col: 1)
            eng.SelectAndForcePlant(plantId: "ultimate_obsidian_tall_nut", row: r, col: 4)
        }
        let steps = Int(secs * 60.0)
        for _ in 0..<steps {
            eng.step(dt: 1.0 / 60.0)
            if eng.outcome != .ongoing { break }
        }
        if useJSON {
            printJSON([
                "stage": st.id,
                "ticks": eng.tickCount,
                "fusionsPerformed": eng.totalFusionsPerformed,
                "zombiesDefeated": eng.totalZombiesDefeated,
                "outcome": eng.outcome.rawValue
            ])
        } else {
            print("SIMULATE [\(st.id)]: ticks=\(eng.tickCount) fusions=\(eng.totalFusionsPerformed) defeated=\(eng.totalZombiesDefeated) outcome=\(eng.outcome.rawValue)")
        }
        return 0

    case "render-icon":
        let outPath = flagValue("--out") ?? "assets/icon_1024.png"
        let size = Int(flagValue("--size") ?? "1024") ?? 1024
        guard let rep = FusionMediaStore.shared.renderAppIcon(size: size) else {
            fputs("Failed to render AppIcon\n", stderr)
            return 1
        }
        do {
            try FusionMediaStore.savePNG(rep, to: URL(fileURLWithPath: outPath))
            if useJSON {
                printJSON(["ok": true, "out": outPath, "size": size])
            } else {
                print("Rendered \(size)x\(size) AppIcon -> \(outPath)")
            }
            return 0
        } catch {
            fputs("Error writing icon: \(error)\n", stderr)
            return 1
        }

    case "snapshot":
        let scene = flagValue("--scene") ?? "cherrizilla_battle"
        let outPath = flagValue("--out") ?? "assets/snapshot.png"
        let scale = Int(flagValue("--scale") ?? "2") ?? 2
        guard let rep = OffscreenSnapshotRenderer.renderScene(named: scene, scale: scale) else {
            fputs("Unknown or failed snapshot scene: \(scene)\n", stderr)
            return 1
        }
        do {
            try FusionMediaStore.savePNG(rep, to: URL(fileURLWithPath: outPath))
            if useJSON {
                printJSON(["ok": true, "scene": scene, "out": outPath, "pixelsWide": rep.pixelsWide, "pixelsHigh": rep.pixelsHigh])
            } else {
                print("Rendered @\(scale)x scene '\(scene)' (\(rep.pixelsWide)x\(rep.pixelsHigh)) -> \(outPath)")
            }
            return 0
        } catch {
            fputs("Error saving snapshot: \(error)\n", stderr)
            return 1
        }

    case "snapshot-suite":
        let outDir = URL(fileURLWithPath: flagValue("--out-dir") ?? "assets")
        let scale = Int(flagValue("--scale") ?? "2") ?? 2
        let mapping: [(String, String)] = [
            ("cherrizilla_battle", "cover.png"),
            ("cherrizilla_battle", "hero.png"),
            ("fusion_preview", "shot1.png"),
            ("cherrizilla_battle", "shot2.png"),
            ("almanac_tree", "shot3.png"),
            ("trainer_select", "shot4.png")
        ]
        do {
            for (sc, fname) in mapping {
                guard let rep = OffscreenSnapshotRenderer.renderScene(named: sc, scale: scale) else {
                    fputs("Failed rendering \(sc)\n", stderr)
                    return 1
                }
                try FusionMediaStore.savePNG(rep, to: outDir.appendingPathComponent(fname))
            }
            print("Generated @\(scale)x gallery suite in \(outDir.path)")
            return 0
        } catch {
            fputs("Error generating suite: \(error)\n", stderr)
            return 1
        }

    case "audio-check":
        let report = FusionSoundEngine(forceHeadlessMute: true).runDiagnostics()
        let ok = report.loadedPopCapEffectsCount >= 20 && report.proceduralFusionBuffersReady && report.isMutedForHeadlessOrTest && report.peakAmplitudeWithinBounds
        if useJSON {
            printJSON([
                "ok": ok,
                "loadedPopCapEffectsCount": report.loadedPopCapEffectsCount,
                "proceduralFusionBuffersReady": report.proceduralFusionBuffersReady,
                "isMutedForHeadlessOrTest": report.isMutedForHeadlessOrTest,
                "peakAmplitudeWithinBounds": report.peakAmplitudeWithinBounds
            ])
        } else {
            print("AUDIO-CHECK: ok=\(ok) popcap_sfx=\(report.loadedPopCapEffectsCount) muted=\(report.isMutedForHeadlessOrTest) peak_ok=\(report.peakAmplitudeWithinBounds)")
        }
        return ok ? 0 : 1

    case "bench":
        let frames = Int(flagValue("--frames") ?? "1200") ?? 1200
        let st = ZombieAndStageCatalog.stagesById["ody_12"]!
        let eng = BattleEngine(stage: st, trainer: TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true))
        eng.selectModifier("ULT_CHERRY_BARRAGE")
        for r in 0..<6 {
            if st.scene.isWaterRow(r) { eng.SelectAndForcePlant(plantId: "lily_pad", row: r, col: 1); eng.SelectAndForcePlant(plantId: "lily_pad", row: r, col: 4) }
            eng.SelectAndForcePlant(plantId: "ultimate_cherry_gatling", row: r, col: 1)
            eng.SelectAndForcePlant(plantId: "ultimate_obsidian_tall_nut", row: r, col: 4)
            eng.spawnZombie(specId: "obsidian_gargantuar", row: r, x: 7.0)
            eng.spawnZombie(specId: "football_tallnut_zombie", row: r, x: 7.8)
        }
        let t0 = ProcessInfo.processInfo.systemUptime
        for _ in 0..<frames {
            eng.step(dt: 1.0 / 120.0)
        }
        let elapsed = max(0.0001, ProcessInfo.processInfo.systemUptime - t0)
        let avgMs = (elapsed * 1000.0) / Double(frames)
        let effectiveHz = Double(frames) / elapsed
        let ok = avgMs < 8.33 // Must fit well within 120Hz (8.33ms) frame budget!

        if useJSON {
            printJSON(["ok": ok, "frames": frames, "avgFrameMs": avgMs, "effectiveHz": effectiveHz])
        } else {
            print(String(format: "BENCH 120Hz: frames=%d avg_ms=%.4f effective_fps=%.1f ok=%@", frames, avgMs, effectiveHz, ok ? "true" : "false"))
        }
        return ok ? 0 : 1

    default:
        print("""
        pvz-fusion — Native macOS CLI for Plants vs. Zombies: Fusion Edition
        Usage:
          pvz-fusion --self-test [--json]
          pvz-fusion list-plants [--json]
          pvz-fusion list-recipes [--json]
          pvz-fusion verify-fusions [--json]
          pvz-fusion verify-modes [--json]
          pvz-fusion verify-trainer [--json]
          pvz-fusion simulate [--stage <id>] [--seconds <n>] [--cheats] [--json]
          pvz-fusion render-icon --out <path.png> [--size 1024]
          pvz-fusion snapshot --scene <fusion_preview|cherrizilla_battle|almanac_tree|trainer_select|izombie> --out <path.png> [--scale 2]
          pvz-fusion snapshot-suite --out-dir <dir> [--scale 2]
          pvz-fusion audio-check [--json]
          pvz-fusion bench [--frames 1200] [--json]
        """)
        return 0
    }
}

private func printJSON(_ dict: [String: Any]) {
    if let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys]),
       let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

exit(runCLI())
