import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@Suite("SMB 1985 Flagship End-to-End Authenticity & Parity Gatekeeper")
struct ManagerEndToEndAuditTests {

    @Test("Exact NES 2C02 Hardware Hex Palette")
    func verifyNES2C02Palette() {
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
    }

    @Test("Zero Solid-Block Placeholder Sprites Across Mario, Enemies, and Tiles")
    func verifyDetailedPixelSprites() {
        for form in [MarioForm.small, .superMario, .fire] {
            for pose in [MarioPose.idle, .walk1, .walk2, .walk3, .skid, .jump, .dead] {
                let sp = MarioSpriteAtlas.sprite(form: form, pose: pose, starPhase: nil)
                let unique = Set(sp.pixels)
                #expect(unique.contains(0), "Mario \(form) \(pose) must have transparent background pixels")
                #expect(unique.count >= 4, "Mario \(form) \(pose) must have >= 3 opaque colors + transparency")
            }
        }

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

    @Test("World 1-1 1:1 Landmark Precision & All 32 Levels Distinct & Verifiable")
    func verifyAll32LevelsAndWorld1_1Landmarks() {
        let all = MarioLevelRegistry.allLevels()
        #expect(all.count == 32)
        let codes = all.map(\.id.code)
        #expect(codes == LevelID.all32.map(\.code))

        // Zero copy-paste fake levels: all 32 tile layouts must be distinct!
        var signatures = Set<String>()
        for lvl in all {
            let sig = "\(lvl.theme.rawValue):\(lvl.widthCols):" + lvl.tiles.map { String($0.rawValue) }.joined(separator: ",")
            signatures.insert(sig)
        }
        #expect(signatures.count == 32, "Every one of the 32 levels must have a unique layout (found \(signatures.count))")

        // Verify World 1-1 iconic landmarks
        let w1_1 = MarioLevelRegistry.level(for: .w1_1)
        #expect(w1_1.widthCols >= 208)
        #expect(w1_1.tileAt(col: 16, row: 9) == .questionCoin)
        #expect(w1_1.tileAt(col: 21, row: 9) == .questionPowerUp)
        #expect(w1_1.tileAt(col: 22, row: 5) == .questionCoin)
        #expect(w1_1.tileAt(col: 28, row: 11) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 38, row: 10) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 46, row: 9) == .pipeTopLeft)
        #expect(w1_1.tileAt(col: 57, row: 9) == .pipeTopLeft)
        // Hidden 1-UP around col 64
        let hasHiddenOneUpAt64 = (7...10).contains { r in w1_1.tileAt(col: 64, row: r) == .hiddenOneUp }
        #expect(hasHiddenOneUpAt64, "World 1-1 must have hidden 1-UP mushroom at col 64")
        #expect(!w1_1.subAreas.isEmpty, "World 1-1 must include underground coin room subArea")
        #expect(w1_1.pipes.contains { $0.entryDirection == .down && (56...58).contains($0.col) })
        #expect(w1_1.flagpoleCol != nil && w1_1.castleCol != nil)

        // Verify 1-2 Warp Zone (4, 3, 2)
        let w1_2 = MarioLevelRegistry.level(for: .w1_2)
        let all12Pipes = w1_2.pipes + w1_2.subAreas.flatMap(\.pipes)
        let warpWorlds12 = Set(all12Pipes.compactMap(\.warpWorld))
        #expect(warpWorlds12.isSuperset(of: [2, 3, 4]), "World 1-2 must have Warp Zone pipes to Worlds 4, 3, 2")

        // Verify 2-2 Underwater & 4-4 / 7-4 / 8-4 Castle Mazes & Princess in 8-4
        #expect(MarioLevelRegistry.level(for: .w2_2).theme == .underwater)
        #expect(!MarioLevelRegistry.level(for: .w4_4).mazeCheckpoints.isEmpty)
        #expect(!MarioLevelRegistry.level(for: .w7_4).mazeCheckpoints.isEmpty)
        let w8_4 = MarioLevelRegistry.level(for: .w8_4)
        #expect(w8_4.enemies.contains { $0.kind == .bowser })
        #expect(w8_4.enemies.contains { $0.kind == .princess })

        // Verify all 32 levels pass LevelVerifier
        let reports = LevelVerifier.verifyAll()
        #expect(reports.count == 32)
        for rep in reports {
            #expect(rep.passed, "Level \(rep.levelCode) failed verification: \(rep.issues)")
        }
    }

    @Test("1985 Variable Jump, Skid Physics & NES 2A03 Headless Audio Verification")
    func verifyPhysicsAndAudio() {
        let map = MarioLevelRegistry.levelMap()

        // Short tap jump vs held jump height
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

        // Audio diagnostics
        let audioReports = NESAudioEngine.verifyAllAudioHeadless()
        #expect(audioReports.count >= 25, "Must verify full set of BGM tracks and SFX")
        for rep in audioReports {
            #expect(rep.passed, "Audio \(rep.name) failed headless check: rms=\(rep.rmsAmplitude), peak=\(rep.peakAmplitude), clipped=\(rep.clippedSamples)")
            #expect(rep.clippedSamples == 0, "Audio \(rep.name) clipped \(rep.clippedSamples) samples")
        }
    }
}
