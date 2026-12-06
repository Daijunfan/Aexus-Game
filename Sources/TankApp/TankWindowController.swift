import AppKit
import GameController
import TankCore
import WebKit

@MainActor
final class TankWindowController: NSWindowController, NSWindowDelegate {
    private let defaults: UserDefaults
    private var resourcesRoot: URL?
    private var catalog: TankCatalog = TankCatalog(games: [])
    private var gameView: OriginalGameView?
    private var stage: PlayerStage?
    private var lobby: TankLobbyView?
    private var selectedGame: TankGame?
    private var god = false
    private var muted = false
    private var helpOpen = false
    private var stripFocus: Int?
    private var padTimer: Timer?
    private var previousPad: UInt16 = 0

    private var history: [String: Int] {
        defaults.dictionary(forKey: "localTankLaunches") as? [String: Int] ?? [:]
    }

    init(
        options: TankLaunchOptions,
        defaults: UserDefaults = .standard,
        resourceDirectory: () throws -> URL = { try TankResources.directory() }
    ) {
        self.defaults = defaults
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 860)
        let frame = NSRect(
            x: 0,
            y: 0,
            width: max(840, min(1200, screen.width - 48)),
            height: max(580, min(780, screen.height - 72))
        )
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)
        window.title = "经典坦克大战 · Tank Classics"
        window.contentMinSize = NSSize(width: 800, height: 560)
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        do {
            let root = try resourceDirectory()
            resourcesRoot = root
            catalog = try TankCatalog.load(from: root)
            god = options.modeExplicitlySet ? options.godMode : defaults.bool(forKey: "lobbyGodMode")
            muted = options.muted || defaults.bool(forKey: "collectionMuted")

            if let lastID = defaults.string(forKey: "lastOpenedGame"),
               let found = catalog.game(id: lastID) {
                selectedGame = found
            } else {
                selectedGame = catalog.games.first
            }

            if let requested = try options.resolveGame(in: catalog) {
                play(requested)
            } else {
                showLobby()
            }

            let timer = Timer(
                timeInterval: 1.0 / 40.0,
                target: self,
                selector: #selector(pollPad(_:)),
                userInfo: nil,
                repeats: true
            )
            RunLoop.main.add(timer, forMode: .common)
            padTimer = timer
        } catch {
            let message = NSTextField(wrappingLabelWithString: "无法初始化经典坦克合集：\(error.localizedDescription)")
            message.frame = frame.insetBy(dx: 32, dy: 40)
            window.contentView = message
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private var contentBounds: NSRect {
        NSRect(origin: .zero, size: window?.contentView?.bounds.size ?? NSSize(width: 1160, height: 740))
    }

    func shutdownCleanly() {
        padTimer?.invalidate()
        padTimer = nil
        teardownPlayer()
        window?.contentView = nil
    }

    func windowWillClose(_ notification: Notification) {
        shutdownCleanly()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if let lobby {
            window?.makeFirstResponder(lobby)
        } else if !helpOpen && stripFocus == nil {
            window?.makeFirstResponder(gameView)
        }
    }

    private func teardownPlayer() {
        gameView?.stopLoading()
        gameView?.removeFromSuperview()
        gameView = nil
        stage = nil
        helpOpen = false
        stripFocus = nil
    }

    func resolveGame(id: String) -> TankGame? {
        catalog.game(id: id)
    }

    func play(_ game: TankGame, godMode: Bool? = nil, forceMute: Bool = false, record: Bool = true) {
        guard let resourcesRoot else { return }
        if let godMode { god = godMode }
        if forceMute { muted = true }

        let bounds = contentBounds
        teardownPlayer()
        lobby = nil
        selectedGame = game

        let player = OriginalGameView(
            frame: bounds,
            resources: resourcesRoot,
            game: game,
            mode: god ? .god : .original,
            startMuted: muted
        )
        let content = PlayerStage(frame: bounds, game: game, god: god, muted: muted, surface: player)
        content.activate = { [weak self] in self?.performControl($0) }
        gameView = player
        stage = content
        window?.contentView = content
        window?.title = "\(game.title) · \(god ? "无敌模式" : "原版模式")"

        if record {
            var values = history
            values[game.id, default: 0] += 1
            defaults.set(values, forKey: "localTankLaunches")
            defaults.set(game.id, forKey: "lastOpenedGame")
        }
        window?.makeFirstResponder(player)
    }

    private func showLobby() {
        guard let resourcesRoot else { return }
        let bounds = contentBounds
        teardownPlayer()
        let gallery = TankLobbyView(
            frame: bounds,
            catalog: catalog,
            resourcesRoot: resourcesRoot,
            selectedGameID: selectedGame?.id,
            godMode: god,
            history: history
        )
        gallery.onChoose = { [weak self] in self?.play($0) }
        gallery.onMode = { [weak self] in self?.handleToggleMode(nil) }
        lobby = gallery
        window?.contentView = gallery
        window?.title = "经典坦克大战 · Tank Classics"
        window?.makeFirstResponder(gallery)
    }

    private func performControl(_ index: Int) {
        switch index {
        case 0: handleLobby(nil)
        case 1: handleToggleMode(nil)
        case 2: handleReturnToTitle(nil)
        case 3: handleToggleMute(nil)
        case 4: handleHelp(nil)
        default: break
        }
    }

    @objc func handleLobby(_ sender: Any?) {
        showLobby()
    }

    @objc func handleToggleMode(_ sender: Any?) {
        god.toggle()
        defaults.set(god, forKey: "lobbyGodMode")
        if let lobby {
            lobby.setMode(god)
        } else if let selectedGame, gameView != nil {
            play(selectedGame, record: false)
            window?.title = "\(selectedGame.title) · \(god ? "已重载为无敌模式" : "已重载为原版模式")"
        }
    }

    @objc func handleHelp(_ sender: Any?) {
        guard let selectedGame, gameView != nil else { return }
        helpOpen.toggle()
        stage?.showHelp(helpOpen, game: selectedGame, god: god)
        setStripFocus(nil)
    }

    @objc func handleReturnToTitle(_ sender: Any?) {
        if let selectedGame, gameView != nil {
            play(selectedGame, record: false)
        }
    }

    @objc func handleTogglePause(_ sender: Any?) {
        if helpOpen { handleHelp(nil) }
        gameView?.sendKey("p")
    }

    @objc func handleToggleMute(_ sender: Any?) {
        muted.toggle()
        defaults.set(muted, forKey: "collectionMuted")
        gameView?.setMuted(muted)
        stage?.updateMode(god, muted: muted)
    }

    private func setStripFocus(_ index: Int?) {
        stripFocus = index
        stage?.setFocus(index)
        gameView?.setNativeInputSuppressed(index != nil || helpOpen)
        if index == nil && !helpOpen {
            window?.makeFirstResponder(gameView)
        }
    }

    @objc private func pollPad(_ timer: Timer) {
        guard window?.isKeyWindow == true else {
            previousPad = 0
            return
        }
        var mask: UInt16 = 0
        for controller in GCController.controllers() {
            guard let pad = controller.extendedGamepad else { continue }
            let x = pad.leftThumbstick.xAxis.value
            let y = pad.leftThumbstick.yAxis.value
            let items: [Bool] = [
                pad.dpad.left.isPressed || x < -0.55,
                pad.dpad.right.isPressed || x > 0.55,
                pad.dpad.down.isPressed || y < -0.55,
                pad.dpad.up.isPressed || y > 0.55,
                pad.buttonA.isPressed,
                pad.buttonB.isPressed,
                pad.buttonY.isPressed,
                pad.buttonOptions?.isPressed == true
                    || (pad.leftThumbstickButton?.isPressed == true && pad.rightThumbstickButton?.isPressed == true),
                pad.rightShoulder.isPressed
            ]
            for (i, value) in items.enumerated() where value {
                mask |= UInt16(1) << i
            }
        }
        let fresh = mask & ~previousPad
        previousPad = mask
        guard fresh != 0 else { return }
        func pressed(_ i: Int) -> Bool { fresh & (UInt16(1) << i) != 0 }

        if let lobby {
            for i in 0..<4 where pressed(i) { lobby.move(UInt16(123 + i)) }
            if pressed(6) { handleToggleMode(nil) }
            if pressed(8) { lobby.cycleCategory() }
            if pressed(4) { lobby.confirm() }
        } else if helpOpen {
            if pressed(2) { stage?.scrollHelp(by: 130) }
            if pressed(3) { stage?.scrollHelp(by: -130) }
            if pressed(4) || pressed(5) || pressed(7) { handleHelp(nil) }
        } else if pressed(7) {
            setStripFocus(stripFocus == nil ? 0 : nil)
        } else if let focus = stripFocus {
            if pressed(0) { setStripFocus((focus + 4) % 5) }
            if pressed(1) { setStripFocus((focus + 1) % 5) }
            if pressed(5) { setStripFocus(nil) }
            if pressed(4) {
                setStripFocus(nil)
                performControl(focus)
            }
        }
    }
}

