import AppKit
import Foundation
import FusionCore
import FusionStorage
import FusionAssets
import FusionAudio
import FusionUI

// MARK: - Native macOS PvZFusionApp Entry + Silent Headless --self-test + Full Live Menu Bar

@MainActor
final class PvZFusionAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    private var mainWindow: NSWindow!
    private var session: GameSessionController!
    private var battleView: LawnBattleCanvasView!
    private var almanacWC: AlmanacWindowController!
    private var trainerWC: TrainerWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        session = GameSessionController()
        battleView = LawnBattleCanvasView(session: session)
        almanacWC = AlmanacWindowController(session: session)
        trainerWC = TrainerWindowController(session: session)

        session.onStateChanged = { [weak self] in
            self?.battleView.needsDisplay = true
            if self?.trainerWC.window?.isVisible == true {
                self?.trainerWC.controlView.needsDisplay = true
            }
            if self?.almanacWC.window?.isVisible == true {
                self?.almanacWC.canvasView.needsDisplay = true
            }
        }
        session.onOpenAlmanacRequested = { [weak self] focusId in
            self?.almanacWC.present(focusPlantId: focusId)
        }
        session.onOpenTrainerRequested = { [weak self] in
            self?.trainerWC.present()
        }

        buildNativeMenuBar()

        mainWindow = NSWindow(
            contentRect: NSRect(x: 100, y: 80, width: 1280, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        mainWindow.title = "植物大战僵尸：融合版 (PvZ Fusion)"
        mainWindow.minSize = NSSize(width: 960, height: 600)
        mainWindow.contentAspectRatio = NSSize(width: 16, height: 10)
        mainWindow.contentView = battleView
        mainWindow.delegate = self
        mainWindow.center()
        mainWindow.makeKeyAndOrderFront(nil)
        mainWindow.makeFirstResponder(battleView)

        NSApp.activate(ignoringOtherApps: true)
        FusionSoundEngine.shared.startBackgroundMusicIfInteractive()
        session.startLoop(fps: 120.0)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        session?.stopLoop()
        session?.syncAndSaveProfile()
    }

    private func makeBoundItem(title: String, action: Selector, key: String = "", mask: NSEvent.ModifierFlags = [.command]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        if !key.isEmpty {
            item.keyEquivalentModifierMask = mask
        }
        item.target = self
        return item
    }

    private func buildNativeMenuBar() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.autoenablesItems = true
        appMenu.addItem(withTitle: "关于 植物大战僵尸：融合版 (PvZ Fusion)", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(makeBoundItem(title: "打开融合配方图鉴...", action: #selector(openAlmanacAction), key: "b"))
        appMenu.addItem(makeBoundItem(title: "打开实时编组换卡器...", action: #selector(toggleDeckEditorAction), key: "d"))
        appMenu.addItem(makeBoundItem(title: "打开免重启实时作弊与选关窗...", action: #selector(openTrainerAction), key: "k"))
        appMenu.addItem(makeBoundItem(title: "重新开始当前关卡", action: #selector(restartStageAction), key: "r"))
        appMenu.addItem(.separator())
        appMenu.addItem(makeBoundItem(title: "静音 / 开启音效", action: #selector(toggleMuteAction), key: "m", mask: [.command, .option]))
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 PvZ Fusion", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let stageRootItem = NSMenuItem()
        mainMenu.addItem(stageRootItem)
        let stageMenu = NSMenu(title: "玩法模式与自由选关")
        stageMenu.autoenablesItems = true
        stageMenu.addItem(makeBoundItem(title: "打开四大玩法模式大厅", action: #selector(toggleModeHubAction), key: "m"))
        stageMenu.addItem(makeBoundItem(title: "重新开始本关", action: #selector(restartStageAction), key: ""))
        stageMenu.addItem(.separator())
        for mode in GameModeKind.allCases {
            let subItem = NSMenuItem(title: mode.displayName, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: mode.displayName)
            sub.autoenablesItems = true
            for lvl in LevelCatalog.levels(for: mode) {
                let item = NSMenuItem(title: "\(lvl.code) · \(lvl.title) (\(lvl.scene.displayName))", action: #selector(selectStageFromMenu(_:)), keyEquivalent: "")
                item.representedObject = lvl.id
                item.target = self
                sub.addItem(item)
            }
            subItem.submenu = sub
            stageMenu.addItem(subItem)
        }
        stageRootItem.submenu = stageMenu

        let trainerRootItem = NSMenuItem()
        mainMenu.addItem(trainerRootItem)
        let tMenu = NSMenu(title: "实时作弊器 (Trainer)")
        tMenu.autoenablesItems = true
        tMenu.addItem(makeBoundItem(title: "显示独立实时作弊与选关控制窗...", action: #selector(openTrainerAction), key: "K", mask: [.command, .shift]))
        tMenu.addItem(.separator())

        let cheatDefs: [(String, Selector, String)] = [
            ("☀️ 无限阳光 (Infinite Sun)", #selector(toggleInfSun), "1"),
            ("🪙 无限金币 (Infinite Coins)", #selector(toggleInfCoins), "2"),
            ("💎 无限钻石 (Infinite Diamonds)", #selector(toggleInfDiamonds), "3"),
            ("⚡️ 卡片与手套无冷却 (No Cooldown)", #selector(toggleNoCD), "4"),
            ("🔓 一键解锁全部究极融合配方", #selector(toggleUnlockUltimates), "5"),
            ("🛡️ 植物绝对无敌 (Invincible Plants)", #selector(toggleInvincible), "6"),
            ("💥 一击必杀 (One-Hit Kill)", #selector(toggleOHK), "7"),
            ("🧲 自动收集阳光/金币/配件", #selector(toggleAutoCollect), "8")
        ]
        for (title, sel, key) in cheatDefs {
            tMenu.addItem(makeBoundItem(title: title, action: sel, key: key, mask: [.option]))
        }
        tMenu.addItem(.separator())
        tMenu.addItem(makeBoundItem(title: "倍速: 1x 标准速度", action: #selector(setSpeed1x), key: "[", mask: []))
        tMenu.addItem(makeBoundItem(title: "倍速: 2x 二倍极速", action: #selector(setSpeed2x), key: "]", mask: []))
        tMenu.addItem(makeBoundItem(title: "倍速: 3x 三倍狂飙", action: #selector(setSpeed3x), key: "\\", mask: []))
        tMenu.addItem(.separator())
        tMenu.addItem(makeBoundItem(title: "🪖 投放铁桶与橄榄球头盔到卡槽", action: #selector(dispenseMetalAction), key: "9", mask: [.option]))
        tMenu.addItem(makeBoundItem(title: "🌟 一键开启全套爽玩作弊", action: #selector(enableAllCheatsAction), key: "g", mask: [.command, .option]))
        tMenu.addItem(makeBoundItem(title: "↺ 关闭全部作弊（保留当前战局）", action: #selector(disableAllCheatsAction), key: "0", mask: [.command]))
        trainerRootItem.submenu = tMenu

        let almRootItem = NSMenuItem()
        mainMenu.addItem(almRootItem)
        let almMenu = NSMenu(title: "融合配方图鉴")
        almMenu.autoenablesItems = true
        almMenu.addItem(makeBoundItem(title: "查看融合配方树状查询窗", action: #selector(openAlmanacAction), key: "B", mask: [.command, .shift]))
        almMenu.addItem(.separator())
        for ult in PlantCatalog.ultimateFusions {
            let item = NSMenuItem(title: "★ \(ult.name) 合成路径", action: #selector(inspectPlantFromMenu(_:)), keyEquivalent: "")
            item.representedObject = ult.id
            item.target = self
            almMenu.addItem(item)
        }
        almRootItem.submenu = almMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func openAlmanacAction() { almanacWC.present() }
    @objc private func openTrainerAction() { trainerWC.present() }
    @objc private func restartStageAction() { session.restartCurrentLevel() }
    @objc private func toggleDeckEditorAction() {
        if session.engine.level.subMode != .iZombie {
            session.showDeckEditorOverlay.toggle()
        } else {
            session.showToast("⚠️ 我是僵尸模式使用固定僵尸进攻卡组")
        }
    }
    @objc private func toggleModeHubAction() { session.showModeHubOverlay.toggle() }
    @objc private func dispenseMetalAction() {
        if session.engine.level.subMode == .iZombie {
            session.showToast("⚠️ 当前为我是僵尸模式，请返回植物关卡领取金属配件")
        } else {
            session.engine.addCustomCardToDeck("iron_bucket")
            session.engine.addCustomCardToDeck("football_helmet")
            session.showToast("🪖 已向卡槽投放【铁桶配件】与【橄榄球头盔】！")
            session.onStateChanged?()
        }
    }
    @objc private func toggleMuteAction() {
        FusionSoundEngine.shared.isUserMuted.toggle()
        if !FusionSoundEngine.shared.isUserMuted {
            FusionSoundEngine.shared.startBackgroundMusicIfInteractive()
        }
        session.showToast(FusionSoundEngine.shared.isUserMuted ? "🔇 已静音" : "🔊 音效已开启")
    }

    @objc private func selectStageFromMenu(_ sender: NSMenuItem) {
        if let lid = sender.representedObject as? String, let lvl = LevelCatalog.byId[lid] {
            session.jumpToLevel(lvl)
        }
    }

    @objc private func inspectPlantFromMenu(_ sender: NSMenuItem) {
        if let pid = sender.representedObject as? String {
            almanacWC.present(focusPlantId: pid)
        }
    }

    @objc private func toggleInfSun() { session.updateTrainer { $0.infiniteSun.toggle() } }
    @objc private func toggleInfCoins() { session.updateTrainer { $0.infiniteCoins.toggle() } }
    @objc private func toggleInfDiamonds() { session.updateTrainer { $0.infiniteDiamonds.toggle() } }
    @objc private func toggleNoCD() { session.updateTrainer { $0.noCooldown.toggle() } }
    @objc private func toggleUnlockUltimates() { session.updateTrainer { $0.unlockAllUltimateRecipes.toggle() } }
    @objc private func toggleInvincible() { session.updateTrainer { $0.invinciblePlants.toggle() } }
    @objc private func toggleOHK() { session.updateTrainer { $0.oneHitKill.toggle() } }
    @objc private func toggleAutoCollect() { session.updateTrainer { $0.autoCollect.toggle() } }
    @objc private func setSpeed1x() { session.updateTrainer { $0.speedMultiplier = .x1 } }
    @objc private func setSpeed2x() { session.updateTrainer { $0.speedMultiplier = .x2 } }
    @objc private func setSpeed3x() { session.updateTrainer { $0.speedMultiplier = .x3 } }
    @objc private func enableAllCheatsAction() { session.updateTrainer { $0.enableGodSuite() } }
    @objc private func disableAllCheatsAction() { session.updateTrainer { $0.disableAll() } }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let session else { return true }
        let t = session.engine.trainer
        switch menuItem.action {
        case #selector(toggleInfSun): menuItem.state = t.infiniteSun ? .on : .off
        case #selector(toggleInfCoins): menuItem.state = t.infiniteCoins ? .on : .off
        case #selector(toggleInfDiamonds): menuItem.state = t.infiniteDiamonds ? .on : .off
        case #selector(toggleNoCD): menuItem.state = t.noCooldown ? .on : .off
        case #selector(toggleUnlockUltimates): menuItem.state = t.unlockAllUltimateRecipes ? .on : .off
        case #selector(toggleInvincible): menuItem.state = t.invinciblePlants ? .on : .off
        case #selector(toggleOHK): menuItem.state = t.oneHitKill ? .on : .off
        case #selector(toggleAutoCollect): menuItem.state = t.autoCollect ? .on : .off
        case #selector(setSpeed1x): menuItem.state = (t.speedMultiplier == .x1) ? .on : .off
        case #selector(setSpeed2x): menuItem.state = (t.speedMultiplier == .x2) ? .on : .off
        case #selector(setSpeed3x): menuItem.state = (t.speedMultiplier == .x3) ? .on : .off
        case #selector(toggleMuteAction): menuItem.state = FusionSoundEngine.shared.isUserMuted ? .on : .off
        case #selector(toggleModeHubAction): menuItem.state = session.showModeHubOverlay ? .on : .off
        case #selector(toggleDeckEditorAction): menuItem.state = session.showDeckEditorOverlay ? .on : .off
        case #selector(selectStageFromMenu(_:)):
            let lid = menuItem.representedObject as? String
            menuItem.state = (lid == session.engine.level.id) ? .on : .off
        default:
            break
        }
        return true
    }
}

@MainActor
private func runHeadlessSelfTest() -> Int32 {
    NSApplication.shared.setActivationPolicy(.prohibited)

    let fusionCount = FusionRegistry.uniqueFusionResultIds.count
    guard fusionCount >= 70,
          PlantCatalog.ultimateFusions.count >= 16,
          LevelCatalog.allLevels.count >= 50 else {
        fputs("SELF-TEST FAILED: Catalog counts below specification (fusions=\(fusionCount))\n", stderr)
        return 1
    }

    guard MediaAtlas.locateMediaRoot() != nil,
          MediaAtlas.shared.plantImage("peashooter") != nil,
          MediaAtlas.shared.plantImage("ultimate_cherrizilla") != nil,
          MediaAtlas.shared.plantImage("ultimate_obsidian_tall_nut") != nil,
          MediaAtlas.shared.zombieImage("obsidian_gargantuar") != nil else {
        fputs("SELF-TEST FAILED: MediaAtlas missing core plant/zombie textures\n", stderr)
        return 2
    }
    let audioRep = FusionSoundEngine(forceHeadless: true).runSilentDiagnostics()
    guard audioRep.healthy && audioRep.isHeadlessMuted else {
        fputs("SELF-TEST FAILED: Audio diagnostics unhealthy\n", stderr)
        return 3
    }

    guard let db = try? SaveDatabase(path: ":memory:") else {
        fputs("SELF-TEST FAILED: In-memory SQLite failed\n", stderr)
        return 4
    }
    let session = GameSessionController(saveDB: db, initialLevelId: "ody_1")
    session.updateTrainer { $0.enableGodSuite() }

    _ = session.engine.plantCard("tall_nut", row: 2, col: 4)
    _ = session.engine.plantCard("ice_shroom", row: 2, col: 4)
    _ = session.engine.plantCard("tall_nut", row: 2, col: 5)
    _ = session.engine.plantCard("jalapeno", row: 2, col: 5)
    let ultOut = session.engine.moveOrFuseWithGlove(fromRow: 2, fromCol: 4, toRow: 2, toCol: 5)
    guard ultOut == .fused(resultPlantId: "ultimate_obsidian_tall_nut", isUltimate: true) else {
        fputs("SELF-TEST FAILED: Ultimate Obsidian Tall-nut glove fusion failed: \(ultOut)\n", stderr)
        return 5
    }

    _ = session.engine.forceSpawnZombie("obsidian_gargantuar", row: 2, xCol: 6.2)
    session.engine.stepTicks(60)

    print("PVZ_FUSION_SELF_TEST_OK plants=\(PlantCatalog.allPlants.count) fusions=\(fusionCount) recipes=\(FusionRegistry.allRecipes.count) ultimates=\(PlantCatalog.ultimateFusions.count) levels=\(LevelCatalog.allLevels.count) sfx=\(audioRep.bundledSfxCount)")
    return 0
}

MainActor.assumeIsolated {
    let rawArgs = Array(CommandLine.arguments.dropFirst())
    if rawArgs.contains("--self-test") || rawArgs.first == "self-test" {
        exit(runHeadlessSelfTest())
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = PvZFusionAppDelegate()
    app.delegate = delegate
    app.run()
}
