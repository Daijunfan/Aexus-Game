import AppKit
import Foundation
import PvZ2Audio
import PvZ2Core
import PvZ2Renderer
import PvZ2Storage

let args = CommandLine.arguments

if args.contains("--self-test") {
    // Strictly silent headless self-test: ZERO GUI window, ZERO audio hardware output!
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let memDB = ProfileDatabase(path: ":memory:")
    let engine = GameEngine()
    engine.trainer.unlockAllWorlds = true
    engine.warpToStage(era: .farFuture, stageNumber: 1, startImmediately: true)
    for _ in 0..<240 {
        AutoPlayBot.act(on: engine)
        engine.stepFrame()
    }
    memDB.saveProfile(engine.profile)
    let reloaded = memDB.loadProfile()

    let silentAudio = EraAudioSynthesizer(headlessSilentMode: true)
    let audioReport = silentAudio.renderOfflineDiagnostics()

    let tmpURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pvz2_selftest_\(ProcessInfo.processInfo.processIdentifier).png")
    defer { try? FileManager.default.removeItem(at: tmpURL) }
    do {
        let dims = try IconAndSnapshotRenderer.saveSnapshotPNG(engine: engine, to: tmpURL, scale: 1)
        guard dims.width == 1440,
              dims.height == 900,
              WorldCampaign.allStages.count == 36,
              PlantCatalog.all.count >= 40,
              audioReport.themesVerified == 8,
              audioReport.clippedSamples == 0,
              reloaded.unlockedEras.count == 6 else {
            fputs("SELF_TEST_FAILED: invariant mismatch\n", stderr)
            exit(1)
        }
        print("SELF_TEST_OK eras=6 stages=\(WorldCampaign.allStages.count) plants=\(PlantCatalog.all.count) zombies=\(ZombieCatalog.all.count) audioThemes=\(audioReport.themesVerified) clipped=0")
        exit(0)
    } catch {
        fputs("SELF_TEST_FAILED: \(error)\n", stderr)
        exit(1)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = PvZ2AppDelegate()
    app.delegate = delegate
    app.run()
}
