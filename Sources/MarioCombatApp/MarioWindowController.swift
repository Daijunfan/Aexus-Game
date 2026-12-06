import AppKit
import GameController
import MarioCombatCore

@MainActor
final class MarioWindowController: NSWindowController, NSWindowDelegate {
    private let resources: URL
    private let editions: [GameEdition]
    private let defaults: UserDefaults
    private var selectedID: String
    private var invincibleByID: [String: Bool]
    private var launchCounts: [String: Int]
    private var muted: Bool
    private var lobby: CollectionLobby?
    private var stage: PlayerStage?
    private var game: OriginalGameView?
    private var currentEdition: GameEdition?
    private var currentInvincible = false
    private var controlsOpen = false
    private var toolbarFocus: Int?
    private var resumeWhenPadReleased = false
    private var uiTimer: Timer?
    private var previousPad: UInt16 = 0
    private var isClosing = false

    init(options: AppLaunchOptions, defaults: UserDefaults = .standard) throws {
        let resources = try GameResources.directory()
        let editions = try GameCatalog.load(from: resources)
        guard let first = editions.first else { throw AppFailure("The game catalog is empty.") }
        if let requested = options.editionID, !editions.contains(where: { $0.id == requested }) {
            throw AppFailure("Unknown game edition: \(requested).")
        }
        self.resources = resources
        self.editions = editions
        self.defaults = defaults
        let remembered = defaults.string(forKey: "selectedEdition")
        self.selectedID = options.editionID
            ?? editions.first(where: { $0.id == remembered })?.id
            ?? first.id
        let savedModes = defaults.dictionary(forKey: "invincibleModes") ?? [:]
        self.invincibleByID = Dictionary(uniqueKeysWithValues: editions.map {
            ($0.id, savedModes[$0.id] as? Bool ?? false)
        })
        self.launchCounts = defaults.dictionary(forKey: "editionLaunchCounts") as? [String: Int] ?? [:]
        self.muted = options.muted || defaults.bool(forKey: "audioMuted")

        let native = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 860),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        native.title = "马里奥战斗 · 经典合集"
        native.titlebarAppearsTransparent = true
        native.titleVisibility = .hidden
        native.backgroundColor = NSColor(srgbRed: 0.06, green: 0.05, blue: 0.045, alpha: 1)
        native.appearance = NSAppearance(named: .darkAqua)
        native.isReleasedWhenClosed = false
        native.contentMinSize = NSSize(width: 1040, height: 760)
        native.collectionBehavior = [.fullScreenPrimary]
        native.center()
        native.setFrameAutosaveName("MarioCombatCollectionWindow")
        super.init(window: native)
        native.delegate = self
        showLobby()
        if let id = options.editionID {
            try play(id: id, invincible: options.modeWasSpecified ? options.invincible : nil,
                     forceMute: options.muted)
        } else if options.modeWasSpecified {
            setMode(options.invincible, for: selectedID)
            lobby?.setMode(options.invincible, for: selectedID)
        }
        let timer = Timer(timeInterval: 1.0 / 60.0, target: self,
                          selector: #selector(sampleNativeController(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        uiTimer = timer
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    func play(id: String, invincible: Bool?, forceMute: Bool) throws {
        guard let edition = editions.first(where: { $0.id == id }) else {
            throw AppFailure("Unknown game edition: \(id).")
        }
        if forceMute {
            muted = true
            defaults.set(true, forKey: "audioMuted")
        }
        play(edition, invincible: invincible ?? (invincibleByID[id] ?? false))
    }

    private var contentFrame: NSRect {
        let size = window?.contentView?.bounds.size ?? NSSize(width: 1240, height: 860)
        return NSRect(origin: .zero, size: size)
    }

    private func play(_ edition: GameEdition, invincible: Bool) {
        guard !isClosing else { return }
        let frame = contentFrame
        detachGame()
        selectedID = edition.id
        defaults.set(selectedID, forKey: "selectedEdition")
        setMode(invincible, for: edition.id)
        launchCounts[edition.id] = (launchCounts[edition.id] ?? 0) + 1
        defaults.set(launchCounts, forKey: "editionLaunchCounts")
        let movieFrame = NSRect(x: 0, y: 0, width: frame.width,
                                height: max(1, frame.height - PlayerStage.barHeight))
        let player = OriginalGameView(frame: movieFrame, resources: resources, offscreen: false,
                                      edition: edition.id, invincible: invincible, startMuted: muted)
        let nativeStage = PlayerStage(frame: frame, edition: edition, invincible: invincible,
                                      muted: muted, surface: player)
        nativeStage.onAction = { [weak self] action in self?.perform(action) }
        currentEdition = edition
        currentInvincible = invincible
        game = player
        stage = nativeStage
        lobby = nil
        window?.contentView = nativeStage
        window?.title = "\(edition.titleZh) · 马里奥战斗"
        nativeStage.layoutSubtreeIfNeeded()
        refreshSuspension()
    }

    private func showLobby() {
        guard !isClosing else { return }
        let frame = contentFrame
        detachGame()
        let next = CollectionLobby(frame: frame, resources: resources, editions: editions,
                                   selectedID: selectedID, invincibleByID: invincibleByID,
                                   launchCounts: launchCounts)
        next.onLaunch = { [weak self] edition, invincible in
            self?.play(edition, invincible: invincible)
        }
        next.onModeChanged = { [weak self] id, enabled in self?.setMode(enabled, for: id) }
        next.onGlobalModeChanged = { [weak self] enabled in
            guard let self else { return }
            for edition in self.editions { self.invincibleByID[edition.id] = enabled }
            self.defaults.set(self.invincibleByID, forKey: "invincibleModes")
        }
        next.onSelectionChanged = { [weak self] id in
            self?.selectedID = id
            self?.defaults.set(id, forKey: "selectedEdition")
        }
        lobby = next
        window?.contentView = next
        window?.title = "马里奥战斗 · 经典合集"
        next.layoutSubtreeIfNeeded()
        window?.makeFirstResponder(next)
    }

    private func setMode(_ enabled: Bool, for id: String) {
        invincibleByID[id] = enabled
        defaults.set(invincibleByID, forKey: "invincibleModes")
    }

    private func detachGame() {
        controlsOpen = false
        toolbarFocus = nil
        resumeWhenPadReleased = false
        game?.setNativeInputSuppressed(true)
        game?.setPaused(true)
        game?.shutdown()
        window?.contentView = nil
        stage = nil
        game = nil
        lobby = nil
        currentEdition = nil
    }

    private func refreshSuspension() {
        let suppressed = controlsOpen || toolbarFocus != nil || resumeWhenPadReleased
        game?.setNativeInputSuppressed(suppressed)
        game?.setPaused(suppressed)
        if !suppressed, window?.isKeyWindow == true, let game {
            window?.makeFirstResponder(game)
        }
    }

    private func perform(_ action: PlayerStageAction) {
        switch action {
        case .lobby: handleLobby(nil)
        case .mode: handleMode(nil)
        case .restart: handleRestart(nil)
        case .mute: handleMute(nil)
        case .controls: handleControls(nil)
        }
    }

    @objc func handleLobby(_ sender: Any?) {
        showLobby()
    }

    @objc func handleMode(_ sender: Any?) {
        if let edition = currentEdition {
            play(edition, invincible: !currentInvincible)
        } else {
            lobby?.toggleSelectedMode()
        }
    }

    @objc func handleRestart(_ sender: Any?) {
        guard let edition = currentEdition else { return }
        play(edition, invincible: currentInvincible)
    }

    @objc func handleMute(_ sender: Any?) {
        muted.toggle()
        defaults.set(muted, forKey: "audioMuted")
        game?.setMuted(muted)
        stage?.update(invincible: currentInvincible, muted: muted)
    }

    @objc func handleControls(_ sender: Any?) {
        guard let stage, game != nil else { return }
        controlsOpen.toggle()
        toolbarFocus = nil
        stage.setToolbarFocus(nil)
        refreshSuspension()
        stage.showControls(controlsOpen)
        if !controlsOpen, let game { window?.makeFirstResponder(game) }
    }

    private func toggleToolbar() {
        guard game != nil else { return }
        if controlsOpen {
            resumeWhenPadReleased = true
            handleControls(nil)
            return
        }
        if toolbarFocus != nil { resumeWhenPadReleased = true }
        toolbarFocus = toolbarFocus == nil ? 0 : nil
        refreshSuspension()
        stage?.setToolbarFocus(toolbarFocus)
    }

    private func moveToolbar(by delta: Int) {
        guard let current = toolbarFocus else { return }
        let count = PlayerStageAction.allCases.count
        toolbarFocus = (current + delta + count) % count
        stage?.setToolbarFocus(toolbarFocus)
    }

    @objc private func sampleNativeController(_ timer: Timer) {
        guard !isClosing, window?.isKeyWindow == true else {
            previousPad = 0
            return
        }
        let mask = nativePadMask()
        let edges = mask & ~previousPad
        previousPad = mask
        func pressed(_ index: Int) -> Bool { edges & (UInt16(1) << index) != 0 }
        func held(_ index: Int) -> Bool { mask & (UInt16(1) << index) != 0 }

        if let lobby {
            if pressed(0) { lobby.moveSelection(horizontal: -1, vertical: 0) }
            if pressed(1) { lobby.moveSelection(horizontal: 1, vertical: 0) }
            if pressed(2) { lobby.moveSelection(horizontal: 0, vertical: -1) }
            if pressed(3) { lobby.moveSelection(horizontal: 0, vertical: 1) }
            if pressed(6) { lobby.toggleSelectedMode() }
            if pressed(7) { lobby.toggleAllModes() }
            if pressed(4) || pressed(8) { lobby.confirmSelection() }
            return
        }
        if resumeWhenPadReleased {
            if mask == 0 {
                resumeWhenPadReleased = false
                refreshSuspension()
            }
            return
        }
        if pressed(9) || pressed(10) {
            toggleToolbar()
            return
        }
        if controlsOpen {
            if pressed(4) || pressed(5) || pressed(8) {
                resumeWhenPadReleased = true
                handleControls(nil)
            } else {
                if held(2) { stage?.scrollControls(by: -9) }
                if held(3) { stage?.scrollControls(by: 9) }
            }
            return
        }
        guard toolbarFocus != nil else { return }
        if pressed(5) {
            resumeWhenPadReleased = true
            toolbarFocus = nil
            stage?.setToolbarFocus(nil)
            refreshSuspension()
            return
        }
        if pressed(0) || pressed(2) { moveToolbar(by: -1) }
        if pressed(1) || pressed(3) { moveToolbar(by: 1) }
        if pressed(4) || pressed(8), let index = toolbarFocus,
           let action = PlayerStageAction(rawValue: index) {
            perform(action)
        }
    }

    /// This mask controls native navigation only. M1 owns the separate movie-input masks.
    private func nativePadMask() -> UInt16 {
        var result: UInt16 = 0
        for controller in GCController.controllers() {
            guard let pad = controller.extendedGamepad else { continue }
            let x = pad.leftThumbstick.xAxis.value
            let y = pad.leftThumbstick.yAxis.value
            let values = [
                pad.dpad.left.isPressed || x < -0.5,
                pad.dpad.right.isPressed || x > 0.5,
                pad.dpad.up.isPressed || y > 0.5,
                pad.dpad.down.isPressed || y < -0.5,
                pad.buttonA.isPressed, pad.buttonB.isPressed,
                pad.buttonX.isPressed, pad.buttonY.isPressed,
                pad.buttonMenu.isPressed,
                pad.buttonOptions?.isPressed == true,
                pad.leftThumbstickButton?.isPressed == true && pad.rightThumbstickButton?.isPressed == true
            ]
            for (index, pressed) in values.enumerated() where pressed { result |= UInt16(1) << index }
        }
        return result
    }

    func windowDidBecomeKey(_ notification: Notification) {
        previousPad = nativePadMask()
        if game != nil {
            refreshSuspension()
            if controlsOpen, let stage { window?.makeFirstResponder(stage) }
            else { stage?.setToolbarFocus(toolbarFocus) }
        } else if let lobby {
            window?.makeFirstResponder(lobby)
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        previousPad = 0
    }

    func windowWillClose(_ notification: Notification) {
        shutdown()
    }

    func shutdown() {
        guard !isClosing else { return }
        isClosing = true
        uiTimer?.invalidate()
        uiTimer = nil
        detachGame()
    }
}
