import AppKit
import CoreGraphics
import Foundation
import FusionCore
import FusionAssets

@MainActor
public enum OffscreenSnapshotRenderer {
    /// Renders any NSView cleanly at @2x Retina resolution in memory without creating or displaying any GUI window.
    public static func renderView(_ view: NSView, scale: Int = 2) -> NSBitmapImageRep? {
        let s = max(1, min(4, scale))
        let logicalW = max(1, Int(view.bounds.width))
        let logicalH = max(1, Int(view.bounds.height))
        let pixelW = logicalW * s
        let pixelH = logicalH * s

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelW,
            pixelsHigh: pixelH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = NSSize(width: logicalW, height: logicalH)

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        view.displayIgnoringOpacity(view.bounds, in: ctx)
        return rep
    }

    /// Generates curated @2x Retina showcase scenes for automated verification & Old Games Hub gallery
    public static func renderScene(named sceneName: String, scale: Int = 2) -> NSBitmapImageRep? {
        switch sceneName {
        case "fusion_preview", "shot1":
            // Scene 1: Real-time Lawn Hover Fusion Aura (Green & Golden Ultimate Halo + Preview Tooltip!)
            let stage = ZombieAndStageCatalog.stagesById["adv_1_5"] ?? ZombieAndStageCatalog.adventureStages[0]
            var trainer = TrainerState()
            trainer.infiniteSun = true
            trainer.noCooldown = true
            trainer.unlockAllUltimateRecipes = true
            let engine = BattleEngine(stage: stage, trainer: trainer)

            // Populate rich multi-tier fusion line on the Daytime Lawn!
            placeDirect(engine, row: 0, col: 0, id: "pea_sunflower")
            placeDirect(engine, row: 1, col: 0, id: "twin_sunflower")
            placeDirect(engine, row: 2, col: 0, id: "pea_sunflower")
            placeDirect(engine, row: 3, col: 0, id: "twin_sunflower")
            placeDirect(engine, row: 4, col: 0, id: "pea_sunflower")

            placeDirect(engine, row: 1, col: 2, id: "cherry_gatling")
            placeDirect(engine, row: 2, col: 2, id: "super_cherry_shooter")
            placeDirect(engine, row: 3, col: 2, id: "gatling_pea")

            placeDirect(engine, row: 1, col: 4, id: "glacier_tall_nut")
            placeDirect(engine, row: 2, col: 4, id: "cherry_nut")
            placeDirect(engine, row: 3, col: 4, id: "sun_nut")

            // Select Jalapeno / Cherry Bomb card & hover over Glacier Tall-nut -> Golden Ultimate Obsidian Tall-nut Aura!
            engine.switchStage(ZombieAndStageCatalog.stagesById["ody_02"]!)
            placeDirect(engine, row: 0, col: 0, id: "pea_sunflower")
            placeDirect(engine, row: 1, col: 0, id: "twin_sunflower")
            placeDirect(engine, row: 2, col: 0, id: "pea_sunflower")
            placeDirect(engine, row: 3, col: 0, id: "twin_sunflower")
            placeDirect(engine, row: 4, col: 0, id: "pea_sunflower")
            placeDirect(engine, row: 1, col: 1, id: "cherry_shooter")
            placeDirect(engine, row: 2, col: 1, id: "super_cherry_shooter")
            placeDirect(engine, row: 3, col: 1, id: "cherry_gatling")
            placeDirect(engine, row: 1, col: 4, id: "tall_nut")
            placeDirect(engine, row: 2, col: 4, id: "glacier_tall_nut")
            placeDirect(engine, row: 3, col: 4, id: "sun_nut")

            engine.selectModifier("ULT_OBSIDIAN_IMMORTAL") // clear draft overlay so lawn aura shines unobstructed
            engine.spawnZombie(specId: "pea_zombie", row: 1, x: 6.8)
            engine.spawnZombie(specId: "cherry_shooter_zombie", row: 2, x: 6.4)
            engine.spawnZombie(specId: "wallnut_bucket_zombie", row: 3, x: 7.1)
            for _ in 0..<50 { engine.step(dt: 1.0 / 60.0) }

            if let jalIdx = engine.deckIds.firstIndex(of: "jalapeno") {
                engine.selectedDeckIndex = jalIdx
            }
            let view = LawnBattleView(engine: engine)
            view.animationClock = 1.25
            view.hoverCell = (row: 2, col: 4) // Hovering Jalapeno over Glacier Tall-nut -> ★究极黑曜石高坚果★!
            return renderView(view, scale: scale)

        case "cherrizilla_battle", "shot2", "hero", "cover":
            // Scene 2: Ultimate Cherrizilla, Obsidian Tall-nut, Ultimate Cherry Gatling, Cob-livion Cannon & Kelp Cattail vs Fusion Zombies & Obsidian Gargantuars on Pool!
            let stage = ZombieAndStageCatalog.stagesById["ody_12"]!
            var trainer = TrainerState()
            trainer.infiniteSun = true
            trainer.noCooldown = true
            trainer.unlockAllUltimateRecipes = true
            let engine = BattleEngine(stage: stage, trainer: trainer)
            engine.selectModifier("ULT_CHERRIZILLA_FEAST")

            for r in [0, 1, 4, 5] {
                placeDirect(engine, row: r, col: 0, id: "ultimate_solar_gatling")
            }
            placeDirect(engine, row: 2, col: 0, id: "ultimate_coblivion_cannon", carrier: "lily_pad")
            placeDirect(engine, row: 3, col: 0, id: "ultimate_coblivion_cannon", carrier: "lily_pad")

            placeDirect(engine, row: 0, col: 1, id: "ultimate_cherry_gatling")
            placeDirect(engine, row: 1, col: 1, id: "ultimate_cherry_gatling")
            placeDirect(engine, row: 2, col: 2, id: "kelp_cattail", carrier: "lily_pad")
            placeDirect(engine, row: 3, col: 2, id: "kelp_cattail", carrier: "lily_pad")
            placeDirect(engine, row: 4, col: 1, id: "ultimate_emerald_leaf")
            placeDirect(engine, row: 5, col: 1, id: "ultimate_magnetar")

            placeDirect(engine, row: 0, col: 2, id: "blazing_torchwood")
            placeDirect(engine, row: 1, col: 2, id: "squash_torchwood")

            placeDirect(engine, row: 0, col: 4, id: "ultimate_cherrizilla")
            placeDirect(engine, row: 1, col: 4, id: "ultimate_cherrizilla", shell: "ultimate_mecha_pumpkin")
            placeDirect(engine, row: 2, col: 4, id: "ultimate_obsidian_tall_nut", carrier: "lily_pad")
            placeDirect(engine, row: 3, col: 4, id: "ultimate_obsidian_tall_nut", carrier: "lily_pad")
            placeDirect(engine, row: 4, col: 4, id: "ultimate_obsidian_tall_nut")
            placeDirect(engine, row: 5, col: 4, id: "ultimate_cherrizilla")

            placeDirect(engine, row: 0, col: 5, id: "ultimate_spikesidian")
            placeDirect(engine, row: 1, col: 5, id: "ultimate_spikesidian")
            placeDirect(engine, row: 4, col: 5, id: "ultimate_spikesidian")
            placeDirect(engine, row: 5, col: 5, id: "ultimate_spikesidian")

            engine.spawnZombie(specId: "obsidian_gargantuar", row: 0, x: 6.1)
            engine.spawnZombie(specId: "football_tallnut_zombie", row: 1, x: 5.5)
            engine.spawnZombie(specId: "dolphin_rider", row: 2, x: 6.3)
            engine.spawnZombie(specId: "snorkel_zombie", row: 3, x: 5.9)
            engine.spawnZombie(specId: "gatling_newspaper_zombie", row: 4, x: 6.4)
            engine.spawnZombie(specId: "obsidian_gargantuar", row: 5, x: 5.8)
            engine.spawnZombie(specId: "cherry_shooter_zombie", row: 1, x: 7.2)
            engine.spawnZombie(specId: "wallnut_bucket_zombie", row: 4, x: 7.5)

            for _ in 0..<85 { engine.step(dt: 1.0 / 60.0) }
            let view = LawnBattleView(engine: engine)
            view.animationClock = 2.1
            return renderView(view, scale: scale)

        case "almanac_tree", "shot3":
            // Scene 3: Fusion Recipe Almanac & Multi-Tier Visual Tree Graph
            let stage = ZombieAndStageCatalog.adventureStages[0]
            var trainer = TrainerState()
            trainer.unlockAllUltimateRecipes = true
            let engine = BattleEngine(stage: stage, trainer: trainer)
            let view = AlmanacTreeView(engine: engine, initialPlantId: "ultimate_cherrizilla")
            return renderView(view, scale: scale)

        case "trainer_select", "shot4":
            // Scene 4: Live Zero-Restart Trainer & Direct Stage Selector Control Window
            let stage = ZombieAndStageCatalog.stagesById["ody_11"]!
            let trainer = TrainerState(
                infiniteSun: true, infiniteCoins: true, infiniteDiamonds: false,
                noCooldown: true, unlockAllUltimateRecipes: true,
                invinciblePlants: true, oneHitKill: false, autoCollect: true,
                gameSpeedMultiplier: 2
            )
            let engine = BattleEngine(stage: stage, trainer: trainer)
            _ = trainer.hasAnyActiveCheat
            let view = TrainerPanelView(engine: engine)
            view.selectedModeTab = .odyssey
            return renderView(view, scale: scale)

        case "izombie":
            let stage = ZombieAndStageCatalog.stagesById["iz_02"]!
            let engine = BattleEngine(stage: stage)
            engine.selectedDeckIndex = 1 // cherry_shooter_zombie
            engine.spawnZombie(specId: "wallnut_bucket_zombie", row: 1, x: 4.8)
            engine.spawnZombie(specId: "cherry_shooter_zombie", row: 0, x: 6.2)
            for _ in 0..<50 { engine.step(dt: 1.0 / 60.0) }
            let view = LawnBattleView(engine: engine)
            view.hoverCell = (row: 2, col: 6)
            return renderView(view, scale: scale)

        default:
            return nil
        }
    }

