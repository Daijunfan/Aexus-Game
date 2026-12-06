import Foundation
import AppKit
import QuartzCore
import PvZHybridCore
import PvZHybridStorage
import PvZHybridArt
import PvZHybridAudio

@MainActor
public final class HybridGameController {
    public let database: HybridDatabase
    public private(set) var profile: PlayerProfileSnapshot
    public let engine: HybridSimulationEngine
    public let renderer = HybridBoardRenderer()

    public var route: ScreenRoute = .mainMenu {
        didSet { syncAudioForCurrentRoute() }
    }
    public var selectedModeFilter: GameModeKind = .adventure
    public var selectedSeedSlot: Int? = nil
    public var shovelSelected: Bool = false
    public var cobAimingActive: Bool = false
    public var isPaused: Bool = false
    public var chooserSelection: [HybridPlantID] = []
    public var almanacShowingZombies: Bool = false
    public var almanacSelectedPlant: HybridPlantID = .peaSunflower
    public var almanacSelectedZombie: HybridZombieID = .zomboniGargantuar

    public var onStateChanged: (() -> Void)?
    public var onRenderFrame: (() -> Void)?
    public var onRequestToggleTrainer: (() -> Void)?

    private var timer: Timer?
    private var lastTickTimestamp: CFTimeInterval = CACurrentMediaTime()
    public private(set) var uiAnimTime: Double = 0
    private var victoryRecordedForCurrentStage: Bool = false

    public init(database: HybridDatabase = HybridDatabase(), initialMode: GameModeKind? = nil, initialStageID: String? = nil) {
        self.database = database
        let loaded = database.loadProfile()
        self.profile = loaded

        let startStage: StageDefinition
        if let sid = initialStageID, let found = StageCatalog.stage(byID: sid) {
            startStage = found
        } else {
            let idx = min(max(0, loaded.highestAdventureIndex), StageCatalog.adventureStages.count - 1)
            startStage = StageCatalog.adventureStages[idx]
        }

        // Cold launch starts with cheats OFF by default unless toggled live, preserving authentic balance
        self.engine = HybridSimulationEngine(
            stage: startStage,
            unlockedPlants: loaded.unlockedPlants,
            coins: loaded.coins,
            diamonds: loaded.diamonds,
            cheats: LiveCheatState()
        )
        self.chooserSelection = engine.seedSlots.map(\.plantID)

        if let initialStageID, StageCatalog.stage(byID: initialStageID) != nil {
            self.route = .battle
        } else if let initialMode {
            switch initialMode {
            case .adventure, .challenge, .blindBox:
                self.selectedModeFilter = initialMode
                self.route = .stageSelect
            case .endless:
                if let cp = database.loadEndlessCheckpoint() {
                    engine.restoreEndlessCheckpoint(cp)
                    chooserSelection = cp.seedLoadout
                    self.route = .battle
                } else {
                    warpDirectlyToStage(StageCatalog.endlessStage)
                }
            case .almanac:
                self.route = .almanac
            case .shop:
                self.route = .shop
            }
        }
    }

    public func start120HzLoop() {
        guard timer == nil else { return }
        lastTickTimestamp = CACurrentMediaTime()
        // Scheduled in `.common` RunLoop mode so menus & floating Trainer window NEVER freeze gameplay!
        let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tickFrame()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        self.timer = t
        syncAudioForCurrentRoute()
    }

    public func stopLoop() {
        timer?.invalidate()
        timer = nil
    }

    private func tickFrame() {
        let now = CACurrentMediaTime()
        let dt = min(max(now - lastTickTimestamp, 0.0), 0.05)
        lastTickTimestamp = now
        uiAnimTime += dt

        if route == .battle && !isPaused {
            engine.step(dt: dt)
            for cue in engine.drainAudioCues() {
                HybridAudioEngine.shared.playCue(cue)
            }
            if engine.stage.mode == .endless && engine.currentEndlessFlags > profile.endlessBestFlags {
                profile.endlessBestFlags = engine.currentEndlessFlags
                persistProfile()
            }
            if engine.stage.mode == .endless && engine.isAwaitingEndlessReseed {
                selectedSeedSlot = nil
                shovelSelected = false
                cobAimingActive = false
                chooserSelection = engine.seedSlots.map(\.plantID).filter { engine.unlockedPlants.contains($0) }
                persistProfile()
                route = .seedChooser
                onStateChanged?()
            } else if engine.stage.mode == .endless && engine.outcome == .defeat {
                database.saveEndlessCheckpoint(nil)
            }
            if engine.outcome == .victory && !victoryRecordedForCurrentStage {
                victoryRecordedForCurrentStage = true
                handleStageVictoryRewards()
            }
        }
        onRenderFrame?()
    }

