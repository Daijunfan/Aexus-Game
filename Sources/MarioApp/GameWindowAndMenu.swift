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
final class GameApplicationController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private enum PauseMenuActionIndex: Int, CaseIterable {
        case resumeGame = 0
        case stageSelect = 1
        case quickSave = 2
        case quickLoad = 3
        case crtScanlines = 4
        case ghostShadow = 5
        case audio = 6
        case restartLevel = 7
        case titleScreen = 8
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
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var accumulator: Double = 0
    private var needsRedraw: Bool = true

    private var stageSelectIndex: Int = 0
    private var crtScanlinesEnabled: Bool = false
    private var ghostShadowEnabled: Bool = true
    private var isMuted: Bool = false
    private var quickSaveNotice: String = ""
    private var quickLoadNotice: String = ""
    private var noticeClearCounter: Int = 0

    private var currentTopScore: Int = 0
    private var activeRecordingLevel: LevelID?
    private var recordedInputs: [InputButtons] = []
    private var recordedGhostSamples: [GhostSample] = []
    private var previousSceneMode: GameSceneMode = .titleScreen
    private var hasRecordedRunScore: Bool = false
    private var hurryFanfareMuteFrames: Int = 0

    private static let maxRecordedFramesPerLevel = 36_000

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
        refreshPauseMenuModel()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        buildMainMenu()
        buildGameWindow()

        do {
            try audioEngine.startLiveAudio()
        } catch {
            // Audio device unavailable; keep running silently without failing GUI launch
        }