extension TankWindowController {
    /// Headless offscreen verification of lobby navigation, mode switch, mute, help sheet, restart, and back-to-lobby.
    static func checkLobbyRouting() throws {
        func failure(_ reason: String) -> NSError {
            NSError(domain: "TankClassics.LobbySelfTest", code: 1, userInfo: [NSLocalizedDescriptionKey: reason])
        }
        let suite = "TankClassics.Offscreen." + UUID().uuidString
        guard let preferences = UserDefaults(suiteName: suite) else {
            throw failure("isolated defaults unavailable")
        }
        let controller = TankWindowController(options: TankLaunchOptions(), defaults: preferences)
        defer {
            controller.shutdownCleanly()
            controller.window?.close()
            preferences.removePersistentDomain(forName: suite)
        }
        guard let lobby = controller.lobby, let window = controller.window, !window.isVisible else {
            throw failure("unordered collection window did not open to the lobby")
        }
        guard controller.catalog.games.count >= 1 else {
            throw failure("catalog has no games")
        }

        func key(_ code: UInt16, characters: String) throws {
            guard let event = NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: code
            ) else {
                throw failure("could not synthesize key \(code)")
            }
            lobby.keyDown(with: event)
        }

        func click(_ index: Int) throws {
            guard let button = controller.stage?.controls[index],
                  let action = button.action,
                  button.sendAction(action, to: button.target) else {
                throw failure("toolbar action \(index) unavailable")
            }
        }

