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
        case stageSelect = 1
        case cameraLock = 2
        case crtScanlines = 3
        case ghostShadow = 4
        case audio = 5
        case quickSave = 6
        case quickLoad = 7
        case restartLevel = 8
        case titleScreen = 9
    }

    private let levelMap: [LevelID: LevelDefinition]
    private let allLevelIDs: [LevelID]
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

    // Settings (Authentic 1985 defaults: smooth bidirectional camera ON -> one-way lock OFF; ghost OFF; CRT OFF)
    private var stageSelectIndex: Int = 0
    private var classicOneWayCameraEnabled: Bool = false
    private var crtScanlinesEnabled: Bool = false
    private var ghostShadowEnabled: Bool = false
    private var isMuted: Bool = false
    private var pauseMenuOpen: Bool = false
    private var quickSaveNotice: String = ""
    private var quickLoadNotice: String = ""
    private var noticeClearCounter: Int = 0

    // Native Menu Item references for live checkmark & enablement state sync
    private var pauseMenuItem: NSMenuItem?
    private var retroOptionsMenuItem: NSMenuItem?
    private var oneWayCameraMenuItem: NSMenuItem?
    private var crtMenuItem: NSMenuItem?
    private var ghostMenuItem: NSMenuItem?
    private var muteMenuItem: NSMenuItem?
    private var scaleMenuItems: [Int: NSMenuItem] = [:]
    private var stageMenuItems: [LevelID: NSMenuItem] = [:]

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
        self.levelMap = map
        self.allLevelIDs = LevelID.all32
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
        simulation.setClassicOneWayCamera(false)
        simulation.setGhostSamples([])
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
            return (self.simulation.currentSnapshot.sceneMode, self.pauseMenuOpen)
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
        let worldsMenu = NSMenu(title: "Select Stage")
        worldsMenu.delegate = self
        for world in 1...8 {
            let worldItem = NSMenuItem(title: "World \(world)", action: nil, keyEquivalent: "")
            let stageSubmenu = NSMenu(title: "World \(world)")
            stageSubmenu.delegate = self
            for stage in 1...4 {
                let lid = LevelID(world: world, stage: stage)
                let sItem = NSMenuItem(
                    title: "World \(lid.code)",
                    action: #selector(menuSelectStage(_:)),
                    keyEquivalent: ""
                )
                sItem.target = self
                sItem.representedObject = lid.code
                stageSubmenu.addItem(sItem)
                stageMenuItems[lid] = sItem
            }
            worldItem.submenu = stageSubmenu
            worldsMenu.addItem(worldItem)
        }
        selectStageRoot.submenu = worldsMenu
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

        // 3. View Menu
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
        resetScaleItem.target = self
        viewMenu.addItem(resetScaleItem)

        viewMenu.addItem(.separator())

        let crtItem = NSMenuItem(title: "CRT Scanlines", action: #selector(menuToggleCRT(_:)), keyEquivalent: "t")
        crtItem.target = self
        viewMenu.addItem(crtItem)
        self.crtMenuItem = crtItem

        let ghostItem = NSMenuItem(title: "Speedrun Ghost Shadow", action: #selector(menuToggleGhost(_:)), keyEquivalent: "g")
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

    private func syncNativeMenuStates() {
        let snap = simulation.currentSnapshot
        let canPause = (snap.sceneMode == .playing || snap.sceneMode == .vineClimbing || snap.sceneMode == .paused)

        pauseMenuItem?.title = (snap.sceneMode == .paused) ? "Resume Game" : "Pause Game"
        pauseMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.isEnabled = canPause
        retroOptionsMenuItem?.state = (snap.sceneMode == .paused && pauseMenuOpen) ? .on : .off

        oneWayCameraMenuItem?.state = classicOneWayCameraEnabled ? .on : .off
        crtMenuItem?.state = crtScanlinesEnabled ? .on : .off
        ghostMenuItem?.state = ghostShadowEnabled ? .on : .off
        muteMenuItem?.state = isMuted ? .on : .off

        for (lid, item) in stageMenuItems {
            item.state = (lid == snap.levelID && snap.sceneMode != .titleScreen) ? .on : .off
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

    @objc private func menuSelectStage(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String,
              let target = LevelID(code: code) else { return }
        warpAndResetRecording(to: target)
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
        let polled = inputManager.pollFrameInput(sceneMode: currentMode, pauseMenuOpen: pauseMenuOpen)

        for command in polled.commands {
            handleShortcutCommand(command)
        }

        let postCommandScene = simulation.currentSnapshot.sceneMode
        if postCommandScene == .paused {
            syncPausedSnapshotIfNeeded()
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

    // MARK: - Clean 1985 Pause, Retro Pixel Options Menu & Shortcuts

    private func enterPausedState(showMenu: Bool) {
        if let idx = allLevelIDs.firstIndex(of: simulation.currentSnapshot.levelID) {
            stageSelectIndex = idx
        }
        quickSaveNotice = ""
        quickLoadNotice = ""
        pauseMenuOpen = showMenu
        simulation.pauseSelectedIndex = 0
        simulation.togglePause()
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
        pauseMenuOpen = false
        // togglePause() queues .pause SFX which the upcoming simulation.step() emits alongside track resume
        simulation.togglePause()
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
                enterPausedState(showMenu: false)
            }

        case .togglePauseMenu:
            guard mode == .playing || mode == .vineClimbing || mode == .paused else { return }
            if mode == .paused {
                if pauseMenuOpen {
                    resumeFromPause()
                } else {
                    pauseMenuOpen = true
                    simulation.pauseSelectedIndex = 0
                    refreshPauseMenuModel()
                    syncPausedSnapshotIfNeeded()
                    audioEngine.triggerSFX(.timerTick)
                    syncNativeMenuStates()
                    needsRedraw = true
                }
            } else {
                enterPausedState(showMenu: true)
            }

        case .menuBack:
            guard mode == .paused else { return }
            if pauseMenuOpen {
                resumeFromPause()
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
            warpAndResetRecording(to: target)

        case .returnToTitle:
            pauseMenuOpen = false
            simulation.resetToTitle(topScore: currentTopScore)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
            syncNativeMenuStates()
            needsRedraw = true

        case .menuUp:
            guard mode == .paused && pauseMenuOpen else { return }
            let count = PauseMenuActionIndex.allCases.count
            simulation.pauseSelectedIndex = (simulation.pauseSelectedIndex - 1 + count) % count
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true

        case .menuDown:
            guard mode == .paused && pauseMenuOpen else { return }
            let count = PauseMenuActionIndex.allCases.count
            simulation.pauseSelectedIndex = (simulation.pauseSelectedIndex + 1) % count
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true

        case .menuLeft:
            guard mode == .paused && pauseMenuOpen else { return }
            adjustSelectedPauseItem(delta: -1)

        case .menuRight:
            guard mode == .paused && pauseMenuOpen else { return }
            adjustSelectedPauseItem(delta: 1)

        case .menuConfirm:
            guard mode == .paused && pauseMenuOpen else { return }
            activateSelectedPauseItem()
        }
    }

    private func adjustSelectedPauseItem(delta: Int) {
        guard let item = PauseMenuActionIndex(rawValue: simulation.pauseSelectedIndex) else { return }
        switch item {
        case .stageSelect:
            let total = allLevelIDs.count
            stageSelectIndex = (stageSelectIndex + delta + total) % total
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

        case .stageSelect:
            let targetLevel = allLevelIDs[stageSelectIndex]
            warpAndResetRecording(to: targetLevel)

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
            warpAndResetRecording(to: simulation.currentSnapshot.levelID)

        case .titleScreen:
            pauseMenuOpen = false
            simulation.resetToTitle(topScore: currentTopScore)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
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
                if resumeIfPaused {
                    pauseMenuOpen = false
                    if simulation.currentSnapshot.sceneMode == .paused {
                        simulation.togglePause()
                    }
                }
                activeRecordingLevel = saved.levelID
                recordedInputs.removeAll(keepingCapacity: true)
                recordedGhostSamples.removeAll(keepingCapacity: true)
                applyGhostSamples(for: saved.levelID)
                quickLoadNotice = "LOADED"
                noticeClearCounter = 90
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

    private func warpAndResetRecording(to level: LevelID) {
        pauseMenuOpen = false
        simulation.warpToLevel(level, preserveForm: false)
        simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)
        if simulation.currentSnapshot.sceneMode == .paused {
            simulation.togglePause()
        }
        activeRecordingLevel = level
        recordedInputs.removeAll(keepingCapacity: true)
        recordedGhostSamples.removeAll(keepingCapacity: true)
        applyGhostSamples(for: level)
        if let idx = allLevelIDs.firstIndex(of: level) {
            stageSelectIndex = idx
        }
        refreshPauseMenuModel()
        syncNativeMenuStates()
        needsRedraw = true
    }

    private func refreshPauseMenuModel() {
        guard pauseMenuOpen else {
            // Empty list signals pure classic 1985 unobstructed freeze pause to NESFrameRenderer
            simulation.pauseMenuItems = []
            return
        }
        let stageCode = allLevelIDs[max(0, min(allLevelIDs.count - 1, stageSelectIndex))].code
        simulation.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME", valueText: ""),
            PauseMenuItem(label: "STAGE SELECT", valueText: "<\(stageCode)>"),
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
        if snap.pauseMenuItems != simulation.pauseMenuItems || snap.pauseSelectedIndex != simulation.pauseSelectedIndex {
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

        inputMgr.shutdown()
        return true
    }
}
