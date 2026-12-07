import Foundation
import AppKit
import PvZHybridCore
import PvZHybridStorage
import PvZHybridArt
import PvZHybridAudio
import PvZHybridUI

@MainActor
final class PvZHybridAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow!
    private var gameController: HybridGameController!
    private var trainerController: HybridTrainerWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        var initialMode: GameModeKind? = nil
        var initialStage: String? = nil
        var showTrainerImmediately = false

        var idx = 1
        while idx < args.count {
            switch args[idx] {
            case "--mode" where idx + 1 < args.count:
                initialMode = GameModeKind(rawValue: args[idx + 1])
                idx += 1
            case "--stage" where idx + 1 < args.count:
                initialStage = args[idx + 1]
                idx += 1
            case "--trainer":
                showTrainerImmediately = true
            default:
                if let m = GameModeKind(rawValue: args[idx]) {
                    initialMode = m
                }
            }
            idx += 1
        }

        gameController = HybridGameController(initialMode: initialMode, initialStageID: initialStage)
        trainerController = HybridTrainerWindowController(gameController: gameController)
        trainerController.installNativeMenuBar()

        gameController.onRequestToggleTrainer = { [weak self] in
            self?.trainerController.toggleWindow()
        }
        gameController.onStateChanged = { [weak self] in
            self?.trainerController.refreshControls()
        }

        let contentRect = NSRect(x: 0, y: 0, width: 1180, height: 772)
        mainWindow = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        mainWindow.title = "PvZ Hybrid · 植物大战僵尸：杂交版"
        mainWindow.minSize = NSSize(width: 960, height: 628)
        mainWindow.center()
        mainWindow.delegate = self

        let gameView = HybridGameView(frame: contentRect, controller: gameController)
        gameView.autoresizingMask = [.width, .height]
        mainWindow.contentView = gameView
        mainWindow.makeFirstResponder(gameView)
        mainWindow.makeKeyAndOrderFront(nil)

        if showTrainerImmediately {
            trainerController.toggleWindow()
        }

        NSApp.activate(ignoringOtherApps: true)
        gameController.start120HzLoop()
    }

    func windowWillClose(_ notification: Notification) {
        gameController.persistProfile()
        gameController.stopLoop()
        NSApp.terminate(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@MainActor
func runSilentSelfTest() -> Int32 {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    guard PopCapPakLoader.shared.isLoaded else {
        fputs("SELF_TEST_FAIL: PopCap asset archive failed to load\n", stderr)
        return 1
    }
    guard HybridCatalog.allPlants.count >= 40, HybridCatalog.allZombies.count >= 22 else {
        fputs("SELF_TEST_FAIL: Roster below 40 plants or 22 zombies\n", stderr)
        return 2
    }
    guard MasterIconRenderer.renderIconImage(size: 128) != nil else {
        fputs("SELF_TEST_FAIL: Icon synthesis failed\n", stderr)
        return 3
    }
    for pid in [HybridPlantID.peaSunflower, .burgerShooter, .torchNut, .iceCattail, .caishenMarigold, .doomCobCannon] {
        guard HybridSpriteSynthesizer.shared.plantFrame(for: pid, phase: 0) != nil else {
            fputs("SELF_TEST_FAIL: Sprite missing for \(pid.rawValue)\n", stderr)
            return 4
        }
    }

    let db = HybridDatabase(path: ":memory:")
    var snap = db.loadProfile()
    snap.coins = 8888
    db.saveProfile(snap)
    guard db.loadProfile().coins == 8888 else {
        fputs("SELF_TEST_FAIL: SQLite persistence check failed\n", stderr)
        return 5
    }

    let sim = HybridSimulationEngine(stage: StageCatalog.adventureStages[0])
    _ = sim.placePlant(.peaSunflower, row: 2, col: 1)
    _ = sim.placePlant(.torchNut, row: 2, col: 3)
    _ = sim.spawnZombie(.bucketScreenDoorZombie, row: 2, x: 6.5)
    for _ in 0..<180 {
        sim.step(dt: 1.0 / 60.0)
    }

    let audioDiag = HybridAudioEngine.shared.runDiagnostics()
    guard audioDiag.healthy && !audioDiag.hardwareOutputStartedInHeadless else {
        fputs("SELF_TEST_FAIL: Audio diagnostics or silent contract failed\n", stderr)
        return 6
    }

    print("SELF_TEST_OK plants=\(HybridCatalog.allPlants.count) zombies=\(HybridCatalog.allZombies.count) stages=\(StageCatalog.allStages.count) pak_assets=\(PopCapPakLoader.shared.assetCount)")
    return 0
}

if CommandLine.arguments.contains("--self-test") {
    MainActor.assumeIsolated {
        exit(runSilentSelfTest())
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = PvZHybridAppDelegate()
    app.delegate = delegate
    app.run()
}
