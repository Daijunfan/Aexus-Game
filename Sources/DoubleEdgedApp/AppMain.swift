import AppKit
import DoubleEdgedArt
import DoubleEdgedCore
import Foundation
import SwiftUI

@MainActor
final class DoubleEdgedAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: DoubleEdgedWindowController?
    private let configuration: LaunchConfiguration

    init(configuration: LaunchConfiguration) {
        self.configuration = configuration
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconCG = try? MasterIconRenderer.renderIconCGImage(size: 512) {
            NSApp.applicationIconImage = NSImage(cgImage: iconCG, size: NSSize(width: 512, height: 512))
        }
        installMainMenu()
        let controller = DoubleEdgedWindowController(configuration: configuration)
        self.windowController = controller
        controller.showGameWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowController?.stageView.shutdown()
    }

    @objc private func toggleInfHealth(_ sender: Any?) {
        windowController?.stageView.toggleInfHealth()
    }

    @objc private func toggleInfWeapon(_ sender: Any?) {
        windowController?.stageView.toggleInfWeapon()
    }

    @objc private func toggleOneHitKill(_ sender: Any?) {
        windowController?.stageView.toggleOneHitKill()
    }

    @objc private func unlockAllStages(_ sender: Any?) {
        windowController?.stageView.unlockAllStages()
    }

    @objc private func openWorldMap(_ sender: Any?) {
        windowController?.stageView.openWorldMap()
    }

    @objc private func selectStageMenuItem(_ sender: NSMenuItem) {
        let stage = sender.tag
        let players = (NSEvent.modifierFlags.contains(.option)) ? 2 : (windowController?.stageView.model.coopPlayers ?? 1)
        windowController?.stageView.jumpToStage(stage, playersOverride: players)
    }

    @objc private func setOnePlayerMode(_ sender: Any?) {
        windowController?.stageView.setPlayers(1)
    }

    @objc private func setTwoPlayerMode(_ sender: Any?) {
        windowController?.stageView.setPlayers(2)
    }

    @objc private func togglePauseGame(_ sender: Any?) {
        windowController?.stageView.togglePause()
    }

    @objc private func toggleMuteAudio(_ sender: Any?) {
        windowController?.stageView.toggleMute()
    }

    @objc private func restartGame(_ sender: Any?) {
        windowController?.stageView.restartGame()
    }

    @objc private func toggleGuidePanel(_ sender: Any?) {
        windowController?.toggleGuidePanel()
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于《双刃战士 Double Edged》", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 Double Edged", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 Double Edged", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // 2. Game Menu
        let gameItem = NSMenuItem()
        let gameMenu = NSMenu(title: "游戏")
        gameMenu.addItem(withTitle: "出招与神兵图鉴（独立悬浮窗）", action: #selector(toggleGuidePanel(_:)), keyEquivalent: "/")
        gameMenu.addItem(withTitle: "暂停 / 继续战斗", action: #selector(togglePauseGame(_:)), keyEquivalent: "")
        let muteItem = gameMenu.addItem(withTitle: "静音开关", action: #selector(toggleMuteAudio(_:)), keyEquivalent: "m")
        muteItem.keyEquivalentModifierMask = [.command, .option]
        gameMenu.addItem(withTitle: "重新载入原版游戏", action: #selector(restartGame(_:)), keyEquivalent: "r")
        gameItem.submenu = gameMenu
        mainMenu.addItem(gameItem)

        // 3. Live Trainer Menu
        let trainerItem = NSMenuItem()
        let trainerMenu = NSMenu(title: "实时作弊")
        trainerMenu.addItem(withTitle: "双人无限生命（不掉血不死）", action: #selector(toggleInfHealth(_:)), keyEquivalent: "1")
        trainerMenu.addItem(withTitle: "武器永不损坏 / 满怒气必杀", action: #selector(toggleInfWeapon(_:)), keyEquivalent: "2")
        trainerMenu.addItem(withTitle: "一击必杀（兼容全部 Boss 过场）", action: #selector(toggleOneHitKill(_:)), keyEquivalent: "3")
        trainerMenu.addItem(.separator())
        trainerMenu.addItem(withTitle: "一键解锁全 12 关", action: #selector(unlockAllStages(_:)), keyEquivalent: "u")
        trainerItem.submenu = trainerMenu
        mainMenu.addItem(trainerItem)

        // 4. Stage Select Menu
        let stageItem = NSMenuItem()
        let stageMenu = NSMenu(title: "选关直达")
        stageMenu.addItem(withTitle: "单人闯关模式 (1P)", action: #selector(setOnePlayerMode(_:)), keyEquivalent: "")
        stageMenu.addItem(withTitle: "双人同屏合作 (2P)", action: #selector(setTwoPlayerMode(_:)), keyEquivalent: "")
        stageMenu.addItem(.separator())
        stageMenu.addItem(withTitle: "打开古希腊全关大地图", action: #selector(openWorldMap(_:)), keyEquivalent: "m")
        stageMenu.addItem(.separator())
        for st in StageCatalog.stages {
            let label = st.bossChineseName != nil
                ? "\(st.code) \(st.chineseTitle) · Boss: \(st.bossChineseName!)"
                : "\(st.code) \(st.chineseTitle)"
            let item = NSMenuItem(title: label, action: #selector(selectStageMenuItem(_:)), keyEquivalent: "")
            item.tag = st.number
            stageMenu.addItem(item)
        }
        stageItem.submenu = stageMenu
        mainMenu.addItem(stageItem)

        // 5. Window Menu
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "窗口")
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        let fs = winMenu.addItem(withTitle: "进入全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fs.keyEquivalentModifierMask = [.command, .control]
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)
        NSApp.windowsMenu = winMenu

        NSApp.mainMenu = mainMenu
    }
}

// MARK: - Silent Offscreen Self-Test & UI Preview Harness

struct NativeSelfTestReport: Codable {
    let status: String
    let swfSHA256: String
    let swfVerified: Bool
    let offlineAudioPassed: Bool
    let bridgeTitleReached: Bool
    let coopStage1Reached: Bool
    let liveCheatToggleZeroReload: Bool
    let nonActivatingGuidePreservedFocus: Bool
    let nonActivatingGuideNeverPausedGame: Bool
}

@MainActor
private enum HeadlessHarness {
    static func waitUntil(timeout: TimeInterval = 20.0, poll: TimeInterval = 0.08, condition: @escaping @MainActor () async -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return true }
            try? await Task.sleep(nanoseconds: UInt64(poll * 1_000_000_000))
        }
        return false
    }

    static func runSelfTest() async throws {
        let integrity = try OriginalResources.verifyIntegrity()
        guard integrity.isHealthy else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "SWF or Ruffle integrity check failed: \(integrity)"])
        }
        let audioReport = try AudioPipelineVerifier.runSilentOfflineCheck()
        guard audioReport.passed else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 2, userInfo: [NSLocalizedDescriptionKey: "Offline AVAudioEngine check failed"])
        }

        let config = LaunchConfiguration(
            initialStage: nil,
            players: 2,
            trainer: TrainerState(),
            startMuted: true,
            silentAudio: true
        )
        let controller = DoubleEdgedWindowController(configuration: config)
        defer { controller.stageView.shutdown() }

        // Keep window strictly offscreen — zero visible popup!
        controller.window?.setFrameOrigin(NSPoint(x: -16_000, y: -16_000))
        controller.window?.orderBack(nil)
        controller.stageView.layoutSubtreeIfNeeded()
        controller.stageView.gameView.focusCanvas()

        let gameView = controller.stageView.gameView

        // 1. Wait for DEBridge ready and Preloader COMPLETE (currentFrame >= 20)
        let booted = await waitUntil(timeout: 22.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.currentFrame >= 20
        }
        guard booted else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 3, userInfo: [NSLocalizedDescriptionKey: "Timed out waiting for DEBridge in WKWebView"])
        }

        let tokenBefore = try await gameView.webView.evaluateJavaScript("window.__selfTestToken = Math.random(); window.__selfTestToken") as? Double

        // 2. Skip to Ancient Greek Title Screen
        gameView.skipToTitle()
        let titleReached = await waitUntil(timeout: 10.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.frameLabel == "title_screen" || st.frameLabel == "show_title"
        }
        guard titleReached else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 4, userInfo: [NSLocalizedDescriptionKey: "Did not reach title_screen"])
        }

        // 3. Jump into Stage 1-1 2P Co-Op
        controller.stageView.jumpToStage(1, playersOverride: 2)
        var lastCoopState: BridgeTelemetry?
        let coopReached = await waitUntil(timeout: 15.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            lastCoopState = st
            return st.frameLabel == "the_game" && st.p1HP == 100 && st.p2HP == 100 && st.startPlayers == 2
        }
        guard coopReached else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to jump into Stage 1-1 2P Co-Op; last=\(String(describing: lastCoopState))"])
        }

        // 4. Live zero-restart Cheat Toggles (ON -> OFF -> ON)
        controller.stageView.toggleInfHealth()
        controller.stageView.toggleInfWeapon()
        controller.stageView.toggleOneHitKill()
        let cheatsActivated = await waitUntil(timeout: 5.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.infHealth && st.infWeapon && st.oneHitKill
        }
        controller.stageView.toggleOneHitKill()
        let cheatsToggledOff = await waitUntil(timeout: 5.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.infHealth && st.infWeapon && !st.oneHitKill
        }
        let tokenAfter = try await gameView.webView.evaluateJavaScript("window.__selfTestToken") as? Double
        let zeroReload = cheatsActivated && cheatsToggledOff && (tokenBefore != nil) && (tokenBefore == tokenAfter)
        guard zeroReload else {
            throw NSError(domain: "DoubleEdgedSelfTest", code: 6, userInfo: [NSLocalizedDescriptionKey: "Live cheat toggle reloaded or failed to sync"])
        }

        // 5. Open & switch tabs on non-activating DoubleEdgedGuidePanel offscreen:
        // Verify panel.canBecomeKey == false, OriginalGameView.webView stays firstResponder, and game stays unpaused!
        controller.guidePanel.setFrameOrigin(NSPoint(x: -15_000, y: -15_000))
        controller.guidePanel.orderBack(nil)
        controller.stageView.model.guideVisible = true
        for tab in GuideSectionTab.allCases {
            controller.guidePanel.panelState.selectedTab = tab
            controller.guidePanel.contentView?.layoutSubtreeIfNeeded()
        }
        let preservedFocus = !controller.guidePanel.canBecomeKey
            && (controller.window?.firstResponder === gameView.webView)
        let afterGuideState = await gameView.queryBridgeState()
        let neverPaused = (afterGuideState?.paused == false)
        controller.guidePanel.close()

        guard preservedFocus && neverPaused else {
            throw NSError(
                domain: "DoubleEdgedSelfTest",
                code: 7,
                userInfo: [NSLocalizedDescriptionKey: "Guide panel violated non-activating focus/pause invariant (focus=\(preservedFocus), neverPaused=\(neverPaused))"]
            )
        }

        let report = NativeSelfTestReport(
            status: "SELF_TEST_OK",
            swfSHA256: integrity.swfSHA256,
            swfVerified: integrity.swfHashMatches,
            offlineAudioPassed: audioReport.passed,
            bridgeTitleReached: titleReached,
            coopStage1Reached: coopReached,
            liveCheatToggleZeroReload: zeroReload,
            nonActivatingGuidePreservedFocus: preservedFocus,
            nonActivatingGuideNeverPausedGame: neverPaused
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let json = String(data: try enc.encode(report), encoding: .utf8) {
            print(json)
        }
        print("SELF_TEST_OK")
    }

    static func runPlayerSnapshot(outputPath: String, stage: Int?, players: Int, warpBoss: Bool) async throws {
        let config = LaunchConfiguration(
            initialStage: stage,
            players: players,
            trainer: TrainerState(infHealth: true, infWeapon: true, oneHitKill: false, unlockAllLevels: true),
            startMuted: true,
            silentAudio: true
        )
        let controller = DoubleEdgedWindowController(configuration: config)
        defer { controller.stageView.shutdown() }
        controller.window?.setFrameOrigin(NSPoint(x: -16_000, y: -16_000))
        controller.window?.orderBack(nil)
        let gameView = controller.stageView.gameView

        let booted = await waitUntil(timeout: 22.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.currentFrame >= 20
        }
        guard booted else {
            throw NSError(domain: "DoubleEdgedSnapshot", code: 1, userInfo: [NSLocalizedDescriptionKey: "Timed out booting SWF"])
        }

        if let stage {
            controller.stageView.jumpToStage(stage, playersOverride: players)
            _ = await waitUntil(timeout: 12.0) {
                guard let st = await gameView.queryBridgeState() else { return false }
                return st.frameLabel == "the_game" && st.p1HP == 100
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            if warpBoss {
                gameView.warpToBoss()
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        } else {
            gameView.skipToTitle()
            try? await Task.sleep(nanoseconds: 700_000_000)
        }

        guard let pngData = await gameView.captureCanvasPNGData() else {
            throw NSError(domain: "DoubleEdgedSnapshot", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to capture WebGL canvas PNG"])
        }
        let outURL = URL(fileURLWithPath: outputPath)
        try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try pngData.write(to: outURL, options: .atomic)
        print("SNAPSHOT_OK -> \(outURL.path)")
    }

    static func renderUIPreviews(outputDirectory: String) async throws {
        let outDir = URL(fileURLWithPath: outputDirectory, isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let config = LaunchConfiguration(
            initialStage: 4,
            players: 2,
            trainer: TrainerState(infHealth: true, infWeapon: true, oneHitKill: false, unlockAllLevels: true),
            startMuted: true,
            silentAudio: true
        )
        let controller = DoubleEdgedWindowController(configuration: config)
        defer { controller.stageView.shutdown() }
        controller.window?.setFrameOrigin(NSPoint(x: -16_000, y: -16_000))
        controller.window?.orderBack(nil)
        controller.stageView.model.guideVisible = true
        controller.stageView.layoutSubtreeIfNeeded()

        let gameView = controller.stageView.gameView
        _ = await waitUntil(timeout: 22.0) {
            guard let st = await gameView.queryBridgeState() else { return false }
            return st.frameLabel == "the_game" && st.p1HP == 100
        }
        try? await Task.sleep(nanoseconds: 450_000_000)
        gameView.warpToBoss()
        try? await Task.sleep(nanoseconds: 1_200_000_000)

        // 1. Render @2x Trainer Toolbar + Live Stage 1-4 Talos WebGL Canvas Composite
        let toolbarImg = try rasterizeSwiftUIViewAt2x(
            TrainerToolbarStrip(
                model: controller.stageView.model,
                onToggleInfHealth: {},
                onToggleInfWeapon: {},
                onToggleOneHitKill: {},
                onUnlockAll: {},
                onSelectPlayers: { _ in },
                onJumpStage: { _ in },
                onOpenWorldMap: {},
                onTogglePause: {},
                onToggleMute: {},
                onRestart: {},
                onToggleGuide: {}
            )
            .environment(\.colorScheme, .dark),
            pointSize: CGSize(width: 1100, height: 46)
        )

        guard let canvasPNG = await gameView.captureCanvasPNGData(),
              let dp = CGDataProvider(data: canvasPNG as CFData),
              let canvasCG = CGImage(pngDataProviderSource: dp, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw NSError(domain: "DoubleEdgedPreview", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to capture live WebGL canvas"])
        }

        let totalW = 2200
        let totalH = 1600 + 92
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: nil,
            width: totalW,
            height: totalH,
            bitsPerComponent: 8,
            bytesPerRow: totalW * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.interpolationQuality = .none
            ctx.draw(canvasCG, in: CGRect(x: 0, y: 0, width: 2200, height: 1600))
            ctx.interpolationQuality = .high
            ctx.draw(toolbarImg, in: CGRect(x: 0, y: 1600, width: 2200, height: 92))
            if let composed = ctx.makeImage() {
                try CatalogArtworkRenderer.savePNG(composed, to: outDir.appendingPathComponent("live_trainer_window.png"))
            }
        }

        // 2. Render @2x Offscreen Previews of Independent Non-Activating Move Guide Panel (all 4 tabs!)
        let tabSlugs: [(GuideSectionTab, String)] = [
            (.controls, "move_guide_controls.png"),
            (.moves, "move_guide_moves.png"),
            (.weapons, "move_guide_weapons.png"),
            (.bosses, "move_guide_bosses.png")
        ]
        for (tab, fileName) in tabSlugs {
            let state = GuidePanelState()
            state.selectedTab = tab
            let guideCG = try rasterizeSwiftUIViewAt2x(
                GuidePanelRootView(state: state, onJumpStage: { _, _ in }, onTabChanged: {})
                    .environment(\.colorScheme, .dark),
                pointSize: CGSize(width: 500, height: 700)
            )
            try CatalogArtworkRenderer.savePNG(guideCG, to: outDir.appendingPathComponent(fileName))
        }
        print("UI_PREVIEWS_OK -> \(outDir.path)")
    }

    private static func rasterizeSwiftUIViewAt2x<V: View>(_ view: V, pointSize: CGSize) throws -> CGImage {
        let renderer = ImageRenderer(content: view.frame(width: pointSize.width, height: pointSize.height))
        renderer.scale = 2.0
        guard let cg = renderer.cgImage else {
            throw NSError(domain: "DoubleEdgedPreview", code: 2, userInfo: [NSLocalizedDescriptionKey: "SwiftUI ImageRenderer failed"])
        }
        return cg
    }
}

@main
@MainActor
enum DoubleEdgedAppEntry {
    private static var retainedDelegate: DoubleEdgedAppDelegate?

    static func main() {
        // Prevent macOS Press-and-Hold accent menu from stealing P2 WASD/GH keys during rapid holds!
        UserDefaults.standard.register(defaults: ["ApplePressAndHoldEnabled": false])

        let args = CommandLine.arguments
        if args.contains("--self-test") {
            let app = NSApplication.shared
            app.setActivationPolicy(.prohibited)
            Task { @MainActor in
                do {
                    try await HeadlessHarness.runSelfTest()
                    fflush(stdout)
                    exit(0)
                } catch {
                    fputs("SELF_TEST_FAILED: \(error.localizedDescription)\n", stderr)
                    fflush(stderr)
                    exit(1)
                }
            }
            RunLoop.main.run()
            return
        }

        if let snapIdx = args.firstIndex(of: "--player-snapshot"), snapIdx + 1 < args.count {
            let outPath = args[snapIdx + 1]
            let cfg = LaunchConfiguration.fromCommandLine(arguments: args)
            let warpBoss = args.contains("--boss")
            let app = NSApplication.shared
            app.setActivationPolicy(.prohibited)
            Task { @MainActor in
                do {
                    try await HeadlessHarness.runPlayerSnapshot(
                        outputPath: outPath,
                        stage: cfg.initialStage,
                        players: cfg.players,
                        warpBoss: warpBoss
                    )
                    fflush(stdout)
                    exit(0)
                } catch {
                    fputs("SNAPSHOT_FAILED: \(error.localizedDescription)\n", stderr)
                    fflush(stderr)
                    exit(1)
                }
            }
            RunLoop.main.run()
            return
        }

        if let prevIdx = args.firstIndex(of: "--render-ui-previews"), prevIdx + 1 < args.count {
            let outDir = args[prevIdx + 1]
            let app = NSApplication.shared
            app.setActivationPolicy(.prohibited)
            Task { @MainActor in
                do {
                    try await HeadlessHarness.renderUIPreviews(outputDirectory: outDir)
                    fflush(stdout)
                    exit(0)
                } catch {
                    fputs("UI_PREVIEWS_FAILED: \(error.localizedDescription)\n", stderr)
                    fflush(stderr)
                    exit(1)
                }
            }
            RunLoop.main.run()
            return
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let config = LaunchConfiguration.fromCommandLine(arguments: args)
        let delegate = DoubleEdgedAppDelegate(configuration: config)
        retainedDelegate = delegate
        app.delegate = delegate
        app.run()
    }
}