    private func handleStageVictoryRewards() {
        profile.completedStageIDs.insert(engine.stage.id)
        if let advIdx = StageCatalog.adventureStages.firstIndex(where: { $0.id == engine.stage.id }) {
            profile.highestAdventureIndex = max(profile.highestAdventureIndex, min(StageCatalog.adventureStages.count - 1, advIdx + 1))
        }
        if let reward = engine.stage.rewardPlant {
            profile.unlockedPlants.insert(reward)
            engine.earnedUnlockedPlants.insert(reward)
            if engine.stage.id == "chal_vip_holo" {
                profile.unlockedPlants.insert(.hologramProjector)
                engine.earnedUnlockedPlants.insert(.hologramProjector)
            }
        }
        engine.earnedCoins = min(9_999_990, engine.earnedCoins + engine.stage.rewardCoins)
        engine.earnedDiamonds = min(99_999, engine.earnedDiamonds + engine.stage.rewardDiamonds)
        profile.totalZombiesDefeated += engine.totalZombiesKilled
        persistProfile()
    }

    public func persistProfile() {
        // Strictly persist ONLY earned balances & unlocked plants — temporary infinite/unlockAll cheats NEVER pollute SQLite!
        profile.coins = engine.earnedCoins
        profile.diamonds = engine.earnedDiamonds
        profile.lastStageID = engine.stage.id
        profile.unlockedPlants = engine.earnedUnlockedPlants.union(HybridCatalog.starterUnlockedPlants)
        profile.savedCheats = engine.cheats
        database.saveProfile(profile)
        if engine.stage.mode == .endless && engine.outcome == .ongoing {
            database.saveEndlessCheckpoint(engine.exportEndlessCheckpoint())
        }
    }

    public func syncAudioForCurrentRoute() {
        switch route {
        case .mainMenu, .stageSelect, .almanac, .shop, .seedChooser:
            HybridAudioEngine.shared.playBGM(.title)
        case .battle:
            HybridAudioEngine.shared.playBGMForStage(engine.stage)
        }
    }

    // MARK: - Live Zero-Restart Cheat & Stage Warp Controls

    public func mutateCheats(_ block: (inout LiveCheatState) -> Void) {
        let prevUnlock = engine.cheats.unlockAllGoldCards
        var next = engine.cheats
        block(&next)
        engine.cheats = next
        if next.unlockAllGoldCards && !prevUnlock {
            if route == .seedChooser && chooserSelection.count < HybridSimulationEngine.maxSeedBankSlots {
                chooserSelection = engine.buildSmartDefaultLoadout(for: engine.stage)
            }
        } else if !next.unlockAllGoldCards && prevUnlock {
            // Strip unearned borrowed gold/diamond cards immediately when turning OFF unlockAllGoldCards!
            chooserSelection = chooserSelection.filter { engine.earnedUnlockedPlants.contains($0) }
            if let sel = selectedSeedSlot, engine.isSlotLockedByRevokedCheat(sel) {
                selectedSeedSlot = nil
            }
        }
        persistProfile()
        onStateChanged?()
    }

    public func warpDirectlyToStage(_ stage: StageDefinition, skipSeedChooser: Bool = true) {
        victoryRecordedForCurrentStage = false
        selectedSeedSlot = nil
        shovelSelected = false
        cobAimingActive = false
        isPaused = false
        database.logStageJump(stage.id)

        if skipSeedChooser || stage.fixedLoadout != nil {
            engine.warpToStage(stage)
            route = .battle
        } else {
            engine.warpToStage(stage)
            chooserSelection = engine.buildSmartDefaultLoadout(for: stage)
            route = .seedChooser
        }
        onStateChanged?()
    }

