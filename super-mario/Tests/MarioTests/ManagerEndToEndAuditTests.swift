import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@Suite("SMB 1985 Flagship End-to-End Authenticity & Parity Gatekeeper")
struct ManagerEndToEndAuditTests {

    @Test("Exact NES 2C02 Hardware Hex Palette & 1985 Nintendo 7px CHR-ROM Font")
    func verifyNES2C02PaletteAndFont() {
        #expect(NESPalette.skyBlue == NESColor.hex(0x5C94FC))
        #expect(NESPalette.nightBlack == NESColor.hex(0x000000))
        #expect(NESPalette.underwaterBlue == NESColor.hex(0x2038EC))
        #expect(NESPalette.brickRed == NESColor.hex(0xC84C0C))
        #expect(NESPalette.brickHighlight == NESColor.hex(0xFCBCB0))
        #expect(NESPalette.pipeGreen == NESColor.hex(0x00A800))
        #expect(NESPalette.pipeLightGreen == NESColor.hex(0x80D010))
        #expect(NESPalette.marioRed == NESColor.hex(0xD82800))
        #expect(NESPalette.marioBrown == NESColor.hex(0x887000))
        #expect(NESPalette.marioSkin == NESColor.hex(0xFCA044))
        #expect(NESPalette.pureWhite == NESColor.hex(0xFCFCFC))

        var questionColors = Set<UInt32>()
        for f in 0..<96 {
            questionColors.insert(NESPalette.questionGold(frame: f))
        }
        #expect(questionColors.contains(NESColor.hex(0xFCA044)))
        #expect(questionColors.contains(NESColor.hex(0xE45C10)))
        #expect(questionColors.contains(NESColor.hex(0xAC7C00)))

        // Verify authentic 1985 Nintendo '0' glyph (oval with chamfer, NO IBM PC internal slash 0x6E/0x76!)
        let zeroRows = NESBitmapFont.glyphRows(for: "0")
        #expect(zeroRows == [0x38, 0x4C, 0xC6, 0xC6, 0xC6, 0x64, 0x38, 0x00])
        // Verify authentic 1985 Nintendo 1px multiplication cross '×'
        let crossRows = NESBitmapFont.glyphRows(for: "×")
        #expect(crossRows == [0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00])
        // Verify 176x88 authentic 3-color title banner
        let logo = SMBTitleAndEndingArt.titleLogoBanner()
        #expect(logo.width == 176 && logo.height == 88)
        let logoOpaque = Set(logo.pixels.filter { $0 != 0 })
        #expect(logoOpaque.count == 3, "1985 Title Banner must obey strict 3-color NES background sub-palette")
    }

    @Test("Zero Solid-Block Placeholder Sprites & 3-Color Hardware Discipline Across Mario, Enemies, and Tiles")
    func verifyDetailedPixelSprites() {
        for form in [MarioForm.small, .superMario, .fire] {
            for pose in [MarioPose.idle, .walk1, .walk2, .walk3, .skid, .jump, .dead] {
                let sp = MarioSpriteAtlas.sprite(form: form, pose: pose, starPhase: nil)
                let unique = Set(sp.pixels)
                #expect(unique.contains(0), "Mario \(form) \(pose) must have transparent background pixels")
                #expect(unique.count == 4, "Mario \(form) \(pose) must obey strict 3-color + transparent NES 2C02 sprite limit (got \(unique.count - 1) opaque colors)")
            }
        }

        // Fire Mario must use cream/white overalls+cap and red shirt/boots/hair
        let fireIdle = MarioSpriteAtlas.sprite(form: .fire, pose: .idle, starPhase: nil)
        let fireOpaque = Set(fireIdle.pixels.filter { $0 != 0 })
        #expect(fireOpaque.contains(NESPalette.marioRed))
        #expect(fireOpaque.contains(NESPalette.marioSkin))

        for kind in EnemyKind.allCases {
            let dummy = EnemyEntity(id: 1, kind: kind, x: 64, y: 160)
            let sp = EnemyAndTileSprites.enemySprite(enemy: dummy, theme: .overworld, frame: 0)
            let opaqueColors = Set(sp.pixels.filter { $0 != 0 })
            #expect(opaqueColors.count >= 2, "Enemy \(kind) must be detailed pixel art, not a monochrome rectangle")
        }

        for tile in [TileKind.ground, .brick, .questionCoin, .usedBlock, .pipeTopLeft, .hardBlock, .castleBrick] {
            let sp = EnemyAndTileSprites.tileSprite(kind: tile, theme: .overworld, frame: 0)
            let unique = Set(sp.pixels)
            #expect(unique.count >= 2, "Tile \(tile) must have pixel shading/mortar detail")
        }
    }