    private static func placeDirect(_ engine: BattleEngine, row: Int, col: Int, id: String, carrier: String? = nil, shell: String? = nil) {
        if let carrier {
            let saved = engine.deckIds
            engine.SelectAndForcePlant(plantId: carrier, row: row, col: col)
            _ = saved
        }
        engine.SelectAndForcePlant(plantId: id, row: row, col: col)
        if let shell {
            engine.SelectAndForcePlant(plantId: shell, row: row, col: col)
        }
    }
}

extension BattleEngine {
    /// Helper for setting up showcase scenes cleanly through public APIs
    public func SelectAndForcePlant(plantId: String, row: Int, col: Int) {
        let prevInf = trainer.infiniteSun
        let prevCD = trainer.noCooldown
        let prevUlt = trainer.unlockAllUltimateRecipes
        trainer.infiniteSun = true
        trainer.noCooldown = true
        trainer.unlockAllUltimateRecipes = true

        // Temporarily ensure plantId is in deck[0] or use direct synthesis
        let tempDeck = [plantId] + deckIds
        let oldDeck = deckIds
        setCustomDeck(tempDeck)
        selectedDeckIndex = 0
        _ = performActionAt(row: row, col: col)
        setCustomDeck(oldDeck)

        trainer.infiniteSun = prevInf
        trainer.noCooldown = prevCD
        trainer.unlockAllUltimateRecipes = prevUlt
    }

    public func setCustomDeck(_ newDeck: [String]) {
        // Keep deck & cooldowns aligned
        var cds = Array(repeating: 0.0, count: newDeck.count)
        for i in 0..<min(cardCooldowns.count, cds.count) {
            cds[i] = cardCooldowns[i]
        }
        self.replaceDeck(newDeck, cooldowns: cds)
    }
}