    public func enterEndlessMode() {
        if let cp = database.loadEndlessCheckpoint() {
            engine.restoreEndlessCheckpoint(cp)
            chooserSelection = cp.seedLoadout
            route = .battle
        } else {
            warpDirectlyToStage(StageCatalog.endlessStage, skipSeedChooser: false)
        }
        onStateChanged?()
    }

    public func advanceToAdjacentStage(delta: Int) {
        let all = StageCatalog.allStages
        guard let idx = all.firstIndex(where: { $0.id == engine.stage.id }) else { return }
        let nextIdx = (idx + delta + all.count) % all.count
        warpDirectlyToStage(all[nextIdx], skipSeedChooser: true)
    }

    // MARK: - Interactive Hit Handling

    public func handleLogicalClick(at pt: CGPoint, rightClick: Bool, zones: [InteractiveHitZone]) {
        if rightClick {
            selectedSeedSlot = nil
            shovelSelected = false
            cobAimingActive = false
            return
        }

        // First check collectibles on battle screen!
        if route == .battle {
            let scene = engine.stage.scene
            let g = renderer.gridRect(for: scene)
            let bx = Double((pt.x - g.minX) / (g.width / 9.0))
            let slopeY = renderer.roofSlopeOffsetY(for: scene, colX: bx)
            let by = Double((pt.y - slopeY - g.minY) / (g.height / CGFloat(scene.rowCount)))
            if engine.collectAt(boardX: bx, boardRow: by) {
                persistProfile()
                return
            }
        }

        // Check UI hit zones
        if let hit = zones.last(where: { $0.rect.contains(pt) }) {
            HybridAudioEngine.shared.playCue(.buttonClick)
            dispatchZoneAction(hit.id)
            return
        }

        // Board cell interaction during battle
        if route == .battle, let (row, col) = renderer.boardCell(at: pt, scene: engine.stage.scene) {
            if cobAimingActive {
                if engine.manualFireDoomCob(atRow: row, col: col) {
                    cobAimingActive = false
                }
                return
            }
            if shovelSelected {
                _ = engine.shovelPlant(row: row, col: col)
                shovelSelected = false
                return
            }
            if let slotIdx = selectedSeedSlot {
                if engine.tryPlantFromSlot(slotIdx, row: row, col: col) {
                    selectedSeedSlot = nil
                }
                return
            }
            // Clicking directly on a loaded Doom Cob Cannon enters manual nuclear target mode
            if engine.cells[row][col].mainPlant?.plantID == .doomCobCannon {
                cobAimingActive = true
            }
        }
    }