    @Test("Default Smooth Bidirectional Camera Backtracking, Non-Respawning Killed Enemies & Optional 1985 Lock")
    func verifyBidirectionalCameraBacktrackingAndEnemyPersistence() {
        let map = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: map, startingLevel: .w1_1)
        #expect(sim.classicOneWayCamera == false, "Smooth bidirectional camera must be enabled by default")

        sim.warpToLevel(.w1_1, preserveForm: false)
        // Stomp first Goomba near col 22 and sprint forward past x = 640 (cameraX > 500)
        var killedFirstGoomba = false
        for f in 0..<260 {
            var inp: InputButtons = [.right, .run]
            // Hop to stomp Goomba or clear pipe at col 28 / 38
            if (72..<90).contains(f) || (145..<168).contains(f) || (205..<230).contains(f) {
                inp.insert(.jump)
            }
            _ = sim.step(input: inp)
            if sim.currentSnapshot.enemies.contains(where: { $0.phase == .squished }) {
                killedFirstGoomba = true
            }
        }
        let peakX = sim.currentSnapshot.mario.x
        let peakCamX = sim.currentSnapshot.cameraX
        #expect(peakX > 450.0 && peakCamX > 300.0, "Mario must advance rightward scrolling camera forward (peakX=\(peakX), peakCamX=\(peakCamX))")

        // Now run ALL THE WAY BACK LEFT to stage origin x = 0..24!
        for f in 0..<320 {
            var inp: InputButtons = [.left, .run]
            // Jump back over pipes at col 38 / 28
            if (30..<54).contains(f) || (95..<120).contains(f) || (160..<184).contains(f) {
                inp.insert(.jump)
            }
            _ = sim.step(input: inp)
            if sim.currentSnapshot.mario.x <= 16.0 {
                break
            }
        }
        #expect(sim.currentSnapshot.mario.x < 48.0, "Mario must smoothly walk all the way back to start of World 1-1 (got x=\(sim.currentSnapshot.mario.x))")
        #expect(sim.currentSnapshot.cameraX == 0.0, "Camera must smoothly scroll all the way back to 0.0 (got cameraX=\(sim.currentSnapshot.cameraX))")
        if killedFirstGoomba {
            let goombasNear22 = sim.currentSnapshot.enemies.filter { $0.alive && $0.kind == .goomba && abs($0.x - 22.0 * 16.0) < 80.0 }
            #expect(goombasNear22.isEmpty, "Previously killed Goomba must NOT resurrect when backtracking")
        }

