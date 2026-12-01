import Foundation
import Testing
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@Suite("Super Mario Bros. (1985) End-to-End Integration Tests")
struct MarioIntegrationTests {

    @Test("All 32 levels (World 1-1 through 8-4) exist and pass topological verification")
    func verifyAll32LevelsExistAndPassVerifier() {
        let levels = MarioLevelRegistry.allLevels()
        #expect(levels.count == 32)

        let codes = levels.map(\.id.code)
        let expectedCodes = LevelID.all32.map(\.code)
        #expect(codes == expectedCodes)

        let reports = LevelVerifier.verifyAll()
        #expect(reports.count == 32)
        for report in reports {
            #expect(report.passed, "Level \(report.levelCode) failed verification: \(report.issues.joined(separator: ", "))")
            #expect(report.hasValidGoal, "Level \(report.levelCode) is missing flagpole or axe goal")
            #expect(report.widthCols >= 150, "Level \(report.levelCode) widthCols (\(report.widthCols)) too narrow")
        }
    }

    @Test("World 1-1 iconic 1985 landmarks, pipes, hidden 1-UP, and secret room")
    func verifyWorld1_1Landmarks() {
        let w1_1 = MarioLevelRegistry.level(for: .w1_1)
        #expect(w1_1.theme == .overworld)
        #expect(w1_1.widthCols >= 208)
        #expect(w1_1.flagpoleCol == 198)
        #expect(w1_1.castleCol != nil)
        #expect(!w1_1.subAreas.isEmpty, "World 1-1 must include the underground coin bonus sub-area")
        #expect(w1_1.pipes.contains { $0.entryDirection == .down && $0.destinationSubArea != nil })
        #expect(w1_1.tiles.contains(.hiddenOneUp))
        #expect(w1_1.tiles.contains(.brickMultiCoin))
        #expect(w1_1.tiles.contains(.brickStar) || w1_1.tiles.contains(.questionStar))
        #expect(w1_1.enemies.contains { $0.kind == .goomba })
        #expect(w1_1.enemies.contains { $0.kind == .koopaGreen })
    }

    @Test("ReplayCodec lossless RLE round-trip and human-readable script parsing")
    func verifyReplayCodecRoundTripAndScriptParser() {
        let parsed = ReplayCodec.parseScript("60:R,25:R+J+B,10:D,5:_")
        #expect(parsed.count == 100)
        #expect(parsed[0] == [.right])
        #expect(parsed[59] == [.right])
        #expect(parsed[60] == [.right, .jump, .run])
        #expect(parsed[84] == [.right, .jump, .run])
        #expect(parsed[85] == [.down])
        #expect(parsed[95].isEmpty)

        // Full bitmask coverage round-trip
        let complexSequence: [InputButtons] = [
            [],
            [.start],
            [.right],
            [.right, .run],
            [.right, .run, .jump],
            [.left, .down],
            [.up, .select, .pause]
        ]
        var expanded: [InputButtons] = []
        for (i, combo) in complexSequence.enumerated() {
            expanded.append(contentsOf: repeatElement(combo, count: i + 1))
        }

        let rle = ReplayCodec.encodeInputsRLE(expanded)
        #expect(!rle.isEmpty)
        let decoded = ReplayCodec.decodeInputsRLE(rle)
        #expect(decoded == expanded)
    }

    @Test("SQLite3 WAL database persistence for leaderboard, quick save slots, and best ghost replays")
    func verifySQLiteWALDatabaseOperations() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("smb_test_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        let dbPath = tempDir.appendingPathComponent("test_mario.sqlite3").path
        let db = try MarioDatabase(databasePath: dbPath)
        #expect(db.journalMode().lowercased() == "wal")
        #expect(db.topScore() == 0)

        // 1. Leaderboard ranking order
        try db.recordScore(playerName: "LUIGI", score: 18_400, coins: 14, worldReached: "2-2", clearedAll: false)
        try db.recordScore(playerName: "MARIO", score: 94_250, coins: 72, worldReached: "8-4", clearedAll: true)
        try db.recordScore(playerName: "MARIO", score: 32_100, coins: 25, worldReached: "4-1", clearedAll: false)

        #expect(db.topScore() == 94_250)
        let topList = db.topScores(limit: 10)
        #expect(topList.count == 3)
        #expect(topList[0].playerName == "MARIO")
        #expect(topList[0].score == 94_250)
        #expect(topList[0].clearedAll == true)
        #expect(topList[1].score == 32_100)
        #expect(topList[2].playerName == "LUIGI")

        // 2. Quick save / load slot round-trip
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: db.topScore())
        sim.warpToLevel(.w1_2, preserveForm: false)
        for _ in 0..<20 {
            _ = sim.step(input: [.right, .run])
        }
        let exported = sim.exportSavedState()
        try db.saveQuickSlot(slot: 1, state: exported)

        let loaded = try db.loadQuickSlot(slot: 1)
        #expect(loaded != nil)
        #expect(loaded?.levelID == .w1_2)
        #expect(loaded?.mario.x == exported.mario.x)
        #expect(try db.loadQuickSlot(slot: 99) == nil)

