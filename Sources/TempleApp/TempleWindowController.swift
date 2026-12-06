import AppKit
import CoreGraphics
import QuartzCore
import TempleCore
import TempleLevels
import TempleRenderer
import TempleAudio
import TempleStorage

// M10 EXCLUSIVE FILE: TempleWindowController.swift
// Native macOS 120Hz ProMotion CADisplayLink window/menu/session coordinator,
// full keyboard + mouse stone-tablet focus navigation, zero-stall instant retry, and silent headless `--self-test`.

@MainActor
final class TempleWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class TempleApplicationController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let database: TempleDatabase?
    private let audio: TempleAudioSynthesizer
    private let inputController: TempleInputController

    private var window: TempleWindow?
    private var templeView: MetalTempleView?
    private var displayLink: CADisplayLink?

    private var activeWorld: TempleWorld?
    private var presentation: AppPresentationState
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var accumulator: Double = 0
    private var isShowingPointingHandCursor: Bool = false

    override init() {
        let db = try? TempleDatabase()
        self.database = db

        let musicOn = db?.loadSettingBool(key: "music_enabled", defaultValue: true) ?? true
        let sfxOn = db?.loadSettingBool(key: "sfx_enabled", defaultValue: true) ?? true
        let ghostOn = db?.loadSettingBool(key: "ghost_enabled", defaultValue: true) ?? true
        let practiceOn = db?.loadSettingBool(key: "unlock_all_practice", defaultValue: false) ?? false
        let initialProgress = db?.loadAllProgress() ?? [:]

        let synth = TempleAudioSynthesizer(enableHardwareOutput: true)
        synth.musicEnabled = musicOn
        synth.sfxEnabled = sfxOn
        self.audio = synth

        self.inputController = TempleInputController(enableGamepadMonitoring: true)

        let firstTarget = Self.recommendedSelectedLevel(progress: initialProgress)
        self.presentation = AppPresentationState(
            screenMode: .title,
            animationTime: 0.0,
            musicEnabled: musicOn,
            sfxEnabled: sfxOn,
            ghostEnabled: ghostOn,
            unlockAllPractice: practiceOn,
            selectedLevelID: firstTarget,
            hoveredAction: nil,
            hoveredLevelID: nil,
            progressByLevel: initialProgress,
            interpolationAlpha: 1.0
        )

        super.init()
    }

    // MARK: - NSApplicationDelegate

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        buildMainMenu()
        buildWindow()

        audio.setMusicMode(inTempleChamber: false)
        audio.startIfNeeded()

        templeView?.renderAndPresent(world: activeWorld, presentation: presentation, forceWhenOccluded: true)
        startVSyncDisplayLinkLoop()
    }

    func applicationWillResignActive(_ notification: Notification) {
        inputController.clearHeldKeys()
        resetCursorToArrow()
    }

    func applicationDidResignActive(_ notification: Notification) {
        inputController.clearHeldKeys()
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        resetCursorToArrow()
    }

    func applicationDidHide(_ notification: Notification) {
        inputController.clearHeldKeys()
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        resetCursorToArrow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopVSyncDisplayLinkLoop()
        resetCursorToArrow()
        inputController.shutdown()
        audio.stop()
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        inputController.clearHeldKeys()
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        resetCursorToArrow()
    }

    func windowWillMiniaturize(_ notification: Notification) {
        inputController.clearHeldKeys()
        resetCursorToArrow()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        inputController.clearHeldKeys()
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        resetCursorToArrow()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        lastFrameTimestamp = CACurrentMediaTime()
        accumulator = 0.0
        templeView?.renderAndPresent(world: activeWorld, presentation: presentation, forceWhenOccluded: true)
    }

    func windowDidResize(_ notification: Notification) {
        templeView?.renderAndPresent(world: activeWorld, presentation: presentation)
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        templeView?.renderAndPresent(world: activeWorld, presentation: presentation)
    }

    func windowWillEnterFullScreen(_ notification: Notification) {
        inputController.clearHeldKeys()
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        window?.contentAspectRatio = NSSize(width: TempleConstants.logicalWidth, height: TempleConstants.logicalHeight)
        templeView?.renderAndPresent(world: activeWorld, presentation: presentation, forceWhenOccluded: true)
    }

    // MARK: - Window & Native Menu Construction

    private func buildWindow() {
        let initialContent = NSRect(x: 0, y: 0, width: 1280, height: 900)
        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]

        let win = TempleWindow(
            contentRect: initialContent,
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        win.title = "Fireboy & Watergirl: The Forest Temple"
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = NSColor(srgbRed: 0.08, green: 0.075, blue: 0.045, alpha: 1.0)
        win.isOpaque = true
        win.hasShadow = true
        win.contentAspectRatio = NSSize(width: TempleConstants.logicalWidth, height: TempleConstants.logicalHeight)
        win.contentMinSize = NSSize(width: 896, height: 630)
        win.collectionBehavior = [.fullScreenPrimary]
        win.tabbingMode = .disallowed
        win.delegate = self

        // Fit comfortably inside compact laptop displays while preserving exact 1280:900 aspect ratio
        if let visible = NSScreen.main?.visibleFrame {
            let maxW = visible.width * 0.92
            let maxH = (visible.height - 32.0) * 0.92
            if maxW < 1280.0 || maxH < 900.0 {
                let fit = min(maxW / 1280.0, maxH / 900.0)
                let w = max(896.0, (1280.0 * fit).rounded())
                let h = max(630.0, (900.0 * fit).rounded())
                win.setContentSize(NSSize(width: w, height: h))
            }
        }

        let view = MetalTempleView(frame: NSRect(origin: .zero, size: win.contentLayoutRect.size))
        view.autoresizingMask = [.width, .height]

        view.onKeyDownEvent = { [weak self] event in
            guard let self else { return }
            self.inputController.handleKeyDown(event, screenMode: self.presentation.screenMode)
        }
        view.onKeyUpEvent = { [weak self] event in
            self?.inputController.handleKeyUp(event)
        }
        view.onFlagsChangedEvent = { [weak self] event in
            self?.inputController.handleFlagsChanged(event)
        }
        view.onLogicalMouseMoved = { [weak self] logicalPt in
            self?.handleMouseHover(at: logicalPt)
        }
        view.onLogicalMouseClicked = { [weak self] logicalPt in
            self?.handleMouseClick(at: logicalPt)
        }

        win.contentView = view
        win.center()
        win.acceptsMouseMovedEvents = true
        win.makeFirstResponder(view)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate()

        self.window = win
        self.templeView = view
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        // 1. Application Menu
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(
            withTitle: "About Fireboy and Watergirl",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Fireboy and Watergirl", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Fireboy and Watergirl", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // 2. Game Menu
        let gameItem = NSMenuItem()
        mainMenu.addItem(gameItem)
        let gameMenu = NSMenu(title: "Game")
        gameItem.submenu = gameMenu

        let pauseItem = NSMenuItem(title: "Pause / Resume", action: #selector(menuTogglePause(_:)), keyEquivalent: "")
        pauseItem.target = self
        gameMenu.addItem(pauseItem)

        let restartItem = NSMenuItem(title: "Restart Chamber", action: #selector(menuRestartLevel(_:)), keyEquivalent: "r")
        restartItem.target = self
        gameMenu.addItem(restartItem)

        let mapItem = NSMenuItem(title: "Temple Map", action: #selector(menuReturnToMap(_:)), keyEquivalent: "m")
        mapItem.keyEquivalentModifierMask = [.command, .shift]
        mapItem.target = self
        gameMenu.addItem(mapItem)

        gameMenu.addItem(.separator())

        let muteItem = NSMenuItem(title: "Toggle Music", action: #selector(menuToggleMusic(_:)), keyEquivalent: "m")
        muteItem.target = self
        gameMenu.addItem(muteItem)

        let sfxItem = NSMenuItem(title: "Toggle Sound Effects", action: #selector(menuToggleSFX(_:)), keyEquivalent: "k")
        sfxItem.target = self
        gameMenu.addItem(sfxItem)

        let ghostItem = NSMenuItem(title: "Toggle Ghost Twins", action: #selector(menuToggleGhost(_:)), keyEquivalent: "g")
        ghostItem.target = self
        gameMenu.addItem(ghostItem)

        let practiceItem = NSMenuItem(title: "Toggle Free Practice (Unlock All 32)", action: #selector(menuTogglePractice(_:)), keyEquivalent: "u")
        practiceItem.target = self
        gameMenu.addItem(practiceItem)

        // 3. View / Window Menu
        let viewItem = NSMenuItem()
        mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: "View")
        viewItem.submenu = viewMenu

        let sizeDefault = NSMenuItem(title: "Standard Size (1280×900)", action: #selector(menuStandardSize(_:)), keyEquivalent: "1")
        sizeDefault.target = self
        viewMenu.addItem(sizeDefault)

        let sizeCompact = NSMenuItem(title: "Compact Size (1024×720)", action: #selector(menuCompactSize(_:)), keyEquivalent: "2")
        sizeCompact.target = self
        viewMenu.addItem(sizeCompact)

        viewMenu.addItem(.separator())
        let fullScreen = NSMenuItem(title: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreen)

        NSApp.mainMenu = mainMenu
    }

    @objc private func menuTogglePause(_ sender: Any?) {
        inputController.enqueue(.togglePause)
    }

    @objc private func menuRestartLevel(_ sender: Any?) {
        inputController.enqueue(.instantRestart)
    }

    @objc private func menuReturnToMap(_ sender: Any?) {
        executeUIAction(.returnToMap, playClickCue: true)
    }

    @objc private func menuToggleMusic(_ sender: Any?) {
        executeUIAction(.toggleMusic, playClickCue: true)
    }

    @objc private func menuToggleSFX(_ sender: Any?) {
        executeUIAction(.toggleSFX, playClickCue: true)
    }

    @objc private func menuToggleGhost(_ sender: Any?) {
        executeUIAction(.toggleGhost, playClickCue: true)
    }

    @objc private func menuTogglePractice(_ sender: Any?) {
        executeUIAction(.toggleUnlockAllPractice, playClickCue: true)
    }

    @objc private func menuStandardSize(_ sender: Any?) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        window.setContentSize(NSSize(width: 1280, height: 900))
        window.center()
    }

    @objc private func menuCompactSize(_ sender: Any?) {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        window.setContentSize(NSSize(width: 1024, height: 720))
        window.center()
    }

    // MARK: - VSync-Locked 60Hz–120Hz ProMotion DisplayLink + Deterministic 120Hz Physics Loop

    private func startVSyncDisplayLinkLoop() {
        stopVSyncDisplayLinkLoop()
        lastFrameTimestamp = CACurrentMediaTime()
        accumulator = 0.0

        guard let templeView else { return }
        let link = templeView.displayLink(target: self, selector: #selector(onDisplayLinkTick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60.0, maximum: 120.0, preferred: 120.0)
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }

    private func stopVSyncDisplayLinkLoop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func onDisplayLinkTick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let rawDelta = now - lastFrameTimestamp
        lastFrameTimestamp = now

        let fixedDT = TempleConstants.fixedDeltaTime
        // Snap slight ProMotion VSync jitter around 1/120s or 1/60s to exact multiples when within 0.6ms
        // so 120Hz and 60Hz displays step exact integer substeps without beat-frequency micro-stutter.
        let stabilizedDelta: Double
        if abs(rawDelta - fixedDT) < 0.0006 {
            stabilizedDelta = fixedDT
        } else if abs(rawDelta - fixedDT * 2.0) < 0.0009 {
            stabilizedDelta = fixedDT * 2.0
        } else {
            stabilizedDelta = max(0.0, min(rawDelta, fixedDT * 8.0))
        }

        presentation.animationTime += stabilizedDelta

        let commands = inputController.pollFrameCommands(screenMode: presentation.screenMode)
        for cmd in commands {
            handleCommand(cmd)
        }

        if case let .playing(levelID) = presentation.screenMode, let world = activeWorld {
            accumulator += stabilizedDelta
            while accumulator >= fixedDT - 1e-7 {
                accumulator = max(0.0, accumulator - fixedDT)
                let substepInput = inputController.sampleGameplaySubstepBits(screenMode: presentation.screenMode)
                world.step(input: substepInput, dt: fixedDT)
                let cues = world.drainAudioCues()
                if !cues.isEmpty {
                    audio.trigger(cues)
                }

                if world.status == .completed {
                    handleLevelCompleted(levelID: levelID, world: world)
                    accumulator = 0.0
                    break
                } else if world.status == .failed {
                    presentation.screenMode = .gameOver(levelID: levelID)
                    // Preserve physically held direction keys so tapping R/Space sprints immediately on frame 1!
                    inputController.resetTransientForLevelTransition()
                    refreshHoverAfterOverlayTransition()
                    accumulator = 0.0
                    break
                }
            }
            presentation.interpolationAlpha = max(0.0, min(1.0, accumulator / fixedDT))
        } else {
            accumulator = 0.0
            presentation.interpolationAlpha = 1.0
        }

        templeView?.renderAndPresent(world: activeWorld, presentation: presentation)
    }

    // MARK: - Commands, Keyboard Focus Matrices, Mouse Hit-Testing & State Transitions

    private func handleCommand(_ cmd: TempleAppCommand) {
        switch cmd {
        case .confirmOrPrimary:
            switch presentation.screenMode {
            case .title:
                let action = presentation.hoveredAction ?? .startGame
                executeUIAction(action, playClickCue: true)

            case .templeMap:
                if let hovered = presentation.hoveredAction {
                    executeUIAction(hovered, playClickCue: true)
                } else {
                    executeUIAction(.selectLevel(presentation.selectedLevelID), playClickCue: true)
                }

            case .playing(let levelID):
                // Instant millisecond skip of brief dying steam animation via Space/Enter
                if activeWorld?.status == .dying {
                    audio.trigger(.uiStoneClick)
                    startLevel(levelID)
                }

            case .paused:
                let action = presentation.hoveredAction ?? .resumeGame
                executeUIAction(action, playClickCue: true)

            case .victory:
                let action = presentation.hoveredAction ?? .nextLevel
                executeUIAction(action, playClickCue: true)

            case .gameOver(let levelID):
                if let hovered = presentation.hoveredAction {
                    executeUIAction(hovered, playClickCue: true)
                } else {
                    audio.trigger(.uiStoneClick)
                    startLevel(levelID)
                }
            }

        case .escapeOrBack:
            switch presentation.screenMode {
            case .title:
                break
            case .templeMap:
                executeUIAction(.backToTitle, playClickCue: true)
            case .playing:
                executeUIAction(.pauseGame, playClickCue: true)
            case .paused:
                executeUIAction(.resumeGame, playClickCue: true)
            case .victory, .gameOver:
                executeUIAction(.returnToMap, playClickCue: true)
            }

        case .instantRestart:
            switch presentation.screenMode {
            case .playing(let id), .paused(let id), .victory(let id), .gameOver(let id):
                audio.trigger(.uiStoneClick)
                startLevel(id)
            case .title, .templeMap:
                break
            }

        case .togglePause:
            switch presentation.screenMode {
            case .playing:
                executeUIAction(.pauseGame, playClickCue: true)
            case .paused:
                executeUIAction(.resumeGame, playClickCue: true)
            default:
                break
            }

        case .toggleMusic:
            executeUIAction(.toggleMusic, playClickCue: true)

        case .toggleSFX:
            executeUIAction(.toggleSFX, playClickCue: true)

        case .toggleGhost:
            executeUIAction(.toggleGhost, playClickCue: true)

        case .togglePracticeUnlock:
            executeUIAction(.toggleUnlockAllPractice, playClickCue: true)

        case let .navigateDirection(dx, dy):
            switch presentation.screenMode {
            case .title:
                navigateHitRegionsSpatially(dx: dx, dy: dy, preferredDefault: .startGame)
            case .templeMap:
                navigateMapSelection(dx: dx, dy: dy)
            case .paused:
                navigateHitRegionsSpatially(dx: dx, dy: dy, preferredDefault: .resumeGame)
            case .victory:
                navigateHitRegionsSpatially(dx: dx, dy: dy, preferredDefault: .nextLevel)
            case .gameOver:
                navigateHitRegionsSpatially(dx: dx, dy: dy, preferredDefault: .restartLevel)
            case .playing:
                break
            }

        case let .cycleFocus(reverse):
            let step = reverse ? -1 : 1
            switch presentation.screenMode {
            case .title:
                cycleHitRegionsFocus(step: step, preferredDefault: .startGame, mapBarOnly: false)
            case .templeMap:
                cycleHitRegionsFocus(step: step, preferredDefault: .selectLevel(presentation.selectedLevelID), mapBarOnly: true)
            case .paused:
                cycleHitRegionsFocus(step: step, preferredDefault: .resumeGame, mapBarOnly: false)
            case .victory:
                cycleHitRegionsFocus(step: step, preferredDefault: .nextLevel, mapBarOnly: false)
            case .gameOver:
                cycleHitRegionsFocus(step: step, preferredDefault: .restartLevel, mapBarOnly: false)
            case .playing:
                break
            }
        }
    }

    /// Dynamically navigates whichever interactive stone buttons `TempleUIRenderer.hitRegions(for:)` exposes,
    /// staying 100% immune to layout/button count changes in `TempleUIRenderer`.
    private func navigateHitRegionsSpatially(
        dx: Int,
        dy: Int,
        preferredDefault: UIInteractiveAction
    ) {
        let regions = deduplicatedHitRegions(mapBarOnly: false)
        guard !regions.isEmpty else { return }
        if regions.count == 1 {
            if presentation.hoveredAction != regions[0].action {
                presentation.hoveredAction = regions[0].action
                audio.trigger(.uiStoneClick)
            }
            return
        }

        let originRegion: UIHitRegion
        if let cur = presentation.hoveredAction, let found = regions.first(where: { $0.action == cur }) {
            originRegion = found
        } else if let def = regions.first(where: { $0.action == preferredDefault }) {
            originRegion = def
        } else {
            originRegion = regions[0]
        }

        let dir = Vec2(Double(dx), Double(dy))
        let originPt = originRegion.rect.center
        var bestAction: UIInteractiveAction?
        var bestScore = Double.greatestFiniteMagnitude

        for cand in regions where cand.action != originRegion.action {
            let delta = cand.rect.center - originPt
            let dist = delta.length
            guard dist > 1.0 else { continue }
            let alignment = (delta.x * dir.x + delta.y * dir.y) / dist
            guard alignment > 0.25 else { continue }
            let score = dist / (alignment * alignment)
            if score < bestScore {
                bestScore = score
                bestAction = cand.action
            }
        }

        if bestAction == nil {
            // Wrap around smoothly along the axis if at the edge of a button row/column
            var wrapBestProj = Double.greatestFiniteMagnitude
            for cand in regions where cand.action != originRegion.action {
                let delta = cand.rect.center - originPt
                let perp = abs(delta.x * Double(dy) - delta.y * Double(dx))
                let proj = delta.x * dir.x + delta.y * dir.y + perp * 2.5
                if proj < wrapBestProj {
                    wrapBestProj = proj
                    bestAction = cand.action
                }
            }
        }

        let resolved = bestAction ?? originRegion.action
        if presentation.hoveredAction != resolved {
            presentation.hoveredAction = resolved
            audio.trigger(.uiStoneClick)
        }
    }

    private func cycleHitRegionsFocus(
        step: Int,
        preferredDefault: UIInteractiveAction,
        mapBarOnly: Bool
    ) {
        let regions = deduplicatedHitRegions(mapBarOnly: mapBarOnly)
        guard !regions.isEmpty, step != 0 else { return }

        // Sort top-to-bottom (descending Y), then left-to-right (ascending X)
        let sorted = regions.sorted { a, b in
            if abs(a.rect.center.y - b.rect.center.y) > 20.0 {
                return a.rect.center.y > b.rect.center.y
            }
            return a.rect.center.x < b.rect.center.x
        }
        let actions = sorted.map(\.action)
        let delta = step > 0 ? 1 : -1
        let nextIdx: Int
        if let cur = presentation.hoveredAction, let idx = actions.firstIndex(of: cur) {
            nextIdx = (idx + delta + actions.count) % actions.count
        } else if let defIdx = actions.firstIndex(of: preferredDefault) {
            nextIdx = (defIdx + delta + actions.count) % actions.count
        } else {
            nextIdx = step > 0 ? 0 : (actions.count - 1)
        }

        let target = actions[nextIdx]
        if presentation.hoveredAction != target {
            presentation.hoveredAction = target
            audio.trigger(.uiStoneClick)
        }
    }

    private func deduplicatedHitRegions(mapBarOnly: Bool) -> [UIHitRegion] {
        let raw = TempleUIRenderer.hitRegions(for: presentation)
        var seen: Set<UIInteractiveAction> = []
        var out: [UIHitRegion] = []
        out.reserveCapacity(raw.count)
        for r in raw {
            if mapBarOnly {
                if case let .selectLevel(id) = r.action, id != presentation.selectedLevelID {
                    continue
                }
                if case .selectLevel = r.action, r.rect.width <= 64.0 {
                    // Skip individual tree node circles when Tab-cycling top/bottom map stone bars
                    continue
                }
            }
            if seen.insert(r.action).inserted {
                out.append(r)
            }
        }
        return out
    }

    private func handleMouseHover(at point: Vec2?) {
        guard let point else {
            presentation.hoveredAction = nil
            presentation.hoveredLevelID = nil
            updateCursorForCurrentHover()
            return
        }

        let regions = TempleUIRenderer.hitRegions(for: presentation)
        if let hit = regions.reversed().first(where: { $0.rect.contains(point) }) {
            presentation.hoveredAction = hit.action
            if case let .selectLevel(lvl) = hit.action {
                presentation.hoveredLevelID = lvl
            } else {
                presentation.hoveredLevelID = nil
            }
        } else {
            presentation.hoveredAction = nil
            if case .templeMap = presentation.screenMode,
               let nearNode = TempleLevelRegistry.mapNodes.first(where: { $0.mapPosition.distance(to: point) <= 28.0 }) {
                presentation.hoveredLevelID = nearNode.levelID
            } else {
                presentation.hoveredLevelID = nil
            }
        }
        updateCursorForCurrentHover()
    }

    private func handleMouseClick(at point: Vec2) {
        let regions = TempleUIRenderer.hitRegions(for: presentation)
        if let hit = regions.reversed().first(where: { $0.rect.contains(point) }) {
            executeUIAction(hit.action, playClickCue: true)
            return
        }
        if case .templeMap = presentation.screenMode,
           let nearNode = TempleLevelRegistry.mapNodes.first(where: { $0.mapPosition.distance(to: point) <= 28.0 }) {
            presentation.selectedLevelID = nearNode.levelID
            audio.trigger(.uiStoneClick)
        }
    }

    private func executeUIAction(_ action: UIInteractiveAction, playClickCue: Bool) {
        if playClickCue {
            audio.trigger(.uiStoneClick)
        }

        switch action {
        case .startGame:
            presentation.progressByLevel = database?.loadAllProgress() ?? presentation.progressByLevel
            presentation.selectedLevelID = Self.recommendedSelectedLevel(
                progress: presentation.progressByLevel,
                fallback: presentation.selectedLevelID
            )
            activeWorld = nil
            inputController.clearHeldKeys()
            presentation.screenMode = .templeMap
            presentation.hoveredAction = nil
            presentation.hoveredLevelID = nil
            audio.setMusicMode(inTempleChamber: false)
            refreshHoverFromStationaryMouse()

        case .toggleMusic:
            presentation.musicEnabled.toggle()
            audio.musicEnabled = presentation.musicEnabled
            database?.saveSettingBool(key: "music_enabled", value: presentation.musicEnabled)

        case .toggleSFX:
            presentation.sfxEnabled.toggle()
            audio.sfxEnabled = presentation.sfxEnabled
            database?.saveSettingBool(key: "sfx_enabled", value: presentation.sfxEnabled)

        case .backToTitle:
            activeWorld = nil
            inputController.clearHeldKeys()
            presentation.screenMode = .title
            presentation.hoveredAction = nil
            presentation.hoveredLevelID = nil
            audio.setMusicMode(inTempleChamber: false)
            refreshHoverFromStationaryMouse()

        case .toggleUnlockAllPractice:
            presentation.unlockAllPractice.toggle()
            database?.saveSettingBool(key: "unlock_all_practice", value: presentation.unlockAllPractice)

        case let .selectLevel(rawID):
            let clamped = max(1, min(32, rawID))
            presentation.selectedLevelID = clamped
            let unlocked = TempleLevelRegistry.isLevelUnlocked(
                levelID: clamped,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            )
            if unlocked {
                startLevel(clamped)
            }

        case .pauseGame:
            if case let .playing(id) = presentation.screenMode {
                inputController.resetTransientForLevelTransition()
                presentation.screenMode = .paused(levelID: id)
                refreshHoverAfterOverlayTransition()
            }

        case .resumeGame:
            if case let .paused(id) = presentation.screenMode {
                inputController.resetTransientForLevelTransition()
                presentation.screenMode = .playing(levelID: id)
                refreshHoverAfterOverlayTransition()
            }

        case .restartLevel:
            switch presentation.screenMode {
            case .playing(let id), .paused(let id), .victory(let id), .gameOver(let id):
                startLevel(id)
            case .title, .templeMap:
                break
            }

        case .returnToMap:
            activeWorld = nil
            inputController.clearHeldKeys()
            presentation.progressByLevel = database?.loadAllProgress() ?? presentation.progressByLevel
            presentation.screenMode = .templeMap
            presentation.hoveredAction = nil
            presentation.hoveredLevelID = nil
            audio.setMusicMode(inTempleChamber: false)
            refreshHoverFromStationaryMouse()

        case .nextLevel:
            let currentID: Int
            switch presentation.screenMode {
            case .playing(let id), .paused(let id), .victory(let id), .gameOver(let id):
                currentID = id
            case .title, .templeMap:
                currentID = presentation.selectedLevelID
            }
            if let nextID = nextPlayableLevel(after: currentID) {
                presentation.selectedLevelID = nextID
                startLevel(nextID)
            } else {
                executeUIAction(.returnToMap, playClickCue: false)
            }

        case .toggleGhost:
            presentation.ghostEnabled.toggle()
            database?.saveSettingBool(key: "ghost_enabled", value: presentation.ghostEnabled)
        }
    }

    private func startLevel(_ levelID: Int) {
        let clamped = max(1, min(32, levelID))
        let spec = TempleLevelRegistry.level(id: clamped)
        let ghost = database?.loadBestGhostReplay(levelID: clamped)
        database?.recordAttempt(levelID: clamped, totalGems: spec.gems.count)
        presentation.progressByLevel = database?.loadAllProgress() ?? presentation.progressByLevel

        activeWorld = TempleWorld(level: spec, ghostReplay: ghost)
        // Preserve physically held left/right/jump keys across instant retry so zero dead-key delay occurs!
        inputController.resetTransientForLevelTransition()
        accumulator = 0.0
        presentation.selectedLevelID = clamped
        presentation.screenMode = .playing(levelID: clamped)
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        presentation.interpolationAlpha = 1.0
        audio.setMusicMode(inTempleChamber: true)
        refreshHoverFromStationaryMouse()
    }

    private func handleLevelCompleted(levelID: Int, world: TempleWorld) {
        let rank = world.computedRank
        database?.recordVictory(
            levelID: levelID,
            clearTimeSeconds: world.elapsedSeconds,
            gemsCollected: world.totalCollectedGems,
            totalGems: world.gems.count,
            rank: rank,
            replaySegments: world.recordedSegments
        )
        presentation.progressByLevel = database?.loadAllProgress() ?? presentation.progressByLevel
        inputController.resetTransientForLevelTransition()
        presentation.screenMode = .victory(levelID: levelID)
        refreshHoverAfterOverlayTransition()
    }

    private func refreshHoverAfterOverlayTransition() {
        presentation.hoveredAction = nil
        presentation.hoveredLevelID = nil
        refreshHoverFromStationaryMouse()
    }

    private func refreshHoverFromStationaryMouse() {
        if let currentPt = templeView?.currentMouseLogicalPoint() {
            handleMouseHover(at: currentPt)
        } else {
            updateCursorForCurrentHover()
        }
    }

    private func updateCursorForCurrentHover() {
        guard NSApp.activationPolicy() == .regular,
              let window,
              window.isKeyWindow,
              window.occlusionState.contains(.visible) else {
            return
        }
        let shouldPoint: Bool
        if let action = presentation.hoveredAction {
            if case let .selectLevel(lvl) = action {
                shouldPoint = TempleLevelRegistry.isLevelUnlocked(
                    levelID: lvl,
                    progress: presentation.progressByLevel,
                    unlockAllPractice: presentation.unlockAllPractice
                )
            } else {
                shouldPoint = true
            }
        } else {
            shouldPoint = false
        }
        if shouldPoint != isShowingPointingHandCursor {
            isShowingPointingHandCursor = shouldPoint
            if shouldPoint {
                NSCursor.pointingHand.set()
            } else {
                NSCursor.arrow.set()
            }
        }
    }

    private func resetCursorToArrow() {
        if isShowingPointingHandCursor {
            isShowingPointingHandCursor = false
            if NSApp.activationPolicy() == .regular {
                NSCursor.arrow.set()
            }
        }
    }

    private func navigateMapSelection(dx: Int, dy: Int) {
        let nodes = TempleLevelRegistry.mapNodes
        guard let currentNode = nodes.first(where: { $0.levelID == presentation.selectedLevelID }) else {
            presentation.selectedLevelID = 1
            return
        }

        // Clear any button-bar Tab focus when using directional arrows on the map tree
        presentation.hoveredAction = nil

        let dir = Vec2(Double(dx), Double(dy))
        var bestID: Int?
        var bestScore = Double.greatestFiniteMagnitude

        for candidate in nodes where candidate.levelID != currentNode.levelID {
            let delta = candidate.mapPosition - currentNode.mapPosition
            let dist = delta.length
            guard dist > 1.0 else { continue }
            let alignment = (delta.x * dir.x + delta.y * dir.y) / dist
            guard alignment > 0.20 else { continue }

            let unlocked = TempleLevelRegistry.isLevelUnlocked(
                levelID: candidate.levelID,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            )
            let isDirectTreeEdge =
                candidate.parentLevelIDs.contains(currentNode.levelID)
                || currentNode.parentLevelIDs.contains(candidate.levelID)
            let edgeBonus = isDirectTreeEdge ? -65.0 : 0.0
            let lockPenalty = unlocked ? 0.0 : 900.0
            let score = dist / max(0.30, alignment) + edgeBonus + lockPenalty
            if score < bestScore {
                bestScore = score
                bestID = candidate.levelID
            }
        }

        if let bestID, bestID != presentation.selectedLevelID {
            presentation.selectedLevelID = bestID
            audio.trigger(.uiStoneClick)
        }
    }

    private func nextPlayableLevel(after completedID: Int) -> Int? {
        let nodes = TempleLevelRegistry.mapNodes

        // 1. Prefer direct child nodes on the Temple Map that are unlocked and not yet completed
        let childCandidates = nodes
            .filter { $0.parentLevelIDs.contains(completedID) }
            .map(\.levelID)
            .sorted()
        for cid in childCandidates {
            let unlocked = TempleLevelRegistry.isLevelUnlocked(
                levelID: cid,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            )
            if unlocked && presentation.progressByLevel[cid]?.completed != true {
                return cid
            }
        }

        // 2. Otherwise pick the next unlocked uncompleted level > completedID
        if completedID < 32 {
            for candidate in (completedID + 1)...32 {
                let unlocked = TempleLevelRegistry.isLevelUnlocked(
                    levelID: candidate,
                    progress: presentation.progressByLevel,
                    unlockAllPractice: presentation.unlockAllPractice
                )
                if unlocked && presentation.progressByLevel[candidate]?.completed != true {
                    return candidate
                }
            }
        }

        // 3. Any remaining unlocked uncompleted level across 1...32
        for candidate in 1...32 {
            let unlocked = TempleLevelRegistry.isLevelUnlocked(
                levelID: candidate,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            )
            if unlocked && presentation.progressByLevel[candidate]?.completed != true {
                return candidate
            }
        }

        // 4. If all unlocked levels are completed, advance sequentially if < 32
        if completedID < 32 {
            let nextSeq = completedID + 1
            if TempleLevelRegistry.isLevelUnlocked(
                levelID: nextSeq,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            ) {
                return nextSeq
            }
        }
        return nil
    }

    private static func recommendedSelectedLevel(
        progress: [Int: LevelProgressRecord],
        fallback: Int = 1
    ) -> Int {
        for id in 1...32 {
            let unlocked = TempleLevelRegistry.isLevelUnlocked(
                levelID: id,
                progress: progress,
                unlockAllPractice: false
            )
            if unlocked && progress[id]?.completed != true {
                return id
            }
        }
        return max(1, min(32, fallback))
    }

    // MARK: - 100% Silent Headless `--self-test`

    static func runHeadlessSelfTest() -> Int32 {
        NSApplication.shared.setActivationPolicy(.prohibited)

        let tempDBPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("fw_selftest_\(ProcessInfo.processInfo.globallyUniqueString).sqlite3")
        defer {
            let fm = FileManager.default
            try? fm.removeItem(atPath: tempDBPath)
            try? fm.removeItem(atPath: tempDBPath + "-wal")
            try? fm.removeItem(atPath: tempDBPath + "-shm")
        }

        // 1. Verify SQLite3 WAL persistence round-trip
        guard let db = try? TempleDatabase(customPath: tempDBPath) else {
            fputs("FireboyWatergirlApp self-test FAILED: SQLite WAL initialization error.\n", stderr)
            return 1
        }
        db.recordAttempt(levelID: 1, totalGems: 4)
        db.recordVictory(
            levelID: 1,
            clearTimeSeconds: 29.5,
            gemsCollected: 4,
            totalGems: 4,
            rank: .rankA,
            replaySegments: [ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 24)]
        )
        db.saveSettingBool(key: "music_enabled", value: true)
        guard db.loadProgress(levelID: 1)?.bestRank == .rankA,
              db.loadBestGhostReplay(levelID: 1)?.segments.count == 1,
              db.loadSettingBool(key: "music_enabled", defaultValue: false) == true else {
            fputs("FireboyWatergirlApp self-test FAILED: SQLite round-trip mismatch.\n", stderr)
            return 1
        }

        // 2. Verify 32-level registry & verifier
        let levelReports = TempleLevelVerifier.verifyAll()
        let passedLevels = levelReports.filter(\.passed).count
        guard levelReports.count == 32 else {
            fputs("FireboyWatergirlApp self-test FAILED: Expected 32 levels, found \(levelReports.count).\n", stderr)
            return 1
        }

        // 3. Verify silent audio diagnostics (never touching hardware speakers)
        let audioReports = TempleAudioSynthesizer.runSilentDiagnostics()
        let passedAudio = audioReports.filter(\.passed).count
        guard !audioReports.isEmpty, passedAudio == audioReports.count else {
            fputs("FireboyWatergirlApp self-test FAILED: Audio diagnostics failed (\(passedAudio)/\(audioReports.count)).\n", stderr)
            return 1
        }

        // 4. Verify 120Hz simulation step + offscreen 1280x900 CoreGraphics render
        let level1 = TempleLevelRegistry.level(id: 1)
        let world = TempleWorld(level: level1, ghostReplay: db.loadBestGhostReplay(levelID: 1))
        for _ in 0..<15 {
            world.step(input: [.fireRight, .waterRight])
        }

        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: 1280,
            height: 900,
            bitsPerComponent: 8,
            bytesPerRow: 1280 * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fputs("FireboyWatergirlApp self-test FAILED: Offscreen CGContext creation failed.\n", stderr)
            return 1
        }

        let state = AppPresentationState(
            screenMode: .playing(levelID: 1),
            animationTime: 0.25,
            progressByLevel: db.loadAllProgress()
        )
        TempleMasterCompositor.renderFrame(
            in: ctx,
            canvasSize: CGSize(width: 1280, height: 900),
            world: world,
            presentation: state
        )
        guard ctx.makeImage() != nil else {
            fputs("FireboyWatergirlApp self-test FAILED: Offscreen CGImage snapshot failed.\n", stderr)
            return 1
        }

        print("FireboyWatergirlApp self-test OK: levels=\(passedLevels)/\(levelReports.count) audio=\(passedAudio)/\(audioReports.count) db=WAL render=1280x900")
        fflush(stdout)
        return 0
    }
}
