import AppKit
import CoreGraphics
import Foundation
import HoboAudio
import HoboCore
import HoboRenderer
import HoboStorage
import HoboWorld

@main
@MainActor
struct HoboBrawlApplicationMain {
    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            setenv("HOBO_SILENT", "1", 1)
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
            runHeadlessSelfTestAndExit()
        }

        let app = NSApplication.shared
        _ = app.setActivationPolicy(.regular)
        let delegate = HoboAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    private static func writeStdErr(_ message: String) {
        if let data = (message + "\n").data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    private static func runHeadlessSelfTestAndExit() -> Never {
        let fm = FileManager.default
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let runUUID = UUID().uuidString
        let shotURL = tempDir.appendingPathComponent("hobo_selftest_shot_\(runUUID).png")
        let iconURL = tempDir.appendingPathComponent("hobo_selftest_icon_\(runUUID).png")
        let dbURL = tempDir.appendingPathComponent("hobo_selftest_db_\(runUUID).sqlite3")

        defer {
            try? fm.removeItem(at: shotURL)
            try? fm.removeItem(at: iconURL)
            try? fm.removeItem(at: dbURL)
            try? fm.removeItem(atPath: dbURL.path + "-wal")
            try? fm.removeItem(atPath: dbURL.path + "-shm")
        }

        do {
            // 1. Verify world catalog structure (4 sections, 11 intro beats, 5 ending beats)
            let world = HoboCampaignBuilder.buildCatalog()
            guard world.sections.count == 4,
                  world.introBeats.count == 11,
                  world.endingBeats.count == 5 else {
                writeStdErr("SELF_TEST_FAILED: Invalid campaign catalog counts")
                Foundation.exit(1)
            }

            // 2. Verify 120Hz core combat engine & password resolution
            guard HoboCombatEngine.resolvePassword("SUPERHOBO")?.unlockAllCombos == true else {
                writeStdErr("SELF_TEST_FAILED: SUPERHOBO password resolution failed")
                Foundation.exit(1)
            }

            var state = HoboMasterCompositor.buildShowcaseState(scene: "section1_brawl", world: world)
            for i in 0..<60 {
                let input = HoboInputFrame(
                    moveX: i < 30 ? 1.0 : 0.0,
                    punchPressed: (i == 10 || i == 18),
                    kickPressed: (i == 26)
                )
                _ = HoboCombatEngine.step(
                    state: &state,
                    input: input,
                    world: world,
                    dt: HoboConstants.fixedDeltaTime
                )
            }

            // 3. Verify @2x Retina offscreen compositor & AppIcon rendering
            try HoboMasterCompositor.renderOffscreenPNG(
                state: state,
                world: world,
                scale: 2.0,
                to: shotURL
            )
            try HoboMasterCompositor.renderIconPNG(size: 128, to: iconURL)

            let shotData = try Data(contentsOf: shotURL)
            let iconData = try Data(contentsOf: iconURL)
            guard shotData.count > 2_048, iconData.count > 1_024 else {
                writeStdErr("SELF_TEST_FAILED: Offscreen PNG output too small")
                Foundation.exit(1)
            }

            // 4. Verify pure in-memory DSP audio diagnostics (zero hardware output)
            let audioReport = HoboAudioEngine.runSilentDiagnostics()
            guard audioReport.healthy, !audioReport.hasNaNOrInf, audioReport.maxPeakAmplitude <= 0.95 else {
                writeStdErr("SELF_TEST_FAILED: Audio DSP diagnostics failed")
                Foundation.exit(1)
            }

            // 5. Verify SQLite3 WAL temporary database persistence
            let db = try HoboDatabase(customPath: dbURL.path)
            let sampleProgress = HoboSavedProgress(
                unlockedCombos: [.spitAAS, .snotSSA],
                unlockedPasswords: ["HOTDOGS"],
                highestSectionReached: 1,
                superhoboUnlocked: false,
                preferredDifficulty: .normal,
                totalKills: 12,
                totalCampaignClears: 0
            )
            try db.saveProgress(sampleProgress)
            let loadedProgress = try db.loadProgress()
            try db.recordHighScore(score: 4200, difficulty: .normal, sectionsCleared: 1, kills: 12)
            let scores = try db.topHighScores(limit: 3)
            guard loadedProgress == sampleProgress, scores.first?.score == 4200 else {
                writeStdErr("SELF_TEST_FAILED: SQLite3 WAL persistence mismatch")
                Foundation.exit(1)
            }

            print("SELF_TEST_OK")
            Foundation.exit(0)
        } catch {
            writeStdErr("SELF_TEST_FAILED: \(error.localizedDescription)")
            Foundation.exit(1)
        }
    }
}

@MainActor
final class HoboAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: HoboWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let world = HoboCampaignBuilder.buildCatalog()
        let audio = HoboAudioEngine(silentMode: false)
        let db = try? HoboDatabase()

        let controller = HoboWindowController(
            world: world,
            audioEngine: audio,
            database: db
        )
        self.windowController = controller
        installMainMenu(targeting: controller)

        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowController?.shutdownCleanly()
    }

    private func installMainMenu(targeting controller: HoboWindowController) {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(
            withTitle: "About Hobo Brawl",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Hide Hobo Brawl",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthers = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(
            withTitle: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Quit Hobo Brawl",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        // 2. Game Menu
        let gameMenuItem = NSMenuItem()
        mainMenu.addItem(gameMenuItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenuItem.submenu = gameMenu

        let pauseItem = NSMenuItem(
            title: "Pause / View Combos",
            action: #selector(HoboWindowController.handleTogglePause(_:)),
            keyEquivalent: "p"
        )
        pauseItem.target = controller
        pauseItem.keyEquivalentModifierMask = [.command]
        gameMenu.addItem(pauseItem)

        let muteItem = NSMenuItem(
            title: "Toggle Mute Audio",
            action: #selector(HoboWindowController.handleToggleMute(_:)),
            keyEquivalent: "m"
        )
        muteItem.target = controller
        muteItem.keyEquivalentModifierMask = [.command, .option]
        gameMenu.addItem(muteItem)

        let qualityItem = NSMenuItem(
            title: "Toggle Vector Quality",
            action: #selector(HoboWindowController.handleToggleQuality(_:)),
            keyEquivalent: "k"
        )
        qualityItem.target = controller
        qualityItem.keyEquivalentModifierMask = [.command]
        gameMenu.addItem(qualityItem)

        gameMenu.addItem(.separator())

        let titleItem = NSMenuItem(
            title: "Return to Title Screen",
            action: #selector(HoboWindowController.handleReturnToTitle(_:)),
            keyEquivalent: "r"
        )
        titleItem.target = controller
        titleItem.keyEquivalentModifierMask = [.command]
        gameMenu.addItem(titleItem)

        // 3. Window Menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu

        windowMenu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenu.addItem(
            withTitle: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        let fullScreenItem = NSMenuItem(
            title: "Enter Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: "f"
        )
        fullScreenItem.keyEquivalentModifierMask = [.command, .control]
        windowMenu.addItem(fullScreenItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }
}
