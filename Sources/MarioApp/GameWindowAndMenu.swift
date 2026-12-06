import AppKit
import QuartzCore
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioStorage

@MainActor
final class GameWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class GameApplicationController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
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
    }

    private enum TrainerPanelActionIndex: Int, CaseIterable {
        case infiniteLives = 0
        case keepBestPowerUp = 1
        case starmanInvincible = 2
        case continuousJump = 3
        case freezeTimer = 4
        case disableAll = 5
    }

    private let levelMap: [LevelID: LevelDefinition]
    private let allLevelIDs: [LevelID]
    private let stageCatalog: [StageCatalogEntry]
    private let database: MarioDatabase?
    private let simulation: GameSimulation
    private let renderer: NESFrameRenderer
    private let audioEngine: NESAudioEngine
    private let inputManager: InputAndGamepadManager

    private var window: GameWindow?
    private var pixelView: MetalPixelView?
    private var frameTimer: Timer?
    private var menuBeginObserver: NSObjectProtocol?
    private var menuEndObserver: NSObjectProtocol?
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var accumulator: Double = 0
    private var needsRedraw: Bool = true

    // Settings (Authentic 1985 defaults: all cheats OFF; smooth bidirectional camera ON -> one-way lock OFF; ghost OFF; CRT OFF)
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

    // Native Menu Item references for live checkmark & enablement state sync
    private var pauseMenuItem: NSMenuItem?
    private var retroOptionsMenuItem: NSMenuItem?
    private var oneWayCameraMenuItem: NSMenuItem?
    private var crtMenuItem: NSMenuItem?
    private var ghostMenuItem: NSMenuItem?
    private var muteMenuItem: NSMenuItem?
    private var scaleMenuItems: [Int: NSMenuItem] = [:]
    private var stageMenuItems: [LevelID: [NSMenuItem]] = [:]

    // Trainer & Stage Select native menu item references
    private var trainerPanelMenuItem: NSMenuItem?
    private var trainerInfiniteLivesMenuItem: NSMenuItem?
    private var trainerKeepBestMenuItem: NSMenuItem?
    private var trainerStarmanMenuItem: NSMenuItem?
    private var trainerContinuousJumpMenuItem: NSMenuItem?
    private var trainerFreezeTimerMenuItem: NSMenuItem?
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

    private static let maxRecordedFramesPerLevel = 36_000
    private static let canvasAspectSize = NSSize(
        width: NESConstants.screenWidth,
        height: NESConstants.screenHeight
    )

    override init() {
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
        self.audioEngine = NESAudioEngine(sampleRate: 44_100, headless: false)
        self.inputManager = InputAndGamepadManager(enableGamepadMonitoring: true)
        super.init()

        recordedInputs.reserveCapacity(4096)
        recordedGhostSamples.reserveCapacity(4096)

        // Cold launch strictly defaults to authentic 1985 play (all cheats OFF),
        // while restoring only the last browsed stage cursor for convenience.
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
        buildMainMenu()
        buildGameWindow()
        installMenuTrackingObservers()

        do {
            try audioEngine.startLiveAudio()
        } catch {
            // Audio device unavailable; keep running silently without failing GUI launch
        }

        syncNativeMenuStates()
        renderCurrentSnapshot()
        startHighPrecisionLoop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationDidResignActive(_ notification: Notification) {
        inputManager.clearHeldInputs()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        lastFrameTimestamp = CACurrentMediaTime()
        if let window, let pixelView {
            window.makeFirstResponder(pixelView)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopHighPrecisionLoop()
        removeMenuTrackingObservers()
        inputManager.shutdown()
        audioEngine.stopLiveAudio()
    }

    func windowDidResignKey(_ notification: Notification) {
        inputManager.clearHeldInputs()
    }

    func windowWillMiniaturize(_ notification: Notification) {
        inputManager.clearHeldInputs()
    }

    func windowDidResize(_ notification: Notification) {
        syncNativeMenuStates()
        needsRedraw = true
        renderCurrentSnapshot()
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        if let window {
            window.contentAspectRatio = Self.canvasAspectSize
            // Snap content height cleanly to 256:240 if fullscreen transition introduced rounding drift
            let w = max(CGFloat(NESConstants.screenWidth * 2), window.contentLayoutRect.width.rounded())
            let exactH = (w * CGFloat(NESConstants.screenHeight) / CGFloat(NESConstants.screenWidth)).rounded()
            if abs(window.contentLayoutRect.height - exactH) > 1.0 {
                window.setContentSize(NSSize(width: w, height: exactH))
            }
        }
        syncNativeMenuStates()
        needsRedraw = true
        renderCurrentSnapshot()
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        needsRedraw = true
        renderCurrentSnapshot()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        syncNativeMenuStates()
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
    }

    // MARK: - Window (Strict 256:240 Aspect Ratio, Zero Titlebar Occlusion) & Native Menu Bar

    private static func recommendedDefaultScale() -> Int {
        guard let visible = NSScreen.main?.visibleFrame else { return 3 }
        if visible.width >= 1160 && visible.height >= 1060 {
            return 4
        }
        return 3
    }

    private func buildGameWindow() {
        let defaultScale = Self.recommendedDefaultScale()
        let contentRect = NSRect(
            x: 0,
            y: 0,
            width: NESConstants.screenWidth * defaultScale,
            height: NESConstants.screenHeight * defaultScale
        )

        // Never include .fullSizeContentView so native titlebar & traffic lights never overlap top HUD
        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        let win = GameWindow(
            contentRect: contentRect,
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        win.title = "Super Mario Bros."
        win.titlebarAppearsTransparent = false
        win.backgroundColor = .black
        win.isOpaque = true
        win.hasShadow = true
        win.contentMinSize = NSSize(
            width: NESConstants.screenWidth * 2,
            height: NESConstants.screenHeight * 2
        )
        win.contentAspectRatio = Self.canvasAspectSize
        win.collectionBehavior = [.fullScreenPrimary]
        win.tabbingMode = .disallowed
        win.delegate = self

        let view = MetalPixelView(frame: NSRect(origin: .zero, size: contentRect.size))
        view.autoresizingMask = [.width, .height]
        view.inputManager = inputManager
        view.sceneStateProvider = { [weak self] in
            guard let self else { return (.titleScreen, false) }
            return (self.simulation.currentSnapshot.sceneMode, self.activeOverlayMode != .none)
        }

        win.contentView = view
        win.center()
        win.makeFirstResponder(view)
        win.makeKeyAndOrderFront(nil)

        self.window = win
        self.pixelView = view
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()
        scaleMenuItems.removeAll()
        stageMenuItems.removeAll()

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

        // 2. Game Menu
        let gameMenuItem = NSMenuItem()
        mainMenu.addItem(gameMenuItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenu.delegate = self
        gameMenuItem.submenu = gameMenu

        let pItem = NSMenuItem(title: "Pause / Resume", action: #selector(menuTogglePause(_:)), keyEquivalent: "")
        pItem.target = self
        gameMenu.addItem(pItem)
        self.pauseMenuItem = pItem

        let optItem = NSMenuItem(title: "Retro Options Menu", action: #selector(menuToggleRetroOptions(_:)), keyEquivalent: "")
        optItem.target = self
        gameMenu.addItem(optItem)
        self.retroOptionsMenuItem = optItem

        gameMenu.addItem(.separator())

        // World 1..8 -> Stage 1-1..8-4 Hierarchical Submenu
        let selectStageRoot = NSMenuItem(title: "Select Stage", action: nil, keyEquivalent: "")
        selectStageRoot.submenu = buildStageWorldsSubmenu(title: "Select Stage")
        gameMenu.addItem(selectStageRoot)

        gameMenu.addItem(.separator())

        let saveItem = NSMenuItem(title: "Quick Save", action: #selector(menuQuickSave(_:)), keyEquivalent: "s")
        saveItem.target = self
        gameMenu.addItem(saveItem)

        let loadItem = NSMenuItem(title: "Quick Load", action: #selector(menuQuickLoad(_:)), keyEquivalent: "l")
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

        let restartItem = NSMenuItem(title: "Restart Stage", action: #selector(menuRestartLevel(_:)), keyEquivalent: "r")
        restartItem.target = self
        gameMenu.addItem(restartItem)

        let titleItem = NSMenuItem(title: "Return to Title Screen", action: #selector(menuReturnToTitle(_:)), keyEquivalent: "t")
        titleItem.keyEquivalentModifierMask = [.command, .shift]
        titleItem.target = self
        gameMenu.addItem(titleItem)

        // 3. Trainer (Live Cheats) Menu
        let trainerMenuItem = NSMenuItem()
        mainMenu.addItem(trainerMenuItem)
        let trainerMenu = NSMenu(title: "Trainer")
        trainerMenu.delegate = self
        trainerMenuItem.submenu = trainerMenu

        let openTrainerItem = NSMenuItem(
            title: "Open Trainer Panel… (F6)",
            action: #selector(menuToggleTrainerPanel(_:)),
            keyEquivalent: "k"
        )
        openTrainerItem.target = self
        trainerMenu.addItem(openTrainerItem)
        self.trainerPanelMenuItem = openTrainerItem

        trainerMenu.addItem(.separator())

        let infLivesItem = NSMenuItem(
            title: "Infinite Lives (99)  [F1]",
            action: #selector(menuToggleInfiniteLives(_:)),
            keyEquivalent: "1"
        )
        infLivesItem.keyEquivalentModifierMask = [.option]
        infLivesItem.target = self
        trainerMenu.addItem(infLivesItem)
        self.trainerInfiniteLivesMenuItem = infLivesItem

        let keepBestItem = NSMenuItem(
            title: "Keep Best Power-Up (Fire)  [F2]",
            action: #selector(menuToggleKeepBestPowerUp(_:)),
            keyEquivalent: "2"
        )
        keepBestItem.keyEquivalentModifierMask = [.option]
        keepBestItem.target = self
        trainerMenu.addItem(keepBestItem)
        self.trainerKeepBestMenuItem = keepBestItem

        let starmanItem = NSMenuItem(
            title: "Starman Invincible (Flash)  [F3]",
            action: #selector(menuToggleStarmanInvincible(_:)),
            keyEquivalent: "3"
        )
        starmanItem.keyEquivalentModifierMask = [.option]
        starmanItem.target = self
        trainerMenu.addItem(starmanItem)
        self.trainerStarmanMenuItem = starmanItem

        let multiJumpItem = NSMenuItem(
            title: "Continuous Jump (Multi-Jump)  [F4]",
            action: #selector(menuToggleContinuousJump(_:)),
            keyEquivalent: "4"
        )
        multiJumpItem.keyEquivalentModifierMask = [.option]
        multiJumpItem.target = self
        trainerMenu.addItem(multiJumpItem)
        self.trainerContinuousJumpMenuItem = multiJumpItem

        let freezeTimerItem = NSMenuItem(
            title: "Freeze Level Timer  [F5]",
            action: #selector(menuToggleFreezeTimer(_:)),
            keyEquivalent: "5"
        )
        freezeTimerItem.keyEquivalentModifierMask = [.option]
        freezeTimerItem.target = self
        trainerMenu.addItem(freezeTimerItem)
        self.trainerFreezeTimerMenuItem = freezeTimerItem

        trainerMenu.addItem(.separator())

        let disableAllItem = NSMenuItem(
            title: "Disable All Cheats (1985 Classic)",
            action: #selector(menuDisableAllCheats(_:)),
            keyEquivalent: "0"
        )
        disableAllItem.target = self
        trainerMenu.addItem(disableAllItem)
        self.trainerDisableAllMenuItem = disableAllItem

        // 4. Stage Select (All 32 Stages) Menu
        let stageSelectMenuItem = NSMenuItem()
        mainMenu.addItem(stageSelectMenuItem)
        let stageSelectMenu = NSMenu(title: "Stage Select")
        stageSelectMenu.delegate = self
        stageSelectMenuItem.submenu = stageSelectMenu

        let openStagePanelItem = NSMenuItem(
            title: "Open 32-Stage Selector… (F7)",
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

        // 5. View Menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "View")
        viewMenu.delegate = self
        viewMenuItem.submenu = viewMenu

        let scaleSpecs: [(factor: Int, key: String)] = [
            (2, "2"),
            (3, "3"),
            (4, "4"),
            (5, "5")
        ]
        for spec in scaleSpecs {
            let w = NESConstants.screenWidth * spec.factor
            let h = NESConstants.screenHeight * spec.factor
            let item = NSMenuItem(
                title: "Window Scale \(spec.factor)x (\(w)×\(h))",
                action: #selector(menuSelectWindowScale(_:)),
                keyEquivalent: spec.key
            )
            item.tag = spec.factor
            item.target = self
            viewMenu.addItem(item)
            scaleMenuItems[spec.factor] = item
        }

        let resetScaleItem = NSMenuItem(
            title: "Reset Default Window Size",
            action: #selector(menuResetDefaultScale(_:)),
            keyEquivalent: "0"
        )
        resetScaleItem.keyEquivalentModifierMask = [.command, .shift]
        resetScaleItem.target = self
        viewMenu.addItem(resetScaleItem)

        viewMenu.addItem(.separator())

        let crtItem = NSMenuItem(title: "CRT Scanlines", action: #selector(menuToggleCRT(_:)), keyEquivalent: "t")
        crtItem.target = self
        viewMenu.addItem(crtItem)
        self.crtMenuItem = crtItem

        let ghostItem = NSMenuItem(title: "Speedrun Ghost Shadow", action: #selector(menuToggleGhost(_:)), keyEquivalent: "g")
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
        fullScreenItem.keyEquivalentModifierMask = [.command]
        viewMenu.addItem(fullScreenItem)

        // 4. Audio Menu
        let audioMenuItem = NSMenuItem()
        mainMenu.addItem(audioMenuItem)
        let audioMenu = NSMenu(title: "Audio")
        audioMenu.delegate = self
        audioMenuItem.submenu = audioMenu

        let mItem = NSMenuItem(title: "Mute Audio", action: #selector(menuToggleMute(_:)), keyEquivalent: "m")
        mItem.target = self
        audioMenu.addItem(mItem)
        self.muteMenuItem = mItem

        // 5. Window Menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: ""
        )
        windowMenu.addItem(
            withTitle: "Zoom",
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        )
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func buildStageWorldsSubmenu(title: String) -> NSMenu {
        let worldsMenu = NSMenu(title: title)
        worldsMenu.delegate = self
        populateWorldSubmenus(into: worldsMenu)
        return worldsMenu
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
        let snap = simulation.currentSnapshot
        let canPause = (snap.sceneMode == .playing || snap.sceneMode == .vineClimbing || snap.sceneMode == .paused)

        pauseMenuItem?.title = (snap.sceneMode == .paused) ? "Resume Game" : "Pause Game"
        pauseMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.state = (snap.sceneMode == .paused && activeOverlayMode == .pauseMenu) ? .on : .off

        oneWayCameraMenuItem?.state = classicOneWayCameraEnabled ? .on : .off
        crtMenuItem?.state = crtScanlinesEnabled ? .on : .off
        ghostMenuItem?.state = ghostShadowEnabled ? .on : .off
        muteMenuItem?.state = isMuted ? .on : .off

        let trainer = snap.trainerConfig
        trainerPanelMenuItem?.state = (activeOverlayMode == .trainerPanel) ? .on : .off
        trainerInfiniteLivesMenuItem?.state = trainer.infiniteLives ? .on : .off
        trainerKeepBestMenuItem?.state = trainer.keepBestPowerUp ? .on : .off
        trainerStarmanMenuItem?.state = trainer.starmanInvincible ? .on : .off
        trainerContinuousJumpMenuItem?.state = trainer.continuousJump ? .on : .off
        trainerFreezeTimerMenuItem?.state = trainer.freezeTimer ? .on : .off
        trainerDisableAllMenuItem?.isEnabled = trainer.hasAnyActive

        stageSelectPanelMenuItem?.state = (activeOverlayMode == .stageSelectPanel) ? .on : .off
        let currentRefLevel = (snap.sceneMode == .titleScreen) ? stageSelectSelectedLevel : snap.levelID
        previousStageMenuItem?.isEnabled = (MarioLevelRegistry.previousLevel(before: currentRefLevel) != nil)
        nextStageMenuItem?.isEnabled = (MarioLevelRegistry.nextLevel(after: currentRefLevel) != nil)

        for (lid, items) in stageMenuItems {
            let isCurrent = (lid == snap.levelID && snap.sceneMode != .titleScreen)
            for item in items {
                item.state = isCurrent ? .on : .off
            }
        }

        let isFS = window?.styleMask.contains(.fullScreen) ?? false
        let contentW = window?.contentView?.bounds.width ?? 0
        let contentH = window?.contentView?.bounds.height ?? 0
        for (factor, item) in scaleMenuItems {
            let targetW = CGFloat(NESConstants.screenWidth * factor)
            let targetH = CGFloat(NESConstants.screenHeight * factor)
            let matches = !isFS && abs(contentW - targetW) <= 1.5 && abs(contentH - targetH) <= 1.5
            item.state = matches ? .on : .off
        }
    }

    @objc private func menuTogglePause(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleCleanPause)
    }

    @objc private func menuToggleRetroOptions(_ sender: Any?) {
        inputManager.enqueueCommand(.togglePauseMenu)
    }

    @objc private func menuToggleTrainerPanel(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleTrainerPanel)
    }

    @objc private func menuToggleStageSelectPanel(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleStageSelectPanel)
    }

    @objc private func menuToggleInfiniteLives(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleInfiniteLives)
    }

    @objc private func menuToggleKeepBestPowerUp(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleKeepBestPowerUp)
    }

    @objc private func menuToggleStarmanInvincible(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleStarmanInvincible)
    }

    @objc private func menuToggleContinuousJump(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleContinuousJump)
    }

    @objc private func menuToggleFreezeTimer(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleFreezeTimer)
    }

    @objc private func menuDisableAllCheats(_ sender: Any?) {
        inputManager.enqueueCommand(.disableAllCheats)
    }

    @objc private func menuPreviousStage(_ sender: Any?) {
        inputManager.enqueueCommand(.previousStage)
    }

    @objc private func menuNextStage(_ sender: Any?) {
        inputManager.enqueueCommand(.nextStage)
    }

    @objc private func menuSelectStage(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String,
              let target = LevelID(code: code) else { return }
        jumpToStageAndResetRecording(to: target, source: "menu")
    }

    @objc private func menuQuickSave(_ sender: Any?) {
        inputManager.enqueueCommand(.quickSave)
    }

    @objc private func menuQuickLoad(_ sender: Any?) {
        inputManager.enqueueCommand(.quickLoad)
    }

    @objc private func menuToggleClassicCamera(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleClassicCamera)
    }

    @objc private func menuRestartLevel(_ sender: Any?) {
        inputManager.enqueueCommand(.restartLevel)
    }

    @objc private func menuReturnToTitle(_ sender: Any?) {
        inputManager.enqueueCommand(.returnToTitle)
    }

    @objc private func menuToggleCRT(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleCRTScanlines)
    }

    @objc private func menuToggleGhost(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleGhostShadow)
    }

    @objc private func menuToggleMute(_ sender: Any?) {
        inputManager.enqueueCommand(.toggleMute)
    }

    @objc private func menuSelectWindowScale(_ sender: NSMenuItem) {
        resizeWindowIntegerScale(sender.tag)
    }

    @objc private func menuResetDefaultScale(_ sender: Any?) {
        resizeWindowIntegerScale(Self.recommendedDefaultScale())
    }

    private func resizeWindowIntegerScale(_ factor: Int) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        let clamped = max(2, min(6, factor))
        var targetSize = NSSize(
            width: NESConstants.screenWidth * clamped,
            height: NESConstants.screenHeight * clamped
        )
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            let maxW = visible.width - 16
            let maxH = visible.height - 36
            if targetSize.width > maxW || targetSize.height > maxH {
                let fitFactor = max(
                    2,
                    min(
                        Int(floor(maxW / CGFloat(NESConstants.screenWidth))),
                        Int(floor(maxH / CGFloat(NESConstants.screenHeight)))
                    )
                )
                targetSize = NSSize(
                    width: NESConstants.screenWidth * fitFactor,
                    height: NESConstants.screenHeight * fitFactor
                )
            }
        }
        window.contentAspectRatio = Self.canvasAspectSize
        window.setContentSize(targetSize)
        window.center()
        syncNativeMenuStates()
        needsRedraw = true
        renderCurrentSnapshot()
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
        let now = CACurrentMediaTime()
        let rawDelta = now - lastFrameTimestamp
        lastFrameTimestamp = now

        // Clamp delta to at most 6 NES frames (~100ms) to avoid lag spikes after window drag/sleep
        let clampedDelta = max(0.0, min(rawDelta, NESConstants.tickDuration * 6.0))
        accumulator += clampedDelta

        var steppedAtLeastOnce = false
        while accumulator >= NESConstants.tickDuration {
            accumulator -= NESConstants.tickDuration
            performSingleNESTick()
            steppedAtLeastOnce = true
        }

        if steppedAtLeastOnce || needsRedraw {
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
        }

        let postCommandScene = simulation.currentSnapshot.sceneMode
        if postCommandScene == .paused {
            syncPausedSnapshotIfNeeded()
            needsRedraw = true
            return
        }

        // When an overlay (Trainer / Stage Select) is open over title/interstitial screens,
        // keep gameplay simulation frozen so panel navigation never triggers title Start.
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
            syncNativeMenuStates()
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
        // Sync paused snapshot & drain queuedSoundEffects so .pause chime plays once immediately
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
        // togglePause() queues .pause SFX which the upcoming simulation.step() emits alongside track resume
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
            // Title screen or interstitial: open overlay cleanly without altering pause state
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
            let enabled = simulation.toggleInfiniteLives()
            finishLiveCheatToggle(enabled: enabled)

        case .toggleKeepBestPowerUp:
            let enabled = simulation.toggleKeepBestPowerUp()
            finishLiveCheatToggle(enabled: enabled)

        case .toggleStarmanInvincible:
            let enabled = simulation.toggleStarmanInvincible()
            finishLiveCheatToggle(enabled: enabled)

        case .toggleContinuousJump:
            let enabled = simulation.toggleContinuousJump()
            finishLiveCheatToggle(enabled: enabled)

        case .toggleFreezeTimer:
            let enabled = simulation.toggleFreezeTimer()
            finishLiveCheatToggle(enabled: enabled)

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
            syncNativeMenuStates()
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
            let enabled = simulation.toggleInfiniteLives()
            finishLiveCheatToggle(enabled: enabled)
        case .keepBestPowerUp:
            let enabled = simulation.toggleKeepBestPowerUp()
            finishLiveCheatToggle(enabled: enabled)
        case .starmanInvincible:
            let enabled = simulation.toggleStarmanInvincible()
            finishLiveCheatToggle(enabled: enabled)
        case .continuousJump:
            let enabled = simulation.toggleContinuousJump()
            finishLiveCheatToggle(enabled: enabled)
        case .freezeTimer:
            let enabled = simulation.toggleFreezeTimer()
            finishLiveCheatToggle(enabled: enabled)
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
        syncNativeMenuStates()
        audioEngine.triggerSFX(enabled ? .coin : .timerTick)
        needsRedraw = true
    }

    private func syncAudioTrackWithSimulation() {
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
            toggleOverlayPanel(.trainerPanel, fromPauseMenu: true)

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
            syncNativeMenuStates()
            needsRedraw = true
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
        syncNativeMenuStates()
        needsRedraw = true
    }

    private func toggleClassicOneWayCamera() {
        classicOneWayCameraEnabled.toggle()
        simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        audioEngine.triggerSFX(.timerTick)
        needsRedraw = true
    }

    private func toggleCRTScanlines() {
        crtScanlinesEnabled.toggle()
        simulation.setCRTScanlines(crtScanlinesEnabled)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        audioEngine.triggerSFX(.timerTick)
        needsRedraw = true
    }

    private func toggleGhostShadow() {
        ghostShadowEnabled.toggle()
        applyGhostSamples(for: simulation.currentSnapshot.levelID)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
        audioEngine.triggerSFX(.timerTick)
        needsRedraw = true
    }

    private func toggleAudioMute() {
        isMuted.toggle()
        audioEngine.isMuted = isMuted
        simulation.setMuted(isMuted)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        syncNativeMenuStates()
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
        syncNativeMenuStates()
        audioEngine.triggerSFX(.powerUpCollect)
        needsRedraw = true
    }

    private func refreshPauseMenuModel() {
        guard activeOverlayMode == .pauseMenu else {
            // Empty list signals pure classic 1985 unobstructed freeze pause to NESFrameRenderer
            simulation.pauseMenuItems = []
            return
        }
        let stageCode = allLevelIDs[max(0, min(allLevelIDs.count - 1, stageSelectIndex))].code
        let trainerCount = simulation.trainerConfig.activeCount
        let trainerBadge = trainerCount > 0 ? "ON(\(trainerCount))" : "OFF"
        simulation.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME", valueText: ""),
            PauseMenuItem(label: "TRAINER / CHEATS", valueText: trainerBadge),
            PauseMenuItem(label: "STAGE SELECT (32)", valueText: "<\(stageCode)>"),
            PauseMenuItem(label: "CAMERA LOCK", valueText: classicOneWayCameraEnabled ? "1985" : "OFF"),
            PauseMenuItem(label: "CRT SCANLINES", valueText: crtScanlinesEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "GHOST SHADOW", valueText: ghostShadowEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "AUDIO", valueText: isMuted ? "MUTED" : "ON"),
            PauseMenuItem(label: "QUICK SAVE", valueText: quickSaveNotice),
            PauseMenuItem(label: "QUICK LOAD", valueText: quickLoadNotice),
            PauseMenuItem(label: "RESTART LEVEL", valueText: ""),
            PauseMenuItem(label: "TITLE SCREEN", valueText: "")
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

        // GameSimulation increments levelPlayFrameCount (1-indexed) exclusively inside stepPlaying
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

    // MARK: - Silent Headless Self-Test (`--self-test`)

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

        // Verify ghost shadow is absent and bidirectional camera is active by default, plus toggle API
        guard sim.currentSnapshot.ghostSample == nil,
              sim.classicOneWayCamera == false else { return false }
        sim.setClassicOneWayCamera(true)
        guard sim.classicOneWayCamera == true else { return false }
        sim.setClassicOneWayCamera(false)
        guard sim.classicOneWayCamera == false else { return false }

        // 1. Title screen render + offscreen Metal texture upload verification
        let titleBuffer = renderer.render(snapshot: sim.currentSnapshot)
        guard titleBuffer.width == NESConstants.screenWidth,
              titleBuffer.height == NESConstants.screenHeight,
              titleBuffer.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        offscreenView.present(frameBuffer: titleBuffer, crtScanlines: false, fallbackRenderer: renderer)

        // 2. Advance into active gameplay & run 120 frames forward + 30 frames leftward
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

        // 3. Verify clean pause vs retro options pause rendering & quick save/load round-trip
        sim.pauseMenuItems = []
        sim.togglePause()
        let cleanPauseBuf = renderer.render(snapshot: sim.currentSnapshot)
        guard cleanPauseBuf.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        sim.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME"),
            PauseMenuItem(label: "CAMERA LOCK", valueText: "OFF")
        ]
        _ = sim.step(input: [])
        let menuPauseBuf = renderer.render(snapshot: sim.currentSnapshot)
        guard menuPauseBuf.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        sim.togglePause()

        let saved = sim.exportSavedState()
        try? db?.saveQuickSlot(slot: 1, state: saved)
        if let loaded = try? db?.loadQuickSlot(slot: 1) {
            sim.restoreState(loaded)
        }

        // 4. Verify Live Trainer hot-toggles (zero-restart), 32-stage jump, overlays & SQLite trainer storage
        guard !sim.trainerConfig.hasAnyActive else { return false }
        let preToggleX = sim.currentSnapshot.mario.x
        let preToggleLevel = sim.currentSnapshot.levelID
        guard sim.toggleInfiniteLives(),
              sim.toggleKeepBestPowerUp(),
              sim.toggleStarmanInvincible(),
              sim.toggleContinuousJump(),
              sim.toggleFreezeTimer() else { return false }
        guard sim.currentSnapshot.levelID == preToggleLevel,
              abs(sim.currentSnapshot.mario.x - preToggleX) < 1.0,
              sim.currentSnapshot.lives >= 99,
              sim.currentSnapshot.mario.form == .fire,
              sim.currentSnapshot.mario.starTimer > 0 else { return false }

        sim.setStageSelectEntries(MarioLevelRegistry.stageCatalogEntries)
        sim.setOverlayMode(.trainerPanel)
        let trainerBuf = renderer.render(snapshot: sim.currentSnapshot)
        guard trainerBuf.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        sim.setOverlayMode(.stageSelectPanel)
        let stageSelBuf = renderer.render(snapshot: sim.currentSnapshot)
        guard stageSelBuf.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        sim.setOverlayMode(.none)

        sim.jumpToStage(.w8_4, preserveTrainer: true, skipIntro: true)
        guard sim.currentSnapshot.levelID == .w8_4,
              sim.currentSnapshot.sceneMode == .playing,
              sim.trainerConfig.hasAnyActive else { return false }

        try? db?.recordStageJump(levelID: .w8_4, source: "self-test")
        try? db?.saveTrainerPreferences(
            TrainerPreferencesRecord(
                lastSelectedStageCode: LevelID.w8_4.code,
                lastTrainerConfig: sim.trainerConfig,
                showHUDIndicator: true
            )
        )
        guard db?.loadTrainerPreferences()?.lastSelectedLevelID == .w8_4 else { return false }

        sim.disableAllCheats()
        guard !sim.trainerConfig.hasAnyActive,
              sim.currentSnapshot.mario.starTimer == 0 else { return false }

        inputMgr.shutdown()
        return true
    }
}
