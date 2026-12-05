import AppKit
import Darwin
import Foundation
import HoboRenderer
import WebKit

@main
@MainActor
struct HoboBrawlApplicationMain {
    static func main() {
        let arguments = CommandLine.arguments
        let options: HoboLaunchOptions
        do { options = try HoboLaunchOptions(arguments) }
        catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
        if arguments.contains("--self-test-lobby") {
            setenv("HOBO_SILENT", "1", 1)
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
            do {
                try HoboWindowController.checkLobbyRouting()
                print("LOBBY_SELF_TEST_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("LOBBY_SELF_TEST_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }
        if let i = arguments.firstIndex(of: "--render-collection-ui") {
            _ = NSApplication.shared.setActivationPolicy(.prohibited)
            do {
                guard arguments.indices.contains(i + 1) else { throw CheckFailure("--render-collection-ui requires a directory") }
                try CollectionCapture.render(to: URL(fileURLWithPath: arguments[i + 1], isDirectory: true))
                print("COLLECTION_UI_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("COLLECTION_UI_FAILED: \(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
        }
        if arguments.contains("--self-test") || arguments.contains("--player-snapshot") {
            setenv("HOBO_SILENT", "1", 1)
            let app = NSApplication.shared
            // A command-line process may already be prohibited and decline this transition.
            _ = app.setActivationPolicy(.prohibited)
            do {
                try checkPlayer(snapshotURL: snapshotDestination(arguments), options: options)
                if arguments.contains("--self-test") {
                    guard try OriginalAudioBridge.verifyOffline() else {
                        throw CheckFailure("native offline stereo verification failed")
                    }
                    print("OFFLINE_AUDIO_OK")
                }
                print("SELF_TEST_OK")
                return
            } catch {
                FileHandle.standardError.write(Data("SELF_TEST_FAILED: \(error.localizedDescription)\n".utf8))
                // checkPlayer has unwound, including its deferred teardown.
                exit(EXIT_FAILURE)
            }
        }

        let app = NSApplication.shared
        _ = app.setActivationPolicy(.regular)
        let delegate = HoboAppDelegate(options: options)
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
        guard let option = arguments.firstIndex(of: "--player-snapshot") else { return nil }
        let path = arguments.dropFirst(option + 1).first
        guard let path, !path.isEmpty, !path.hasPrefix("--") else {
            throw CheckFailure("--player-snapshot requires a PNG output path")
        }
        return URL(fileURLWithPath: path)
    }

    private static func checkPlayer(snapshotURL: URL?, options: HoboLaunchOptions) throws {
        let resources = try OriginalResources.directory()
        let stage = NSRect(x: 0, y: 0, width: 600, height: 450)
        let window = NSWindow(contentRect: stage, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let edition = options.edition ?? HoboEdition.all[0]
        let mode = options.godMode ? "god" : "original"
        let expectedMovie = edition.number == 1 && !options.godMode ? "original.swf"
            : "editions/\(edition.id)/\(mode).swf"
        let view = OriginalGameView(frame: stage, resources: resources, offscreen: true, edition: edition, godMode: options.godMode)
        let probeSource = probeScript.replacingOccurrences(of: "__EDITION__", with: edition.id)
            .replacingOccurrences(of: "__MODE__", with: mode)
            .replacingOccurrences(of: "__SOURCE__", with: expectedMovie)
        // Suspend WebKit media before the first run-loop turn can deliver movie data.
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
                        throw CheckFailure("unexpected response from the original player")
                    }
                    if state != lastState {
                        lastState = state
                        FileHandle.standardError.write(Data("PLAYER: \(state)\n".utf8))
                    }
                    if state.hasPrefix("error:") { throw CheckFailure(state) }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(150))
                }
                if let snapshotURL {
                    lastState = "encoding the original movie canvas"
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

        // Keep AppKit and WebKit serviced even if a WebContent process never replies.
        let deadline = ProcessInfo.processInfo.systemUptime + 60
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        guard let outcome else {
            throw CheckFailure("original player timed out (\(lastState), URL \(view.url?.absoluteString ?? "unavailable"), page progress \(view.estimatedProgress))")
        }
        try outcome.get()
    }

    private static func saveSnapshot(of view: WKWebView, to url: URL) async throws {
        let value = try await view.evaluateJavaScript("""
            window.hoboHost.player.shadowRoot.querySelector('canvas').toDataURL('image/png')
            """, in: nil, contentWorld: .page)
        try Task.checkCancellation()
        let prefix = "data:image/png;base64,"
        guard let value = value as? String, value.hasPrefix(prefix),
              let png = Data(base64Encoded: String(value.dropFirst(prefix.count))),
              NSBitmapImageRep(data: png) != nil else {
            throw CheckFailure("could not encode the rendered WebKit canvas as PNG")
        }
        try png.write(to: url, options: .atomic)
    }

    private static let probeScript = """
        (() => {
            const host = window.hoboHost;
            if (!host) return 'waiting for player host';
            if (host.error) return 'error: ' + host.error;
            if (host.ready !== true) return 'loading original.swf';
            const api = host.player.ruffle();
            const m = api.metadata;
            if (!m) return 'waiting for movie metadata';
            if (host.edition !== '__EDITION__' || host.mode !== '__MODE__' ||
                !String(host.source).endsWith('__SOURCE__')) return 'error: unexpected edition or movie route';
            if (!(m.width > 0 && m.height > 0 && m.frameRate > 0)) {
                return 'error: unexpected movie ' + m.width + 'x' + m.height + ' @ ' + m.frameRate;
            }
            api.volume = 0;
            if (api.volume !== 0) return 'error: could not mute original player';
            // An unordered NSWindow was hidden before the player subscribed to visibilitychange.
            // Deliver that initial state once so Ruffle starts its built-in background clock.
            if (!host.offscreenClockStarted) {
                host.offscreenClockStarted = true;
                api.resume();
                if (document.hidden) document.dispatchEvent(new Event('visibilitychange'));
            }
            const canvas = host.player.shadowRoot?.querySelector('canvas');
            if (!canvas || !canvas.width || !canvas.height) return 'waiting for movie canvas';
            const sample = document.createElement('canvas');
            sample.width = 48;
            sample.height = 36;
            const ctx = sample.getContext('2d');
            ctx.drawImage(canvas, 0, 0, sample.width, sample.height);
            const pixels = ctx.getImageData(0, 0, sample.width, sample.height).data;
            const colors = new Set();
            for (let i = 0; i < pixels.length; i += 4) {
                if (pixels[i + 3] < 128) continue;
                colors.add(((pixels[i] >> 4) << 8) | ((pixels[i+1] >> 4) << 4) | (pixels[i+2] >> 4));
                if (colors.size >= 4) return 'ready';
            }
            return 'loaded movie, waiting for painted canvas (' + canvas.width + 'x' +
                canvas.height + ', ' + document.visibilityState + ', mode=' +
                api.loadedConfig?.backgroundExecutionMode + ', playing=' + api.isPlaying + ')';
        })()
        """
}

@MainActor
final class HoboAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: HoboWindowController?
    private let options: HoboLaunchOptions
    private var pendingLaunch: (HoboEdition, Bool, Bool)?
    init(options: HoboLaunchOptions) { self.options = options; super.init() }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == "hobo-brawl", url.host == "play",
                  let edition = HoboEdition.named(url.lastPathComponent),
                  let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { continue }
            let mode = parts.queryItems?.first { $0.name == "mode" }?.value ?? "original"
            guard ["original", "god"].contains(mode) else { continue }
            let muted = parts.queryItems?.first { $0.name == "mute" }?.value == "1"
            if let controller = windowController { controller.play(edition, godMode: mode == "god", forceMute: muted) }
            else { pendingLaunch = (edition, mode == "god", muted) }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = HoboWindowController(options: options)
        self.windowController = controller
        installMainMenu(targeting: controller)
        if let (edition, god, muted) = pendingLaunch {
            controller.play(edition, godMode: god, forceMute: muted)
            pendingLaunch = nil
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

        for (title, key, action) in [
            ("版本大厅", "l", #selector(HoboWindowController.handleLobby(_:))),
            ("切换原版 / 无限生命并重载", "g", #selector(HoboWindowController.handleToggleMode(_:))),
            ("键位与出招表", "/", #selector(HoboWindowController.handleHelp(_:)))
        ] {
            let item = gameMenu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.target = controller
        }
        gameMenu.addItem(.separator())
        let progressItem = gameMenu.addItem(withTitle: "标记下一个检查点或通关", action: #selector(HoboWindowController.handleProgress(_:)), keyEquivalent: "p")
        progressItem.keyEquivalentModifierMask = [.command, .shift]
        progressItem.target = controller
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
