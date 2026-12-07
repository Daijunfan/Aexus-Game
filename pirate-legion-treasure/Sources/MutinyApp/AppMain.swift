import AppKit
import Darwin
import Foundation
import WebKit

@main
@MainActor
struct PirateLegionTreasureAppMain {
    static func main() {
        let arguments = CommandLine.arguments
        let options: MutinyLaunchOptions
        do {
            options = try MutinyLaunchOptions(arguments)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }

        let isHeadlessTask = arguments.contains("--self-test")
            || arguments.contains("--player-snapshot")
            || arguments.contains("--guide-snapshot")
            || arguments.contains("--window-snapshot")

        if isHeadlessTask {
            setenv("MUTINY_SILENT", "1", 1)
            let app = NSApplication.shared
            _ = app.setActivationPolicy(.prohibited)
            do {
                if let guideURL = flagDestination(arguments, flag: "--guide-snapshot") {
                    try MutinyGuidePanel.renderOffscreenPNG(to: guideURL)
                    print("GUIDE_SNAPSHOT_OK path=\(guideURL.path)")
                    if !arguments.contains("--self-test")
                        && !arguments.contains("--player-snapshot")
                        && !arguments.contains("--window-snapshot") {
                        return
                    }
                }
                try checkPlayer(
                    snapshotURL: flagDestination(arguments, flag: "--player-snapshot"),
                    windowSnapshotURL: flagDestination(arguments, flag: "--window-snapshot"),
                    options: options,
                    verifyLiveBridge: arguments.contains("--self-test")
                )
                if arguments.contains("--self-test") {
                    try verifyMenuShortcutsUnique()
                    guard try OriginalAudioBridge.verifyOffline() else {
                        throw CheckFailure("native offline stereo verification failed")
                    }
                    print("OFFLINE_AUDIO_OK")
                }
                print("SELF_TEST_OK mode=\(options.mode.rawValue)")
                return
            } catch {
                FileHandle.standardError.write(Data("SELF_TEST_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }

        let app = NSApplication.shared
        _ = app.setActivationPolicy(.regular)
        let delegate = MutinyAppDelegate(options: options)
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    private struct CheckFailure: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }

    private static func flagDestination(_ arguments: [String], flag: String) -> URL? {
        guard let idx = arguments.firstIndex(of: flag) else { return nil }
        let path = arguments.dropFirst(idx + 1).first
        guard let path, !path.isEmpty, !path.hasPrefix("--") else { return nil }
        return URL(fileURLWithPath: path)
    }

    private static func verifyMenuShortcutsUnique() throws {
        let opts = try MutinyLaunchOptions(["PirateLegionTreasureApp", "--mute"])
        let controller = MutinyWindowController(options: opts)
        defer { controller.shutdownCleanly() }
        let menu = MutinyAppDelegate.buildMainMenu(targeting: controller)

        var seen: [String: String] = [:]
        func walk(_ m: NSMenu) throws {
            for item in m.items {
                if !item.keyEquivalent.isEmpty {
                    let key = "\(item.keyEquivalentModifierMask.rawValue):\(item.keyEquivalent.lowercased())"
                    if let prev = seen[key] {
                        throw CheckFailure("Duplicate menu shortcut \(key) between '\(prev)' and '\(item.title)'")
                    }
                    seen[key] = item.title
                }
                if let sub = item.submenu {
                    try walk(sub)
                }
            }
        }
        try walk(menu)
    }

    private static func checkPlayer(
        snapshotURL: URL?,
        windowSnapshotURL: URL?,
        options: MutinyLaunchOptions,
        verifyLiveBridge: Bool
    ) throws {
        let resources = try OriginalResources.directory()
        let stage = NSRect(x: 0, y: 0, width: 1100, height: 846)
        let window = NSWindow(contentRect: stage, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = OriginalGameView(
            frame: NSRect(x: 0, y: 0, width: 1100, height: 800),
            resources: resources,
            offscreen: true,
            options: options,
            startMuted: true
        )
        let stageContainer = MutinyStageView(
            frame: stage,
            state: view.liveState,
            muted: true,
            guideOpen: false,
            surface: view
        )
        view.onLiveStateChanged = { [weak stageContainer] st in
            stageContainer?.update(state: st, muted: true, guideOpen: false)
        }
        view.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        window.contentView = stageContainer
        stageContainer.layoutSubtreeIfNeeded()

        var outcome: Result<Void, Error>?
        var lastState = "waiting for WebKit"
        let expectedMode = options.mode.rawValue
        let probe = Task { @MainActor in
            do {
                while true {
                    try Task.checkCancellation()
                    if view.isLoading {
                        try await Task.sleep(for: .milliseconds(120))
                        continue
                    }
                    let value = try await view.evaluateJavaScript(
                        probeScript.replacingOccurrences(of: "__MODE__", with: expectedMode),
                        in: nil,
                        contentWorld: .page
                    )
                    guard let state = value as? String else {
                        throw CheckFailure("unexpected response from player host")
                    }
                    if state != lastState {
                        lastState = state
                        FileHandle.standardError.write(Data("PLAYER[\(expectedMode)]: \(state)\n".utf8))
                    }
                    if state.hasPrefix("error:") { throw CheckFailure(state) }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(120))
                }

                if verifyLiveBridge {
                    let bridgeVerifyResult = try await view.callAsyncJavaScript(
                        liveBridgeSelfTestBody,
                        arguments: [:],
                        in: nil,
                        contentWorld: .page
                    )
                    guard let okStr = bridgeVerifyResult as? String, okStr == "LIVE_BRIDGE_OK" else {
                        throw CheckFailure("live bridge check failed: \(String(describing: bridgeVerifyResult))")
                    }
                    // Also instantiate MutinyGuidePanel offscreen and verify non-activating properties & Ruffle non-freeze
                    let panel = MutinyGuidePanel()
                    guard panel.canBecomeKey == false && panel.canBecomeMain == false else {
                        throw CheckFailure("MutinyGuidePanel must never steal key/main window status")
                    }
                    let stillPlaying = try await view.evaluateJavaScript(
                        "(() => { window.mutinyInput.setFocus(false); return window.mutinyHost.isPlaying(); })()",
                        in: nil,
                        contentWorld: .page
                    ) as? Bool
                    guard stillPlaying == true else {
                        throw CheckFailure("Ruffle paused when auxiliary panel focus simulation ran")
                    }
                    FileHandle.standardError.write(Data("LIVE_BRIDGE_AND_GUIDE_PANEL_OK\n".utf8))
                }

                if let snapshotURL {
                    try await Task.sleep(for: .milliseconds(900))
                    try await saveCanvasSnapshot(of: view, to: snapshotURL)
                }
                if let windowSnapshotURL {
                    try await Task.sleep(for: .milliseconds(400))
                    let st = view.liveState
                    stageContainer.update(state: st, muted: false, guideOpen: true)
                    stageContainer.layoutSubtreeIfNeeded()
                    try await saveToolbarCompositeSnapshot(stage: stageContainer, webView: view, to: windowSnapshotURL)
                }
                outcome = .success(())
            } catch {
                outcome = .failure(error)
            }
        }
        defer {
            probe.cancel()
            view.stopLoading()
            window.contentView = nil
            window.close()
        }

        let deadline = ProcessInfo.processInfo.systemUptime + 45
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        guard let outcome else {
            throw CheckFailure("player timed out (\(lastState), URL \(view.url?.absoluteString ?? "nil"))")
        }
        try outcome.get()
    }

    private static func saveCanvasSnapshot(of view: WKWebView, to url: URL) async throws {
        let value = try await view.evaluateJavaScript(
            "window.mutinyHost.player.shadowRoot.querySelector('canvas').toDataURL('image/png')",
            in: nil, contentWorld: .page
        )
        let prefix = "data:image/png;base64,"
        guard let value = value as? String, value.hasPrefix(prefix),
              let png = Data(base64Encoded: String(value.dropFirst(prefix.count))),
              NSBitmapImageRep(data: png) != nil else {
            throw CheckFailure("could not encode rendered Ruffle canvas as PNG")
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url, options: .atomic)
    }

    private static func saveToolbarCompositeSnapshot(stage: MutinyStageView, webView: WKWebView, to url: URL) async throws {
        let scale: CGFloat = 2.0
        let w = Int(stage.bounds.width * scale)
        let h = Int(stage.bounds.height * scale)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else {
            throw CheckFailure("could not allocate composite bitmap")
        }
        rep.size = stage.bounds.size

        // Render top toolbar view
        let barRect = NSRect(x: 0, y: 0, width: stage.bounds.width, height: stage.bounds.height)
        stage.cacheDisplay(in: barRect, to: rep)

        // Composite the live Ruffle canvas below the 46pt bar
        let prefix = "data:image/png;base64,"
        if let value = try await webView.evaluateJavaScript(
            "window.mutinyHost.player.shadowRoot.querySelector('canvas').toDataURL('image/png')",
            in: nil, contentWorld: .page
        ) as? String,
           value.hasPrefix(prefix),
           let canvasPNG = Data(base64Encoded: String(value.dropFirst(prefix.count))),
           let canvasImg = NSImage(data: canvasPNG) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSGraphicsContext.current?.imageInterpolation = .high
            canvasImg.draw(
                in: NSRect(x: 0, y: 0, width: stage.bounds.width, height: stage.bounds.height - MutinyStageView.barHeight),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
            NSGraphicsContext.restoreGraphicsState()
        }

        guard let outData = rep.representation(using: .png, properties: [:]) else {
            throw CheckFailure("failed encoding composite window PNG")
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try outData.write(to: url, options: .atomic)
    }

    private static let probeScript = """
        (() => {
            const host = window.mutinyHost;
            if (!host) return 'waiting for host';
            if (host.error) return 'error: ' + host.error;
            if (host.ready !== true || host.bridgeReady !== true) return 'loading live.swf';
            const api = host.player.ruffle();
            const m = api.metadata;
            if (!m) return 'waiting for metadata';
            if (host.mode !== '__MODE__' || !String(host.source).endsWith('live.swf')) {
                return 'error: unexpected mode (' + host.mode + ') or swf (' + host.source + ')';
            }
            if (!(m.width === 550 && m.height === 400 && m.frameRate > 0)) {
                return 'error: unexpected movie ' + m.width + 'x' + m.height + ' @ ' + m.frameRate;
            }
            api.volume = 0;
            if (!host.offscreenClockStarted) {
                host.offscreenClockStarted = true;
                api.resume();
                if (document.hidden) document.dispatchEvent(new Event('visibilitychange'));
            }
            const canvas = host.player.shadowRoot?.querySelector('canvas');
            if (!canvas || !canvas.width || !canvas.height) return 'waiting for canvas';
            const sample = document.createElement('canvas');
            sample.width = 48; sample.height = 36;
            const ctx = sample.getContext('2d');
            ctx.drawImage(canvas, 0, 0, 48, 36);
            const pixels = ctx.getImageData(0, 0, 48, 36).data;
            const colors = new Set();
            for (let i = 0; i < pixels.length; i += 4) {
                if (pixels[i + 3] < 128) continue;
                colors.add(((pixels[i] >> 4) << 8) | ((pixels[i+1] >> 4) << 4) | (pixels[i+2] >> 4));
                if (colors.size >= 4) return 'ready';
            }
            return 'waiting for painted canvas (' + canvas.width + 'x' + canvas.height + ')';
        })()
        """

    private static let liveBridgeSelfTestBody = """
        const h = window.mutinyHost;
        const boot0 = h.bootId;
        const origHP = h.state.infHP;
        const origAmmo = h.state.infAmmo;

        let s = h.setAllLevelsUnlocked(true);
        if (s.u1p !== 15 || s.u2p !== 18 || s.reloadGen !== 1) return 'unlock_on_failed:' + JSON.stringify(s);
        s = h.setAllLevelsUnlocked(false);
        if (s.u1p !== 1 || s.reloadGen !== 1) return 'unlock_off_failed:' + JSON.stringify(s);
        s = h.setAllLevelsUnlocked(true);

        s = await h.jumpTo(5);
        for (let i = 0; i < 20 && s.t1hp <= 0; i++) {
            await new Promise(r => setTimeout(r, 50));
            s = h.getState();
        }
        if (s.level !== 5 || s.t1hp <= 0 || h.bootId !== boot0) return 'jump_lv5_failed:' + JSON.stringify(s);

        s = h.setInfiniteHealth(true);
        if (s.infHP !== true) return 'infhp_on_failed';
        s = h.setInfiniteHealth(false);
        if (s.infHP !== false) return 'infhp_off_failed';

        s = h.setInfiniteAmmo(true);
        if (s.infAmmo !== true) return 'infammo_on_failed';
        s = h.setInfiniteAmmo(false);
        if (s.infAmmo !== false) return 'infammo_off_failed';

        h.setInfiniteHealth(origHP);
        h.setInfiniteAmmo(origAmmo);
        if (h.bootId !== boot0 || h.state.reloadGen !== 1) return 'unexpected_reload';
        return 'LIVE_BRIDGE_OK';
        """
}

@MainActor
final class MutinyAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: MutinyWindowController?
    private let options: MutinyLaunchOptions
    private var pendingURLCommand: (MutinyMode, Bool?, Int?)?

    init(options: MutinyLaunchOptions) {
        self.options = options
        super.init()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == "pirate-legion-treasure",
                  let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { continue }
            let modeStr = parts.queryItems?.first { $0.name == "mode" }?.value ?? "original"
            let mode = MutinyMode(rawValue: modeStr) ?? .original
            let muteVal = parts.queryItems?.first { $0.name == "mute" }?.value
            let muted: Bool? = muteVal != nil ? (muteVal == "1") : nil
            let level = parts.queryItems?.first { $0.name == "level" }?.value.flatMap(Int.init)
            if let controller = windowController {
                controller.applyURLCommand(mode: mode, muted: muted, level: level)
            } else {
                pendingURLCommand = (mode, muted, level)
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = MutinyWindowController(options: options)
        windowController = controller
        NSApp.mainMenu = Self.buildMainMenu(targeting: controller)
        if let (mode, muted, level) = pendingURLCommand {
            controller.applyURLCommand(mode: mode, muted: muted, level: level)
            pendingURLCommand = nil
        }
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

    static func buildMainMenu(targeting controller: MutinyWindowController) -> NSMenu {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Pirate Legion Treasure")
        appMenu.addItem(withTitle: "关于海盗军团抢宝藏", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // 2. Game & Live Cheats Menu (100% unique shortcuts)
        let gameItem = NSMenuItem()
        let gameMenu = NSMenu(title: "游戏")

        let infHP = NSMenuItem(title: "己方无限生命（零重载实时开关）", action: #selector(MutinyWindowController.handleToggleInfiniteHealth(_:)), keyEquivalent: "1")
        infHP.target = controller
        gameMenu.addItem(infHP)

        let infAmmo = NSMenuItem(title: "全 15 种武器无限弹药（零重载实时开关）", action: #selector(MutinyWindowController.handleToggleInfiniteAmmo(_:)), keyEquivalent: "2")
        infAmmo.target = controller
        gameMenu.addItem(infAmmo)

        let toggleGod = NSMenuItem(title: "一键双开无敌模式（生命 + 弹药）", action: #selector(MutinyWindowController.handleToggleMode(_:)), keyEquivalent: "g")
        toggleGod.target = controller
        gameMenu.addItem(toggleGod)

        let unlockAll = NSMenuItem(title: "一键全解锁单人 15 关与双人 18 关", action: #selector(MutinyWindowController.handleToggleUnlockAll(_:)), keyEquivalent: "u")
        unlockAll.target = controller
        gameMenu.addItem(unlockAll)

        gameMenu.addItem(.separator())

        // Attach level selection items directly with unique shortcuts (⌘L, ⇧⌘L, ⇧⌘R + 1P/2P submenus)
        let levelMenu = controller.buildLevelSelectMenu(includeKeyEquivalents: true)
        for item in levelMenu.items {
            levelMenu.removeItem(item)
            gameMenu.addItem(item)
        }

        gameMenu.addItem(.separator())

        let restart = NSMenuItem(title: "重新开始游戏", action: #selector(MutinyWindowController.handleRestart(_:)), keyEquivalent: "r")
        restart.target = controller
        gameMenu.addItem(restart)

        let mute = NSMenuItem(title: "静音 / 恢复声音", action: #selector(MutinyWindowController.handleToggleMute(_:)), keyEquivalent: "m")
        mute.keyEquivalentModifierMask = [.command, .option]
        mute.target = controller
        gameMenu.addItem(mute)

        gameMenu.addItem(.separator())

        let guide = NSMenuItem(title: "15 种武器与双人键位辅助窗口", action: #selector(MutinyWindowController.handleToggleGuide(_:)), keyEquivalent: "/")
        guide.target = controller
        gameMenu.addItem(guide)

        gameItem.submenu = gameMenu
        mainMenu.addItem(gameItem)

        // 3. View Menu
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "显示")
        let fullScreen = NSMenuItem(title: "进入/退出全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.control, .command]
        viewMenu.addItem(fullScreen)
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // 4. Window Menu
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "窗口")
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        return mainMenu
    }
}
