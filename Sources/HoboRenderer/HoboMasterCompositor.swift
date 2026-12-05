import AppKit
import CoreGraphics
import Foundation
import HoboCore
import HoboWorld
import ImageIO
import UniformTypeIdentifiers

public enum HoboMasterCompositor {
    /// Renders a complete 600x470 logical frame into an arbitrary scaled CGContext (bottom-left CoreGraphics standard),
    /// flipping internally so all sub-renderers use top-left (0,0) -> (600,470) Flash coordinates.
    public static func renderFrame(
        in rawContext: CGContext,
        pixelSize: CGSize,
        state: HoboGameState,
        world: HoboCampaignCatalog,
        highScores: [HoboHighScoreEntry] = []
    ) {
        rawContext.saveGState()
        rawContext.interpolationQuality = state.highQualityVector ? .high : .medium
        rawContext.setAllowsAntialiasing(state.highQualityVector)
        rawContext.setShouldAntialias(state.highQualityVector)

        let scaleX = pixelSize.width / CGFloat(HoboConstants.logicalWidth)
        let scaleY = pixelSize.height / CGFloat(HoboConstants.logicalHeight)
        rawContext.translateBy(x: 0, y: pixelSize.height)
        rawContext.scaleBy(x: scaleX, y: -scaleY)

        let sectionIdx = min(max(0, state.sectionIndex), max(0, world.sections.count - 1))
        let currentSection = world.sections.isEmpty ? nil : world.sections[sectionIdx]

        switch state.screenMode {
        case .playing:
            if let currentSection {
                HoboStreetBackdropRenderer.renderSectionBackdrop(
                    in: rawContext,
                    section: currentSection,
                    cameraX: state.cameraX,
                    frameTick: state.frameTick
                )
            }
            HoboCharacterAndFXRenderer.renderWorldEntities(in: rawContext, state: state)
            HoboUIRenderer.renderGameplayHUD(in: rawContext, state: state)

        case .pausedCombos, .checkpointCard, .gameOver:
            if let currentSection {
                HoboStreetBackdropRenderer.renderSectionBackdrop(
                    in: rawContext,
                    section: currentSection,
                    cameraX: state.cameraX,
                    frameTick: state.frameTick
                )
            }
            HoboCharacterAndFXRenderer.renderWorldEntities(in: rawContext, state: state)
            HoboUIRenderer.renderScreenOverlay(in: rawContext, state: state, highScores: highScores)

        case .title, .credits, .difficultySelect, .introCutscene, .endingCutscene, .congratsSuperhobo:
            HoboUIRenderer.renderScreenOverlay(in: rawContext, state: state, highScores: highScores)
        }

        rawContext.restoreGState()
    }