        func checkRoute(expectedGame: TankGame, expectedMode: String) throws {
            guard let player = controller.gameView else {
                throw failure("player missing after navigation")
            }
            let script = """
                (() => {
                   const h = window.tankHost;
                   if (!h) return 'loading';
                   if (h.error) return 'error: ' + h.error;
                   if (!h.ready) return 'loading';
                   return [h.game, h.mode, h.runtime].join('|');
                })()
                """
            let expected = "\(expectedGame.id)|\(expectedMode)|\(expectedGame.runtime.rawValue)"
            var last = "loading"
            var inFlight = false
            let deadline = ProcessInfo.processInfo.systemUptime + 45
            while ProcessInfo.processInfo.systemUptime < deadline {
                if !inFlight, !player.isLoading {
                    inFlight = true
                    player.evaluateJavaScript(script) { result, _ in
                        if let value = result as? String { last = value }
                        inFlight = false
                    }
                }
                _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.035))
                if last == expected {
                    print("LOBBY_ROUTE \(last)")
                    return
                }
                if last != "loading" {
                    throw failure("expected \(expected), observed \(last)")
                }
            }
            throw failure("timed out waiting for \(expected): \(last)")
        }

        if controller.catalog.games.count > 1 {
            try key(124, characters: "")
        }
        guard let targetGame = lobby.selectedGame else {
            throw failure("no selected game in lobby")
        }
        try key(5, characters: "g")
        try key(36, characters: "\r")
        try checkRoute(expectedGame: targetGame, expectedMode: "god")

        try click(3)
        guard controller.muted, controller.stage?.controls[3].title == "已静音" else {
            throw failure("mute action failed")
        }

        try click(4)
        guard controller.helpOpen, let guide = controller.stage?.visibleGuide, guide.contains(targetGame.title) else {
            throw failure("controls guide did not open")
        }

        try click(4)
        guard !controller.helpOpen else {
            throw failure("controls guide did not close")
        }

        try click(1)
        try checkRoute(expectedGame: targetGame, expectedMode: "original")

        let oldPlayer = controller.gameView
        try click(2)
        guard controller.gameView !== oldPlayer else {
            throw failure("restart did not replace the player")
        }
        try checkRoute(expectedGame: targetGame, expectedMode: "original")

        try click(0)
        guard controller.lobby != nil, controller.gameView == nil, !window.isVisible,
              controller.history[targetGame.id] == 1 else {
            throw failure("return to lobby or launch count failed")
        }
        print("LOBBY_ACTIONS_OK game=\(targetGame.id) runtime=\(targetGame.runtime.rawValue) mute=on help=ok restart=ok back=ok")
    }
}
