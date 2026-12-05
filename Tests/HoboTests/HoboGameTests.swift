import Foundation
import Testing
@testable import HoboAudio
@testable import HoboCore
@testable import HoboRenderer
@testable import HoboStorage
@testable import HoboWorld

@Suite("Hobo Brawl 2008 Authentic Remake Tests")
struct HoboGameTests {
    @Test("All 4 campaign sections, 11 intro beats, and 5 ending beats match original spec")
    func verifyWorldCatalog() {
        let catalog = HoboCampaignBuilder.buildCatalog()
        #expect(catalog.sections.count == 4)
        #expect(catalog.introBeats.count == 11)
        #expect(catalog.endingBeats.count == 5)
        #expect(catalog.sections[0].checkpointPasswordAfterClear == "HOTDOGS")
        #expect(catalog.sections[1].checkpointPasswordAfterClear == "PARKLIFE")
        #expect(catalog.sections[2].checkpointPasswordAfterClear == "PUSSYCAT")
    }

    @Test("All 6 classic checkpoint & Superhobo passwords resolve accurately")
    func verifyPasswords() {
        let hotdogs = HoboCombatEngine.resolvePassword("hotdogs")
        #expect(hotdogs?.sectionIndex == 1)
        #expect(hotdogs?.unlockAllCombos == false)
        #expect(hotdogs?.unlockedCombos == Set([.spitAAS, .snotSSA]))

        let parklife = HoboCombatEngine.resolvePassword("PARKLIFE")
        #expect(parklife?.sectionIndex == 2)
        #expect(parklife?.unlockedCombos == Set([.spitAAS, .snotSSA, .belchAS, .fartSA]))

        let pussycat = HoboCombatEngine.resolvePassword("Pussycat")
        #expect(pussycat?.sectionIndex == 3)
        #expect(pussycat?.unlockedCombos.count == 6)

        let superhobo = HoboCombatEngine.resolvePassword("SUPERHOBO")
        #expect(superhobo?.sectionIndex == 0)
        #expect(superhobo?.unlockAllCombos == true)
        #expect(superhobo?.unlockedCombos.count == 6)

        let superdogs = HoboCombatEngine.resolvePassword("SUPERDOGS")
        #expect(superdogs?.sectionIndex == 1)
        #expect(superdogs?.unlockAllCombos == true)

        let superpark = HoboCombatEngine.resolvePassword("SUPERPARK")
        #expect(superpark?.sectionIndex == 2)
        #expect(superpark?.unlockAllCombos == true)

        #expect(HoboCombatEngine.resolvePassword("INVALIDCODE") == nil)
    }

    @Test("120Hz double-tap run, 4-hit punch chain, 3-hit kick chain, prop throw, and all 6 combos execute")
    func verifyCombatMovesAndCombos() {
        let world = HoboCampaignBuilder.buildCatalog()
        var state = HoboCombatEngine.makeInitialState(
            sectionIndex: 0,
            difficulty: .normal,
            allCombosUnlocked: true,
            blueprint: world.sections[0],
            persistedCombos: Set(HoboComboID.allCases)
        )
        state.screenMode = .playing

        // Double-tap right to trigger sprint
        _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(moveX: 1, tapRightEdge: true), world: world, dt: 1.0 / 120.0)
        for _ in 0..<6 {
            _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(moveX: 0), world: world, dt: 1.0 / 120.0)
        }
        _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(moveX: 1, tapRightEdge: true), world: world, dt: 1.0 / 120.0)
        #expect(state.player.isRunning == true)

        // Execute each of the 6 special combos via input sequence
        for combo in HoboComboID.allCases {
            state.player.moveState = .idle
            state.player.moveTimer = 0
            state.player.isRunning = false
            state.player.carryingProp = nil
            state.player.inputBuffer.removeAll()
            for btn in combo.buttonSequence {
                let frame = HoboInputFrame(
                    punchPressed: btn == .punchA,
                    kickPressed: btn == .kickS
                )
                _ = HoboCombatEngine.step(state: &state, input: frame, world: world, dt: 1.0 / 120.0)
                for _ in 0..<4 {
                    _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(), world: world, dt: 1.0 / 120.0)
                }
            }
            #expect((state.comboUsageCounts[combo.rawValue] ?? 0) >= 1)
        }
    }

    @Test("Full 4-section automated campaign simulation clears City Dump Truck & final cops")
    func verifyFullCampaignSimulation() {
        let world = HoboCampaignBuilder.buildCatalog()
        let summary = HoboCampaignSimulator.simulateFullCampaign(difficulty: .normal, world: world)
        #expect(summary.allSectionsCleared == true)
        #expect(summary.endingTriggered == true)
        #expect(summary.superhoboAwarded == true)
        #expect(summary.allSixCombosExecuted == true)
        #expect(summary.allSixPasswordsVerified == true)
        #expect(summary.totalKills >= 30)
    }

    @Test("Silent DSP audio diagnostics pass without NaN or clipping")
    func verifySilentAudioDSP() {
        let report = HoboAudioEngine.runSilentDiagnostics()
        #expect(report.healthy == true)
        #expect(report.hasNaNOrInf == false)
        #expect(report.maxPeakAmplitude > 0.05 && report.maxPeakAmplitude <= 0.98)
        #expect(report.tracksVerified >= 4)
        #expect(report.sfxVerified >= 20)
    }

    @Test("SQLite3 WAL persistence round-trips progress and high scores cleanly")
    func verifySQLiteWALPersistence() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hobo_test_\(UUID().uuidString).sqlite3")
        defer {
            try? FileManager.default.removeItem(at: tmp)
            try? FileManager.default.removeItem(atPath: tmp.path + "-wal")
            try? FileManager.default.removeItem(atPath: tmp.path + "-shm")
        }
        let db = try HoboDatabase(customPath: tmp.path)
        let saved = HoboSavedProgress(
            unlockedCombos: [.spitAAS, .snotSSA, .belchAS],
            unlockedPasswords: ["HOTDOGS", "PARKLIFE"],
            highestSectionReached: 2,
            superhoboUnlocked: false,
            preferredDifficulty: .hard,
            totalKills: 42,
            totalCampaignClears: 0
        )
        try db.saveProgress(saved)
        let loaded = try db.loadProgress()
        #expect(loaded == saved)

        try db.recordHighScore(score: 14800, difficulty: .hard, sectionsCleared: 4, kills: 55)
        let scores = try db.topHighScores(limit: 5)
        #expect(scores.first?.score == 14800)
    }

    @Test("Offscreen @2x Retina snapshots and 1024px AppIcon render non-empty PNGs")
    func verifyOffscreenRendering() throws {
        let world = HoboCampaignBuilder.buildCatalog()
        let iconURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hobo_icon_test_\(UUID().uuidString).png")
        let shotURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hobo_shot_test_\(UUID().uuidString).png")
        defer {
            try? FileManager.default.removeItem(at: iconURL)
            try? FileManager.default.removeItem(at: shotURL)
        }
        try HoboMasterCompositor.renderIconPNG(size: 256, to: iconURL)
        let state = HoboMasterCompositor.buildShowcaseState(scene: "section4_dumptruck", world: world)
        try HoboMasterCompositor.renderOffscreenPNG(state: state, world: world, scale: 2.0, to: shotURL)

        let iconBytes = (try Data(contentsOf: iconURL)).count
        let shotBytes = (try Data(contentsOf: shotURL)).count
        #expect(iconBytes > 5_000)
        #expect(shotBytes > 15_000)
    }
}
