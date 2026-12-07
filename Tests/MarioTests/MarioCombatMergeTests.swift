import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioCombatCatalog

@Suite("Mario Combat 6-SWF Merge & Extended Live Cheats Tests")
struct MarioCombatMergeTests {

    @Test("All 6 Mario Combat editions and 12 offline SWF SHA-256 hashes verify cleanly")
    func verifySixMarioCombatEditionsAndHashes() throws {
        let root = try CombatResources.directory()
        let editions = try GameCatalog.load(from: root)
        #expect(editions.count == 6)

        let expectedIDs = [
            "mario-combat",
            "mario-combat-deluxe",
            "super-smash-flash",
            "mario-remix-boss",
            "super-mario-rampage",
            "gangster-bros"
        ]
        #expect(editions.map(\.id) == expectedIDs)

        for ed in editions {
            #expect(!ed.title.isEmpty)
            #expect(!ed.titleZh.isEmpty)
            #expect(!ed.controls.isEmpty)
            #expect(!ed.combos.isEmpty)
            #expect(!ed.gamepad.isEmpty)
            #expect(ed.width >= 500 && ed.height >= 300)
            #expect(ed.fps >= 12.0)

            let coverURL = root.appendingPathComponent(ed.cover)
            #expect(FileManager.default.fileExists(atPath: coverURL.path), "Missing cover frame for \(ed.id)")
        }

        // Verify offline Ruffle WASM & bridge files exist inside OriginalPlayer
        for rel in ["index.html", "host.js", "audio-bridge.js", "gamepad.js", "player/ruffle.js"] {
            #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(rel).path), "Missing \(rel)")
        }
        let playerContents = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("player").path)
        #expect(playerContents.contains { $0.hasSuffix(".wasm") })

        // Verify all 12 SWF SHA-256 digests
        let validatedLines = try GameCatalog.validate(root: root)
        #expect(validatedLines.count == 12)
    }

    @Test("Extended cheats: High Jump, Super Speed, Max Coins 99, Starman/Fire Flower summons & Projectile Starman kill")
    func verifyExtendedLiveCheatsAndSummons() throws {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        sim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)

        // 1. High Jump & Super Speed boost jump height and sprint travel
        let baseSim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        baseSim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
        let startY = baseSim.currentSnapshot.mario.y
        let startX = baseSim.currentSnapshot.mario.x
        var baseMinY = startY
        for f in 0..<40 {
            _ = baseSim.step(input: f < 20 ? [.right, .run, .jump] : [.right, .run])
            baseMinY = min(baseMinY, baseSim.currentSnapshot.mario.y)
        }

        #expect(sim.toggleHighJump() == true)
        #expect(sim.toggleSuperSpeed() == true)
        var boostMinY = startY
        for f in 0..<40 {
            _ = sim.step(input: f < 20 ? [.right, .run, .jump] : [.right, .run])
            boostMinY = min(boostMinY, sim.currentSnapshot.mario.y)
        }
        #expect((startY - boostMinY) > (startY - baseMinY) + 14.0)
        #expect((sim.currentSnapshot.mario.x - startX) > (baseSim.currentSnapshot.mario.x - startX) + 18.0)

        // 2. Instant Max Coins 99 + Starman & Fire Flower summons
        let scoreBeforeCoins = sim.currentSnapshot.score
        let coinsAfter = sim.fillCoinsToMax()
        #expect(coinsAfter == 99)
        #expect(sim.currentSnapshot.coins == 99)
        #expect(sim.currentSnapshot.score >= scoreBeforeCoins + 2000)

        #expect(sim.spawnStarmanItem() == true)
        #expect(sim.spawnFireFlowerItem() == true)
        #expect(sim.currentSnapshot.items.contains { $0.alive && $0.kind == .starman })
        #expect(sim.currentSnapshot.items.contains { $0.alive && $0.kind == .fireFlower })

        // 3. Starman Invincible destroys enemy Hammers & Bowser Flames on contact without harming Mario
        let castleSim = GameSimulation(levels: levels, startingLevel: .w8_4, topScore: 0)
        castleSim.jumpToStage(.w8_4, preserveTrainer: false, skipIntro: true)
        _ = castleSim.toggleStarmanInvincible()
        var projState = castleSim.exportSavedState()
        let mx = projState.mario.x
        let my = projState.mario.y
        projState.projectiles = [
            ProjectileEntity(id: 501, kind: .hammer, x: mx + 2, y: my + 2, vx: -1.0, vy: 0, alive: true),
            ProjectileEntity(id: 502, kind: .bowserFlame, x: mx + 2, y: my + 4, vx: -1.2, vy: 0, targetY: my + 4, alive: true)
        ]
        castleSim.restoreState(projState)
        for _ in 0..<6 {
            _ = castleSim.step(input: [])
        }
        #expect(castleSim.currentSnapshot.sceneMode == .playing)
        #expect(castleSim.currentSnapshot.projectiles.filter(\.alive).isEmpty)

        // 4. Legacy 5-field TrainerConfig JSON backward compatibility
        let legacyJSON = """
        {"infiniteLives":true,"keepBestPowerUp":true,"starmanInvincible":false,"continuousJump":true,"freezeTimer":false}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(TrainerConfig.self, from: legacyJSON)
        #expect(decoded.infiniteLives == true)
        #expect(decoded.keepBestPowerUp == true)
        #expect(decoded.continuousJump == true)
        #expect(decoded.highJump == false)
        #expect(decoded.superSpeed == false)
        #expect(decoded.activeCount == 3)
    }

    @Test("All cheats OFF preserves 100% bit-identical 1985 256x240 pixel output")
    func verifyZeroHUDPollutionWhenAllCheatsOff() {
        let levels = MarioLevelRegistry.levelMap()
        let renderer = NESFrameRenderer()

        let pureSim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 50_000)
        pureSim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
        let purePixels = renderer.render(snapshot: pureSim.currentSnapshot).pixels

        let cheatSim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 50_000)
        cheatSim.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
        _ = cheatSim.toggleStarmanInvincible()
        _ = cheatSim.toggleHighJump()
        _ = cheatSim.toggleSuperSpeed()
        let cheatPixels = renderer.render(snapshot: cheatSim.currentSnapshot).pixels
        #expect(cheatPixels != purePixels)

        cheatSim.disableAllCheats()
        cheatSim.currentSnapshot.trainerToastText = ""
        let restoredPixels = renderer.render(snapshot: cheatSim.currentSnapshot).pixels
        #expect(restoredPixels == purePixels)
    }
}