    private func dispatchZoneAction(_ id: String) {
        if id == "menu_adventure" {
            selectedModeFilter = .adventure
            route = .stageSelect
        } else if id == "menu_challenge" {
            selectedModeFilter = .challenge
            route = .stageSelect
        } else if id == "menu_blindbox" {
            selectedModeFilter = .blindBox
            route = .stageSelect
        } else if id == "menu_endless" {
            enterEndlessMode()
        } else if id == "menu_almanac" {
            route = .almanac
        } else if id == "menu_shop" {
            route = .shop
        } else if id == "menu_trainer" || id == "hud_open_trainer" {
            onRequestToggleTrainer?()
        } else if id == "nav_main_menu" {
            persistProfile()
            route = .mainMenu
        } else if id == "nav_stage_select" {
            route = .stageSelect
        } else if id.hasPrefix("mode_tab:") {
            let raw = String(id.dropFirst("mode_tab:".count))
            if let m = GameModeKind(rawValue: raw) { selectedModeFilter = m }
        } else if id.hasPrefix("pick_stage:") {
            let sid = String(id.dropFirst("pick_stage:".count))
            if let st = StageCatalog.stage(byID: sid) {
                warpDirectlyToStage(st, skipSeedChooser: st.fixedLoadout != nil)
            }
        } else if id == "chooser_autofill" {
            chooserSelection = engine.buildSmartDefaultLoadout(for: engine.stage)
        } else if id == "chooser_start" {
            let validCards = chooserSelection.filter { engine.unlockedPlants.contains($0) }
            let finalCards = validCards.isEmpty ? engine.buildSmartDefaultLoadout(for: engine.stage) : validCards
            if engine.isAwaitingEndlessReseed {
                engine.resumeEndlessAfterReseed(newLoadout: finalCards)
                persistProfile()
            } else {
                engine.warpToStage(engine.stage, customLoadout: finalCards)
            }
            route = .battle
        } else if id.hasPrefix("chooser_remove:") {
            let raw = String(id.dropFirst("chooser_remove:".count))
            chooserSelection.removeAll { $0.rawValue == raw }
        } else if id.hasPrefix("chooser_toggle:") {
            let raw = String(id.dropFirst("chooser_toggle:".count))
            guard let pid = HybridPlantID(rawValue: raw) else { return }
            if let idx = chooserSelection.firstIndex(of: pid) {
                chooserSelection.remove(at: idx)
            } else if chooserSelection.count < HybridSimulationEngine.maxSeedBankSlots {
                chooserSelection.append(pid)
            }
        } else if id.hasPrefix("seed_slot:") {
            if let idx = Int(id.dropFirst("seed_slot:".count)) {
                if engine.isSlotLockedByRevokedCheat(idx) {
                    HybridAudioEngine.shared.playCue(.buzzer)
                } else {
                    shovelSelected = false
                    cobAimingActive = false
                    selectedSeedSlot = (selectedSeedSlot == idx) ? nil : idx
                }
            }
        } else if id == "hud_shovel" {
            selectedSeedSlot = nil
            cobAimingActive = false
            shovelSelected.toggle()
        } else if id == "hud_cob_aim" {
            selectedSeedSlot = nil
            shovelSelected = false
            cobAimingActive.toggle()
        } else if id == "hud_speed_cycle" {
            mutateCheats { c in
                c.speedMultiplier = (c.speedMultiplier % 3) + 1
            }
        } else if id == "hud_endless_restart" {
            database.saveEndlessCheckpoint(nil)
            warpDirectlyToStage(StageCatalog.endlessStage, skipSeedChooser: false)
        } else if id == "outcome_retry" {
            if engine.stage.mode == .endless {
                database.saveEndlessCheckpoint(nil)
                warpDirectlyToStage(engine.stage, skipSeedChooser: false)
            } else {
                warpDirectlyToStage(engine.stage, skipSeedChooser: true)
            }
        } else if id == "outcome_next" {
            advanceToAdjacentStage(delta: 1)
        } else if id == "almanac_tab:plants" {
            almanacShowingZombies = false
        } else if id == "almanac_tab:zombies" {
            almanacShowingZombies = true
        } else if id.hasPrefix("almanac_plant:") {
            let raw = String(id.dropFirst("almanac_plant:".count))
            if let p = HybridPlantID(rawValue: raw) { almanacSelectedPlant = p }
        } else if id.hasPrefix("almanac_zombie:") {
            let raw = String(id.dropFirst("almanac_zombie:".count))
            if let z = HybridZombieID(rawValue: raw) { almanacSelectedZombie = z }
        } else if id.hasPrefix("shop_buy:") {
            let raw = String(id.dropFirst("shop_buy:".count))
            guard let pid = HybridPlantID(rawValue: raw) else { return }
            let spec = HybridCatalog.plant(pid)
            if spec.shopDiamondPrice > 0 {
                if engine.cheats.infiniteDiamonds || engine.diamonds >= spec.shopDiamondPrice {
                    if !engine.cheats.infiniteDiamonds {
                        engine.earnedDiamonds = max(0, engine.earnedDiamonds - spec.shopDiamondPrice)
                    }
                    profile.unlockedPlants.insert(pid)
                    engine.earnedUnlockedPlants.insert(pid)
                    persistProfile()
                } else {
                    HybridAudioEngine.shared.playCue(.buzzer)
                }
            } else if spec.shopCoinPrice > 0 {
                if engine.cheats.infiniteCoins || engine.coins >= spec.shopCoinPrice {
                    if !engine.cheats.infiniteCoins {
                        engine.earnedCoins = max(0, engine.earnedCoins - spec.shopCoinPrice)
                    }
                    profile.unlockedPlants.insert(pid)
                    engine.earnedUnlockedPlants.insert(pid)
                    persistProfile()
                } else {
                    HybridAudioEngine.shared.playCue(.buzzer)
                }
            }
        }
        onStateChanged?()
    }
}