    public static func renderOffscreenPNG(
        state: HoboGameState,
        world: HoboCampaignCatalog,
        highScores: [HoboHighScoreEntry] = [],
        scale: CGFloat = 2.0,
        to destinationURL: URL
    ) throws {
        let width = max(1, Int((CGFloat(HoboConstants.logicalWidth) * scale).rounded()))
        let height = max(1, Int((CGFloat(HoboConstants.logicalHeight) * scale).rounded()))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "HoboMasterCompositor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate offscreen CGContext"])
        }

        renderFrame(
            in: ctx,
            pixelSize: CGSize(width: width, height: height),
            state: state,
            world: world,
            highScores: highScores
        )

        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "HoboMasterCompositor", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGImage"])
        }
        try writePNG(cgImage: cgImage, to: destinationURL)
    }

    public static func renderIconPNG(size: Int, to destinationURL: URL) throws {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "HoboMasterCompositor", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate icon CGContext"])
        }
        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
        HoboMasterArtwork.renderAppIcon(in: ctx, size: CGFloat(size))
        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "HoboMasterCompositor", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to create icon CGImage"])
        }
        try writePNG(cgImage: cgImage, to: destinationURL)
    }

    public static func renderContainerAssets(
        to directoryURL: URL,
        world: HoboCampaignCatalog
    ) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        // 1. Cover Art (600x800 @1x = 600x800 or @2x 1200x1600 -> crisp 900x1200)
        try renderCustomCanvas(size: CGSize(width: 900, height: 1200), to: directoryURL.appendingPathComponent("cover.png")) { ctx, sz in
            HoboMasterArtwork.renderCoverArt(in: ctx, size: sz)
        }

        // 2. Hero Banner (1600x680)
        try renderCustomCanvas(size: CGSize(width: 1600, height: 680), to: directoryURL.appendingPathComponent("hero.png")) { ctx, sz in
            HoboMasterArtwork.renderHeroBanner(in: ctx, size: sz)
        }

        // 3. Four @2x Retina In-Game Action Screenshots (shot1.png .. shot4.png)
        let scenes: [(String, HoboGameState)] = [
            ("shot1.png", buildShowcaseState(scene: "section1_brawl", world: world)),
            ("shot2.png", buildShowcaseState(scene: "section2_park_combo", world: world)),
            ("shot3.png", buildShowcaseState(scene: "section3_nightclub", world: world)),
            ("shot4.png", buildShowcaseState(scene: "section4_dumptruck", world: world))
        ]
        for (name, st) in scenes {
            try renderOffscreenPNG(
                state: st,
                world: world,
                scale: 2.0,
                to: directoryURL.appendingPathComponent(name)
            )
        }
    }

    public static func buildShowcaseState(scene: String, world: HoboCampaignCatalog) -> HoboGameState {
        let safeSections = world.sections
        guard !safeSections.isEmpty else { return HoboGameState(screenMode: .title) }

        switch scene {
        case "title":
            var s = HoboGameState(screenMode: .title)
            s.frameTick = 48
            return s

        case "difficulty":
            var s = HoboGameState(screenMode: .difficultySelect)
            s.passwordBuffer = "HOTDOGS"
            s.frameTick = 30
            return s

        case "intro":
            var s = HoboGameState(screenMode: .introCutscene)
            s.cutsceneBeatIndex = 2
            s.frameTick = 40
            return s

        case "combos", "pause":
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: 0,
                difficulty: .normal,
                allCombosUnlocked: true,
                blueprint: safeSections[0],
                persistedCombos: Set(HoboComboID.allCases)
            )
            s.screenMode = .pausedCombos
            s.frameTick = 60
            return s

        case "checkpoint":
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: 0,
                difficulty: .normal,
                allCombosUnlocked: false,
                blueprint: safeSections[0],
                persistedCombos: [.spitAAS, .snotSSA]
            )
            s.screenMode = .checkpointCard
            s.unlockedCheckpointPassword = "HOTDOGS"
            s.frameTick = 36
            return s

        case "section1", "section1_brawl":
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: 0,
                difficulty: .normal,
                allCombosUnlocked: false,
                blueprint: safeSections[0],
                persistedCombos: [.spitAAS, .snotSSA]
            )
            s.screenMode = .playing
            s.cameraX = 320
            s.player.x = 465
            s.player.groundY = 372
            s.player.moveState = .bellyStrike4
            s.player.moveTimer = 0.14
            s.player.moveDuration = 0.30
            s.frameTick = 96
            s.newlyUnlockedComboBanner = .spitAAS
            s.comboBannerTimer = 1.6
            let cop = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .beatCop, offsetX: 525, groundY: 374, startsHostile: true, variantSeed: 1),
                difficulty: .normal,
                nextID: 901
            )
            var garbageman = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .wasteCollector, offsetX: 615, groundY: 405, initialProp: .trashCan, startsHostile: true, variantSeed: 2),
                difficulty: .normal,
                nextID: 902
            )
            garbageman.hp = garbageman.maxHP * 0.65
            var punk = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .bartKid, offsetX: 390, groundY: 342, startsHostile: true, variantSeed: 3),
                difficulty: .normal,
                nextID: 903
            )
            punk.aiState = .hurt
            s.enemies = [punk, cop, garbageman]
            s.props.append(HoboPropState(id: 950, kind: .trashCan, x: 580, groundY: 335))
            s.props.append(HoboPropState(id: 951, kind: .glassBottle, x: 430, groundY: 425))
            s.particles.append(HoboFXParticle(id: 980, kind: .hitStarPow, x: 505, y: 315, scale: 1.15, maxLifetime: 0.5, label: "POW!"))
            s.targetHUD = HoboTargetHUDInfo(archetype: .beatCop, hp: cop.hp * 0.55, maxHP: cop.maxHP, expression: .hurt)
            return s

        case "section2", "section2_park_combo":
            let idx = min(1, safeSections.count - 1)
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: idx,
                difficulty: .normal,
                allCombosUnlocked: false,
                blueprint: safeSections[idx],
                persistedCombos: [.spitAAS, .snotSSA, .belchAS, .fartSA]
            )
            s.screenMode = .playing
            s.cameraX = 1150
            s.player.x = 1320
            s.player.groundY = 382
            s.player.moveState = .combo(.belchAS)
            s.player.moveTimer = 0.18
            s.player.moveDuration = 0.45
            s.frameTick = 140
            var boss = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .bossBusinessman, offsetX: 1410, groundY: 384, startsHostile: true, variantSeed: 4),
                difficulty: .normal,
                nextID: 910
            )
            boss.aiState = .disgustedStun
            boss.hp = boss.maxHP * 0.62
            let jogger = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .femaleJogger, offsetX: 1510, groundY: 348, startsHostile: true, variantSeed: 5),
                difficulty: .normal,
                nextID: 911
            )
            s.enemies = [jogger, boss]
            s.projectiles.append(HoboProjectileState(
                id: 960,
                kind: .belchCloud,
                x: 1378,
                groundY: 382,
                zHeight: 42,
                vx: 85,
                radius: 44,
                damage: 21,
                stunDuration: 1.7,
                remainingTime: 0.4,
                facingRight: true
            ))
            s.targetHUD = HoboTargetHUDInfo(archetype: .bossBusinessman, hp: boss.hp, maxHP: boss.maxHP, expression: .disgusted)
            return s

        case "section3", "section3_nightclub":
            let idx = min(2, safeSections.count - 1)
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: idx,
                difficulty: .normal,
                allCombosUnlocked: true,
                blueprint: safeSections[idx],
                persistedCombos: Set(HoboComboID.allCases)
            )
            s.screenMode = .playing
            s.cameraX = 1780
            s.player.x = 1920
            s.player.groundY = 388
            s.player.moveState = .combo(.vomitASA)
            s.player.moveTimer = 0.22
            s.player.moveDuration = 0.55
            s.showGoArrow = true
            s.frameTick = 180
            var angryCop = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .bossAngryCop, offsetX: 2065, groundY: 390, startsHostile: true, variantSeed: 7),
                difficulty: .normal,
                nextID: 920
            )
            angryCop.aiState = .disgustedStun
            angryCop.hp = angryCop.maxHP * 0.48
            let bouncer = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .bouncer, offsetX: 2145, groundY: 356, startsHostile: true, variantSeed: 8),
                difficulty: .normal,
                nextID: 921
            )
            s.enemies = [bouncer, angryCop]
            s.projectiles.append(HoboProjectileState(
                id: 961,
                kind: .vomitStream,
                x: 2005,
                groundY: 388,
                zHeight: 44,
                vx: 220,
                radius: 56,
                damage: 34,
                stunDuration: 2.35,
                remainingTime: 0.45,
                facingRight: true
            ))
            s.targetHUD = HoboTargetHUDInfo(archetype: .bossAngryCop, hp: angryCop.hp, maxHP: angryCop.maxHP, expression: .disgusted)
            return s

        case "section4", "section4_dumptruck":
            let idx = min(3, safeSections.count - 1)
            var s = HoboCombatEngine.makeInitialState(
                sectionIndex: idx,
                difficulty: .normal,
                allCombosUnlocked: true,
                blueprint: safeSections[idx],
                persistedCombos: Set(HoboComboID.allCases)
            )
            s.screenMode = .playing
            s.cameraX = 1280
            s.player.x = 1425
            s.player.groundY = 406
            s.player.carryingProp = .trashCan
            s.player.moveState = .walk
            s.frameTick = 220
            var truck = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .bossCityDumpTruck, offsetX: 1645, groundY: 376, startsHostile: true, variantSeed: 9),
                difficulty: .normal,
                nextID: 930
            )
            truck.aiState = .truckRamming
            truck.facingRight = false
            truck.hp = truck.maxHP * 0.54
            let riot = HoboEnemyAndPropAI.makeEnemyInstance(
                spawn: HoboEnemySpawnSpec(archetype: .riotCop, offsetX: 1515, groundY: 424, startsHostile: true, variantSeed: 10),
                difficulty: .normal,
                nextID: 931
            )
            s.enemies = [truck, riot]
            s.particles.append(HoboFXParticle(id: 985, kind: .truckSmoke, x: 1715, y: 270, scale: 1.3, maxLifetime: 0.8))
            s.particles.append(HoboFXParticle(id: 986, kind: .hitStarSmack, x: 1545, y: 310, scale: 1.2, maxLifetime: 0.5, label: "CLANG!"))
            s.targetHUD = HoboTargetHUDInfo(archetype: .bossCityDumpTruck, hp: truck.hp, maxHP: truck.maxHP, expression: .shocked)
            return s

        case "ending":
            var s = HoboGameState(screenMode: .endingCutscene)
            s.cutsceneBeatIndex = 3
            s.frameTick = 90
            return s

        case "superhobo":
            var s = HoboGameState(screenMode: .congratsSuperhobo)
            s.score = 18450
            s.frameTick = 60
            return s

        case "gameover":
            var s = HoboGameState(screenMode: .gameOver)
            s.sectionIndex = 2
            s.frameTick = 45
            return s

        default:
            return HoboGameState(screenMode: .title)
        }
    }

    private static func renderCustomCanvas(
        size: CGSize,
        to destinationURL: URL,
        drawBlock: (CGContext, CGSize) -> Void
    ) throws {
        let width = max(1, Int(size.width.rounded()))
        let height = max(1, Int(size.height.rounded()))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "HoboMasterCompositor", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate custom CGContext"])
        }
        drawBlock(ctx, size)
        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "HoboMasterCompositor", code: 6, userInfo: [NSLocalizedDescriptionKey: "Failed to make custom CGImage"])
        }
        try writePNG(cgImage: cgImage, to: destinationURL)
    }

    private static func writePNG(cgImage: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "HoboMasterCompositor", code: 7, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(domain: "HoboMasterCompositor", code: 8, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG write"])
        }
    }
}