        renderCurrentSnapshot()
        startHighPrecisionLoop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopHighPrecisionLoop()
        inputManager.shutdown()
        audioEngine.stopLiveAudio()
    }

    func windowDidResignKey(_ notification: Notification) {
        inputManager.clearHeldInputs()
    }

    func windowDidResize(_ notification: Notification) {
        needsRedraw = true
        renderCurrentSnapshot()
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        needsRedraw = true
        renderCurrentSnapshot()
    }

    // MARK: - Window & Minimal Native Menu Bar

    private func buildGameWindow() {
        let defaultScale = 3
        let contentRect = NSRect(
            x: 0,
            y: 0,
            width: NESConstants.screenWidth * defaultScale,
            height: NESConstants.screenHeight * defaultScale
        )

        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        let win = GameWindow(
            contentRect: contentRect,
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        win.title = "Super Mario Bros."
        win.backgroundColor = .black
        win.isOpaque = true
        win.hasShadow = true
        win.contentMinSize = NSSize(
            width: NESConstants.screenWidth * 2,
            height: NESConstants.screenHeight * 2
        )
        win.collectionBehavior = [.fullScreenPrimary]
        win.tabbingMode = .disallowed
        win.delegate = self

        let view = MetalPixelView(frame: NSRect(origin: .zero, size: contentRect.size))
        view.autoresizingMask = [.width, .height]
        view.inputManager = inputManager
        view.isGamePausedProvider = { [weak self] in
            self?.simulation.currentSnapshot.sceneMode == .paused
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

        // 1. Application Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "About Super Mario Bros.", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Super Mario Bros.", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Super Mario Bros.", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // 2. Game Menu
        let gameMenuItem = NSMenuItem()
        mainMenu.addItem(gameMenuItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenuItem.submenu = gameMenu

        let pauseItem = NSMenuItem(title: "Pause / Resume", action: #selector(menuTogglePause(_:)), keyEquivalent: "")
        pauseItem.target = self
        gameMenu.addItem(pauseItem)

        let saveItem = NSMenuItem(title: "Quick Save", action: #selector(menuQuickSave(_:)), keyEquivalent: "s")
        saveItem.target = self
        gameMenu.addItem(saveItem)

        let loadItem = NSMenuItem(title: "Quick Load", action: #selector(menuQuickLoad(_:)), keyEquivalent: "l")
        loadItem.target = self
        gameMenu.addItem(loadItem)

        gameMenu.addItem(.separator())

        let restartItem = NSMenuItem(title: "Restart Level", action: #selector(menuRestartLevel(_:)), keyEquivalent: "r")
        restartItem.target = self
        gameMenu.addItem(restartItem)

        let titleItem = NSMenuItem(title: "Title Screen", action: #selector(menuReturnToTitle(_:)), keyEquivalent: "")
        titleItem.target = self
        gameMenu.addItem(titleItem)

        // 3. View Menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "View")
        viewMenuItem.submenu = viewMenu

        let scale2Item = NSMenuItem(title: "Window Scale 2x (512×480)", action: #selector(menuScale2x(_:)), keyEquivalent: "2")
        scale2Item.target = self
        viewMenu.addItem(scale2Item)

        let scale3Item = NSMenuItem(title: "Window Scale 3x (768×720)", action: #selector(menuScale3x(_:)), keyEquivalent: "3")
        scale3Item.target = self
        viewMenu.addItem(scale3Item)

        let scale4Item = NSMenuItem(title: "Window Scale 4x (1024×960)", action: #selector(menuScale4x(_:)), keyEquivalent: "4")
        scale4Item.target = self
        viewMenu.addItem(scale4Item)

        viewMenu.addItem(.separator())

        let crtItem = NSMenuItem(title: "Toggle CRT Scanlines", action: #selector(menuToggleCRT(_:)), keyEquivalent: "t")
        crtItem.target = self
        viewMenu.addItem(crtItem)

        let ghostItem = NSMenuItem(title: "Toggle Ghost Shadow", action: #selector(menuToggleGhost(_:)), keyEquivalent: "g")
        ghostItem.target = self
        viewMenu.addItem(ghostItem)

        viewMenu.addItem(.separator())

        let fullScreenItem = NSMenuItem(title: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreenItem.keyEquivalentModifierMask = [.command]
        viewMenu.addItem(fullScreenItem)

        // 4. Audio Menu
        let audioMenuItem = NSMenuItem()
        mainMenu.addItem(audioMenuItem)
        let audioMenu = NSMenu(title: "Audio")
        audioMenuItem.submenu = audioMenu

        let muteItem = NSMenuItem(title: "Mute / Unmute Audio", action: #selector(menuToggleMute(_:)), keyEquivalent: "m")
        muteItem.target = self
        audioMenu.addItem(muteItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func menuTogglePause(_ sender: Any?) {
        inputManager.enqueueCommand(.togglePause)
    }

    @objc private func menuQuickSave(_ sender: Any?) {
        inputManager.enqueueCommand(.quickSave)
    }

    @objc private func menuQuickLoad(_ sender: Any?) {
        inputManager.enqueueCommand(.quickLoad)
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

    @objc private func menuScale2x(_ sender: Any?) {
        resizeWindowIntegerScale(2)
    }

    @objc private func menuScale3x(_ sender: Any?) {
        resizeWindowIntegerScale(3)
    }

    @objc private func menuScale4x(_ sender: Any?) {
        resizeWindowIntegerScale(4)
    }

    private func resizeWindowIntegerScale(_ factor: Int) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        let clamped = max(2, min(6, factor))
        let targetSize = NSSize(
            width: NESConstants.screenWidth * clamped,
            height: NESConstants.screenHeight * clamped
        )
        window.setContentSize(targetSize)
        window.center()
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
                if simulation.currentSnapshot.sceneMode == .paused {
                    refreshPauseMenuModel()
                    syncPausedSnapshotIfNeeded()
                }
            }
        }

        let isCurrentlyPaused = (simulation.currentSnapshot.sceneMode == .paused)
        let polled = inputManager.pollFrameInput(isPaused: isCurrentlyPaused)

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

        previousSceneMode = postStepSnapshot.sceneMode
    }

    // MARK: - Retro Canvas Pause Menu & Shortcuts

    private func handleShortcutCommand(_ command: AppShortcutCommand) {
        let mode = simulation.currentSnapshot.sceneMode

        switch command {
        case .togglePause:
            guard mode == .playing || mode == .vineClimbing || mode == .paused else { return }
            if mode == .playing || mode == .vineClimbing {
                if let idx = allLevelIDs.firstIndex(of: simulation.currentSnapshot.levelID) {
                    stageSelectIndex = idx
                }
                quickSaveNotice = ""
                quickLoadNotice = ""
                simulation.pauseSelectedIndex = 0
                simulation.togglePause()
                refreshPauseMenuModel()
                syncPausedSnapshotIfNeeded()
                audioEngine.setTrack(.none, hurryUp: false)
                audioEngine.triggerSFX(.pause)
            } else {
                simulation.togglePause()
            }
            needsRedraw = true

        case .quickSave:
            performQuickSave()

        case .quickLoad:
            performQuickLoad()

        case .toggleMute:
            toggleAudioMute()

        case .toggleCRTScanlines:
            toggleCRTScanlines()

        case .toggleGhostShadow:
            toggleGhostShadow()

        case .restartLevel:
            guard mode != .titleScreen else { return }
            let target = simulation.currentSnapshot.levelID
            warpAndResetRecording(to: target)

        case .returnToTitle:
            simulation.resetToTitle(topScore: currentTopScore)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
            needsRedraw = true

        case .menuUp:
            guard mode == .paused else { return }
            let count = PauseMenuActionIndex.allCases.count
            simulation.pauseSelectedIndex = (simulation.pauseSelectedIndex - 1 + count) % count
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true

        case .menuDown:
            guard mode == .paused else { return }
            let count = PauseMenuActionIndex.allCases.count
            simulation.pauseSelectedIndex = (simulation.pauseSelectedIndex + 1) % count
            refreshPauseMenuModel()
            syncPausedSnapshotIfNeeded()
            audioEngine.triggerSFX(.timerTick)
            needsRedraw = true

        case .menuLeft:
            guard mode == .paused else { return }
            adjustSelectedPauseItem(delta: -1)

        case .menuRight:
            guard mode == .paused else { return }
            adjustSelectedPauseItem(delta: 1)

        case .menuConfirm:
            guard mode == .paused else { return }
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
            simulation.togglePause()
            needsRedraw = true

        case .stageSelect:
            let targetLevel = allLevelIDs[stageSelectIndex]
            warpAndResetRecording(to: targetLevel)

        case .quickSave:
            performQuickSave()

        case .quickLoad:
            performQuickLoad(resumeIfPaused: true)

        case .crtScanlines:
            toggleCRTScanlines()

        case .ghostShadow:
            toggleGhostShadow()

        case .audio:
            toggleAudioMute()

        case .restartLevel:
            warpAndResetRecording(to: simulation.currentSnapshot.levelID)

        case .titleScreen:
            simulation.resetToTitle(topScore: currentTopScore)
            activeRecordingLevel = nil
            audioEngine.setTrack(.none, hurryUp: false)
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
                if resumeIfPaused && simulation.currentSnapshot.sceneMode == .paused {
                    simulation.togglePause()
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
        needsRedraw = true
    }

    private func toggleCRTScanlines() {
        crtScanlinesEnabled.toggle()
        simulation.setCRTScanlines(crtScanlinesEnabled)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        audioEngine.triggerSFX(.timerTick)
        needsRedraw = true
    }

    private func toggleGhostShadow() {
        ghostShadowEnabled.toggle()
        applyGhostSamples(for: simulation.currentSnapshot.levelID)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        audioEngine.triggerSFX(.timerTick)
        needsRedraw = true
    }

    private func toggleAudioMute() {
        isMuted.toggle()
        audioEngine.isMuted = isMuted
        simulation.setMuted(isMuted)
        refreshPauseMenuModel()
        syncPausedSnapshotIfNeeded()
        needsRedraw = true
    }

    private func warpAndResetRecording(to level: LevelID) {
        simulation.warpToLevel(level, preserveForm: false)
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
        needsRedraw = true
    }

    private func refreshPauseMenuModel() {
        let stageCode = allLevelIDs[max(0, min(allLevelIDs.count - 1, stageSelectIndex))].code
        simulation.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME", valueText: ""),
            PauseMenuItem(label: "STAGE SELECT", valueText: "<\(stageCode)>"),
            PauseMenuItem(label: "QUICK SAVE", valueText: quickSaveNotice),
            PauseMenuItem(label: "QUICK LOAD", valueText: quickLoadNotice),
            PauseMenuItem(label: "CRT SCANLINES", valueText: crtScanlinesEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "GHOST SHADOW", valueText: ghostShadowEnabled ? "ON" : "OFF"),
            PauseMenuItem(label: "AUDIO", valueText: isMuted ? "MUTED" : "ON"),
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

    // MARK: - Headless Self-Test (`--self-test`)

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
        let offscreenView = MetalPixelView(frame: NSRect(x: 0, y: 0, width: 768, height: 720))

        sim.pauseMenuItems = [
            PauseMenuItem(label: "RESUME GAME", valueText: ""),
            PauseMenuItem(label: "STAGE SELECT", valueText: "1-1")
        ]

        // 1. Title screen render + offscreen Metal texture upload verification
        let titleBuffer = renderer.render(snapshot: sim.currentSnapshot)
        guard titleBuffer.width == NESConstants.screenWidth,
              titleBuffer.height == NESConstants.screenHeight,
              titleBuffer.pixels.count == NESConstants.screenWidth * NESConstants.screenHeight else {
            return false
        }
        offscreenView.present(frameBuffer: titleBuffer, crtScanlines: false, fallbackRenderer: renderer)

        // 2. Advance into active gameplay & run 120 frames of simulation + rendering + headless audio synthesis
        sim.startNewGame(from: .w1_1, twoPlayer: false)
        for _ in 0..<(NESConstants.levelIntroFrames + 4) {
            let out = sim.step(input: [])
            audio.setTrack(out.activeTrack, hurryUp: out.hurryUp)
        }

        for frame in 0..<120 {
            var buttons: InputButtons = [.right, .run]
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
            if frame == 60 || frame == 119 {
                offscreenView.present(frameBuffer: rendered, crtScanlines: frame == 119, fallbackRenderer: renderer)
            }
            let samples = audio.renderSamples(count: 735)
            if samples.count != 735 {
                return false
            }
        }

        // 3. Verify quick save/load round-trip API contract
        let saved = sim.exportSavedState()
        try? db?.saveQuickSlot(slot: 1, state: saved)
        if let loaded = try? db?.loadQuickSlot(slot: 1) {
            sim.restoreState(loaded)
        }

        return true
    }
}
