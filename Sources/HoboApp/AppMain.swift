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
        if arguments.contains("--self-test") || arguments.contains("--player-snapshot") {
            setenv("HOBO_SILENT", "1", 1)
            let app = NSApplication.shared
            // A command-line process may already be prohibited and decline this transition.
            _ = app.setActivationPolicy(.prohibited)
            do {
                try checkPlayer(snapshotURL: snapshotDestination(arguments))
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
        let delegate = HoboAppDelegate()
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

    private static func checkPlayer(snapshotURL: URL?) throws {
        let resources = try OriginalResources.directory()
        let stage = NSRect(x: 0, y: 0, width: 600, height: 450)
        let window = NSWindow(contentRect: stage, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = OriginalGameView(frame: stage, resources: resources)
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
                    let value = try await view.evaluateJavaScript(probeScript, in: nil, contentWorld: .page)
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
            if (m.width !== 600 || m.height !== 450 || m.frameRate !== 25) {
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
            return 'loaded 600x450 @ 25, waiting for painted canvas (' + canvas.width + 'x' +
                canvas.height + ', ' + document.visibilityState + ', mode=' +
                api.loadedConfig?.backgroundExecutionMode + ', playing=' + api.isPlaying + ')';
        })()
        """
}

@MainActor
final class HoboAppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: HoboWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = HoboWindowController()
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