        // Verify optional 1985 one-way camera lock still works when explicitly toggled ON
        sim.setClassicOneWayCamera(true)
        for _ in 0..<120 {
            _ = sim.step(input: [.right, .run])
        }
        // Let 1985 rightward momentum settle to rest (vx == 0) before testing leftward run
        for _ in 0..<65 {
            _ = sim.step(input: [])
        }
        let lockedCam = sim.currentSnapshot.cameraX
        #expect(lockedCam > 80.0)
        for _ in 0..<90 {
            _ = sim.step(input: [.left, .run])
        }
        #expect(sim.currentSnapshot.cameraX == lockedCam, "When classicOneWayCamera is ON, cameraX must not scroll left")
        #expect(sim.currentSnapshot.mario.x >= lockedCam - 0.01, "When classicOneWayCamera is ON, Mario cannot walk left of cameraX")
    }

    @Test("Super Mario Brick-Shatter Downward Rebound & Sprinting Across 1-Tile Gaps")
    func verifySuperBrickBreakReboundAndSingleTileGapSprint() {
        var b = LevelBuilder(id: .w1_1, theme: .overworld, scenery: .none, widthCols: 64, startCol: 3.0, startRow: 12.0)
        b.fillGround()
        b.set(.brick, col: 6, row: 9)
        b.cutPit(cols: 16...16) // Classic 1-tile (16px) gap
        b.addGoalFlagAndCastle(flagCol: 50, castleCol: 54)
        let map: [LevelID: LevelDefinition] = [.w1_1: b.build()]

        let sim = GameSimulation(levels: map, startingLevel: .w1_1)
        sim.warpToLevel(.w1_1)
        var st = sim.exportSavedState()
        st.mario.form = .superMario
        st.mario.x = 6.0 * 16.0
        st.mario.y = 176.0 // Super Mario (height 32) standing on row 13 (y=208)
        st.mario.onGround = true
        sim.restoreState(st)

        // Jump straight into brick at (col 6, row 9)
        var brokeBrick = false
        var vyRightAfterBreak: Double = -999
        for f in 0..<24 {
            let out = sim.step(input: f < 16 ? [.jump] : [])
            if out.soundEffects.contains(.breakBlock) {
                brokeBrick = true
                vyRightAfterBreak = sim.currentSnapshot.mario.vy
                break
            }
        }
        #expect(brokeBrick, "Super Mario jumping under a brick must shatter it")
        #expect(vyRightAfterBreak > 0.0, "Shattering a brick must rebound Mario downward (vy > 0), got \(vyRightAfterBreak)")

        // Now land and sprint straight across the 1-tile gap at col 16 WITHOUT pressing jump!
        for _ in 0..<30 { _ = sim.step(input: []) }
        for _ in 0..<115 {
            _ = sim.step(input: [.right, .run])
        }
        #expect(sim.currentSnapshot.sceneMode == .playing, "Sprinting across a 1-tile gap must not kill Mario")
        #expect(sim.currentSnapshot.mario.x > 19.0 * 16.0, "Mario must sprint smoothly across a 1-tile gap without snagging on the far lip (got x=\(sim.currentSnapshot.mario.x))")
    }

    @Test("1985 Frame Renderer Authenticity: Title HUD Blank Timer, Underwater Sky Band & Clean Pause")
    func verifyFrameRendererAuthenticityDetails() {
        let map = MarioLevelRegistry.levelMap()
        let renderer = NESFrameRenderer()

        // 1. Title screen: timer digits area (x=208..231, y=24..30) must be pure skyBlue (blank)
        let simTitle = GameSimulation(levels: map, startingLevel: .w1_1)
        let titleFB = renderer.render(snapshot: simTitle.currentSnapshot)
        for y in 24...30 {
            for x in 208...231 {
                #expect(titleFB.pixel(x: x, y: y) == NESPalette.skyBlue, "Title screen must not display countdown digits under TIME at (\(x),\(y))")
            }
        }

        // 2. Clean 1985 Pause (empty pauseMenuItems): zero full-screen darkening box!
        simTitle.warpToLevel(.w1_1)
        simTitle.pauseMenuItems = []
        simTitle.togglePause()
        #expect(simTitle.currentSnapshot.sceneMode == .paused)
        let cleanPauseFB = renderer.render(snapshot: simTitle.currentSnapshot)
        #expect(cleanPauseFB.pixel(x: 8, y: 8) == NESPalette.skyBlue, "Clean 1985 pause must preserve pure #5C94FC sky without dimming")

        // 3. Underwater World 2-2: top HUD air band (y=8) is skyBlue, deep water (y=120) is underwaterBlue
        let simWater = GameSimulation(levels: map, startingLevel: .w2_2)
        simWater.warpToLevel(.w2_2)
        let waterFB = renderer.render(snapshot: simWater.currentSnapshot)
        #expect(waterFB.pixel(x: 8, y: 8) == NESPalette.skyBlue, "Underwater World 2-2 HUD band (y=0..31) must be overworld skyBlue above waves")
        #expect(waterFB.pixel(x: 8, y: 120) == NESPalette.underwaterBlue, "Underwater World 2-2 body must be underwaterBlue")
    }

    @Test("World 1-1 1:1 Landmark Precision & All 32 Levels Distinct & Verifiable")
    func verifyAll32LevelsAndWorld1_1Landmarks() {
        let all = MarioLevelRegistry.allLevels()
        #expect(all.count == 32)
        let codes = all.map(\.id.code)
        #expect(codes == LevelID.all32.map(\.code))

        var signatures = Set<String>()
        for lvl in all {
            let sig = "\(lvl.theme.rawValue):\(lvl.widthCols):" + lvl.tiles.map { String($0.rawValue) }.joined(separator: ",")
            signatures.insert(sig)
        }
        #expect(signatures.count == 32, "Every one of the 32 levels must have a unique layout (found \(signatures.count))")

        let w1_1 = MarioLevelRegistry.level(for: .w1_1)
        #expect(w1_1.widthCols >= 208)
        #expect(w1_1.tileAt(col: 16, row: 9) == .questionCoin)
        #expect(w1_1.tileAt(col: 21, row: 9) == .questionPowerUp)
        #expect(w1_1.tileAt(col: 22, row: 5) == .questionCoin)
        #expect(w1_1.tileAt(col: 28, row: 11) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 38, row: 10) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 46, row: 9) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 57, row: 9) == .pipeTopLeft)
        let hasHiddenOneUpAt64 = (7...10).contains { r in w1_1.tileAt(col: 64, row: r) == .hiddenOneUp }
        #expect(hasHiddenOneUpAt64, "World 1-1 must have hidden 1-UP mushroom at col 64")
        #expect(!w1_1.subAreas.isEmpty, "World 1-1 must include underground coin room subArea")
        #expect(w1_1.pipes.contains { $0.entryDirection == .down && (56...58).contains($0.col) })
        #expect(w1_1.flagpoleCol != nil && w1_1.castleCol != nil)

        let w1_2 = MarioLevelRegistry.level(for: .w1_2)
        let all12Pipes = w1_2.pipes + w1_2.subAreas.flatMap(\.pipes)
        let warpWorlds12 = Set(all12Pipes.compactMap(\.warpWorld))
        #expect(warpWorlds12.isSuperset(of: [2, 3, 4]), "World 1-2 must have Warp Zone pipes to Worlds 4, 3, 2")

        #expect(MarioLevelRegistry.level(for: .w2_2).theme == .underwater)
        #expect(!MarioLevelRegistry.level(for: .w4_4).mazeCheckpoints.isEmpty)
        #expect(!MarioLevelRegistry.level(for: .w7_4).mazeCheckpoints.isEmpty)
        let w8_4 = MarioLevelRegistry.level(for: .w8_4)
        #expect(w8_4.enemies.contains { $0.kind == .bowser })
        #expect(w8_4.enemies.contains { $0.kind == .princess })

        let reports = LevelVerifier.verifyAll()
        #expect(reports.count == 32)
        for rep in reports {
            #expect(rep.passed, "Level \(rep.levelCode) failed verification: \(rep.issues)")
        }
    }

    @Test("1985 Variable Jump, Skid Physics & NES 2A03 Headless Audio Verification")
    func verifyPhysicsAndAudio() {
        let map = MarioLevelRegistry.levelMap()

        let simTap = GameSimulation(levels: map, startingLevel: .w1_1)
        simTap.warpToLevel(.w1_1)
        var minTapY = simTap.currentSnapshot.mario.y
        for f in 0..<45 {
            simTap.step(input: f < 3 ? [.jump] : [])
            minTapY = min(minTapY, simTap.currentSnapshot.mario.y)
        }

        let simHold = GameSimulation(levels: map, startingLevel: .w1_1)
        simHold.warpToLevel(.w1_1)
        var minHoldY = simHold.currentSnapshot.mario.y
        for f in 0..<45 {
            simHold.step(input: f < 24 ? [.jump] : [])
            minHoldY = min(minHoldY, simHold.currentSnapshot.mario.y)
        }
        #expect(minHoldY < minTapY - 12.0, "Holding Jump must reach noticeably higher peak than tapping Jump")

        let audioReports = NESAudioEngine.verifyAllAudioHeadless()
        #expect(audioReports.count >= 25, "Must verify full set of BGM tracks and SFX")
        for rep in audioReports {
            #expect(rep.passed, "Audio \(rep.name) failed headless check: rms=\(rep.rmsAmplitude), peak=\(rep.peakAmplitude), clipped=\(rep.clippedSamples)")
            #expect(rep.clippedSamples == 0, "Audio \(rep.name) clipped \(rep.clippedSamples) samples")
        }
    }
}
