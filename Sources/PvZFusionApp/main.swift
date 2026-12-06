import AppKit
import Foundation
import FusionCore
import FusionStorage
import FusionAssets
import FusionAudio
import FusionUI

@MainActor
final class PvZFusionAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private var mainWindow: NSWindow!
    private var battleView: LawnBattleView!
    private var almanacController: AlmanacWindowController!
    private var trainerController: TrainerWindowController!
    private var saveStore: FusionSaveStore!
    private var engine: BattleEngine!
    private var frameTimer: Timer?
    private var lastFrameTimestamp: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var saveAccumulator: Double = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        saveStore = FusionSaveStore()
        let profile = saveStore.loadSnapshot()
        let initialStage = ZombieAndStageCatalog.stagesById[profile.lastStageId] ?? ZombieAndStageCatalog.adventureStages[0]

        engine = BattleEngine(
            stage: initialStage,
            trainer: TrainerState(),
            initialCoins: profile.coins,
            initialDiamonds: profile.diamonds,
            knownDiscoveredIds: profile.discoveredPlantIds
        )

        engine.onRecipeDiscovered = { [weak self] plantId in
            self?.saveStore.recordDiscoveredPlant(plantId)
        }
        engine.onStageCompleted = { [weak self] st, flags in
            guard let self else { return }
            self.saveStore.recordStageCompleted(st.id, flags: flags)
            self.saveStore.saveCurrencyAndStage(
                coins: self.engine.coins,
                diamonds: self.engine.diamonds,
                lastStageId: st.id,
                endlessFlags: st.endless ? flags : 0
            )
        }

        battleView = LawnBattleView(frame: NSRect(x: 0, y: 0, width: 1280, height: 800), engine: engine)
        almanacController = AlmanacWindowController(engine: engine)
        trainerController = TrainerWindowController(engine: engine, saveStore: saveStore)

        battleView.onOpenAlmanac = { [weak self] pid in
            self?.almanacController.presentFocusing(plantId: pid)
        }
        battleView.onOpenTrainer = { [weak self] in
            self?.trainerController.presentLive()
        }
        battleView.onSelectModeQuick = { [weak self] mode in
            guard let self else { return }
            if let first = ZombieAndStageCatalog.allStages.first(where: { $0.mode == mode }) {
                self.engine.switchStage(first)
                self.battleView.needsDisplay = true
                self.trainerController.trainerView.needsDisplay = true
            }
        }
        trainerController.trainerView.onStageSelected = { [weak self] st in
            guard let self else { return }
            self.saveStore.saveCurrencyAndStage(coins: self.engine.coins, diamonds: self.engine.diamonds, lastStageId: st.id)
            self.battleView.needsDisplay = true
        }
        trainerController.trainerView.onTrainerMutated = { [weak self] in
            self?.battleView.needsDisplay = true
            self?.almanacController.almanacView.needsDisplay = true
        }

        buildNativeMenuBar()

        mainWindow = NSWindow(
            contentRect: NSRect(x: 120, y: 100, width: 1280, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        mainWindow.title = "PvZ Fusion — 植物大战僵尸：融合版"
        mainWindow.contentMinSize = NSSize(width: 1024, height: 680)
        mainWindow.contentView = battleView
        mainWindow.center()
        mainWindow.makeKeyAndOrderFront(nil)
        mainWindow.makeFirstResponder(battleView)

        if let iconRep = FusionMediaStore.shared.renderAppIcon(size: 512) {
            let iconImg = NSImage(size: NSSize(width: 512, height: 512))
            iconImg.addRepresentation(iconRep)
            NSApp.applicationIconImage = iconImg
        }

        NSApp.activate(ignoringOtherApps: true)

        // Smooth 120Hz simulation & render timer in .common RunLoop mode so utility panels/menus NEVER freeze combat!
        lastFrameTimestamp = ProcessInfo.processInfo.systemUptime
        let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tickFrame()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        frameTimer = t
    }

    func applicationWillTerminate(_ notification: Notification) {
        frameTimer?.invalidate()
        saveStore?.saveCurrencyAndStage(
            coins: engine.coins,
            diamonds: engine.diamonds,
            lastStageId: engine.stage.id,
            endlessFlags: engine.stage.endless ? engine.flagsCompleted : 0
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func tickFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.05, max(1.0 / 240.0, now - lastFrameTimestamp))
        lastFrameTimestamp = now

        if engine.pendingModifierChoices.isEmpty {
            engine.step(dt: dt)
        }
        battleView.animationClock += dt
        for cue in engine.drainAudioCues() {
            FusionSoundEngine.shared.play(cue)
        }
        if mainWindow.occlusionState.contains(.visible) {
            battleView.needsDisplay = true
        }

        saveAccumulator += dt
        if saveAccumulator >= 8.0 {
            saveAccumulator = 0
            saveStore.saveCurrencyAndStage(
                coins: engine.coins,
                diamonds: engine.diamonds,
                lastStageId: engine.stage.id,
                endlessFlags: engine.stage.endless ? engine.flagsCompleted : 0
            )
        }
    }

    // MARK: - Native macOS Menu Bar (Modes + Almanac + Live Trainer + Stage Select)
    private func buildNativeMenuBar() {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 PvZ Fusion（植物大战僵尸：融合版）", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "打开融合配方图鉴与树状查询", action: #selector(openAlmanacAction), keyEquivalent: "b")
        appMenu.addItem(withTitle: "打开实时作弊与自由选关窗", action: #selector(openTrainerAction), keyEquivalent: "k")
        appMenu.addItem(.separator())
        let muteItem = NSMenuItem(title: "静音 / 开启音效", action: #selector(toggleMuteAction), keyEquivalent: "M")
        muteItem.keyEquivalentModifierMask = [.command, .shift]
        muteItem.target = self
        appMenu.addItem(muteItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 PvZ Fusion", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        // 2. Modes & Stage Select Menu (自由选关菜单)
        let stageMenuItem = NSMenuItem(title: "模式与选关", action: nil, keyEquivalent: "")
        mainMenu.addItem(stageMenuItem)
        let stageMenu = NSMenu(title: "模式与选关")
        for mode in GameMode.allCases {
            let subItem = NSMenuItem(title: mode.titleCN, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: mode.titleCN)
            for st in ZombieAndStageCatalog.allStages where st.mode == mode {
                let item = NSMenuItem(title: "[\(st.code)] \(st.nameCN)", action: #selector(jumpToStageMenuAction(_:)), keyEquivalent: "")
                item.representedObject = st.id
                item.target = self
                sub.addItem(item)
            }
            subItem.submenu = sub
            stageMenu.addItem(subItem)
        }
        stageMenu.addItem(.separator())
        stageMenu.addItem(withTitle: "打开可视化自由选关面板…", action: #selector(openTrainerAction), keyEquivalent: "g")
        stageMenuItem.submenu = stageMenu

        // 3. Live Zero-Restart Trainer Menu (实时免重启作弊菜单)
        let trainerMenuItem = NSMenuItem(title: "实时作弊 (Trainer)", action: nil, keyEquivalent: "")
        mainMenu.addItem(trainerMenuItem)
        let trainerMenu = NSMenu(title: "实时作弊 (Trainer)")
        addCheatMenuItem(to: trainerMenu, title: "无限阳光 (≥9990)", tag: 0, key: "1")
        addCheatMenuItem(to: trainerMenu, title: "无限金币 (≥999k)", tag: 1, key: "2")
        addCheatMenuItem(to: trainerMenu, title: "无限钻石 (≥9999)", tag: 2, key: "3")
        addCheatMenuItem(to: trainerMenu, title: "卡片与手套无冷却", tag: 3, key: "4")
        addCheatMenuItem(to: trainerMenu, title: "一键解锁全部究极融合配方", tag: 4, key: "5")
        addCheatMenuItem(to: trainerMenu, title: "植物无敌", tag: 5, key: "6")
        addCheatMenuItem(to: trainerMenu, title: "一击必杀", tag: 6, key: "7")
        addCheatMenuItem(to: trainerMenu, title: "自动收集阳光/金币/铁桶", tag: 7, key: "8")
        trainerMenu.addItem(.separator())
        for spd in [1, 2, 3] {
            let sItem = NSMenuItem(title: "游戏速度 \(spd)x", action: #selector(setSpeedMenuAction(_:)), keyEquivalent: "")
            sItem.tag = spd
            sItem.target = self
            trainerMenu.addItem(sItem)
        }
        trainerMenu.addItem(.separator())
        let resetItem = NSMenuItem(title: "关闭全部作弊（恢复默认）", action: #selector(resetCheatsAction), keyEquivalent: "0")
        resetItem.keyEquivalentModifierMask = [.command, .option]
        resetItem.target = self
        trainerMenu.addItem(resetItem)
        trainerMenuItem.submenu = trainerMenu

        // 4. Almanac Menu (全部 16 种究极融合植物速查)
        let almMenuItem = NSMenuItem(title: "融合图鉴", action: nil, keyEquivalent: "")
        mainMenu.addItem(almMenuItem)
        let almMenu = NSMenu(title: "融合图鉴")
        let openAlmItem = NSMenuItem(title: "打开融合配方树状图鉴窗", action: #selector(openAlmanacAction), keyEquivalent: "")
        openAlmItem.target = self
        almMenu.addItem(openAlmItem)
        almMenu.addItem(.separator())
        for ult in PlantCatalog.ultimateFusions {
            let uItem = NSMenuItem(title: "★ \(ult.nameCN)", action: #selector(inspectUltimateAction(_:)), keyEquivalent: "")
            uItem.representedObject = ult.id
            uItem.target = self
            almMenu.addItem(uItem)
        }
        almMenuItem.submenu = almMenu

        // 5. Standard macOS Window Menu (保留标准 ⌘M 最小化与 ⌘W 关窗)
        let winMenuItem = NSMenuItem(title: "窗口", action: nil, keyEquivalent: "")
        mainMenu.addItem(winMenuItem)
        let winMenu = NSMenu(title: "窗口")
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "关闭当前子窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winMenuItem.submenu = winMenu
        NSApp.windowsMenu = winMenu

        NSApp.mainMenu = mainMenu
    }

    private func addCheatMenuItem(to menu: NSMenu, title: String, tag: Int, key: String) {
        let item = NSMenuItem(title: title, action: #selector(toggleCheatMenuAction(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = [.command, .option]
        item.tag = tag
        item.target = self
        menu.addItem(item)
    }

    @objc private func openAlmanacAction() {
        if almanacController.window?.isVisible == true && almanacController.window?.isKeyWindow == true {
            almanacController.window?.orderOut(nil)
        } else {
            almanacController.presentFocusing(plantId: nil)
        }
    }

    @objc private func openTrainerAction() {
        if trainerController.window?.isVisible == true {
            trainerController.window?.orderOut(nil)
        } else {
            trainerController.presentLive()
        }
    }

    @objc private func toggleMuteAction() {
        FusionSoundEngine.shared.toggleMute()
    }

    @objc private func jumpToStageMenuAction(_ sender: NSMenuItem) {
        guard let sid = sender.representedObject as? String,
              let st = ZombieAndStageCatalog.stagesById[sid] else { return }
        engine.switchStage(st)
        saveStore.recordStageJump(sid)
        battleView.needsDisplay = true
        trainerController.trainerView.needsDisplay = true
    }

    @objc private func toggleCheatMenuAction(_ sender: NSMenuItem) {
        switch sender.tag {
        case 0: engine.trainer.infiniteSun.toggle()
        case 1: engine.trainer.infiniteCoins.toggle()
        case 2: engine.trainer.infiniteDiamonds.toggle()
        case 3: engine.trainer.noCooldown.toggle()
        case 4: engine.trainer.unlockAllUltimateRecipes.toggle()
        case 5: engine.trainer.invinciblePlants.toggle()
        case 6: engine.trainer.oneHitKill.toggle()
        case 7: engine.trainer.autoCollect.toggle()
        default: break
        }
        battleView.needsDisplay = true
        trainerController.trainerView.needsDisplay = true
        almanacController.almanacView.needsDisplay = true
    }

    @objc private func setSpeedMenuAction(_ sender: NSMenuItem) {
        engine.trainer.gameSpeedMultiplier = sender.tag
        battleView.needsDisplay = true
        trainerController.trainerView.needsDisplay = true
    }

    @objc private func resetCheatsAction() {
        engine.trainer.resetAll()
        battleView.needsDisplay = true
        trainerController.trainerView.needsDisplay = true
    }

    @objc private func inspectUltimateAction(_ sender: NSMenuItem) {
        almanacController.presentFocusing(plantId: sender.representedObject as? String)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let engine else { return true }
        switch menuItem.action {
        case #selector(toggleCheatMenuAction(_:)):
            let on: Bool
            switch menuItem.tag {
            case 0: on = engine.trainer.infiniteSun
            case 1: on = engine.trainer.infiniteCoins
            case 2: on = engine.trainer.infiniteDiamonds
            case 3: on = engine.trainer.noCooldown
            case 4: on = engine.trainer.unlockAllUltimateRecipes
            case 5: on = engine.trainer.invinciblePlants
            case 6: on = engine.trainer.oneHitKill
            case 7: on = engine.trainer.autoCollect
            default: on = false
            }
            menuItem.state = on ? .on : .off
        case #selector(setSpeedMenuAction(_:)):
            menuItem.state = (engine.trainer.gameSpeedMultiplier == menuItem.tag) ? .on : .off
        case #selector(jumpToStageMenuAction(_:)):
            let sid = menuItem.representedObject as? String
            menuItem.state = (sid == engine.stage.id) ? .on : .off
        case #selector(toggleMuteAction):
            menuItem.state = FusionSoundEngine.shared.isMuted ? .on : .off
        default:
            break
        }
        return true
    }
}

// MARK: - Silent Headless Self-Test (`PvZFusionApp --self-test`)
@MainActor
private func runSilentSelfTest() -> Int32 {
    setenv("PVZ_FUSION_MUTE", "1", 1)
    setenv("PVZ_FUSION_HEADLESS", "1", 1)
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)

    // 1. Verify catalog counts (>= 45 fusions!)
    let fusionCount = PlantCatalog.fusionAndUltimateCount
    guard fusionCount >= 45 else {
        fputs("SELF-TEST FAIL: Expected >=45 fusion plants, got \(fusionCount)\n", stderr)
        return 1
    }

    // 2. Verify real-time lawn stacking fusion (Tier 1 -> Tier 2 -> Ultimate!)
    let stage = ZombieAndStageCatalog.stagesById["ody_02"]!
    let trainer = TrainerState(infiniteSun: true, noCooldown: true, unlockAllUltimateRecipes: true)
    let engine = BattleEngine(stage: stage, trainer: trainer)
    _ = trainer.hasAnyActiveCheat

    engine.SelectAndForcePlant(plantId: "tall_nut", row: 2, col: 4)
    engine.SelectAndForcePlant(plantId: "ice_shroom", row: 2, col: 4)
    guard engine.grid[2][4].mainPlantId == "glacier_tall_nut" else {
        fputs("SELF-TEST FAIL: Tall-nut + Ice-shroom did not fuse into glacier_tall_nut\n", stderr)
        return 2
    }
    engine.SelectAndForcePlant(plantId: "jalapeno", row: 2, col: 4)
    guard engine.grid[2][4].mainPlantId == "ultimate_obsidian_tall_nut" else {
        fputs("SELF-TEST FAIL: Glacier Tall-nut + Jalapeno did not evolve into ultimate_obsidian_tall_nut\n", stderr)
        return 3
    }

    // 3. Verify SQLite in-memory persistence, audio mute & @2x offscreen render
    let db = FusionSaveStore(inMemory: true)
    db.recordDiscoveredPlant("ultimate_cherrizilla")
    let snap = db.loadSnapshot()
    guard snap.discoveredPlantIds.contains("ultimate_cherrizilla") else {
        fputs("SELF-TEST FAIL: SQLite discovered recipe persistence failed\n", stderr)
        return 4
    }

    let audioReport = FusionSoundEngine.shared.runDiagnostics()
    guard audioReport.isMutedForHeadlessOrTest && audioReport.peakAmplitudeWithinBounds else {
        fputs("SELF-TEST FAIL: Audio headless mute or peak check failed\n", stderr)
        return 5
    }

    guard let bmp = OffscreenSnapshotRenderer.renderScene(named: "fusion_preview", scale: 2),
          bmp.pixelsWide == 2560 && bmp.pixelsHigh == 1600 else {
        fputs("SELF-TEST FAIL: @2x offscreen snapshot render failed\n", stderr)
        return 6
    }

    print("PVZ_FUSION_SELF_TEST_OK plants=\(PlantCatalog.allPlants.count) fusions=\(fusionCount) recipes=\(FusionRegistry.allRecipes.count) stages=\(ZombieAndStageCatalog.allStages.count) audio_sfx=\(audioReport.loadedPopCapEffectsCount)")
    return 0
}

@MainActor
private func launchMain() {
    if CommandLine.arguments.contains("--self-test") {
        exit(runSilentSelfTest())
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = PvZFusionAppDelegate()
    app.delegate = delegate
    app.run()
}

launchMain()
