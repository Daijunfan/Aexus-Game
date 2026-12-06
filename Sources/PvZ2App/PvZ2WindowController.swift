import AppKit
import Foundation
import QuartzCore
import PvZ2Audio
import PvZ2Core
import PvZ2Renderer
import PvZ2Storage

@MainActor
public final class PvZ2AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let database = ProfileDatabase()
    private let engine: GameEngine
    private let audio = EraAudioSynthesizer(headlessSilentMode: false)

    private var mainWindow: NSWindow!
    private var gameView: MetalPvZ2View!
    private var trainerController: TrainerControlWindowController?
    private var displayTimer: Timer?
    private var lastFrameTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var accumulator: Double = 0.0
    private var lastRecordedVictoryStageID: String? = nil
    private var draggingPlantFoodFromBar: Bool = false

    // Menu items for live checkmark synchronization
    private var miInfSun: NSMenuItem!
    private var miInfCoins: NSMenuItem!
    private var miInfGems: NSMenuItem!
    private var miInfPF: NSMenuItem!
    private var miNoCD: NSMenuItem!
    private var miUnlockAll: NSMenuItem!
    private var miMaxTier5: NSMenuItem!
    private var miInvincible: NSMenuItem!
    private var miOneHit: NSMenuItem!
    private var miSpeed1x: NSMenuItem!
    private var miSpeed2x: NSMenuItem!
    private var miSpeed3x: NSMenuItem!
    private var miMuteAudio: NSMenuItem!

    public override init() {
        let loadedProfile = database.loadProfile()
        self.engine = GameEngine(profile: loadedProfile)
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        buildMainMenu()
        buildMainWindow()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )
        start120HzGameLoop()
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func handleAppDidResignActive() {
        // Auto-pause ONLY when Cmd+Tab switching to an external app; clicking our own floating Trainer NSPanel keeps NSApp.isActive == true and NEVER pauses!
        if engine.screen == .battle {
            engine.isPaused = true
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        displayTimer?.invalidate()
        displayTimer = nil
        database.saveProfile(engine.profile)
        database.checkpointAndClose()
        audio.stop()
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Window & 120Hz Loop
    private func buildMainWindow() {
        let rect = NSRect(x: 0, y: 0, width: 1360, height: 850)
        let win = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "Plants vs. Zombies 2 — It's About Time"
        win.contentAspectRatio = NSSize(width: 16, height: 10)
        win.minSize = NSSize(width: 960, height: 600)
        win.collectionBehavior = [.fullScreenPrimary]
        win.backgroundColor = .black
        win.center()
        win.delegate = self

        let view = MetalPvZ2View(frame: rect)
        view.onMouseDownLogical = { [weak self] pt, isRight in
            self?.handleMouseDown(pt, isRightClick: isRight)
        }
        view.onMouseDraggedLogical = { [weak self] pt in
            self?.handleMouseDragged(pt)
        }
        view.onMouseUpLogical = { [weak self] pt in
            self?.handleMouseUp(pt)
        }
        view.onMouseMovedLogical = { [weak self] pt in
            self?.handleMouseMoved(pt)
        }
        view.onKeyDownEvent = { [weak self] event in
            self?.handleKeyDown(event)
        }

        win.contentView = view
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(view)

        self.mainWindow = win
        self.gameView = view
    }

    private func start120HzGameLoop() {
        lastFrameTimestamp = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tickDisplayFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.displayTimer = timer
    }

    private func tickDisplayFrame() {
        let now = CACurrentMediaTime()
        let elapsed = min(0.05, max(0.0, now - lastFrameTimestamp))
        lastFrameTimestamp = now

        if engine.screen == .battle && !engine.isPaused {
            accumulator += elapsed
            while accumulator >= PvZ2Constants.fixedDeltaTime {
                engine.stepFrame(baseDelta: PvZ2Constants.fixedDeltaTime)
                accumulator -= PvZ2Constants.fixedDeltaTime
            }
        } else {
            accumulator = 0
        }

        if engine.screen == .victory && lastRecordedVictoryStageID != engine.stage.id {
            lastRecordedVictoryStageID = engine.stage.id
            database.recordStageClear(stageID: engine.stage.id, clearSeconds: engine.elapsedBattleTime)
            database.saveProfile(engine.profile)
        } else if engine.screen == .battle {
            lastRecordedVictoryStageID = nil
        }

        audio.setThemeForEngine(engine)
        for cue in engine.drainAudioCues() {
            audio.trigger(cue)
        }

        gameView.presentFrame(engine: engine)
    }

    // MARK: - Logical Mouse & Keyboard Interaction
    private func handleMouseMoved(_ pt: Vec2) {
        engine.cursorLogicalPos = pt
        if engine.screen == .battle {
            // Smooth hover collection of Suns & Coins!
            _ = engine.collectDropsNear(pt, radius: 48)
        }
    }

    private func handleMouseDown(_ pt: Vec2, isRightClick: Bool) {
        engine.cursorLogicalPos = pt
        let cg = CGPoint(x: pt.x, y: pt.y)

        switch engine.screen {
        case .worldMap:
            if engine.showingAlmanacLab {
                if HUDHitMap.almanacCloseRect.contains(cg) {
                    engine.showingAlmanacLab = false
                    return
                }
                if HUDHitMap.almanacUpgradeBtnRect.contains(cg) {
                    if engine.upgradePlantInLab(engine.inspectedPlant) {
                        database.saveProfile(engine.profile)
                    }
                    return
                }
                for (idx, spec) in PlantCatalog.all.enumerated() {
                    if HUDHitMap.almanacPlantCellRect(index: idx).contains(cg) {
                        engine.inspectedPlant = spec.id
                        return
                    }
                }
                return
            }

            if HUDHitMap.trainerTopButtonRect.contains(cg) {
                showTrainerPanel()
                return
            }
            if HUDHitMap.almanacButtonRect.contains(cg) {
                engine.showingAlmanacLab = true
                return
            }

            for (idx, era) in EraID.allCases.enumerated() {
                if HUDHitMap.eraIslandRect(index: idx).contains(cg) {
                    engine.selectedEra = era
                    return
                }
            }
            for sNum in 1...6 {
                if HUDHitMap.stageNodeRect(stageNumber: sNum).contains(cg) {
                    let st = WorldCampaign.stage(era: engine.selectedEra, number: sNum)
                    engine.prepareStage(st, autoStartBattle: false)
                    return
                }
            }

        case .seedSelection:
            if HUDHitMap.seedSelectBackMapRect.contains(cg) {
                engine.openWorldMap()
                return
            }
            if HUDHitMap.letsRockButtonRect.contains(cg) {
                engine.startBattle()
                database.saveProfile(engine.profile)
                return
            }
            for idx in engine.pendingLoadout.indices {
                if HUDHitMap.seedSlotRect(index: idx).contains(cg) {
                    engine.toggleSeedInLoadout(engine.pendingLoadout[idx])
                    return
                }
            }
            for (idx, spec) in PlantCatalog.all.enumerated() {
                if HUDHitMap.seedPickerCardRect(index: idx).contains(cg) {
                    engine.toggleSeedInLoadout(spec.id)
                    return
                }
            }

        case .battle:
            if isRightClick {
                if let cell = GridCoord.fromPoint(pt) {
                    _ = engine.digPlantAt(col: cell.col, row: cell.row)
                }
                engine.selectedSeedIndex = nil
                engine.shovelArmed = false
                engine.plantFoodArmed = false
                return
            }

            if HUDHitMap.battleSpeedButtonRect.contains(cg) {
                engine.trainer.speedMultiplier = (engine.trainer.speedMultiplier % 3) + 1
                syncMenusAndTrainer()
                return
            }
            if HUDHitMap.battleTrainerButtonRect.contains(cg) {
                showTrainerPanel()
                return
            }
            if HUDHitMap.battlePauseButtonRect.contains(cg) {
                engine.isPaused.toggle()
                return
            }

            // Collect drops first if clicked directly
            if engine.collectDropsNear(pt, radius: 46) > 0 {
                return
            }

            // Active Tactical Power-Up Cursor Click
            if engine.activePowerUp != nil {
                engine.applyActivePowerUp(at: pt)
                return
            }

            // Plant Food Bar (click or drag onto plant!)
            if HUDHitMap.plantFoodBarRect.contains(cg) {
                if engine.trainer.infinitePlantFood || engine.plantFoodCount > 0 {
                    engine.plantFoodArmed.toggle()
                    draggingPlantFoodFromBar = true
                    engine.selectedSeedIndex = nil
                    engine.shovelArmed = false
                }
                return
            }
            if HUDHitMap.buyPlantFoodRect.contains(cg) {
                _ = engine.buyPlantFoodWithCoins()
                return
            }
            if HUDHitMap.shovelButtonRect.contains(cg) {
                engine.shovelArmed.toggle()
                engine.selectedSeedIndex = nil
                engine.plantFoodArmed = false
                return
            }

            // Tactical Power-Up Buttons (Bottom-Right)
            for (idx, power) in PowerUpKind.allCases.enumerated() {
                if HUDHitMap.powerUpButtonRect(index: idx).contains(cg) {
                    _ = engine.activateTacticalPowerUp(power)
                    return
                }
            }

            // Left Seed Packet Column
            for idx in engine.seedSlots.indices {
                if HUDHitMap.seedSlotRect(index: idx).contains(cg) {
                    engine.selectedSeedIndex = (engine.selectedSeedIndex == idx) ? nil : idx
                    engine.shovelArmed = false
                    engine.plantFoodArmed = false
                    return
                }
            }

            // Grid Cell Interactions (Plant / Shovel / Feed Plant Food / Tap Manual Plant / Drag Minecart)
            if let cell = GridCoord.fromPoint(pt) {
                if engine.shovelArmed {
                    _ = engine.digPlantAt(col: cell.col, row: cell.row)
                    return
                }
                if engine.plantFoodArmed {
                    if engine.feedPlantFoodAt(col: cell.col, row: cell.row) {
                        return
                    }
                }
                if let seedIdx = engine.selectedSeedIndex {
                    if engine.plantSeed(slotIndex: seedIdx, col: cell.col, row: cell.row) {
                        return
                    }
                }
                // Begin Minecart Drag if clicking a Minecart!
                if engine.beginMinecartDrag(at: pt) {
                    // Also allow tapping Coconut Cannon / Magnifying Grass / Fire Gourd riding inside the cart if not dragged
                    _ = engine.tapPlantAt(col: cell.col, row: cell.row)
                    return
                }
                // Click rail track cell directly to slide Minecart to that row!
                if let railCart = engine.isRailTile(col: cell.col, row: cell.row) {
                    _ = engine.slideMinecart(id: railCart.id, toRow: cell.row)
                    return
                }
                // Manual tap plant (Coconut Cannon, Magnifying Grass, Fire Gourd)
                if engine.tapPlantAt(col: cell.col, row: cell.row) {
                    return
                }
            }

        case .victory, .defeat:
            if HUDHitMap.outcomeSecondaryRect.contains(cg) {
                engine.openWorldMap(era: engine.stage.era)
                return
            }
            if HUDHitMap.outcomePrimaryRect.contains(cg) {
                if engine.screen == .victory, let next = WorldCampaign.nextStage(after: engine.stage) {
                    engine.prepareStage(next, autoStartBattle: false)
                } else {
                    engine.startBattle()
                }
                return
            }
        }
    }

    private func handleMouseDragged(_ pt: Vec2) {
        engine.cursorLogicalPos = pt
        if engine.draggedMinecartID != nil {
            engine.updateMinecartDrag(to: pt)
        } else if engine.activePowerUp != nil {
            engine.applyActivePowerUp(at: pt)
        }
    }

    private func handleMouseUp(_ pt: Vec2) {
        if draggingPlantFoodFromBar {
            draggingPlantFoodFromBar = false
            if let cell = GridCoord.fromPoint(pt) {
                _ = engine.feedPlantFoodAt(col: cell.col, row: cell.row)
            }
        }
        engine.endMinecartDrag()
    }

    private func handleKeyDown(_ event: NSEvent) {
        guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return }

        // Function keys F1...F9 toggle live cheats instantly!
        switch event.keyCode {
        case 122: engine.trainer.infiniteSun.toggle(); syncMenusAndTrainer(); return       // F1
        case 120: engine.trainer.infiniteCoins.toggle(); syncMenusAndTrainer(); return     // F2
        case 99:  engine.trainer.infiniteGems.toggle(); syncMenusAndTrainer(); return      // F3
        case 118: engine.trainer.infinitePlantFood.toggle(); syncMenusAndTrainer(); return // F4
        case 96:  engine.trainer.noSeedCooldown.toggle(); syncMenusAndTrainer(); return    // F5
        case 97:  engine.trainer.unlockAllWorlds.toggle(); syncMenusAndTrainer(); return   // F6
        case 98:  engine.trainer.allPlantsMaxTier.toggle(); syncMenusAndTrainer(); return  // F7
        case 100: engine.trainer.invinciblePlants.toggle(); syncMenusAndTrainer(); return  // F8
        case 101: engine.trainer.oneHitKill.toggle(); syncMenusAndTrainer(); return        // F9
        default: break
        }

        switch chars {
        case "p", "\u{1b}":
            if engine.screen == .battle { engine.isPaused.toggle() }
            else if engine.showingAlmanacLab { engine.showingAlmanacLab = false }
        case "s":
            if engine.screen == .battle { engine.shovelArmed.toggle(); engine.selectedSeedIndex = nil; engine.plantFoodArmed = false }
        case " ", "f":
            if engine.screen == .battle && (engine.trainer.infinitePlantFood || engine.plantFoodCount > 0) {
                engine.plantFoodArmed.toggle()
                engine.selectedSeedIndex = nil
                engine.shovelArmed = false
            }
        case "1": _ = engine.activateTacticalPowerUp(.powerToss)
        case "2": _ = engine.activateTacticalPowerUp(.powerZap)
        case "3": _ = engine.activateTacticalPowerUp(.powerSnow)
        case "4": _ = engine.activateTacticalPowerUp(.tacticalCuke)
        case "q": if engine.seedSlots.indices.contains(0) { engine.selectedSeedIndex = 0 }
        case "w": if engine.seedSlots.indices.contains(1) { engine.selectedSeedIndex = 1 }
        case "e": if engine.seedSlots.indices.contains(2) { engine.selectedSeedIndex = 2 }
        case "r": if engine.seedSlots.indices.contains(3) { engine.selectedSeedIndex = 3 }
        default: break
        }
    }

    // MARK: - Native Menu Bar + Floating Trainer Panel
    @objc private func showTrainerPanel() {
        if trainerController == nil {
            trainerController = TrainerControlWindowController(
                engine: engine,
                onStateChanged: { [weak self] in
                    self?.syncMenusAndTrainer()
                },
                onStageWarp: { [weak self] era, num in
                    guard let self else { return }
                    self.engine.warpToStage(era: era, stageNumber: num, startImmediately: true)
                    self.database.recordStageJump(stageID: self.engine.stage.id, trainer: self.engine.trainer)
                    self.syncMenusAndTrainer()
                }
            )
        }
        trainerController?.syncFromEngine()
        trainerController?.showWindow(nil)
    }

    private func syncMenusAndTrainer() {
        let t = engine.trainer
        miInfSun?.state = t.infiniteSun ? .on : .off
        miInfCoins?.state = t.infiniteCoins ? .on : .off
        miInfGems?.state = t.infiniteGems ? .on : .off
        miInfPF?.state = t.infinitePlantFood ? .on : .off
        miNoCD?.state = t.noSeedCooldown ? .on : .off
        miUnlockAll?.state = t.unlockAllWorlds ? .on : .off
        miMaxTier5?.state = t.allPlantsMaxTier ? .on : .off
        miInvincible?.state = t.invinciblePlants ? .on : .off
        miOneHit?.state = t.oneHitKill ? .on : .off
        miSpeed1x?.state = t.speedMultiplier == 1 ? .on : .off
        miSpeed2x?.state = t.speedMultiplier == 2 ? .on : .off
        miSpeed3x?.state = t.speedMultiplier == 3 ? .on : .off
        miMuteAudio?.state = audio.isMuted ? .on : .off
        trainerController?.syncFromEngine()
        database.saveProfile(engine.profile)
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()
        NSApp.mainMenu = mainMenu

        // 1. App Menu
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 Plants vs. Zombies 2", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let trainerWinItem = NSMenuItem(title: "打开实时作弊与选关控制窗…", action: #selector(showTrainerPanel), keyEquivalent: "k")
        trainerWinItem.target = self
        appMenu.addItem(trainerWinItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 Plants vs. Zombies 2", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 Plants vs. Zombies 2", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // 2. Game Menu
        let gameItem = NSMenuItem()
        mainMenu.addItem(gameItem)
        let gameMenu = NSMenu(title: "游戏")
        gameItem.submenu = gameMenu

        let mapItem = NSMenuItem(title: "返回时空世界大地图", action: #selector(menuReturnWorldMap), keyEquivalent: "m")
        mapItem.target = self
        gameMenu.addItem(mapItem)

        let labItem = NSMenuItem(title: "打开植物 1–5 阶升阶工坊", action: #selector(menuOpenUpgradeLab), keyEquivalent: "u")
        labItem.target = self
        gameMenu.addItem(labItem)

        let restartItem = NSMenuItem(title: "重新开始当前关卡", action: #selector(menuRestartBattle), keyEquivalent: "r")
        restartItem.target = self
        gameMenu.addItem(restartItem)

        gameMenu.addItem(.separator())
        miMuteAudio = NSMenuItem(title: "静音游戏音乐与音效", action: #selector(menuToggleMute), keyEquivalent: "M")
        miMuteAudio.target = self
        gameMenu.addItem(miMuteAudio)

        // 3. Live Trainer Menu (实时作弊器)
        let trainerItem = NSMenuItem()
        mainMenu.addItem(trainerItem)
        let trainerMenu = NSMenu(title: "实时作弊器")
        trainerItem.submenu = trainerMenu

        let openPanel = NSMenuItem(title: "⚡ 显示独立作弊/选关浮窗 (不冻结战斗)", action: #selector(showTrainerPanel), keyEquivalent: "K")
        openPanel.target = self
        trainerMenu.addItem(openPanel)
        trainerMenu.addItem(.separator())

        func addCheatItem(_ title: String, tag: Int, key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: #selector(menuToggleCheatTag(_:)), keyEquivalent: key)
            item.tag = tag
            item.target = self
            trainerMenu.addItem(item)
            return item
        }

        miInfSun     = addCheatItem("无限阳光 (Infinite Sun)", tag: 1)
        miInfCoins   = addCheatItem("无限金币 (Infinite Coins)", tag: 2)
        miInfGems    = addCheatItem("无限钻石 (Infinite Gems)", tag: 3)
        miInfPF      = addCheatItem("无限能量豆 (Infinite Plant Food)", tag: 4)
        miNoCD       = addCheatItem("全卡片与战术技能无冷却 (Zero Cooldown)", tag: 5)
        miUnlockAll  = addCheatItem("一键解锁全时代与全 42 种植物", tag: 6)
        miMaxTier5   = addCheatItem("一键全植物满 5 阶觉醒 (即时生效)", tag: 7)
        miInvincible = addCheatItem("植物绝对无敌 (Invincible Plants)", tag: 8)
        miOneHit     = addCheatItem("一击必杀 (One-Hit Kill)", tag: 9)

        trainerMenu.addItem(.separator())
        miSpeed1x = NSMenuItem(title: "1x 标准倍速", action: #selector(menuSetSpeed(_:)), keyEquivalent: "1")
        miSpeed1x.tag = 1; miSpeed1x.target = self; trainerMenu.addItem(miSpeed1x)
        miSpeed2x = NSMenuItem(title: "2x 爽快倍速", action: #selector(menuSetSpeed(_:)), keyEquivalent: "2")
        miSpeed2x.tag = 2; miSpeed2x.target = self; trainerMenu.addItem(miSpeed2x)
        miSpeed3x = NSMenuItem(title: "3x 极速推进", action: #selector(menuSetSpeed(_:)), keyEquivalent: "3")
        miSpeed3x.tag = 3; miSpeed3x.target = self; trainerMenu.addItem(miSpeed3x)

        trainerMenu.addItem(.separator())
        let resetAll = NSMenuItem(title: "关闭全部作弊项 (恢复默认单机平衡)", action: #selector(menuDisableAllCheats), keyEquivalent: "0")
        resetAll.target = self
        trainerMenu.addItem(resetAll)

        // 4. Direct Stage Select Menu (时空选关 · 6 Eras x 6 Stages = 36 Direct Jumps!)
        let stageItem = NSMenuItem()
        mainMenu.addItem(stageItem)
        let stageMenu = NSMenu(title: "时空选关")
        stageItem.submenu = stageMenu

        for era in EraID.allCases {
            let eraParent = NSMenuItem(title: "\(era.chineseTitle) (\(era.yearLabel))", action: nil, keyEquivalent: "")
            let sub = NSMenu(title: era.chineseTitle)
            eraParent.submenu = sub
            for st in WorldCampaign.stages(for: era) {
                let stItem = NSMenuItem(title: st.title, action: #selector(menuDirectWarpStage(_:)), keyEquivalent: "")
                stItem.representedObject = st.id
                stItem.target = self
                sub.addItem(stItem)
            }
            stageMenu.addItem(eraParent)
        }

        // 5. Window Menu
        let winItem = NSMenuItem()
        mainMenu.addItem(winItem)
        let winMenu = NSMenu(title: "窗口")
        winItem.submenu = winMenu
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "进入全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")

        syncMenusAndTrainer()
    }

    @objc private func menuReturnWorldMap() {
        engine.openWorldMap()
    }

    @objc private func menuOpenUpgradeLab() {
        engine.openWorldMap()
        engine.showingAlmanacLab = true
    }

    @objc private func menuRestartBattle() {
        engine.startBattle()
    }

    @objc private func menuToggleMute() {
        audio.isMuted.toggle()
        syncMenusAndTrainer()
    }

    @objc private func menuToggleCheatTag(_ sender: NSMenuItem) {
        switch sender.tag {
        case 1: engine.trainer.infiniteSun.toggle()
        case 2: engine.trainer.infiniteCoins.toggle()
        case 3: engine.trainer.infiniteGems.toggle()
        case 4: engine.trainer.infinitePlantFood.toggle()
        case 5: engine.trainer.noSeedCooldown.toggle()
        case 6: engine.trainer.unlockAllWorlds.toggle()
        case 7: engine.trainer.allPlantsMaxTier.toggle()
        case 8: engine.trainer.invinciblePlants.toggle()
        case 9: engine.trainer.oneHitKill.toggle()
        default: break
        }
        syncMenusAndTrainer()
    }

    @objc private func menuSetSpeed(_ sender: NSMenuItem) {
        engine.trainer.speedMultiplier = max(1, min(3, sender.tag))
        syncMenusAndTrainer()
    }

    @objc private func menuDisableAllCheats() {
        engine.trainer.disableAll()
        syncMenusAndTrainer()
    }

    @objc private func menuDirectWarpStage(_ sender: NSMenuItem) {
        guard let stageID = sender.representedObject as? String,
              let target = WorldCampaign.byID[stageID] else { return }
        engine.prepareStage(target, autoStartBattle: true)
        database.recordStageJump(stageID: stageID, trainer: engine.trainer)
        syncMenusAndTrainer()
    }
}
