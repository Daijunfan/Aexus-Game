import AppKit
import Darwin
import Foundation
import TankCore
import WebKit

@main
@MainActor
struct TankClassicsApplicationMain {
    static func main() {
        let arguments = CommandLine.arguments
        let options: TankLaunchOptions
        do {
            options = try TankLaunchOptions(arguments)
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }

        if options.selfTestLobby {
            setenv("TANK_SILENT", "1", 1)
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
            do {
                try TankWindowController.checkLobbyRouting()
                print("LOBBY_SELF_TEST_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("LOBBY_SELF_TEST_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }

        if let outDir = options.renderCollectionUIDir {
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
            do {
                try CollectionCapture.render(to: URL(fileURLWithPath: outDir, isDirectory: true))
                print("COLLECTION_UI_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("COLLECTION_UI_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }

        if options.selfTest || options.playerSnapshotPath != nil {
            setenv("TANK_SILENT", "1", 1)
            let app = NSApplication.shared
            _ = app.setActivationPolicy(.prohibited)
            do {
                let snapshotURL = options.playerSnapshotPath.map { URL(fileURLWithPath: $0) }
                try checkPlayer(snapshotURL: snapshotURL, options: options)
                if options.selfTest {
                    guard try OriginalAudioBridge.verifyOffline() else {
                        throw CheckFailure("native offline stereo audio verification failed")
                    }
                    print("OFFLINE_AUDIO_OK")
                }
                print("SELF_TEST_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("SELF_TEST_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }

        let app = NSApplication.shared
        _ = app.setActivationPolicy(.regular)
        let delegate = TankAppDelegate(options: options)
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

    private static func checkPlayer(snapshotURL: URL?, options: TankLaunchOptions) throws {
        let resources = try TankResources.directory()
        let catalog = try TankCatalog.load(from: resources)
        guard let game = try options.resolveGame(in: catalog) ?? catalog.games.first else {
            throw CheckFailure("catalog contains no games")
        }

        let mode = options.playMode
        let stageWidth = max(256, min(960, game.stageWidth))
        let stageHeight = max(240, min(720, game.stageHeight))
        let stage = NSRect(x: 0, y: 0, width: stageWidth, height: stageHeight)
        let window = NSWindow(contentRect: stage, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false

        let view = OriginalGameView(
            frame: stage,
            resources: resources,
            offscreen: true,
            game: game,
            mode: mode,
            startMuted: true
        )
        let expectedFile = game.mediaFile(for: mode)
        let probeSource = probeScript
            .replacingOccurrences(of: "__GAME__", with: game.id)
            .replacingOccurrences(of: "__MODE__", with: mode.rawValue)
            .replacingOccurrences(of: "__RUNTIME__", with: game.runtime.rawValue)
            .replacingOccurrences(of: "__SOURCE__", with: expectedFile)

        view.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        window.contentView = view
        view.layoutSubtreeIfNeeded()

        var outcome: Result<Void, Error>?
        var lastState = "waiting for WebKit"
        let probe = Task { @MainActor in
            do {
                while true {
                    try Task.checkCancellation()
                    if view.isLoading {
                        try await Task.sleep(for: .milliseconds(150))
                        continue
                    }
                    let value = try await view.evaluateJavaScript(probeSource, in: nil, contentWorld: .page)
                    guard let state = value as? String else {
                        throw CheckFailure("unexpected response from player host")
                    }
                    if state != lastState {
                        lastState = state
                        FileHandle.standardError.write(Data("PLAYER[\(game.id)/\(mode.rawValue)]: \(state)\n".utf8))
                    }
                    if state.hasPrefix("error:") {
                        throw CheckFailure(state)
                    }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(150))
                }
                let liveCheck = try await view.evaluateJavaScript("""
                    (() => {
                        const host = window.tankHost, surface = host.getCanvas(), core = host.nes || host.player;
                        const initial = host.mode;
                        if (!host.setGod(false)) return false;
                        for (const {id} of host.entry.liveOptions) {
                            if (!host.setCheat(id, true) || !host.getCheatState().enabled.includes(id)) return false;
                            if (!host.setCheat(id, false) || host.getCheatState().enabled.includes(id)) return false;
                        }
                        return host.setGod(initial === 'god') && host === window.tankHost &&
                            core === (host.nes || host.player) && surface === host.getCanvas();
                    })()
                    """, in: nil, contentWorld: .page)
                guard liveCheck as? Bool == true else { throw CheckFailure("live switches or player identity failed") }
                print("LIVE_TOGGLE_OK \(game.id) options=\(game.liveOptions.count)")
                if let snapshotURL {
                    lastState = "encoding rendered canvas PNG"
                    try await saveSnapshot(of: view, to: snapshotURL)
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

        let deadline = ProcessInfo.processInfo.systemUptime + 60
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        guard let outcome else {
            throw CheckFailure("player timed out (\(lastState), URL \(view.url?.absoluteString ?? "unavailable"), progress \(view.estimatedProgress))")
        }
        try outcome.get()
    }

    private static func saveSnapshot(of view: WKWebView, to url: URL) async throws {
        let value = try await view.evaluateJavaScript("""
            (() => {
                const canvas = window.tankHost?.getCanvas?.();
                if (!canvas) return '';
                const h = window.tankHost;
                if (h.game === 'battle-city-1985') {
                    for (let i=0; i<6 && h.readRam(0x68)!==128; i++) {
                        h.stepFrames(80); h.setNesButton(0,"START",true); h.stepFrames(2); h.setNesButton(0,"START",false);
                    }
                    h.selectStage(12); h.stepFrames(220);
                    h.setNesButton(0,"UP",true); h.setNesButton(0,"A",true); h.stepFrames(46);
                    h.setNesButton(0,"UP",false); h.setNesButton(0,"A",false);
                    if (h.readRam(0x85)!==12 || h.readRam(0x68)!==128) return '';
                }
                const image = document.createElement('canvas');
                image.width=canvas.width*2; image.height=canvas.height*2;
                const ctx=image.getContext('2d'); ctx.imageSmoothingEnabled=false;
                ctx.drawImage(canvas,0,0,image.width,image.height);
                return image.toDataURL('image/png');
            })()
            """, in: nil, contentWorld: .page)
        try Task.checkCancellation()
        let prefix = "data:image/png;base64,"
        guard let value = value as? String,
              value.hasPrefix(prefix),
              let png = Data(base64Encoded: String(value.dropFirst(prefix.count))),
              NSBitmapImageRep(data: png) != nil else {
            throw CheckFailure("could not encode rendered WebKit canvas as PNG")
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url, options: .atomic)
    }

    private static let probeScript = """
        (() => {
            const host = window.tankHost;
            if (!host) return 'waiting for tankHost';
            if (host.error) return 'error: ' + host.error;
            if (host.ready !== true) return 'loading game media';
            if (host.game !== '__GAME__' || host.mode !== '__MODE__' || host.runtime !== '__RUNTIME__') {
                return 'error: route mismatch ' + host.game + '/' + host.mode + '/' + host.runtime;
            }
            if (!String(host.source || '').endsWith('__SOURCE__')) {
                return 'error: unexpected source ' + host.source;
            }
            const meta = host.getMeta ? host.getMeta() : null;
            if (!meta || !(meta.width > 0 && meta.height > 0)) {
                return 'waiting for stage metadata';
            }
            if (host.runtime === 'swf' && host.player?.ruffle) {
                const api = host.player.ruffle();
                api.volume = 0;
                if (!host.offscreenClockStarted) {
                    host.offscreenClockStarted = true;
                    api.resume();
                    if (document.hidden) document.dispatchEvent(new Event('visibilitychange'));
                }
            }
            const canvas = host.getCanvas ? host.getCanvas() : null;
            if (!canvas || !canvas.width || !canvas.height) return 'waiting for painted canvas';
            const sample = document.createElement('canvas');
            sample.width = 48;
            sample.height = 36;
            const ctx = sample.getContext('2d');
            ctx.drawImage(canvas, 0, 0, sample.width, sample.height);
            const pixels = ctx.getImageData(0, 0, sample.width, sample.height).data;
            const colors = new Set();
            for (let i = 0; i < pixels.length; i += 4) {
                if (pixels[i + 3] < 128) continue;
                colors.add(((pixels[i] >> 4) << 8) | ((pixels[i + 1] >> 4) << 4) | (pixels[i + 2] >> 4));
                if (colors.size >= 4) return 'ready';
            }
            return 'loaded, waiting for painted pixels (' + canvas.width + 'x' + canvas.height + ')';
        })()
        """
}

@MainActor
final class TankAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: TankWindowController?
    private let options: TankLaunchOptions
    private var pendingURL: URL?

    init(options: TankLaunchOptions) {
        self.options = options
        super.init()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.last else { return }
        if let controller = windowController {
            apply(url: url, to: controller)
        } else {
            pendingURL = url
        }
    }

    private func apply(url: URL, to controller: TankWindowController) {
        var parsed = TankLaunchOptions()
        parsed.apply(url: url)
        guard let id = parsed.gameID, let game = controller.resolveGame(id: id) else { return }
        controller.play(
            game,
            godMode: parsed.modeExplicitlySet ? parsed.godMode : nil,
            forceMute: parsed.muted
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = TankWindowController(options: options)
        windowController = controller
        installMainMenu(targeting: controller)
        if let pendingURL {
            apply(url: pendingURL, to: controller)
            self.pendingURL = nil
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

    private func installMainMenu(targeting controller: TankWindowController) {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(
            withTitle: "About Tank Classics",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Hide Tank Classics",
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
            withTitle: "Quit Tank Classics",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        // 2. Game Menu
        let gameMenuItem = NSMenuItem()
        mainMenu.addItem(gameMenuItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenuItem.submenu = gameMenu

        for (title, key, action) in [
            ("合集大厅", "l", #selector(TankWindowController.handleLobby(_:))),
            ("实时切换原版 / 无敌模式", "g", #selector(TankWindowController.handleToggleMode(_:))),
            ("查看本作键位", "/", #selector(TankWindowController.handleHelp(_:)))
        ] {
            let item = gameMenu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.target = controller
        }

        gameMenu.addItem(.separator())

        let pauseItem = NSMenuItem(
            title: "暂停 / 恢复游戏",
            action: #selector(TankWindowController.handleTogglePause(_:)),
            keyEquivalent: "p"
        )
        pauseItem.target = controller
        pauseItem.keyEquivalentModifierMask = [.command]
        gameMenu.addItem(pauseItem)

        let muteItem = NSMenuItem(
            title: "静音 / 恢复声音",
            action: #selector(TankWindowController.handleToggleMute(_:)),
            keyEquivalent: "m"
        )
        muteItem.target = controller
        muteItem.keyEquivalentModifierMask = [.command, .option]
        gameMenu.addItem(muteItem)

        gameMenu.addItem(.separator())

        let restartItem = NSMenuItem(
            title: "重新开始当前游戏",
            action: #selector(TankWindowController.handleReturnToTitle(_:)),
            keyEquivalent: "r"
        )
        restartItem.target = controller
        restartItem.keyEquivalentModifierMask = [.command]
        gameMenu.addItem(restartItem)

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
