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

        if arguments.contains("--self-test") || arguments.contains("--player-snapshot") {
            setenv("MUTINY_SILENT", "1", 1)
            let app = NSApplication.shared
            _ = app.setActivationPolicy(.prohibited)
            do {
                try checkPlayer(snapshotURL: snapshotDestination(arguments), mode: options.mode)
                if arguments.contains("--self-test") {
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

    private static func snapshotDestination(_ arguments: [String]) throws -> URL? {
        guard let idx = arguments.firstIndex(of: "--player-snapshot") else { return nil }
        let path = arguments.dropFirst(idx + 1).first
        guard let path, !path.isEmpty, !path.hasPrefix("--") else {
            throw CheckFailure("--player-snapshot requires a PNG output path")
        }
        return URL(fileURLWithPath: path)
    }

    private static func checkPlayer(snapshotURL: URL?, mode: MutinyMode) throws {
        let resources = try OriginalResources.directory()
        let stage = NSRect(x: 0, y: 0, width: 1100, height: 800)
        let window = NSWindow(contentRect: stage, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = OriginalGameView(frame: stage, resources: resources, offscreen: true, mode: mode, startMuted: true)
        let probeSource = probeScript
            .replacingOccurrences(of: "__MODE__", with: mode.rawValue)
            .replacingOccurrences(of: "__SOURCE__", with: mode.swfFilename)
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
                        FileHandle.standardError.write(Data("PLAYER[\(mode.rawValue)]: \(state)\n".utf8))
                    }
                    if state.hasPrefix("error:") { throw CheckFailure(state) }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(150))
                }
                if let snapshotURL {
                    try await Task.sleep(for: .milliseconds(1500))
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

        let deadline = ProcessInfo.processInfo.systemUptime + 45
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        guard let outcome else {
            throw CheckFailure("player timed out (\(lastState), URL \(view.url?.absoluteString ?? "nil"))")
        }
        try outcome.get()
    }

    private static func saveSnapshot(of view: WKWebView, to url: URL) async throws {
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

    private static let probeScript = """
        (() => {
            const host = window.mutinyHost;
            if (!host) return 'waiting for host';
            if (host.error) return 'error: ' + host.error;
            if (host.ready !== true) return 'loading __SOURCE__';
            const api = host.player.ruffle();
            const m = api.metadata;
            if (!m) return 'waiting for metadata';
            if (host.mode !== '__MODE__' || !String(host.source).endsWith('__SOURCE__')) {
                return 'error: unexpected mode or swf route';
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
}

@MainActor
final class MutinyAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: MutinyWindowController?
    private let options: MutinyLaunchOptions
    private var pendingURLMode: (MutinyMode, Bool)?

    init(options: MutinyLaunchOptions) {
        self.options = options
        super.init()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == "pirate-legion-treasure",
                  let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { continue }
            let modeStr = parts.queryItems?.first { $0.name == "mode" }?.value ?? "original"
            guard let mode = MutinyMode(rawValue: modeStr) else { continue }
            let muted = parts.queryItems?.first { $0.name == "mute" }?.value == "1"
            if let controller = windowController {
                controller.loadGame(mode: mode, muted: muted)
            } else {
                pendingURLMode = (mode, muted)
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = MutinyWindowController(options: options)
        windowController = controller
        installMainMenu(targeting: controller)
        if let (mode, muted) = pendingURLMode {
            controller.loadGame(mode: mode, muted: muted)
            pendingURLMode = nil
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

    private func installMainMenu(targeting controller: MutinyWindowController) {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Pirate Legion Treasure")
        appMenu.addItem(withTitle: "关于海盗军团抢宝藏", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let gameItem = NSMenuItem()
        let gameMenu = NSMenu(title: "游戏")
        let toggleMode = NSMenuItem(title: "切换原版 / 无敌爽玩版", action: #selector(MutinyWindowController.handleToggleMode(_:)), keyEquivalent: "g")
        toggleMode.target = controller
        gameMenu.addItem(toggleMode)
        let restart = NSMenuItem(title: "重新开始", action: #selector(MutinyWindowController.handleRestart(_:)), keyEquivalent: "r")
        restart.target = controller
        gameMenu.addItem(restart)
        let mute = NSMenuItem(title: "静音 / 恢复声音", action: #selector(MutinyWindowController.handleToggleMute(_:)), keyEquivalent: "m")
        mute.keyEquivalentModifierMask = [.command, .option]
        mute.target = controller
        gameMenu.addItem(mute)
        gameMenu.addItem(.separator())
        let guide = NSMenuItem(title: "15 种武器与双人指南", action: #selector(MutinyWindowController.handleToggleGuide(_:)), keyEquivalent: "/")
        guide.target = controller
        gameMenu.addItem(guide)
        gameItem.submenu = gameMenu
        mainMenu.addItem(gameItem)

        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "显示")
        let fullScreen = NSMenuItem(title: "进入/退出全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.control, .command]
        viewMenu.addItem(fullScreen)
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "窗口")
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        NSApp.mainMenu = mainMenu
    }
}
