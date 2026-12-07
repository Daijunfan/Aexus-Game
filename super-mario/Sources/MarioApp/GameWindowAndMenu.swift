import AppKit
import QuartzCore
import GameController
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage
import MarioCombatCatalog

@MainActor
final class GameWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

struct AppLaunchConfiguration {
    var startInClassic: Bool = false
    var initialClassicStage: LevelID? = nil
    var openClassicTrainerOnStart: Bool = false
    var initialCombatEditionID: String? = nil
    var initialCombatInvincible: Bool? = nil
    var startMuted: Bool = false
}

@MainActor
final class GameApplicationController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private enum ActiveCollectionScreen: Equatable {
        case lobby
        case classic1985
        case combatSWF(GameEdition)
    }

    private enum PauseMenuActionIndex: Int, CaseIterable {
        case resumeGame = 0
        case trainerPanel = 1
        case stageSelect = 2
        case cameraLock = 3
        case crtScanlines = 4
        case ghostShadow = 5
        case audio = 6
        case quickSave = 7
        case quickLoad = 8
        case restartLevel = 9
        case titleScreen = 10
        case backToLobby = 11
    }

    private enum TrainerPanelActionIndex: Int, CaseIterable {
        case infiniteLives = 0
        case keepBestPowerUp = 1
        case starmanInvincible = 2
        case continuousJump = 3
        case freezeTimer = 4
        case highJump = 5
        case superSpeed = 6
        case fillMaxCoins = 7
        case spawnStarman = 8
        case spawnFireFlower = 9
        case disableAll = 10
    }

    private static let defaultsSelectedKey = "MarioCollection.SelectedItemID"
    private static let defaultsCombatModesKey = "MarioCollection.CombatInvincibleByID"
    private static let defaultCollectionSize = NSSize(width: 1280, height: 880)
    private static let minCollectionSize = NSSize(width: 980, height: 740)
    private static let maxRecordedFramesPerLevel = 36_000

    private let launchConfig: AppLaunchConfiguration
    private let levelMap: [LevelID: LevelDefinition]
    private let allLevelIDs: [LevelID]
    private let stageCatalog: [StageCatalogEntry]
    private let database: MarioDatabase?
    private let simulation: GameSimulation
    private let renderer: NESFrameRenderer
    private let audioEngine: NESAudioEngine
    private let inputManager: InputAndGamepadManager

    private let combatResources: URL?
    private let combatEditions: [GameEdition]
    private var combatInvincibleByID: [String: Bool] = [:]
    private var selectedLobbyItemID: String = MarioCollectionLobbyView.classicHeroID
    private var activeScreen: ActiveCollectionScreen = .lobby

    private var window: GameWindow?
    private var lobbyView: MarioCollectionLobbyView?
    private var pixelView: MetalPixelView?
    private var classicContainerView: ClassicStageContainerView?
    private var combatContainerView: CombatStageContainerView?
    private var combatWebView: OriginalGameView?

    private var classicTrainerWindow: ClassicTrainerFloatingPanel?
    private var combatMovesWindow: CombatMovesFloatingPanel?

    private var frameTimer: Timer?
    private var lobbyGamepadTimer: Timer?
    private var lobbyPadPreviousMask: UInt16 = 0
    private var localKeyMonitor: Any?
    private var menuBeginObserver: NSObjectProtocol?
    private var menuEndObserver: NSObjectProtocol?
    private var panelCloseObserver: NSObjectProtocol?

    private var lastFrameTimestamp: CFTimeInterval = 0
    private var accumulator: Double = 0
    private var needsRedraw: Bool = true
    private var lastSyncedFloatingConfig = TrainerConfig()
    private var lastSyncedFloatingLevel: LevelID = .w1_1
    private var lastSyncedFloatingCoins: Int = -1
    private var lastSyncedFloatingLives: Int = -1

    // Settings (Authentic 1985 defaults: all cheats OFF; smooth bidirectional camera ON)
    private var stageSelectIndex: Int = 0
    private var stageSelectSelectedLevel: LevelID = .w1_1
    private var trainerSelectedIndex: Int = 0
    private var activeOverlayMode: GameOverlayMode = .none
    private var pausedByOverlay: Bool = false
    private var openedOverlayFromPauseMenu: Bool = false
    private var classicOneWayCameraEnabled: Bool = false
    private var crtScanlinesEnabled: Bool = false
    private var ghostShadowEnabled: Bool = false
    private var isMuted: Bool = false
    private var quickSaveNotice: String = ""
    private var quickLoadNotice: String = ""
    private var noticeClearCounter: Int = 0

    private var pauseMenuOpen: Bool {
        activeOverlayMode == .pauseMenu
    }

    // Native Menu Item references
    private var returnToLobbyMenuItem: NSMenuItem?
    private var combatModeMenuItem: NSMenuItem?
    private var combatEditionMenuItems: [String: NSMenuItem] = [:]
    private var pauseMenuItem: NSMenuItem?
    private var retroOptionsMenuItem: NSMenuItem?
    private var oneWayCameraMenuItem: NSMenuItem?
    private var crtMenuItem: NSMenuItem?
    private var ghostMenuItem: NSMenuItem?
    private var muteMenuItem: NSMenuItem?
    private var floatingCompanionMenuItem: NSMenuItem?
    private var scaleMenuItems: [Int: NSMenuItem] = [:]
    private var stageMenuItems: [LevelID: [NSMenuItem]] = [:]

    // Trainer & Stage Select native menu item references
    private var floatingTrainerMenuItem: NSMenuItem?
    private var trainerPanelMenuItem: NSMenuItem?
    private var trainerInfiniteLivesMenuItem: NSMenuItem?
    private var trainerKeepBestMenuItem: NSMenuItem?
    private var trainerStarmanMenuItem: NSMenuItem?
    private var trainerContinuousJumpMenuItem: NSMenuItem?
    private var trainerFreezeTimerMenuItem: NSMenuItem?
    private var trainerHighJumpMenuItem: NSMenuItem?
    private var trainerSuperSpeedMenuItem: NSMenuItem?
    private var trainerFillCoinsMenuItem: NSMenuItem?
    private var trainerSpawnStarMenuItem: NSMenuItem?
    private var trainerSpawnFlowerMenuItem: NSMenuItem?
    private var trainerDisableAllMenuItem: NSMenuItem?
    private var stageSelectPanelMenuItem: NSMenuItem?
    private var previousStageMenuItem: NSMenuItem?
    private var nextStageMenuItem: NSMenuItem?

    // Telemetry & leaderboard persistence
    private var currentTopScore: Int = 0
    private var activeRecordingLevel: LevelID?
    private var recordedInputs: [InputButtons] = []
    private var recordedGhostSamples: [GhostSample] = []
    private var previousSceneMode: GameSceneMode = .titleScreen
    private var hasRecordedRunScore: Bool = false
    private var hurryFanfareMuteFrames: Int = 0

    init(launchConfig: AppLaunchConfiguration = AppLaunchConfiguration()) {
        self.launchConfig = launchConfig
        let map = MarioLevelRegistry.levelMap()
        let catalog = MarioLevelRegistry.stageCatalogEntries
        self.levelMap = map
        self.allLevelIDs = LevelID.all32
        self.stageCatalog = catalog
        let db = try? MarioDatabase()
        self.database = db
        let initialTop = db?.topScore() ?? 0
        self.currentTopScore = initialTop
        self.simulation = GameSimulation(levels: map, startingLevel: .w1_1, topScore: initialTop)
        self.renderer = NESFrameRenderer()
        let silentEnv = ProcessInfo.processInfo.environment["MARIO_SILENT"] == "1"
            || ProcessInfo.processInfo.environment["MARIO_COMBAT_SILENT"] == "1"
        self.audioEngine = NESAudioEngine(sampleRate: 44_100, headless: silentEnv)
        self.inputManager = InputAndGamepadManager(enableGamepadMonitoring: true)

        let resDir = try? CombatResources.directory()
        self.combatResources = resDir
        let loadedEditions = (resDir.flatMap { try? GameCatalog.load(from: $0) }) ?? []
        self.combatEditions = loadedEditions

        super.init()

        self.isMuted = launchConfig.startMuted || silentEnv
        self.audioEngine.isMuted = self.isMuted
        self.simulation.setMuted(self.isMuted)

        let defaults = UserDefaults.standard
        if let savedModes = defaults.dictionary(forKey: Self.defaultsCombatModesKey) as? [String: Bool] {
            for ed in loadedEditions {
                combatInvincibleByID[ed.id] = savedModes[ed.id] ?? false
            }
        } else {
            for ed in loadedEditions {
                combatInvincibleByID[ed.id] = false
            }
        }
        if let savedSel = defaults.string(forKey: Self.defaultsSelectedKey),
           (savedSel == MarioCollectionLobbyView.classicHeroID || loadedEditions.contains(where: { $0.id == savedSel })) {
            selectedLobbyItemID = savedSel
        }

        recordedInputs.reserveCapacity(4096)
        recordedGhostSamples.reserveCapacity(4096)

        if let prefs = db?.loadTrainerPreferences() {
            let savedLevel = prefs.lastSelectedLevelID
            stageSelectSelectedLevel = savedLevel
            if let idx = allLevelIDs.firstIndex(of: savedLevel) {
                stageSelectIndex = idx
            }
        }

        simulation.setClassicOneWayCamera(false)
        simulation.setGhostSamples([])
        simulation.setStageSelectEntries(catalog)
        simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
        simulation.setTrainerSelectedIndex(0)
        simulation.setOverlayMode(.none)
        inputManager.activeOverlayMode = .none
        refreshPauseMenuModel()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        buildMainMenu()
        buildCollectionWindow()
        installMenuTrackingObservers()
        installLocalShortcutMonitor()

        if !audioEngine.isMuted {
            try? audioEngine.startLiveAudio()
        } else {
            try? audioEngine.startLiveAudio()
            audioEngine.isMuted = true
        }

        if let combatID = launchConfig.initialCombatEditionID,
           let edition = combatEditions.first(where: { $0.id == combatID }) {
            let inv = launchConfig.initialCombatInvincible ?? (combatInvincibleByID[edition.id] ?? false)
            combatInvincibleByID[edition.id] = inv
            persistLobbyState()
            enterCombatEdition(edition, invincible: inv)
        } else if launchConfig.startInClassic || launchConfig.initialClassicStage != nil {
            enterClassic1985(
                openTrainerWindow: launchConfig.openClassicTrainerOnStart,
                warpStage: launchConfig.initialClassicStage
            )
        } else {
            showLobby(selecting: selectedLobbyItemID)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationDidResignActive(_ notification: Notification) {
        inputManager.clearHeldInputs()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        lastFrameTimestamp = CACurrentMediaTime()
        restoreActiveFirstResponder()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopHighPrecisionLoop()
        stopLobbyGamepadLoop()
        removeMenuTrackingObservers()
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        combatWebView?.shutdown()
        combatWebView = nil
        classicTrainerWindow?.close()
        combatMovesWindow?.close()
        inputManager.shutdown()
        audioEngine.stopLiveAudio()
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        if closing === window {
            combatWebView?.shutdown()
            combatWebView = nil
            classicTrainerWindow?.orderOut(nil)
            combatMovesWindow?.orderOut(nil)
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        inputManager.clearHeldInputs()
    }

    func windowWillMiniaturize(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        inputManager.clearHeldInputs()
    }

    func windowDidResize(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        syncNativeMenuStates()
        if activeScreen == .classic1985 {
            needsRedraw = true
            renderCurrentSnapshot()
        }
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        if activeScreen == .classic1985 {
            needsRedraw = true
            renderCurrentSnapshot()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        syncNativeMenuStates()
    }

    private func restoreActiveFirstResponder() {
        guard let window else { return }
        switch activeScreen {
        case .lobby:
            if let lobbyView { window.makeFirstResponder(lobbyView) }
        case .classic1985:
            if let pixelView { window.makeFirstResponder(pixelView) }
        case .combatSWF:
            if let combatWebView { window.makeFirstResponder(combatWebView) }
        }
    }

    private func installMenuTrackingObservers() {
        removeMenuTrackingObservers()
        menuBeginObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.inputManager.clearHeldInputs()
                self?.syncNativeMenuStates()
            }
        }
        menuEndObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didEndTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.lastFrameTimestamp = CACurrentMediaTime()
            }
        }
        panelCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let closedID = note.object.map { ObjectIdentifier($0 as AnyObject) }
            MainActor.assumeIsolated {
                guard let self, let closedID else { return }
                let trainerID = self.classicTrainerWindow.map(ObjectIdentifier.init)
                let movesID = self.combatMovesWindow.map(ObjectIdentifier.init)
                if closedID == trainerID || closedID == movesID {
                    DispatchQueue.main.async {
                        self.refreshStageContainersAndMenus()
                    }
                }
            }
        }
    }

    private func removeMenuTrackingObservers() {
        if let menuBeginObserver {
            NotificationCenter.default.removeObserver(menuBeginObserver)
            self.menuBeginObserver = nil
        }
        if let menuEndObserver {
            NotificationCenter.default.removeObserver(menuEndObserver)
            self.menuEndObserver = nil
        }
        if let panelCloseObserver {
            NotificationCenter.default.removeObserver(panelCloseObserver)
            self.panelCloseObserver = nil
        }
    }

    private func installLocalShortcutMonitor() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let mods = event.modifierFlags.intersection([.command, .option, .control])
            // Handle non-menu or mode-specific hotkeys when WKWebView owns responder chain in Mario Combat
            if case .combatSWF = self.activeScreen {
                if mods == [.command] && !event.isARepeat && event.keyCode == 5 {
                    // Cmd+G -> Toggle Original / Invincible SWF live (Stage Select Cmd+G menu item is disabled outside 1985 mode)
                    self.toggleActiveCombatInvincibleMode()
                    return nil
                } else if mods == [.command, .option] && !event.isARepeat && event.keyCode == 46 {
                    // Cmd+Opt+M -> Alternate mute shortcut from original Mario Combat
                    self.toggleAudioMute()
                    return nil
                } else if mods.isEmpty && !event.isARepeat && event.keyCode == 97 {
                    // F6 -> Toggle Non-Freezing Moves Window
                    self.toggleFloatingCompanionWindow()
                    return nil
                }
            }
            return event
        }
    }

    // MARK: - Window & Screen Routing (Lobby <-> Classic 1985 <-> 6 Mario Combat SWFs)

    private func buildCollectionWindow() {
        let contentRect = NSRect(origin: .zero, size: Self.defaultCollectionSize)
        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        let win = GameWindow(
            contentRect: contentRect,
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        win.title = "Super Mario Bros. — 超级马里奥典藏合集"
        win.titlebarAppearsTransparent = false
        win.backgroundColor = ArcadeUIInk.windowBg
        win.isOpaque = true
        win.hasShadow = true
        win.contentMinSize = Self.minCollectionSize
        win.collectionBehavior = [.fullScreenPrimary]
        win.tabbingMode = .disallowed
        win.delegate = self
        win.center()
        win.makeKeyAndOrderFront(nil)
        self.window = win
    }

    private func persistLobbyState() {
        let defaults = UserDefaults.standard
        defaults.set(selectedLobbyItemID, forKey: Self.defaultsSelectedKey)
        defaults.set(combatInvincibleByID, forKey: Self.defaultsCombatModesKey)
    }

    func showLobby(selecting itemID: String? = nil) {
        guard let window else { return }
        if let itemID {
            selectedLobbyItemID = itemID
            persistLobbyState()
        }

        // Tear down active game engines cleanly
        stopHighPrecisionLoop()
        audioEngine.setTrack(.none, hurryUp: false)
        inputManager.clearHeldInputs()
        classicTrainerWindow?.orderOut(nil)
        combatMovesWindow?.orderOut(nil)

        if let web = combatWebView {
            web.shutdown()
            combatWebView = nil
        }
        combatContainerView = nil
        classicContainerView = nil

        activeScreen = .lobby
        window.title = "Super Mario Bros. — 超级马里奥典藏合集"
        window.backgroundColor = ArcadeUIInk.windowBg

        let bounds = NSRect(origin: .zero, size: window.contentLayoutRect.size)
        let lobby = MarioCollectionLobbyView(
            frame: bounds,
            resources: combatResources,
            editions: combatEditions,
            selectedID: selectedLobbyItemID,
            invincibleByID: combatInvincibleByID
        )
        lobby.onSelectionChanged = { [weak self] newID in
            self?.selectedLobbyItemID = newID
            self?.persistLobbyState()
        }
        lobby.onCombatModeChanged = { [weak self] id, enabled in
            self?.combatInvincibleByID[id] = enabled
            self?.persistLobbyState()
            self?.syncNativeMenuStates()
        }
        lobby.onAllCombatModesChanged = { [weak self] enabled in
            guard let self else { return }
            for ed in self.combatEditions {
                self.combatInvincibleByID[ed.id] = enabled
            }
            self.persistLobbyState()
            self.syncNativeMenuStates()
        }
        lobby.onLaunchClassic = { [weak self] openTrainer in
            guard let self else { return }
            self.selectedLobbyItemID = MarioCollectionLobbyView.classicHeroID
            self.persistLobbyState()
            self.enterClassic1985(openTrainerWindow: openTrainer, warpStage: nil)
        }
        lobby.onLaunchCombat = { [weak self] edition, invincible in
            guard let self else { return }
            self.selectedLobbyItemID = edition.id
            self.combatInvincibleByID[edition.id] = invincible
            self.persistLobbyState()
            self.enterCombatEdition(edition, invincible: invincible)
        }

        window.contentView = lobby
        window.makeFirstResponder(lobby)
        self.lobbyView = lobby
        startLobbyGamepadLoop()
        syncNativeMenuStates()
    }

    func enterClassic1985(openTrainerWindow: Bool, warpStage: LevelID?) {
        guard let window else { return }
        stopLobbyGamepadLoop()
        lobbyView = nil
        if let web = combatWebView {
            web.shutdown()
            combatWebView = nil
        }
        combatContainerView = nil
        combatMovesWindow?.orderOut(nil)

        activeScreen = .classic1985
        selectedLobbyItemID = MarioCollectionLobbyView.classicHeroID
        persistLobbyState()

        window.title = "Super Mario Bros. (1985)"
        window.backgroundColor = .black

        let view: MetalPixelView
        if let existing = self.pixelView {
            view = existing
        } else {
            let created = MetalPixelView(frame: NSRect(x: 0, y: 0, width: 768, height: 720))
            created.inputManager = inputManager
            created.sceneStateProvider = { [weak self] in
                guard let self else { return (.titleScreen, false) }
                return (self.simulation.currentSnapshot.sceneMode, self.activeOverlayMode != .none)
            }
            self.pixelView = created
            view = created
        }

        let bounds = NSRect(origin: .zero, size: window.contentLayoutRect.size)
        let container = ClassicStageContainerView(frame: bounds, pixelView: view)
        container.onAction = { [weak self] action in
            guard let self else { return }
            switch action {
            case .backToLobby:
                self.showLobby(selecting: MarioCollectionLobbyView.classicHeroID)
            case .toggleTrainerWindow:
                self.toggleFloatingCompanionWindow()
            case .previousStage:
                self.stepRelativeStage(delta: -1)
            case .nextStage:
                self.stepRelativeStage(delta: 1)
            case .restartStage:
                self.inputManager.enqueueCommand(.restartLevel)
            case .toggleMute:
                self.toggleAudioMute()
            }
            self.restoreActiveFirstResponder()
        }

        window.contentView = container
        self.classicContainerView = container

        if let targetStage = warpStage {
            jumpToStageAndResetRecording(to: targetStage, source: "launch")
        } else if openTrainerWindow && simulation.currentSnapshot.sceneMode == .titleScreen {
            // Entering via "开启作弊与选关器进入" starts active World 1-1 immediately for instant live cheat action
            jumpToStageAndResetRecording(to: .w1_1, source: "lobby-trainer")
        }

        syncAudioTrackWithSimulation()
        refreshStageContainersAndMenus()
        needsRedraw = true
        renderCurrentSnapshot()
        window.makeFirstResponder(view)
        startHighPrecisionLoop()

        if openTrainerWindow {
            showClassicTrainerFloatingPanel()
        }
    }

    func enterCombatEdition(_ edition: GameEdition, invincible: Bool) {
        guard let window, let resources = combatResources else { return }
        stopHighPrecisionLoop()
        stopLobbyGamepadLoop()
        audioEngine.setTrack(.none, hurryUp: false)
        inputManager.clearHeldInputs()
        classicTrainerWindow?.orderOut(nil)
        lobbyView = nil
        classicContainerView = nil

        if let oldWeb = combatWebView {
            oldWeb.shutdown()
            combatWebView = nil
        }

        combatInvincibleByID[edition.id] = invincible
        selectedLobbyItemID = edition.id
        persistLobbyState()
        activeScreen = .combatSWF(edition)

        window.title = "\(edition.titleZh) — \(edition.title) (\(edition.year))"
        window.backgroundColor = NSColor(srgbRed: 0.03, green: 0.035, blue: 0.045, alpha: 1)

        let bounds = NSRect(origin: .zero, size: window.contentLayoutRect.size)
        let webFrame = NSRect(x: 0, y: 0, width: bounds.width, height: max(1, bounds.height - CombatStageContainerView.barHeight))
        let web = OriginalGameView(
            frame: webFrame,
            resources: resources,
            offscreen: false,
            edition: edition.id,
            invincible: invincible,
            startMuted: isMuted
        )

        let movesVisible = combatMovesWindow?.isVisible == true
        let container = CombatStageContainerView(
            frame: bounds,
            edition: edition,
            invincible: invincible,
            muted: isMuted,
            movesOpen: movesVisible,
            surface: web
        )
        container.onAction = { [weak self] action in
            guard let self else { return }
            switch action {
            case .backToLobby:
                self.showLobby(selecting: edition.id)
                return
            case .toggleMode:
                self.toggleActiveCombatInvincibleMode()
            case .restart:
                self.combatWebView?.restart()
            case .toggleMute:
                self.toggleAudioMute()
            case .toggleMovesWindow:
                self.toggleFloatingCompanionWindow()
            }
            self.restoreActiveFirstResponder()
        }

        window.contentView = container
        window.makeFirstResponder(web)
        self.combatWebView = web
        self.combatContainerView = container

        if let movesPanel = combatMovesWindow, movesPanel.isVisible {
            movesPanel.update(edition: edition, invincible: invincible)
        }
        refreshStageContainersAndMenus()
    }

    private func toggleActiveCombatInvincibleMode() {
        guard case .combatSWF(let edition) = activeScreen else { return }
        let next = !(combatInvincibleByID[edition.id] ?? false)
        combatInvincibleByID[edition.id] = next
        persistLobbyState()
        combatWebView?.loadEditionRoute(edition: edition.id, invincible: next)
        combatMovesWindow?.update(edition: edition, invincible: next)
        refreshStageContainersAndMenus()
        restoreActiveFirstResponder()
    }

    // MARK: - Lobby Gamepad Navigation Loop

    private func startLobbyGamepadLoop() {
        stopLobbyGamepadLoop()
        lobbyPadPreviousMask = 0
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pollLobbyGamepad()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        lobbyGamepadTimer = timer
    }

    private func stopLobbyGamepadLoop() {
        lobbyGamepadTimer?.invalidate()
        lobbyGamepadTimer = nil
        lobbyPadPreviousMask = 0
    }

    private func pollLobbyGamepad() {
        guard activeScreen == .lobby, NSApp.isActive, let pad = GCController.controllers().first?.extendedGamepad else {
            lobbyPadPreviousMask = 0
            return
        }
        let x = pad.leftThumbstick.xAxis.value
        let y = pad.leftThumbstick.yAxis.value
        let buttons: [Bool] = [
            pad.dpad.left.isPressed || x < -0.5,
            pad.dpad.right.isPressed || x > 0.5,
            pad.dpad.up.isPressed || y > 0.5,
            pad.dpad.down.isPressed || y < -0.5,
            pad.buttonA.isPressed,
            pad.buttonX.isPressed
        ]
        var mask: UInt16 = 0
        for (idx, pressed) in buttons.enumerated() where pressed {
            mask |= UInt16(1) << idx
        }
        let edges = mask & ~lobbyPadPreviousMask
        lobbyPadPreviousMask = mask
        guard edges != 0 else { return }

        if edges & (1 << 0) != 0 { lobbyView?.moveSelection(horizontal: -1, vertical: 0) }
        if edges & (1 << 1) != 0 { lobbyView?.moveSelection(horizontal: 1, vertical: 0) }
        if edges & (1 << 2) != 0 { lobbyView?.moveSelection(horizontal: 0, vertical: -1) }
        if edges & (1 << 3) != 0 { lobbyView?.moveSelection(horizontal: 0, vertical: 1) }
        if edges & (1 << 4) != 0 { lobbyView?.confirmSelection() }
        if edges & (1 << 5) != 0 { lobbyView?.toggleSelectedMode() }
    }

    // MARK: - Independent Non-Freezing Floating Companion Windows

    private func toggleFloatingCompanionWindow() {
        switch activeScreen {
        case .lobby:
            enterClassic1985(openTrainerWindow: true, warpStage: nil)
        case .classic1985:
            if let win = classicTrainerWindow, win.isVisible {
                win.orderOut(nil)
            } else {
                showClassicTrainerFloatingPanel()
            }
            refreshStageContainersAndMenus()
            restoreActiveFirstResponder()
        case .combatSWF(let edition):
            if let win = combatMovesWindow, win.isVisible {
                win.orderOut(nil)
            } else {
                showCombatMovesFloatingPanel(for: edition)
            }
            refreshStageContainersAndMenus()
            restoreActiveFirstResponder()
        }
    }

    private func showClassicTrainerFloatingPanel() {
        let panel: ClassicTrainerFloatingPanel
        if let existing = classicTrainerWindow {
            panel = existing
        } else {
            let created = ClassicTrainerFloatingPanel(stageCatalog: stageCatalog)
            created.bodyView.onAction = { [weak self] action in
                guard let self else { return }
                self.handleFloatingTrainerAction(action)
                self.restoreActiveFirstResponder()
            }
            self.classicTrainerWindow = created
            panel = created
        }
        syncClassicFloatingPanel(force: true)
        panel.showBeside(mainWindow: window)
        refreshStageContainersAndMenus()
    }

    private func showCombatMovesFloatingPanel(for edition: GameEdition) {
        let inv = combatInvincibleByID[edition.id] ?? false
        let panel: CombatMovesFloatingPanel
        if let existing = combatMovesWindow {
            existing.update(edition: edition, invincible: inv)
            panel = existing
        } else {
            let created = CombatMovesFloatingPanel(edition: edition, invincible: inv)
            created.bodyView.onToggleMode = { [weak self] in
                self?.toggleActiveCombatInvincibleMode()
            }
            self.combatMovesWindow = created
            panel = created
        }
        panel.showBeside(mainWindow: window)
        refreshStageContainersAndMenus()
    }

    private func handleFloatingTrainerAction(_ action: ClassicTrainerPanelAction) {
        if activeScreen != .classic1985 {
            enterClassic1985(openTrainerWindow: true, warpStage: nil)
        }
        switch action {
        case .toggleInfiniteLives:
            finishLiveCheatToggle(enabled: simulation.toggleInfiniteLives())
        case .toggleKeepBestPowerUp:
            finishLiveCheatToggle(enabled: simulation.toggleKeepBestPowerUp())
        case .toggleStarmanInvincible:
            finishLiveCheatToggle(enabled: simulation.toggleStarmanInvincible())
        case .toggleContinuousJump:
            finishLiveCheatToggle(enabled: simulation.toggleContinuousJump())
        case .toggleFreezeTimer:
            finishLiveCheatToggle(enabled: simulation.toggleFreezeTimer())
        case .toggleHighJump:
            finishLiveCheatToggle(enabled: simulation.toggleHighJump())
        case .toggleSuperSpeed:
            finishLiveCheatToggle(enabled: simulation.toggleSuperSpeed())
        case .fillMaxCoins:
            _ = simulation.fillCoinsToMax()
            finishLiveCheatToggle(enabled: true)
        case .spawnStarman:
            let ok = simulation.spawnStarmanItem()
            finishLiveCheatToggle(enabled: ok)
        case .spawnFireFlower:
            let ok = simulation.spawnFireFlowerItem()
            finishLiveCheatToggle(enabled: ok)
        case .disableAllCheats:
            simulation.disableAllCheats()
            finishLiveCheatToggle(enabled: false)
        case .selectStage(let lid):
            jumpToStageAndResetRecording(to: lid, source: "floating-panel")
        case .previousStage:
            stepRelativeStage(delta: -1)
        case .nextStage:
            stepRelativeStage(delta: 1)
        }
    }

    private func syncClassicFloatingPanel(force: Bool = false) {
        let snap = simulation.currentSnapshot
        let cfg = snap.trainerConfig
        let lvl = (snap.sceneMode == .titleScreen) ? stageSelectSelectedLevel : snap.levelID
        let coins = snap.coins
        let lives = snap.lives

        let changed = force
            || cfg != lastSyncedFloatingConfig
            || lvl != lastSyncedFloatingLevel
            || coins != lastSyncedFloatingCoins
            || lives != lastSyncedFloatingLives
        guard changed else { return }

        lastSyncedFloatingConfig = cfg
        lastSyncedFloatingLevel = lvl
        lastSyncedFloatingCoins = coins
        lastSyncedFloatingLives = lives

        classicTrainerWindow?.bodyView.sync(config: cfg, levelID: lvl, coins: coins, lives: lives)
        classicContainerView?.updateStatus(
            levelCode: lvl.code,
            trainerOpen: classicTrainerWindow?.isVisible == true,
            cheatCount: cfg.activeCount,
            muted: isMuted
        )
    }

    private func refreshStageContainersAndMenus() {
        let snap = simulation.currentSnapshot
        let lvl = (snap.sceneMode == .titleScreen) ? stageSelectSelectedLevel : snap.levelID
        classicContainerView?.updateStatus(
            levelCode: lvl.code,
            trainerOpen: classicTrainerWindow?.isVisible == true,
            cheatCount: snap.trainerConfig.activeCount,
            muted: isMuted
        )
        if case .combatSWF(let edition) = activeScreen {
            let inv = combatInvincibleByID[edition.id] ?? false
            combatContainerView?.update(
                invincible: inv,
                muted: isMuted,
                movesOpen: combatMovesWindow?.isVisible == true
            )
        }
        syncNativeMenuStates()
    }

    // MARK: - Native Menu Bar Construction & Live Sync

    private func buildMainMenu() {
        let mainMenu = NSMenu()
        scaleMenuItems.removeAll()
        stageMenuItems.removeAll()
        combatEditionMenuItems.removeAll()

        // 1. Application Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(
            withTitle: "About Super Mario Bros.",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        let lobbyAppItem = NSMenuItem(
            title: "Return to Collection Lobby",
            action: #selector(menuReturnToLobby(_:)),
            keyEquivalent: "l"
        )
        lobbyAppItem.target = self
        appMenu.addItem(lobbyAppItem)
        self.returnToLobbyMenuItem = lobbyAppItem
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Hide Super Mario Bros.",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthers = appMenu.addItem(
            withTitle: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(
            withTitle: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Quit Super Mario Bros.",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        // 2. Collection Menu (1985 Classic + 6 Mario Combat SWFs)
        let collectionMenuItem = NSMenuItem()
        mainMenu.addItem(collectionMenuItem)
        let collectionMenu = NSMenu(title: "Collection")
        collectionMenu.delegate = self
        collectionMenuItem.submenu = collectionMenu

        let openLobbyItem = NSMenuItem(title: "Collection Lobby", action: #selector(menuReturnToLobby(_:)), keyEquivalent: "")
        openLobbyItem.target = self
        collectionMenu.addItem(openLobbyItem)

        let play1985Item = NSMenuItem(
            title: "1985 Super Mario Bros. (Classic Engine)",
            action: #selector(menuPlayClassic1985(_:)),
            keyEquivalent: ""
        )
        play1985Item.target = self
        collectionMenu.addItem(play1985Item)

        collectionMenu.addItem(.separator())
        for ed in combatEditions {
            let item = NSMenuItem(
                title: "\(ed.titleZh) · \(ed.title) (\(ed.year))",
                action: #selector(menuPlayCombatEdition(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = ed.id
            collectionMenu.addItem(item)
            combatEditionMenuItems[ed.id] = item
        }

        collectionMenu.addItem(.separator())
        let cModeItem = NSMenuItem(
            title: "Toggle Mario Combat Invincible Mode",
            action: #selector(menuToggleCombatInvincible(_:)),
            keyEquivalent: "i"
        )
        cModeItem.keyEquivalentModifierMask = [.command, .option]
        cModeItem.target = self
        collectionMenu.addItem(cModeItem)
        self.combatModeMenuItem = cModeItem

        // 3. Game Menu
        let gameMenuItem = NSMenuItem()
        mainMenu.addItem(gameMenuItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenu.delegate = self
        gameMenuItem.submenu = gameMenu

        let pItem = NSMenuItem(title: "Pause / Resume (1985)", action: #selector(menuTogglePause(_:)), keyEquivalent: "")
        pItem.target = self
        gameMenu.addItem(pItem)
        self.pauseMenuItem = pItem

        let optItem = NSMenuItem(title: "Retro Options Menu (1985)", action: #selector(menuToggleRetroOptions(_:)), keyEquivalent: "")
        optItem.target = self
        gameMenu.addItem(optItem)
        self.retroOptionsMenuItem = optItem

        gameMenu.addItem(.separator())

        let saveItem = NSMenuItem(title: "Quick Save (F9)", action: #selector(menuQuickSave(_:)), keyEquivalent: "s")
        saveItem.target = self
        gameMenu.addItem(saveItem)

        let loadItem = NSMenuItem(title: "Quick Load (F8)", action: #selector(menuQuickLoad(_:)), keyEquivalent: "l")
        loadItem.keyEquivalentModifierMask = [.command, .shift]
        loadItem.target = self
        gameMenu.addItem(loadItem)

        gameMenu.addItem(.separator())

        let camLockItem = NSMenuItem(
            title: "1985 One-Way Camera Lock",
            action: #selector(menuToggleClassicCamera(_:)),
            keyEquivalent: "k"
        )
        camLockItem.keyEquivalentModifierMask = [.command, .shift]
        camLockItem.target = self
        gameMenu.addItem(camLockItem)
        self.oneWayCameraMenuItem = camLockItem

        gameMenu.addItem(.separator())

        let restartItem = NSMenuItem(title: "Restart Current Game / Stage", action: #selector(menuRestartLevel(_:)), keyEquivalent: "r")
        restartItem.target = self
        gameMenu.addItem(restartItem)

        let titleItem = NSMenuItem(title: "Return to 1985 Title Screen", action: #selector(menuReturnToTitle(_:)), keyEquivalent: "t")
        titleItem.keyEquivalentModifierMask = [.command, .shift]
        titleItem.target = self
        gameMenu.addItem(titleItem)

        // 4. Trainer (Live Cheats) Menu
        let trainerMenuItem = NSMenuItem()
        mainMenu.addItem(trainerMenuItem)
        let trainerMenu = NSMenu(title: "Trainer")
        trainerMenu.delegate = self
        trainerMenuItem.submenu = trainerMenu

        let floatTrainerItem = NSMenuItem(
            title: "Floating Cheat & Controls Window… (F6)",
            action: #selector(menuToggleFloatingCompanion(_:)),
            keyEquivalent: "k"
        )
        floatTrainerItem.target = self
        trainerMenu.addItem(floatTrainerItem)
        self.floatingTrainerMenuItem = floatTrainerItem

        let openTrainerItem = NSMenuItem(
            title: "In-Canvas 2C02 Pixel Trainer Overlay…",
            action: #selector(menuToggleTrainerPanel(_:)),
            keyEquivalent: "k"
        )
        openTrainerItem.keyEquivalentModifierMask = [.command, .option]
        openTrainerItem.target = self
        trainerMenu.addItem(openTrainerItem)
        self.trainerPanelMenuItem = openTrainerItem

        trainerMenu.addItem(.separator())

        func makeCheatItem(_ title: String, action: Selector, optKey: String) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: optKey)
            item.keyEquivalentModifierMask = [.option]
            item.target = self
            trainerMenu.addItem(item)
            return item
        }

        self.trainerInfiniteLivesMenuItem = makeCheatItem("Infinite Lives (99)  [F1]", action: #selector(menuToggleInfiniteLives(_:)), optKey: "1")
        self.trainerKeepBestMenuItem = makeCheatItem("Keep Best Power-Up (Fire)  [F2]", action: #selector(menuToggleKeepBestPowerUp(_:)), optKey: "2")
        self.trainerStarmanMenuItem = makeCheatItem("Starman Flash Invincible  [F3]", action: #selector(menuToggleStarmanInvincible(_:)), optKey: "3")
        self.trainerContinuousJumpMenuItem = makeCheatItem("Continuous Multi-Jump  [F4]", action: #selector(menuToggleContinuousJump(_:)), optKey: "4")
        self.trainerFreezeTimerMenuItem = makeCheatItem("Freeze Level Timer  [F5]", action: #selector(menuToggleFreezeTimer(_:)), optKey: "5")
        self.trainerHighJumpMenuItem = makeCheatItem("Super High Jump (1.3x)", action: #selector(menuToggleHighJump(_:)), optKey: "6")
        self.trainerSuperSpeedMenuItem = makeCheatItem("Super Sprint Speed (1.6x)", action: #selector(menuToggleSuperSpeed(_:)), optKey: "7")

        trainerMenu.addItem(.separator())

        self.trainerFillCoinsMenuItem = makeCheatItem("Fill Max Coins ×99", action: #selector(menuFillMaxCoins(_:)), optKey: "8")
        self.trainerSpawnStarMenuItem = makeCheatItem("Summon Starman ★ Ahead", action: #selector(menuSpawnStarman(_:)), optKey: "9")
        self.trainerSpawnFlowerMenuItem = makeCheatItem("Summon Fire Flower ✿ Ahead", action: #selector(menuSpawnFireFlower(_:)), optKey: "0")

        trainerMenu.addItem(.separator())

        let disableAllItem = NSMenuItem(
            title: "Disable All Cheats (Pure 1985)",
            action: #selector(menuDisableAllCheats(_:)),
            keyEquivalent: "0"
        )
        disableAllItem.target = self
        trainerMenu.addItem(disableAllItem)
        self.trainerDisableAllMenuItem = disableAllItem

        // 5. Stage Select (All 32 Stages) Menu
        let stageSelectMenuItem = NSMenuItem()
        mainMenu.addItem(stageSelectMenuItem)
        let stageSelectMenu = NSMenu(title: "Stage Select")
        stageSelectMenu.delegate = self
        stageSelectMenuItem.submenu = stageSelectMenu

        let openStagePanelItem = NSMenuItem(
            title: "Open 32-Stage Pixel Grid… (F7)",
            action: #selector(menuToggleStageSelectPanel(_:)),
            keyEquivalent: "g"
        )
        openStagePanelItem.target = self
        stageSelectMenu.addItem(openStagePanelItem)
        self.stageSelectPanelMenuItem = openStagePanelItem

        let prevStageItem = NSMenuItem(
            title: "Previous Stage",
            action: #selector(menuPreviousStage(_:)),
            keyEquivalent: "["
        )
        prevStageItem.target = self
        stageSelectMenu.addItem(prevStageItem)
        self.previousStageMenuItem = prevStageItem

        let nextStageItem = NSMenuItem(
            title: "Next Stage",
            action: #selector(menuNextStage(_:)),
            keyEquivalent: "]"
        )
        nextStageItem.target = self
        stageSelectMenu.addItem(nextStageItem)
        self.nextStageMenuItem = nextStageItem

        stageSelectMenu.addItem(.separator())
        populateWorldSubmenus(into: stageSelectMenu)

        // 6. View Menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "View")
        viewMenu.delegate = self
        viewMenuItem.submenu = viewMenu

        let floatCompViewItem = NSMenuItem(
            title: "Floating Cheat / Moves Companion Window",
            action: #selector(menuToggleFloatingCompanion(_:)),
            keyEquivalent: "/"
        )
        floatCompViewItem.target = self
        viewMenu.addItem(floatCompViewItem)
        self.floatingCompanionMenuItem = floatCompViewItem

        viewMenu.addItem(.separator())

        let resetCollectionSizeItem = NSMenuItem(
            title: "Reset Flagship Window Size (1280×880)",
            action: #selector(menuResetDefaultScale(_:)),
            keyEquivalent: "0"
        )
        resetCollectionSizeItem.keyEquivalentModifierMask = [.command, .shift]
        resetCollectionSizeItem.target = self
        viewMenu.addItem(resetCollectionSizeItem)

        for spec in [(3, "3"), (4, "4"), (5, "5")] {
            let w = max(Int(Self.minCollectionSize.width), NESConstants.screenWidth * spec.0)
            let h = NESConstants.screenHeight * spec.0 + Int(ClassicStageContainerView.barHeight)
            let item = NSMenuItem(
                title: "Classic Viewport \(spec.0)x (\(w)×\(h))",
                action: #selector(menuSelectWindowScale(_:)),
                keyEquivalent: spec.1
            )
            item.tag = spec.0
            item.target = self
            viewMenu.addItem(item)
            scaleMenuItems[spec.0] = item
        }

        viewMenu.addItem(.separator())

        let crtItem = NSMenuItem(title: "1985 CRT Scanlines", action: #selector(menuToggleCRT(_:)), keyEquivalent: "t")
        crtItem.target = self
        viewMenu.addItem(crtItem)
        self.crtMenuItem = crtItem

        let ghostItem = NSMenuItem(title: "1985 Speedrun Ghost Shadow", action: #selector(menuToggleGhost(_:)), keyEquivalent: "g")
        ghostItem.keyEquivalentModifierMask = [.command, .shift]
        ghostItem.target = self
        viewMenu.addItem(ghostItem)
        self.ghostMenuItem = ghostItem

        viewMenu.addItem(.separator())

        let fullScreenItem = NSMenuItem(
            title: "Toggle Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: "f"
        )
        fullScreenItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreenItem)

        // 7. Audio Menu
        let audioMenuItem = NSMenuItem()
        mainMenu.addItem(audioMenuItem)
        let audioMenu = NSMenu(title: "Audio")
        audioMenu.delegate = self
        audioMenuItem.submenu = audioMenu

        let mItem = NSMenuItem(title: "Mute Audio", action: #selector(menuToggleMute(_:)), keyEquivalent: "m")
        mItem.target = self
        audioMenu.addItem(mItem)
        self.muteMenuItem = mItem

        // 8. Window Menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func populateWorldSubmenus(into parentMenu: NSMenu) {
        for world in 1...8 {
            let worldItem = NSMenuItem(title: "World \(world)", action: nil, keyEquivalent: "")
            let stageSubmenu = NSMenu(title: "World \(world)")
            stageSubmenu.delegate = self
            for stage in 1...4 {
                let lid = LevelID(world: world, stage: stage)
                let entry = MarioLevelRegistry.stageEntry(for: lid)
                let sItem = NSMenuItem(
                    title: "\(entry.code)  \(entry.title) [\(entry.themeLabelZH) · \(entry.themeLabelEN)]",
                    action: #selector(menuSelectStage(_:)),
                    keyEquivalent: ""
                )
                sItem.target = self
                sItem.representedObject = lid.code
                stageSubmenu.addItem(sItem)
                stageMenuItems[lid, default: []].append(sItem)
            }
            worldItem.submenu = stageSubmenu
            parentMenu.addItem(worldItem)
        }
    }

    private func syncNativeMenuStates() {
        let inClassic = (activeScreen == .classic1985)
        let inLobby = (activeScreen == .lobby)
        returnToLobbyMenuItem?.isEnabled = !inLobby

        for (id, item) in combatEditionMenuItems {
            if case .combatSWF(let ed) = activeScreen, ed.id == id {
                item.state = .on
            } else {
                item.state = .off
            }
        }
        if case .combatSWF(let ed) = activeScreen {
            combatModeMenuItem?.isEnabled = true
            combatModeMenuItem?.state = (combatInvincibleByID[ed.id] == true) ? .on : .off
        } else {
            combatModeMenuItem?.isEnabled = false
            combatModeMenuItem?.state = .off
        }

        let snap = simulation.currentSnapshot
        let canPause = inClassic && (snap.sceneMode == .playing || snap.sceneMode == .vineClimbing || snap.sceneMode == .paused)

        pauseMenuItem?.title = (snap.sceneMode == .paused) ? "Resume Game (1985)" : "Pause Game (1985)"
        pauseMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.state = (inClassic && snap.sceneMode == .paused && activeOverlayMode == .pauseMenu) ? .on : .off

        oneWayCameraMenuItem?.state = classicOneWayCameraEnabled ? .on : .off
        crtMenuItem?.state = crtScanlinesEnabled ? .on : .off
        ghostMenuItem?.state = ghostShadowEnabled ? .on : .off
        muteMenuItem?.state = isMuted ? .on : .off

        let companionOpen: Bool = {
            switch activeScreen {
            case .lobby: return false
            case .classic1985: return classicTrainerWindow?.isVisible == true
            case .combatSWF: return combatMovesWindow?.isVisible == true
            }
        }()
        floatingTrainerMenuItem?.state = companionOpen ? .on : .off
        floatingCompanionMenuItem?.state = companionOpen ? .on : .off

        let trainer = snap.trainerConfig
        trainerPanelMenuItem?.isEnabled = inClassic
        trainerPanelMenuItem?.state = (inClassic && activeOverlayMode == .trainerPanel) ? .on : .off
        trainerInfiniteLivesMenuItem?.state = trainer.infiniteLives ? .on : .off
        trainerKeepBestMenuItem?.state = trainer.keepBestPowerUp ? .on : .off
        trainerStarmanMenuItem?.state = trainer.starmanInvincible ? .on : .off
        trainerContinuousJumpMenuItem?.state = trainer.continuousJump ? .on : .off
        trainerFreezeTimerMenuItem?.state = trainer.freezeTimer ? .on : .off
        trainerHighJumpMenuItem?.state = trainer.highJump ? .on : .off
        trainerSuperSpeedMenuItem?.state = trainer.superSpeed ? .on : .off
        trainerDisableAllMenuItem?.isEnabled = trainer.hasAnyActive

        stageSelectPanelMenuItem?.isEnabled = inClassic
        stageSelectPanelMenuItem?.state = (inClassic && activeOverlayMode == .stageSelectPanel) ? .on : .off
        let currentRefLevel = (snap.sceneMode == .titleScreen) ? stageSelectSelectedLevel : snap.levelID
        previousStageMenuItem?.isEnabled = (MarioLevelRegistry.previousLevel(before: currentRefLevel) != nil)
        nextStageMenuItem?.isEnabled = (MarioLevelRegistry.nextLevel(after: currentRefLevel) != nil)

        for (lid, items) in stageMenuItems {
            let isCurrent = inClassic && (lid == snap.levelID && snap.sceneMode != .titleScreen)
            for item in items {
                item.state = isCurrent ? .on : .off
            }
        }

        let isFS = window?.styleMask.contains(.fullScreen) ?? false
        let contentW = window?.contentView?.bounds.width ?? 0
        let contentH = window?.contentView?.bounds.height ?? 0
        for (factor, item) in scaleMenuItems {
            let targetW = max(Self.minCollectionSize.width, CGFloat(NESConstants.screenWidth * factor))
            let targetH = CGFloat(NESConstants.screenHeight * factor) + ClassicStageContainerView.barHeight
            let matches = !isFS && abs(contentW - targetW) <= 2.0 && abs(contentH - targetH) <= 2.0
            item.state = matches ? .on : .off
        }
    }

    // MARK: - Menu Actions

    @objc private func menuReturnToLobby(_ sender: Any?) {
        showLobby(selecting: selectedLobbyItemID)
    }

    @objc private func menuPlayClassic1985(_ sender: Any?) {
        enterClassic1985(openTrainerWindow: false, warpStage: nil)
    }

    @objc private func menuPlayCombatEdition(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let edition = combatEditions.first(where: { $0.id == id }) else { return }
        enterCombatEdition(edition, invincible: combatInvincibleByID[edition.id] ?? false)
    }

    @objc private func menuToggleCombatInvincible(_ sender: Any?) {
        toggleActiveCombatInvincibleMode()
    }

    @objc private func menuToggleFloatingCompanion(_ sender: Any?) {
        toggleFloatingCompanionWindow()
    }

    @objc private func menuTogglePause(_ sender: Any?) {
        guard activeScreen == .classic1985 else { return }
        inputManager.enqueueCommand(.toggleCleanPause)
    }

    @objc private func menuToggleRetroOptions(_ sender: Any?) {
        guard activeScreen == .classic1985 else { return }
        inputManager.enqueueCommand(.togglePauseMenu)
    }

    @objc private func menuToggleTrainerPanel(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: nil) }
        inputManager.enqueueCommand(.toggleTrainerPanel)
    }

    @objc private func menuToggleStageSelectPanel(_ sender: Any?) {
        if case .combatSWF = activeScreen {
            toggleActiveCombatInvincibleMode()
            return
        }
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: nil) }
        inputManager.enqueueCommand(.toggleStageSelectPanel)
    }

    @objc private func menuToggleInfiniteLives(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleInfiniteLives)
    }

    @objc private func menuToggleKeepBestPowerUp(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleKeepBestPowerUp)
    }

    @objc private func menuToggleStarmanInvincible(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleStarmanInvincible)
    }

    @objc private func menuToggleContinuousJump(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleContinuousJump)
    }

    @objc private func menuToggleFreezeTimer(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleFreezeTimer)
    }

    @objc private func menuToggleHighJump(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleHighJump)
    }

    @objc private func menuToggleSuperSpeed(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.toggleSuperSpeed)
    }

    @objc private func menuFillMaxCoins(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.fillMaxCoins)
    }

    @objc private func menuSpawnStarman(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.spawnStarman)
    }

    @objc private func menuSpawnFireFlower(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1) }
        inputManager.enqueueCommand(.spawnFireFlower)
    }

    @objc private func menuDisableAllCheats(_ sender: Any?) {
        guard activeScreen == .classic1985 else { return }
        inputManager.enqueueCommand(.disableAllCheats)
    }

    @objc private func menuPreviousStage(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1); return }
        inputManager.enqueueCommand(.previousStage)
    }

    @objc private func menuNextStage(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: .w1_1); return }
        inputManager.enqueueCommand(.nextStage)
    }

    @objc private func menuSelectStage(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String,
              let target = LevelID(code: code) else { return }
        if activeScreen != .classic1985 {
            enterClassic1985(openTrainerWindow: false, warpStage: target)
        } else {
            jumpToStageAndResetRecording(to: target, source: "menu")
        }
    }

    @objc private func menuQuickSave(_ sender: Any?) {
        guard activeScreen == .classic1985 else { return }
        inputManager.enqueueCommand(.quickSave)
    }

    @objc private func menuQuickLoad(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: nil) }
        inputManager.enqueueCommand(.quickLoad)
    }

    @objc private func menuToggleClassicCamera(_ sender: Any?) {
        if activeScreen == .classic1985 {
            inputManager.enqueueCommand(.toggleClassicCamera)
        } else {
            toggleClassicOneWayCamera()
        }
    }

    @objc private func menuRestartLevel(_ sender: Any?) {
        switch activeScreen {
        case .lobby:
            break
        case .classic1985:
            inputManager.enqueueCommand(.restartLevel)
        case .combatSWF:
            combatWebView?.restart()
        }
    }

    @objc private func menuReturnToTitle(_ sender: Any?) {
        if activeScreen != .classic1985 { enterClassic1985(openTrainerWindow: false, warpStage: nil) }
        inputManager.enqueueCommand(.returnToTitle)
    }

    @objc private func menuToggleCRT(_ sender: Any?) {
        if activeScreen == .classic1985 {
            inputManager.enqueueCommand(.toggleCRTScanlines)
        } else {
            toggleCRTScanlines()
        }
    }

    @objc private func menuToggleGhost(_ sender: Any?) {
        if activeScreen == .classic1985 {
            inputManager.enqueueCommand(.toggleGhostShadow)
        } else {
            toggleGhostShadow()
        }
    }

    @objc private func menuToggleMute(_ sender: Any?) {
        toggleAudioMute()
    }

    @objc private func menuSelectWindowScale(_ sender: NSMenuItem) {
        resizeWindowIntegerScale(sender.tag)
    }

    @objc private func menuResetDefaultScale(_ sender: Any?) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        window.setContentSize(Self.defaultCollectionSize)
        window.center()
        syncNativeMenuStates()
        if activeScreen == .classic1985 {
            needsRedraw = true
            renderCurrentSnapshot()
        }
    }

    private func resizeWindowIntegerScale(_ factor: Int) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        let clamped = max(3, min(5, factor))
        var targetSize = NSSize(
            width: max(Self.minCollectionSize.width, CGFloat(NESConstants.screenWidth * clamped)),
            height: CGFloat(NESConstants.screenHeight * clamped) + ClassicStageContainerView.barHeight
        )
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            targetSize.width = min(targetSize.width, visible.width - 20)
            targetSize.height = min(targetSize.height, visible.height - 40)
        }
        window.setContentSize(targetSize)
        window.center()
        syncNativeMenuStates()
        if activeScreen == .classic1985 {
            needsRedraw = true
            renderCurrentSnapshot()
        }
    }

    // MARK: - 60.0988Hz Monotonic Clock Loop (120Hz ProMotion Compatible)

    private func startHighPrecisionLoop() {
        stopHighPrecisionLoop()
        lastFrameTimestamp = CACurrentMediaTime()
        accumulator = 0

        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.onDisplayTimerTick()
            }
        }
        timer.tolerance = 0.0005
        RunLoop.main.add(timer, forMode: .common)
        self.frameTimer = timer
    }

    private func stopHighPrecisionLoop() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    private func onDisplayTimerTick() {
        guard activeScreen == .classic1985 else { return }
        let now = CACurrentMediaTime()
        let rawDelta = now - lastFrameTimestamp
        lastFrameTimestamp = now

        let clampedDelta = max(0.0, min(rawDelta, NESConstants.tickDuration * 6.0))
        accumulator += clampedDelta

        var steppedAtLeastOnce = false
        while accumulator >= NESConstants.tickDuration {
            accumulator -= NESConstants.tickDuration
            performSingleNESTick()
            if activeScreen != .classic1985 { return }
            steppedAtLeastOnce = true
        }

        if steppedAtLeastOnce || needsRedraw {
            syncClassicFloatingPanel()
            renderCurrentSnapshot()
            needsRedraw = false
        }
    }

    private func performSingleNESTick() {
        if noticeClearCounter > 0 {
            noticeClearCounter -= 1
            if noticeClearCounter == 0 {
                quickSaveNotice = ""
                quickLoadNotice = ""
                if simulation.currentSnapshot.sceneMode == .paused && pauseMenuOpen {
                    refreshPauseMenuModel()
                    syncPausedSnapshotIfNeeded()
                }
            }
        }

        let currentMode = simulation.currentSnapshot.sceneMode
        let polled = inputManager.pollFrameInput(
            sceneMode: currentMode,
            pauseMenuOpen: activeOverlayMode != .none,
            overlayMode: activeOverlayMode
        )

        for command in polled.commands {
            handleShortcutCommand(command)
            if activeScreen != .classic1985 { return }
        }

        let postCommandScene = simulation.currentSnapshot.sceneMode
        if postCommandScene == .paused {
            syncPausedSnapshotIfNeeded()
            needsRedraw = true
            return
        }

        if activeOverlayMode != .none {
            needsRedraw = true
            return
        }

        let preStepSnapshot = simulation.currentSnapshot
        prepareLevelRecordingIfNeeded(snapshot: preStepSnapshot)

        let stepOut = simulation.step(input: polled.buttons)
        let postStepSnapshot = simulation.currentSnapshot

        recordGameplayTelemetry(
            input: polled.buttons,
            preSnapshot: preStepSnapshot,
            postSnapshot: postStepSnapshot,
            stepOutput: stepOut
        )

        if stepOut.soundEffects.contains(.warningHurry) {
            hurryFanfareMuteFrames = 64
        } else if postStepSnapshot.sceneMode != .playing && postStepSnapshot.sceneMode != .vineClimbing {
            hurryFanfareMuteFrames = 0
        }
        if hurryFanfareMuteFrames > 0 {
            hurryFanfareMuteFrames -= 1
            audioEngine.setTrack(.none, hurryUp: false)
        } else {
            audioEngine.setTrack(stepOut.activeTrack, hurryUp: stepOut.hurryUp)
        }
        for sfx in stepOut.soundEffects {
            audioEngine.triggerSFX(sfx)
        }

        if previousSceneMode != postStepSnapshot.sceneMode || preStepSnapshot.levelID != postStepSnapshot.levelID {
            refreshStageContainersAndMenus()
        }
        previousSceneMode = postStepSnapshot.sceneMode
    }

    // MARK: - Clean 1985 Pause, Retro Options, Live Trainer & 32-Stage Selector Overlays

    private func setActiveOverlayMode(_ mode: GameOverlayMode) {
        activeOverlayMode = mode
        simulation.setOverlayMode(mode)
        inputManager.activeOverlayMode = mode
    }

    private func enterPausedState(overlay: GameOverlayMode) {
        if let idx = allLevelIDs.firstIndex(of: simulation.currentSnapshot.levelID) {
            stageSelectIndex = idx
        }
        stageSelectSelectedLevel = simulation.currentSnapshot.levelID
        simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
        quickSaveNotice = ""
        quickLoadNotice = ""
        pausedByOverlay = false
        openedOverlayFromPauseMenu = false
        simulation.pauseSelectedIndex = 0
        simulation.togglePause()
        setActiveOverlayMode(overlay)
        refreshPauseMenuModel()
        _ = simulation.step(input: [])
        audioEngine.setTrack(.none, hurryUp: false)
        audioEngine.triggerSFX(.pause)
        syncNativeMenuStates()
        needsRedraw = true
    }

    private func resumeFromPause() {
        guard simulation.currentSnapshot.sceneMode == .paused else { return }
        pausedByOverlay = false
        openedOverlayFromPauseMenu = false
        setActiveOverlayMode(.none)
        refreshPauseMenuModel()
        simulation.togglePause()
        syncAudioTrackWithSimulation()
        syncNativeMenuStates()
        needsRedraw = true
    }

    private func toggleOverlayPanel(_ target: GameOverlayMode, fromPauseMenu: Bool = false) {
        let mode = simulation.currentSnapshot.sceneMode

        if activeOverlayMode == target {
            closeActiveOverlay(returnToPauseMenu: false)
            return
        }

        if target == .stageSelectPanel {
            let focusLevel = (mode == .titleScreen || fromPauseMenu) ? stageSelectSelectedLevel : simulation.currentSnapshot.levelID
            stageSelectSelectedLevel = focusLevel
            if let idx = allLevelIDs.firstIndex(of: focusLevel) {
                stageSelectIndex = idx
            }
            simulation.setStageSelectEntries(stageCatalog)
            simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
        } else if target == .trainerPanel {
            trainerSelectedIndex = max(0, min(TrainerPanelActionIndex.allCases.count - 1, trainerSelectedIndex))
            simulation.setTrainerSelectedIndex(trainerSelectedIndex)
        }

        if mode == .playing || mode == .vineClimbing {
            pausedByOverlay = true
            openedOverlayFromPauseMenu = false
            simulation.togglePause()
            setActiveOverlayMode(target)
            refreshPauseMenuModel()
            _ = simulation.step(input: [])
            audioEngine.setTrack(.none, hurryUp: false)
            audioEngine.triggerSFX(.timerTick)
        } else if mode == .paused {
            openedOverlayFromPauseMenu = fromPauseMenu || (activeOverlayMode == .pauseMenu)
            setActiveOverlayMode(target)
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
        } else {
            pausedByOverlay = false
            openedOverlayFromPauseMenu = false
            setActiveOverlayMode(target)
            audioEngine.triggerSFX(.timerTick)
        }

        syncNativeMenuStates()
        needsRedraw = true
    }

    private func closeActiveOverlay(returnToPauseMenu: Bool) {
        let mode = simulation.currentSnapshot.sceneMode

        if returnToPauseMenu && openedOverlayFromPauseMenu && mode == .paused && !pausedByOverlay {
            openedOverlayFromPauseMenu = false
            setActiveOverlayMode(.pauseMenu)
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            syncNativeMenuStates()
            needsRedraw = true
            return
        }

        let shouldResume = pausedByOverlay && (mode == .paused)
        pausedByOverlay = false
        openedOverlayFromPauseMenu = false
        setActiveOverlayMode(.none)
        refreshPauseMenuModel()

        if shouldResume {
            simulation.togglePause()
            syncAudioTrackWithSimulation()
        } else if mode == .paused {
            syncPausedSnapshotIfNeeded()
        }

        audioEngine.triggerSFX(.timerTick)
        syncNativeMenuStates()
        needsRedraw = true
    }

    private func handleShortcutCommand(_ command: AppShortcutCommand) {
        let mode = simulation.currentSnapshot.sceneMode

        switch command {
        case .returnToLobby:
            showLobby(selecting: MarioCollectionLobbyView.classicHeroID)

        case .toggleFloatingTrainerWindow:
            toggleFloatingCompanionWindow()

        case .toggleCleanPause:
            guard mode == .playing || mode == .vineClimbing || mode == .paused else { return }
            if mode == .paused {
                resumeFromPause()
            } else {
                enterPausedState(overlay: .none)
            }

        case .togglePauseMenu:
            guard mode == .playing || mode == .vineClimbing || mode == .paused else { return }
            if mode == .paused {
                if activeOverlayMode == .pauseMenu {
                    resumeFromPause()
                } else {
                    pausedByOverlay = false
                    openedOverlayFromPauseMenu = false
                    setActiveOverlayMode(.pauseMenu)
                    simulation.pauseSelectedIndex = 0
                    refreshPauseMenuModel()
                    syncPausedSnapshotIfNeeded()
                    audioEngine.triggerSFX(.timerTick)
                    syncNativeMenuStates()
                    needsRedraw = true
                }
            } else {
                enterPausedState(overlay: .pauseMenu)
            }

        case .toggleTrainerPanel:
            toggleOverlayPanel(.trainerPanel, fromPauseMenu: false)

        case .toggleStageSelectPanel:
            toggleOverlayPanel(.stageSelectPanel, fromPauseMenu: false)

        case .toggleInfiniteLives:
            finishLiveCheatToggle(enabled: simulation.toggleInfiniteLives())

        case .toggleKeepBestPowerUp:
            finishLiveCheatToggle(enabled: simulation.toggleKeepBestPowerUp())

        case .toggleStarmanInvincible:
            finishLiveCheatToggle(enabled: simulation.toggleStarmanInvincible())

        case .toggleContinuousJump:
            finishLiveCheatToggle(enabled: simulation.toggleContinuousJump())

        case .toggleFreezeTimer:
            finishLiveCheatToggle(enabled: simulation.toggleFreezeTimer())

        case .toggleHighJump:
            finishLiveCheatToggle(enabled: simulation.toggleHighJump())

        case .toggleSuperSpeed:
            finishLiveCheatToggle(enabled: simulation.toggleSuperSpeed())

        case .fillMaxCoins:
            _ = simulation.fillCoinsToMax()
            finishLiveCheatToggle(enabled: true)

        case .spawnStarman:
            finishLiveCheatToggle(enabled: simulation.spawnStarmanItem())

        case .spawnFireFlower:
            finishLiveCheatToggle(enabled: simulation.spawnFireFlowerItem())

        case .disableAllCheats:
            simulation.disableAllCheats()
            finishLiveCheatToggle(enabled: false)

        case .previousStage:
            stepRelativeStage(delta: -1)

        case .nextStage:
            stepRelativeStage(delta: 1)

        case .menuBack:
            switch activeOverlayMode {
            case .pauseMenu:
                if mode == .paused {
                    resumeFromPause()
                } else {
                    closeActiveOverlay(returnToPauseMenu: false)
                }
            case .trainerPanel, .stageSelectPanel:
                closeActiveOverlay(returnToPauseMenu: true)
            case .none:
                break
            }

        case .quickSave:
            performQuickSave()

        case .quickLoad:
            performQuickLoad()

        case .toggleMute:
            toggleAudioMute()

        case .toggleCRTScanlines:
            toggleCRTScanlines()

        case .toggleClassicCamera:
            toggleClassicOneWayCamera()

        case .toggleGhostShadow:
            toggleGhostShadow()

        case .restartLevel:
            guard mode != .titleScreen else { return }
            let target = simulation.currentSnapshot.levelID
            jumpToStageAndResetRecording(to: target, source: "restart")

        case .returnToTitle:
            pausedByOverlay = false
            openedOverlayFromPauseMenu = false
            setActiveOverlayMode(.none)
            simulation.resetToTitle(topScore: currentTopScore)
            simulation.setStageSelectEntries(stageCatalog)
            simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
            refreshPauseMenuModel()
            refreshStageContainersAndMenus()
            syncClassicFloatingPanel(force: true)
            needsRedraw = true

        case .menuUp:
            handleOverlayNavigation(dx: 0, dy: -1)

        case .menuDown:
            handleOverlayNavigation(dx: 0, dy: 1)

        case .menuLeft:
            handleOverlayNavigation(dx: -1, dy: 0)

        case .menuRight:
            handleOverlayNavigation(dx: 1, dy: 0)

        case .menuConfirm:
            activateActiveOverlaySelection()
        }
    }

    private func handleOverlayNavigation(dx: Int, dy: Int) {
        switch activeOverlayMode {
        case .none:
            return

        case .pauseMenu:
            guard simulation.currentSnapshot.sceneMode == .paused else { return }
            if dy != 0 {
                let count = PauseMenuActionIndex.allCases.count
                simulation.pauseSelectedIndex = (simulation.pauseSelectedIndex + dy + count) % count
                refreshPauseMenuModel()
                syncPausedSnapshotIfNeeded()
                audioEngine.triggerSFX(.timerTick)
                needsRedraw = true
            } else if dx != 0 {
                adjustSelectedPauseItem(delta: dx)
            }

        case .trainerPanel:
            if dy != 0 {
                let count = TrainerPanelActionIndex.allCases.count
                trainerSelectedIndex = (trainerSelectedIndex + dy + count) % count
                simulation.setTrainerSelectedIndex(trainerSelectedIndex)
                syncPausedSnapshotIfNeeded()
                audioEngine.triggerSFX(.timerTick)
                needsRedraw = true
            } else if dx != 0 {
                activateTrainerPanelItem(at: trainerSelectedIndex)
            }

        case .stageSelectPanel:
            let curWorld = stageSelectSelectedLevel.world
            let curStage = stageSelectSelectedLevel.stage
            var newWorld = curWorld
            var newStage = curStage
            if dy != 0 {
                newWorld = ((curWorld - 1 + dy + 8) % 8) + 1
            }
            if dx != 0 {
                let linear = stageSelectSelectedLevel.linearIndex
                let nextLinear = (linear + dx + 32) % 32
                newWorld = (nextLinear / 4) + 1
                newStage = (nextLinear % 4) + 1
            }
            let nextLevel = LevelID(world: newWorld, stage: newStage)
            stageSelectSelectedLevel = nextLevel
            if let idx = allLevelIDs.firstIndex(of: nextLevel) {
                stageSelectIndex = idx
            }
            simulation.setStageSelectSelectedLevel(nextLevel)
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true
        }
    }

    private func activateActiveOverlaySelection() {
        switch activeOverlayMode {
        case .none:
            return
        case .pauseMenu:
            guard simulation.currentSnapshot.sceneMode == .paused else { return }
            activateSelectedPauseItem()
        case .trainerPanel:
            activateTrainerPanelItem(at: trainerSelectedIndex)
        case .stageSelectPanel:
            jumpToStageAndResetRecording(to: stageSelectSelectedLevel, source: "panel")
        }
    }

    private func activateTrainerPanelItem(at index: Int) {
        guard let action = TrainerPanelActionIndex(rawValue: index) else { return }
        switch action {
        case .infiniteLives:
            finishLiveCheatToggle(enabled: simulation.toggleInfiniteLives())
        case .keepBestPowerUp:
            finishLiveCheatToggle(enabled: simulation.toggleKeepBestPowerUp())
        case .starmanInvincible:
            finishLiveCheatToggle(enabled: simulation.toggleStarmanInvincible())
        case .continuousJump:
            finishLiveCheatToggle(enabled: simulation.toggleContinuousJump())
        case .freezeTimer:
            finishLiveCheatToggle(enabled: simulation.toggleFreezeTimer())
        case .highJump:
            finishLiveCheatToggle(enabled: simulation.toggleHighJump())
        case .superSpeed:
            finishLiveCheatToggle(enabled: simulation.toggleSuperSpeed())
        case .fillMaxCoins:
            _ = simulation.fillCoinsToMax()
            finishLiveCheatToggle(enabled: true)
        case .spawnStarman:
            finishLiveCheatToggle(enabled: simulation.spawnStarmanItem())
        case .spawnFireFlower:
            finishLiveCheatToggle(enabled: simulation.spawnFireFlowerItem())
        case .disableAll:
            simulation.disableAllCheats()
            finishLiveCheatToggle(enabled: false)
        }
    }

    private func finishLiveCheatToggle(enabled: Bool) {
        syncAudioTrackWithSimulation()
        persistTrainerPreferences()
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncClassicFloatingPanel(force: true)
        refreshStageContainersAndMenus()
        audioEngine.triggerSFX(enabled ? .coin : .timerTick)
        needsRedraw = true
    }

    private func syncAudioTrackWithSimulation() {
        guard activeScreen == .classic1985 else {
            audioEngine.setTrack(.none, hurryUp: false)
            return
        }
        let snap = simulation.currentSnapshot
        if snap.sceneMode == .paused || snap.sceneMode == .titleScreen {
            audioEngine.setTrack(.none, hurryUp: false)
            return
        }
        if hurryFanfareMuteFrames > 0 {
            audioEngine.setTrack(.none, hurryUp: false)
            return
        }
        let resolvedTrack = simulation.currentActiveAudioTrack()
        audioEngine.setTrack(resolvedTrack, hurryUp: snap.hurryUp)
    }

    private func stepRelativeStage(delta: Int) {
        let snap = simulation.currentSnapshot
        let baseLevel = (snap.sceneMode == .titleScreen) ? stageSelectSelectedLevel : snap.levelID
        let target: LevelID? = (delta < 0)
            ? MarioLevelRegistry.previousLevel(before: baseLevel)
            : MarioLevelRegistry.nextLevel(after: baseLevel)
        guard let destination = target else {
            simulation.showTrainerToast(delta < 0 ? "AT FIRST STAGE (1-1)" : "AT FINAL STAGE (8-4)")
            audioEngine.triggerSFX(.bump)
            needsRedraw = true
            return
        }
        jumpToStageAndResetRecording(to: destination, source: "hotkey")
    }

    private func persistTrainerPreferences() {
        let record = TrainerPreferencesRecord(
            lastSelectedStageCode: stageSelectSelectedLevel.code,
            lastTrainerConfig: simulation.trainerConfig,
            showHUDIndicator: true
        )
        try? database?.saveTrainerPreferences(record)
    }

    private func adjustSelectedPauseItem(delta: Int) {
        guard let item = PauseMenuActionIndex(rawValue: simulation.pauseSelectedIndex) else { return }
        switch item {
        case .stageSelect:
            let total = allLevelIDs.count
            stageSelectIndex = (stageSelectIndex + delta + total) % total
            stageSelectSelectedLevel = allLevelIDs[stageSelectIndex]
            simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true
        case .cameraLock:
            toggleClassicOneWayCamera()
        case .crtScanlines:
            toggleCRTScanlines()
        case .ghostShadow:
            toggleGhostShadow()
        case .audio:
            toggleAudioMute()
        default:
            break
        }
    }

    private func activateSelectedPauseItem() {
        guard let item = PauseMenuActionIndex(rawValue: simulation.pauseSelectedIndex) else { return }
        switch item {
        case .resumeGame:
            resumeFromPause()
        case .trainerPanel:
            showClassicTrainerFloatingPanel()
            resumeFromPause()
        case .stageSelect:
            toggleOverlayPanel(.stageSelectPanel, fromPauseMenu: true)
        case .cameraLock:
            toggleClassicOneWayCamera()
        case .crtScanlines:
            toggleCRTScanlines()
        case .ghostShadow:
            toggleGhostShadow()
        case .audio:
            toggleAudioMute()
        case .quickSave:
            performQuickSave()
        case .quickLoad:
            performQuickLoad(resumeIfPaused: true)
        case .restartLevel:
            jumpToStageAndResetRecording(to: simulation.currentSnapshot.levelID, source: "restart")
        case .titleScreen:
            pausedByOverlay = false
            openedOverlayFromPauseMenu = false
            setActiveOverlayMode(.none)
            simulation.resetToTitle(topScore: currentTopScore)
            simulation.setStageSelectEntries(stageCatalog)
            simulation.setStageSelectSelectedLevel(stageSelectSelectedLevel)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
            refreshPauseMenuModel()
            refreshStageContainersAndMenus()
            needsRedraw = true
        case .backToLobby:
            resumeFromPause()
            showLobby(selecting: MarioCollectionLobbyView.classicHeroID)
        }
    }

    private func performQuickSave() {
        let snap = simulation.currentSnapshot
        guard snap.sceneMode != .titleScreen && snap.sceneMode != .gameOver else { return }
        let state = simulation.exportSavedState()
        do {
            try database?.saveQuickSlot(slot: 1, state: state)
            quickSaveNotice = "SAVED"
            noticeClearCounter = 90
            audioEngine.triggerSFX(.coin)
        } catch {
            quickSaveNotice = "ERR"
            noticeClearCounter = 90
            audioEngine.triggerSFX(.bump)
        }
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        needsRedraw = true
    }

    private func performQuickLoad(resumeIfPaused: Bool = false) {
        do {
            if let saved = try database?.loadQuickSlot(slot: 1) {
                simulation.restoreState(saved)
                simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)
                simulation.setStageSelectEntries(stageCatalog)
                stageSelectSelectedLevel = saved.levelID
                simulation.setStageSelectSelectedLevel(saved.levelID)
                if let idx = allLevelIDs.firstIndex(of: saved.levelID) {
                    stageSelectIndex = idx
                }
                pausedByOverlay = false
                openedOverlayFromPauseMenu = false
                setActiveOverlayMode(.none)
                if resumeIfPaused && simulation.currentSnapshot.sceneMode == .paused {
                    simulation.togglePause()
                }
                activeRecordingLevel = saved.levelID
                recordedInputs.removeAll(keepingCapacity: true)
                recordedGhostSamples.removeAll(keepingCapacity: true)
                applyGhostSamples(for: saved.levelID)
                quickLoadNotice = "LOADED"
                noticeClearCounter = 90
                syncAudioTrackWithSimulation()
                audioEngine.triggerSFX(.powerUpCollect)
            } else {
                quickLoadNotice = "EMPTY"
                noticeClearCounter = 90
                audioEngine.triggerSFX(.bump)
            }
        } catch {
            quickLoadNotice = "ERR"
            noticeClearCounter = 90
            audioEngine.triggerSFX(.bump)
        }
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncClassicFloatingPanel(force: true)
        refreshStageContainersAndMenus()
        needsRedraw = true
    }

    private func toggleClassicOneWayCamera() {
        classicOneWayCameraEnabled.toggle()
        simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        if activeScreen == .classic1985 { audioEngine.triggerSFX(.timerTick) }
        needsRedraw = true
    }

    private func toggleCRTScanlines() {
        crtScanlinesEnabled.toggle()
        simulation.setCRTScanlines(crtScanlinesEnabled)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        if activeScreen == .classic1985 { audioEngine.triggerSFX(.timerTick) }
        needsRedraw = true
    }

    private func toggleGhostShadow() {
        ghostShadowEnabled.toggle()
        applyGhostSamples(for: simulation.currentSnapshot.levelID)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        if activeScreen == .classic1985 { audioEngine.triggerSFX(.timerTick) }
        needsRedraw = true
    }

    private func toggleAudioMute() {
        isMuted.toggle()
        audioEngine.isMuted = isMuted
        simulation.setMuted(isMuted)
        combatWebView?.setMuted(isMuted)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        refreshStageContainersAndMenus()
        needsRedraw = true
    }

    private func jumpToStageAndResetRecording(to level: LevelID, source: String) {
        pausedByOverlay = false
        openedOverlayFromPauseMenu = false
        setActiveOverlayMode(.none)
        hurryFanfareMuteFrames = 0

        simulation.jumpToStage(level, preserveTrainer: true, skipIntro: true)
        simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)
        simulation.setStageSelectEntries(stageCatalog)
        simulation.setStageSelectSelectedLevel(level)

        stageSelectSelectedLevel = level
        if let idx = allLevelIDs.firstIndex(of: level) {
            stageSelectIndex = idx
        }

        let entry = MarioLevelRegistry.stageEntry(for: level)
        simulation.showTrainerToast("WORLD \(entry.code) \(entry.themeLabelEN)")

        activeRecordingLevel = level
        recordedInputs.removeAll(keepingCapacity: true)
        recordedGhostSamples.removeAll(keepingCapacity: true)
        applyGhostSamples(for: level)

        try? database?.recordStageJump(levelID: level, source: source)
        persistTrainerPreferences()

        refreshPauseMenuModel()
        syncAudioTrackWithSimulation()
        syncClassicFloatingPanel(force: true)
        refreshStageContainersAndMenus()
        audioEngine.triggerSFX(.powerUpCollect)
        needsRedraw = true
    }

    private func refreshPauseMenuModel() {
        guard activeOverlayMode == .pauseMenu else {
            simulation.pauseMenuItems = []
            return
        }
        let stageCode = allLevelIDs[max(0, min(allLevelIDs.count - 1, stageSelectIndex))].code
        let trainerCount = simulation.trainerConfig.activeCount
        let trainerBadge = trainerCount > 0 ? "ON(\(trainerCount))" : "OFF"
        simulation.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME", valueText: ""),
            PauseMenuItem(label: "CHEAT WINDOW", valueText: trainerBadge),
            PauseMenuItem(label: "STAGE SELECT (32)", valueText: "<\(stageCode)>"),
            PauseMenuItem(label: "CAMERA LOCK", valueText: classicOneWayCameraEnabled ? "1985" : "OFF"),
            PauseMenuItem(label: "CRT SCANLINES", valueText: crtScanlinesEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "GHOST SHADOW", valueText: ghostShadowEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "AUDIO", valueText: isMuted ? "MUTED" : "ON"),
            PauseMenuItem(label: "QUICK SAVE", valueText: quickSaveNotice),
            PauseMenuItem(label: "QUICK LOAD", valueText: quickLoadNotice),
            PauseMenuItem(label: "RESTART LEVEL", valueText: ""),
            PauseMenuItem(label: "TITLE SCREEN", valueText: ""),
            PauseMenuItem(label: "COLLECTION LOBBY", valueText: "")
        ]
    }

    private func syncPausedSnapshotIfNeeded() {
        let snap = simulation.currentSnapshot
        guard snap.sceneMode == .paused else { return }
        if snap.pauseMenuItems != simulation.pauseMenuItems
            || snap.pauseSelectedIndex != simulation.pauseSelectedIndex
            || snap.overlayMode != activeOverlayMode
            || snap.trainerSelectedIndex != trainerSelectedIndex
            || snap.stageSelectSelectedLevel != stageSelectSelectedLevel {
            _ = simulation.step(input: [])
        }
    }

    // MARK: - Persistence: Leaderboard & Ghost Replay Recording

    private func prepareLevelRecordingIfNeeded(snapshot: GameWorldSnapshot) {
        if snapshot.sceneMode == .titleScreen {
            hasRecordedRunScore = false
            activeRecordingLevel = nil
            return
        }

        if snapshot.sceneMode == .levelIntro && previousSceneMode != .levelIntro {
            activeRecordingLevel = snapshot.levelID
            recordedInputs.removeAll(keepingCapacity: true)
            recordedGhostSamples.removeAll(keepingCapacity: true)
            applyGhostSamples(for: snapshot.levelID)
            return
        }

        if snapshot.sceneMode == .playing && activeRecordingLevel != snapshot.levelID {
            activeRecordingLevel = snapshot.levelID
            recordedInputs.removeAll(keepingCapacity: true)
            recordedGhostSamples.removeAll(keepingCapacity: true)
            applyGhostSamples(for: snapshot.levelID)
        }
    }

    private func applyGhostSamples(for levelID: LevelID) {
        guard ghostShadowEnabled else {
            simulation.setGhostSamples([])
            return
        }
        let samples = database?.bestGhost(for: levelID.code) ?? []
        simulation.setGhostSamples(samples)
    }

    private func recordGameplayTelemetry(
        input: InputButtons,
        preSnapshot: GameWorldSnapshot,
        postSnapshot: GameWorldSnapshot,
        stepOutput: SimulationStepOutput
    ) {
        if preSnapshot.sceneMode != .titleScreen
            && preSnapshot.sceneMode != .levelIntro
            && preSnapshot.sceneMode != .gameOver
            && preSnapshot.sceneMode != .timeUp
            && recordedInputs.count < Self.maxRecordedFramesPerLevel {
            recordedInputs.append(input)
        }

        if preSnapshot.sceneMode == .playing && recordedGhostSamples.count < Self.maxRecordedFramesPerLevel {
            let nextPlayFrame = recordedGhostSamples.count + 1
            recordedGhostSamples.append(
                GhostSample(
                    frame: nextPlayFrame,
                    x: postSnapshot.mario.x,
                    y: postSnapshot.mario.y,
                    form: postSnapshot.mario.form,
                    pose: postSnapshot.mario.pose,
                    facing: postSnapshot.mario.facing,
                    subAreaID: postSnapshot.subAreaID
                )
            )
        }

        if stepOutput.levelCompleted {
            let clearedLevel = preSnapshot.levelID
            if !recordedInputs.isEmpty {
                try? database?.saveReplay(
                    levelCode: clearedLevel.code,
                    finalScore: postSnapshot.score,
                    cleared: true,
                    inputs: recordedInputs,
                    ghost: recordedGhostSamples
                )
            }
            recordedInputs.removeAll(keepingCapacity: true)
            recordedGhostSamples.removeAll(keepingCapacity: true)
        }

        if postSnapshot.score > currentTopScore {
            currentTopScore = postSnapshot.score
        }

        let enteredGameOver = (postSnapshot.sceneMode == .gameOver && previousSceneMode != .gameOver)
        if (stepOutput.gameCleared || enteredGameOver) && !hasRecordedRunScore {
            hasRecordedRunScore = true
            if postSnapshot.score > 0 {
                try? database?.recordScore(
                    playerName: "MARIO",
                    score: postSnapshot.score,
                    coins: postSnapshot.coins,
                    worldReached: postSnapshot.levelID.code,
                    clearedAll: stepOutput.gameCleared
                )
                if let dbTop = database?.topScore() {
                    currentTopScore = max(currentTopScore, dbTop)
                }
            }
        }
    }

    private func renderCurrentSnapshot() {
        guard let pixelView else { return }
        let snapshot = simulation.currentSnapshot
        let buffer = renderer.render(snapshot: snapshot)
        pixelView.present(
            frameBuffer: buffer,
            crtScanlines: crtScanlinesEnabled || snapshot.crtScanlinesEnabled,
            fallbackRenderer: renderer
        )
    }

    // MARK: - Silent Headless Self-Test (`--self-test`: 1985 Engine + All Live Cheats + 6 Mario Combat SWFs)

    static func runHeadlessSelfTest() -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)

        let tempDBPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("smb_selftest_\(ProcessInfo.processInfo.globallyUniqueString).sqlite3")
        defer {
            let fm = FileManager.default
            try? fm.removeItem(atPath: tempDBPath)
            try? fm.removeItem(atPath: tempDBPath + "-wal")
            try? fm.removeItem(atPath: tempDBPath + "-shm")
        }

        let map = MarioLevelRegistry.levelMap()
        guard !map.isEmpty else { return false }

        let db = try? MarioDatabase(databasePath: tempDBPath)
        let sim = GameSimulation(levels: map, startingLevel: .w1_1, topScore: db?.topScore() ?? 0)
        let renderer = NESFrameRenderer()
        let audio = NESAudioEngine(sampleRate: 44_100, headless: true)
        let inputMgr = InputAndGamepadManager(enableGamepadMonitoring: false)
        let offscreenView = MetalPixelView(frame: NSRect(x: 0, y: 0, width: 768, height: 720))
        offscreenView.inputManager = inputMgr
        defer { inputMgr.shutdown() }

        guard sim.currentSnapshot.ghostSample == nil,
              sim.classicOneWayCamera == false else { return false }
        sim.setClassicOneWayCamera(true)
        guard sim.classicOneWayCamera == true else { return false }
        sim.setClassicOneWayCamera(false)
        guard sim.classicOneWayCamera == false else { return false }

        // 1. Title screen render + Metal upload
        let titleBuffer = renderer.render(snapshot: sim.currentSnapshot)
        guard titleBuffer.width == NESConstants.screenWidth,
              titleBuffer.height == NESConstants.screenHeight,
              titleBuffer.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        offscreenView.present(frameBuffer: titleBuffer, crtScanlines: false, fallbackRenderer: renderer)

        // 2. Gameplay + 2A03 audio synthesis + bidirectional backtracking
        sim.startNewGame(from: .w1_1, twoPlayer: false)
        for _ in 0..<(NESConstants.levelIntroFrames + 4) {
            let out = sim.step(input: [])
            audio.setTrack(out.activeTrack, hurryUp: out.hurryUp)
        }

        for frame in 0..<150 {
            var buttons: InputButtons = (frame < 120) ? [.right, .run] : [.left, .run]
            if (10..<32).contains(frame) || (65..<90).contains(frame) {
                buttons.insert(.jump)
            }
            let stepOut = sim.step(input: buttons)
            audio.setTrack(stepOut.activeTrack, hurryUp: stepOut.hurryUp)
            for sfx in stepOut.soundEffects {
                audio.triggerSFX(sfx)
            }
            let rendered = renderer.render(snapshot: sim.currentSnapshot)
            guard rendered.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
                return false
            }
            if frame == 60 || frame == 149 {
                offscreenView.present(frameBuffer: rendered, crtScanlines: frame == 149, fallbackRenderer: renderer)
            }
            let samples = audio.renderSamples(count: 735)
            if samples.count != 735 {
                return false
            }
        }

        // 3. Save/load round-trip
        let saved = sim.exportSavedState()
        try? db?.saveQuickSlot(slot: 1, state: saved)
        if let loaded = try? db?.loadQuickSlot(slot: 1) {
            sim.restoreState(loaded)
        }

        // 4. All 7 live zero-restart cheats + 3 instant summon actions + 32-stage direct warp
        guard !sim.trainerConfig.hasAnyActive else { return false }
        let preToggleX = sim.currentSnapshot.mario.x
        let preToggleLevel = sim.currentSnapshot.levelID
        guard sim.toggleInfiniteLives(),
              sim.toggleKeepBestPowerUp(),
              sim.toggleStarmanInvincible(),
              sim.toggleContinuousJump(),
              sim.toggleFreezeTimer(),
              sim.toggleHighJump(),
              sim.toggleSuperSpeed() else { return false }
        guard sim.fillCoinsToMax() == 99,
              sim.spawnStarmanItem(),
              sim.spawnFireFlowerItem() else { return false }
        guard sim.currentSnapshot.levelID == preToggleLevel,
              abs(sim.currentSnapshot.mario.x - preToggleX) < 1.0,
              sim.currentSnapshot.lives >= 99,
              sim.currentSnapshot.coins == 99,
              sim.currentSnapshot.mario.form == .fire,
              sim.currentSnapshot.mario.starTimer > 0,
              sim.trainerConfig.activeCount == 7 else { return false }

        // Verify non-freezing floating panels instantiate cleanly offscreen
        let trainerPanel = ClassicTrainerFloatingPanel(stageCatalog: MarioLevelRegistry.stageCatalogEntries)
        trainerPanel.bodyView.sync(config: sim.trainerConfig, levelID: .w1_1, coins: 99, lives: 99)
        guard !trainerPanel.canBecomeKey else { return false }

        sim.jumpToStage(.w8_4, preserveTrainer: true, skipIntro: true)
        guard sim.currentSnapshot.levelID == .w8_4,
              sim.currentSnapshot.sceneMode == .playing,
              sim.trainerConfig.activeCount == 7 else { return false }

        sim.disableAllCheats()
        guard !sim.trainerConfig.hasAnyActive,
              sim.currentSnapshot.mario.starTimer == 0 else { return false }

        // 5. Verify all 6 Mario Combat editions (12 SWF SHA-256 hashes) + headless Ruffle WASM + offline PCM bridge
        do {
            try HeadlessAuditAndSnapshots.verifyCombatSWFHeadless(allRoutes: false)
        } catch {
            fputs("Combat SWF headless check failed: \(error.localizedDescription)\n", stderr)
            return false
        }

        return true
    }
}