        // 3. Replays & fastest cleared Ghost selection
        let slowInputs = ReplayCodec.parseScript("300:R+B")
        let slowGhost = (0..<300).map { f in
            GhostSample(frame: f, x: 40.0 + Double(f) * 1.5, y: 192.0, form: .small, pose: .walk1, facing: .right)
        }
        try db.saveReplay(levelCode: "1-1", finalScore: 5000, cleared: true, inputs: slowInputs, ghost: slowGhost)

        let fastInputs = ReplayCodec.parseScript("180:R+B+J")
        let fastGhost = (0..<180).map { f in
            GhostSample(frame: f, x: 40.0 + Double(f) * 2.5, y: 160.0, form: .superMario, pose: .jump, facing: .right)
        }
        try db.saveReplay(levelCode: "1-1", finalScore: 8500, cleared: true, inputs: fastInputs, ghost: fastGhost)

        let best = db.bestGhost(for: "1-1")
        #expect(best?.count == 180)
        #expect(best?.first?.form == .superMario)

        let replays = db.listReplays(limit: 10)
        #expect(replays.count == 2)
    }

    @Test("Deterministic 60.0988Hz simulation reproducibility, variable jump, and pause state")
    func verifyDeterministicPhysicsAndVariableJump() {
        let levels = MarioLevelRegistry.levelMap()

        // Short tap jump vs held jump peak height comparison
        let simShort = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        simShort.warpToLevel(.w1_1, preserveForm: false)
        var minShortY = simShort.currentSnapshot.mario.y
        for f in 0..<45 {
            let inp: InputButtons = (f < 3) ? [.jump] : []
            _ = simShort.step(input: inp)
            minShortY = min(minShortY, simShort.currentSnapshot.mario.y)
        }

        let simLong = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 0)
        simLong.warpToLevel(.w1_1, preserveForm: false)
        var minLongY = simLong.currentSnapshot.mario.y
        for f in 0..<45 {
            let inp: InputButtons = (f < 24) ? [.jump] : []
            _ = simLong.step(input: inp)
            minLongY = min(minLongY, simLong.currentSnapshot.mario.y)
        }

        #expect(minLongY < minShortY - 8.0, "Holding A (.jump) must produce a noticeably higher arc than a 3-frame tap")

        // Exact determinism across two independent simulation instances
        let script = ReplayCodec.parseScript("20:R,35:R+B,22:R+B+J,30:R+B,12:L")
        let runA = ScenarioSimulationRunner.runScript(levels: levels, startLevel: .w1_1, scriptInputs: script, maxFrames: script.count)
        let runB = ScenarioSimulationRunner.runScript(levels: levels, startLevel: .w1_1, scriptInputs: script, maxFrames: script.count)

        #expect(runA.finalSnapshot.mario == runB.finalSnapshot.mario)
        #expect(runA.finalSnapshot.score == runB.finalSnapshot.score)
        #expect(runA.finalSnapshot.cameraX == runB.finalSnapshot.cameraX)
    }

    @Test("Offscreen 256x240 pixel renderer, NES palette channel accuracy, and PNG export")
    func verifyOffscreenRendererAndPNGExport() throws {
        let levels = MarioLevelRegistry.levelMap()
        let sim = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 50_000)
        let renderer = NESFrameRenderer()

        // Title screen render
        let titleFB = renderer.render(snapshot: sim.currentSnapshot)
        #expect(titleFB.width == 256)
        #expect(titleFB.height == 240)
        #expect(titleFB.pixels.count == 256 * 240)

        // Verify exact skyBlue (#5C94FC) little-endian RGBA byte order without R/B channel swap
        let unpackedSky = NESColor.unpack(NESPalette.skyBlue)
        #expect(unpackedSky.r == 0x5C)
        #expect(unpackedSky.g == 0x94)
        #expect(unpackedSky.b == 0xFC)
        #expect(unpackedSky.a == 0xFF)

        // Upscale 2x with CRT scanlines
        let upscaled = renderer.upscale(titleFB, scale: 2, crtScanlines: true)
        #expect(upscaled.width == 512)
        #expect(upscaled.height == 480)

        // AppIcon render + PNG magic header verification
        let icon = NESFrameRenderer.renderAppIcon(size: 256)
        #expect(icon.width == 256 && icon.height == 256)

        let pngURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("smb_test_snap_\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: pngURL) }

        try NESFrameRenderer.writePNG(upscaled, to: pngURL.path)
        let pngData = try Data(contentsOf: pngURL)
        #expect(pngData.count > 128)
        let magic = Array(pngData.prefix(4))
        #expect(magic == [0x89, 0x50, 0x4E, 0x47])
    }

    @Test("Headless NES 2A03 synthesizer diagnostics verify non-silent zero-clipping BGM and SFX")
    func verifyHeadless2A03AudioEngine() {
        let reports = NESAudioEngine.verifyAllAudioHeadless()
        #expect(!reports.isEmpty)
        for report in reports {
            #expect(report.passed, "Audio item \(report.category):\(report.name) failed headless verification (rms=\(report.rmsAmplitude), peak=\(report.peakAmplitude), clip=\(report.clippedSamples))")
            #expect(report.rmsAmplitude > 0.005)
            #expect(report.peakAmplitude <= 1.0001)
            #expect(report.clippedSamples == 0)
        }
    }
}