@MainActor
public final class HybridGameView: NSView {
    public let controller: HybridGameController
    private var lastHitZones: [InteractiveHitZone] = []
    private var hoverLogicalPoint: CGPoint?
    private var trackingAreaRef: NSTrackingArea?

    public init(frame frameRect: NSRect, controller: HybridGameController) {
        self.controller = controller
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layerContentsRedrawPolicy = .onSetNeedsDisplay
        controller.onRenderFrame = { [weak self] in
            self?.needsDisplay = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { true }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef { removeTrackingArea(trackingAreaRef) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    private func toLogicalPoint(_ event: NSEvent) -> CGPoint {
        let loc = convert(event.locationInWindow, from: nil)
        let lx = loc.x * (HybridBoardRenderer.baseWidth / max(1, bounds.width))
        let ly = (bounds.height - loc.y) * (HybridBoardRenderer.baseHeight / max(1, bounds.height))
        return CGPoint(x: lx, y: ly)
    }

    public override func mouseMoved(with event: NSEvent) {
        let pt = toLogicalPoint(event)
        hoverLogicalPoint = pt
        // Smooth hover sun/coin pickup when moving cursor over collectibles!
        if controller.route == .battle {
            let scene = controller.engine.stage.scene
            let g = controller.renderer.gridRect(for: scene)
            let bx = Double((pt.x - g.minX) / (g.width / 9.0))
            let slopeY = controller.renderer.roofSlopeOffsetY(for: scene, colX: bx)
            let by = Double((pt.y - slopeY - g.minY) / (g.height / CGFloat(scene.rowCount)))
            _ = controller.engine.collectAt(boardX: bx, boardRow: by, radius: 0.45)
        }
    }

    public override func mouseDown(with event: NSEvent) {
        let pt = toLogicalPoint(event)
        controller.handleLogicalClick(at: pt, rightClick: false, zones: lastHitZones)
        needsDisplay = true
    }

    public override func rightMouseDown(with event: NSEvent) {
        let pt = toLogicalPoint(event)
        controller.handleLogicalClick(at: pt, rightClick: true, zones: lastHitZones)
        needsDisplay = true
    }

    public override func keyDown(with event: NSEvent) {
        guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return }
        switch chars {
        case " ":
            if controller.route == .battle { controller.isPaused.toggle() }
        case "s":
            if controller.route == .battle {
                controller.selectedSeedSlot = nil
                controller.shovelSelected.toggle()
            }
        case "\u{1b}": // Esc
            if controller.selectedSeedSlot != nil || controller.shovelSelected || controller.cobAimingActive {
                controller.selectedSeedSlot = nil
                controller.shovelSelected = false
                controller.cobAimingActive = false
            } else if controller.route != .mainMenu {
                controller.route = .mainMenu
            }
        case "1", "2", "3", "4", "5", "6", "7", "8", "9", "0":
            let idx = chars == "0" ? 9 : (Int(chars)! - 1)
            if controller.route == .battle && idx < controller.engine.seedSlots.count {
                if controller.engine.isSlotLockedByRevokedCheat(idx) {
                    HybridAudioEngine.shared.playCue(.buzzer)
                } else {
                    controller.shovelSelected = false
                    controller.cobAimingActive = false
                    controller.selectedSeedSlot = idx
                }
            }
        default:
            super.keyDown(with: event)
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        lastHitZones = controller.renderer.renderFrame(
            in: ctx,
            viewportSize: bounds.size,
            route: controller.route,
            engine: controller.engine,
            profile: controller.profile,
            selectedModeFilter: controller.selectedModeFilter,
            selectedSeedSlot: controller.selectedSeedSlot,
            shovelSelected: controller.shovelSelected,
            cobAimingActive: controller.cobAimingActive,
            hoverPoint: hoverLogicalPoint,
            chooserSelection: controller.chooserSelection,
            almanacShowingZombies: controller.almanacShowingZombies,
            almanacSelectedPlant: controller.almanacSelectedPlant,
            almanacSelectedZombie: controller.almanacSelectedZombie,
            uiAnimTime: controller.uiAnimTime
        )
    }
}
