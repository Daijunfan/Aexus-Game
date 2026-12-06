import Foundation
import AppKit
import PvZHybridCore
import PvZHybridAudio

@MainActor
public final class HybridTrainerWindowController: NSWindowController {
    public let gameController: HybridGameController

    private var infSunCheck: NSButton!
    private var infCoinsCheck: NSButton!
    private var infDiamondsCheck: NSButton!
    private var noCooldownCheck: NSButton!
    private var autoCollectCheck: NSButton!
    private var oneHitKillCheck: NSButton!
    private var invincibleCheck: NSButton!
    private var unlockGoldCheck: NSButton!
    private var speedSegment: NSSegmentedControl!
    private var stagePopup: NSPopUpButton!
    private var statusLabel: NSTextField!

    // Menu bar items for instant checkmark synchronization
    private var menuInfSun: NSMenuItem?
    private var menuInfCoins: NSMenuItem?
    private var menuInfDiamonds: NSMenuItem?
    private var menuNoCooldown: NSMenuItem?
    private var menuAutoCollect: NSMenuItem?
    private var menuOneHit: NSMenuItem?
    private var menuInvincible: NSMenuItem?
    private var menuUnlockAll: NSMenuItem?
    private var menuMute: NSMenuItem?
    private var menuSpeedItems: [Int: NSMenuItem] = [:]

    public init(gameController: HybridGameController) {
        self.gameController = gameController

        let panel = NSPanel(
            contentRect: NSRect(x: 120, y: 140, width: 450, height: 590),
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "⚡ PvZ Hybrid 实时修改器 & 自由选关台（免重启）"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .darkAqua)

        super.init(window: panel)
        buildPanelContent(in: panel)
        refreshControls()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public func toggleWindow() {
        guard let window else { return }
        if window.isVisible {
            window.orderOut(nil)
        } else {
            refreshControls()
            window.orderFront(nil)
        }
    }

    private func buildPanelContent(in panel: NSPanel) {
        let root = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 450, height: 590))
        root.material = .hudWindow
        root.blendingMode = .behindWindow
        root.state = .active

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            stack.topAnchor.constraint(equalTo: root.topAnchor)
        ])

        let header = NSTextField(labelWithString: "免重启实时作弊开关（对局中随时热切换，绝不冻结游戏）")
        header.font = .systemFont(ofSize: 13.5, weight: .heavy)
        header.textColor = .systemYellow
        stack.addArrangedSubview(header)

        infSunCheck = makeCheckbox("☀️ 无限阳光（锁定 9,990 阳光 & 0费种卡）", action: #selector(toggleInfSun))
        infCoinsCheck = makeCheckbox("💰 无限金币（锁定 999,990 金币畅买商店）", action: #selector(toggleInfCoins))
        infDiamondsCheck = makeCheckbox("💎 无限钻石（锁定 9,999 蓝钻兑换钻卡）", action: #selector(toggleInfDiamonds))
        noCooldownCheck = makeCheckbox("⚡ 全卡片零冷却（连点秒铺全屏阵容）", action: #selector(toggleNoCooldown))
        autoCollectCheck = makeCheckbox("🧲 全自动收集（阳光/银币/金币/蓝钻秒吸）", action: #selector(toggleAutoCollect))
        oneHitKillCheck = makeCheckbox("💀 僵尸一击必杀（含巨人与杂交僵王机甲）", action: #selector(toggleOneHitKill))
        invincibleCheck = makeCheckbox("🛡️ 植物绝对无敌（免疫啃咬/碾压/爆炸）", action: #selector(toggleInvincible))
        unlockGoldCheck = makeCheckbox("👑 40款金钻神卡一键全开（白卡/金卡/钻卡）", action: #selector(toggleUnlockAll))

        for btn in [infSunCheck!, infCoinsCheck!, infDiamondsCheck!, noCooldownCheck!, autoCollectCheck!, oneHitKillCheck!, invincibleCheck!, unlockGoldCheck!] {
            stack.addArrangedSubview(btn)
        }

        // Speed segmented control
        let speedRow = NSStackView()
        speedRow.orientation = .horizontal
        speedRow.spacing = 10
        let spLabel = NSTextField(labelWithString: "⏩ 全局仿真倍速：")
        spLabel.font = .systemFont(ofSize: 13, weight: .bold)
        speedSegment = NSSegmentedControl(labels: ["1x 原速", "2x 爽快", "3x 极速"], trackingMode: .selectOne, target: self, action: #selector(speedChanged))
        speedSegment.selectedSegment = 0
        speedRow.addArrangedSubview(spLabel)
        speedRow.addArrangedSubview(speedSegment)
        stack.addArrangedSubview(speedRow)

        // Tactical action buttons
        let actionRow1 = NSStackView()
        actionRow1.orientation = .horizontal
        actionRow1.spacing = 8
        actionRow1.addArrangedSubview(makeActionButton("⚡ 全开爽玩预设", action: #selector(enableGodPreset)))
        actionRow1.addArrangedSubview(makeActionButton("🔄 恢复经典规则", action: #selector(resetClassicRules)))
        actionRow1.addArrangedSubview(makeActionButton("☢️ 全屏核爆清怪", action: #selector(nukeAllZombies)))
        stack.addArrangedSubview(actionRow1)

        let actionRow2 = NSStackView()
        actionRow2.orientation = .horizontal
        actionRow2.spacing = 8
        actionRow2.addArrangedSubview(makeActionButton("☀️ 立即 +2000 阳光", action: #selector(grantBonusSun)))
        actionRow2.addArrangedSubview(makeActionButton("🚩 立即召唤下一波", action: #selector(summonNextWave)))
        actionRow2.addArrangedSubview(makeActionButton("📖 打开杂交图鉴", action: #selector(openAlmanacNow)))
        stack.addArrangedSubview(actionRow2)

        // Divider
        let sep = NSBox()
        sep.boxType = .separator
        sep.widthAnchor.constraint(equalToConstant: 410).isActive = true
        stack.addArrangedSubview(sep)

        let warpHeader = NSTextField(labelWithString: "🎯 全模式 38 关卡一键直达挑选（保留已开启作弊项）：")
        warpHeader.font = .systemFont(ofSize: 13.5, weight: .heavy)
        warpHeader.textColor = .systemCyan
        stack.addArrangedSubview(warpHeader)

        let popupRow = NSStackView()
        popupRow.orientation = .horizontal
        popupRow.spacing = 8
        stagePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        stagePopup.widthAnchor.constraint(equalToConstant: 295).isActive = true
        for st in StageCatalog.allStages {
            stagePopup.addItem(withTitle: "[\(st.mode.displayName)] \(st.code) · \(st.titleZh)")
            stagePopup.lastItem?.representedObject = st.id
        }
        let goBtn = makeActionButton("🚀 立即直达此关", action: #selector(jumpSelectedPopupStage))
        popupRow.addArrangedSubview(stagePopup)
        popupRow.addArrangedSubview(goBtn)
        stack.addArrangedSubview(popupRow)

        // Quick bookmark grid for hottest modes
        let quickRow = NSStackView()
        quickRow.orientation = .horizontal
        quickRow.spacing = 6
        for (title, sid) in [("白天1-1", "adv_1_1"), ("黑夜2-5", "adv_2_5"), ("泳池3-5", "adv_3_5"), ("僵王5-5", "adv_5_5"), ("汉堡挑战", "chal_burger"), ("盲盒狂欢", "box_pool"), ("泳池无尽", "endless_pool")] {
            let b = NSButton(title: title, target: self, action: #selector(quickStageClicked(_:)))
            b.bezelStyle = .rounded
            b.controlSize = .small
            b.identifier = NSUserInterfaceItemIdentifier(sid)
            quickRow.addArrangedSubview(b)
        }
        stack.addArrangedSubview(quickRow)

        statusLabel = NSTextField(labelWithString: "")
        statusLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        statusLabel.textColor = .secondaryLabelColor
        stack.addArrangedSubview(statusLabel)

        panel.contentView = root
    }

    private func makeCheckbox(_ title: String, action: Selector) -> NSButton {
        let btn = NSButton(checkboxWithTitle: title, target: self, action: action)
        btn.font = .systemFont(ofSize: 13, weight: .semibold)
        return btn
    }

    private func makeActionButton(_ title: String, action: Selector) -> NSButton {
        let btn = NSButton(title: title, target: self, action: action)
        btn.bezelStyle = .rounded
        btn.font = .systemFont(ofSize: 12, weight: .bold)
        return btn
    }

    public func refreshControls() {
        let c = gameController.engine.cheats
        infSunCheck?.state = c.infiniteSun ? .on : .off
        infCoinsCheck?.state = c.infiniteCoins ? .on : .off
        infDiamondsCheck?.state = c.infiniteDiamonds ? .on : .off
        noCooldownCheck?.state = c.noCooldown ? .on : .off
        autoCollectCheck?.state = c.autoCollect ? .on : .off
        oneHitKillCheck?.state = c.oneHitKill ? .on : .off
        invincibleCheck?.state = c.invinciblePlants ? .on : .off
        unlockGoldCheck?.state = c.unlockAllGoldCards ? .on : .off
        speedSegment?.selectedSegment = max(0, min(2, c.speedMultiplier - 1))

        if let stagePopup {
            for i in 0..<stagePopup.numberOfItems {
                if (stagePopup.item(at: i)?.representedObject as? String) == gameController.engine.stage.id {
                    stagePopup.selectItem(at: i)
                    break
                }
            }
        }
        statusLabel?.stringValue = "当前关卡：\(gameController.engine.stage.code) \(gameController.engine.stage.titleZh) | 阳光 \(gameController.engine.sun) | 金币 \(gameController.engine.coins) | 蓝钻 \(gameController.engine.diamonds)"

        // Sync macOS top menu bar checkmarks
        menuInfSun?.state = c.infiniteSun ? .on : .off
        menuInfCoins?.state = c.infiniteCoins ? .on : .off
        menuInfDiamonds?.state = c.infiniteDiamonds ? .on : .off
        menuNoCooldown?.state = c.noCooldown ? .on : .off
        menuAutoCollect?.state = c.autoCollect ? .on : .off
        menuOneHit?.state = c.oneHitKill ? .on : .off
        menuInvincible?.state = c.invinciblePlants ? .on : .off
        menuUnlockAll?.state = c.unlockAllGoldCards ? .on : .off
        menuMute?.state = HybridAudioEngine.shared.isMuted ? .on : .off
        for (sp, item) in menuSpeedItems {
            item.state = (c.speedMultiplier == sp) ? .on : .off
        }
    }

    // MARK: - Native macOS Menu Bar Builder

    public func installNativeMenuBar() {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 PvZ Hybrid（植物大战僵尸：杂交版）", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let trainerItem = NSMenuItem(title: "打开实时修改器 & 选关台…", action: #selector(openTrainerFromMenu), keyEquivalent: "k")
        trainerItem.target = self
        appMenu.addItem(trainerItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 PvZ Hybrid", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 PvZ Hybrid", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // 2. Modes Menu
        let modeMenuItem = NSMenuItem(title: "模式", action: nil, keyEquivalent: "")
        let modeMenu = NSMenu(title: "游戏模式")
        let mItems: [(String, Selector, String)] = [
            ("返回主菜单", #selector(goMainMenu), "0"),
            ("杂交冒险模式（25关）", #selector(goAdventure), ""),
            ("金卡专属挑战（8关）", #selector(goChallenge), ""),
            ("随机植物盲盒（4关）", #selector(goBlindBox), ""),
            ("泳池无尽生存", #selector(goEndless), ""),
            ("杂交博物图鉴（40植物+22僵尸）", #selector(openAlmanacNow), "b"),
            ("戴夫金钻商店", #selector(goShop), "")
        ]
        for (title, sel, key) in mItems {
            let item = NSMenuItem(title: title, action: sel, keyEquivalent: key)
            item.target = self
            modeMenu.addItem(item)
        }
        modeMenu.addItem(.separator())
        let muteItem = NSMenuItem(title: "静音音频 (Mute)", action: #selector(toggleMuteAudio), keyEquivalent: "m")
        muteItem.keyEquivalentModifierMask = [.command, .option]
        muteItem.target = self
        modeMenu.addItem(muteItem)
        self.menuMute = muteItem
        modeMenuItem.submenu = modeMenu
        mainMenu.addItem(modeMenuItem)

        // 3. Live Trainer Menu
        let trainerMenuItem = NSMenuItem(title: "实时作弊器", action: nil, keyEquivalent: "")
        let trainerMenu = NSMenu(title: "实时作弊器")

        let showPanelItem = NSMenuItem(title: "显示独立实时修改器窗口", action: #selector(openTrainerFromMenu), keyEquivalent: "k")
        showPanelItem.target = self
        trainerMenu.addItem(showPanelItem)
        trainerMenu.addItem(.separator())

        menuInfSun = addCheatMenuItem(to: trainerMenu, title: "无限阳光 (9,990)", action: #selector(toggleInfSun), key: "1")
        menuInfCoins = addCheatMenuItem(to: trainerMenu, title: "无限金币 (999,990)", action: #selector(toggleInfCoins), key: "2")
        menuInfDiamonds = addCheatMenuItem(to: trainerMenu, title: "无限钻石 (9,999)", action: #selector(toggleInfDiamonds), key: "3")
        menuNoCooldown = addCheatMenuItem(to: trainerMenu, title: "全卡片零冷却", action: #selector(toggleNoCooldown), key: "4")
        menuAutoCollect = addCheatMenuItem(to: trainerMenu, title: "全自动收集资源", action: #selector(toggleAutoCollect), key: "5")
        menuOneHit = addCheatMenuItem(to: trainerMenu, title: "僵尸一击必杀", action: #selector(toggleOneHitKill), key: "6")
        menuInvincible = addCheatMenuItem(to: trainerMenu, title: "植物绝对无敌", action: #selector(toggleInvincible), key: "7")
        menuUnlockAll = addCheatMenuItem(to: trainerMenu, title: "一键解锁全部杂交金卡/钻卡", action: #selector(toggleUnlockAll), key: "8")

        trainerMenu.addItem(.separator())
        for sp in [1, 2, 3] {
            let spItem = NSMenuItem(title: "\(sp)x 对局倍速", action: #selector(selectSpeedMenu(_:)), keyEquivalent: "")
            spItem.tag = sp
            spItem.target = self
            trainerMenu.addItem(spItem)
            menuSpeedItems[sp] = spItem
        }
        trainerMenu.addItem(.separator())
        let nukeItem = NSMenuItem(title: "全屏毁灭天罚清怪", action: #selector(nukeAllZombies), keyEquivalent: "9")
        nukeItem.keyEquivalentModifierMask = [.command, .option]
        nukeItem.target = self
        trainerMenu.addItem(nukeItem)

        let resetItem = NSMenuItem(title: "恢复全部原版经典规则", action: #selector(resetClassicRules), keyEquivalent: "r")
        resetItem.keyEquivalentModifierMask = [.command, .option]
        resetItem.target = self
        trainerMenu.addItem(resetItem)

        trainerMenuItem.submenu = trainerMenu
        mainMenu.addItem(trainerMenuItem)

        // 4. Direct Stage Select Menu (Grouped Submenus!)
        let stageMenuItem = NSMenuItem(title: "自由选关", action: nil, keyEquivalent: "")
        let stageMenu = NSMenu(title: "自由选关")

        let prevItem = NSMenuItem(title: "上一关卡", action: #selector(prevStageMenu), keyEquivalent: "[")
        prevItem.target = self
        let nextItem = NSMenuItem(title: "下一关卡", action: #selector(nextStageMenu), keyEquivalent: "]")
        nextItem.target = self
        stageMenu.addItem(prevItem)
        stageMenu.addItem(nextItem)
        stageMenu.addItem(.separator())

        let groups: [(String, [StageDefinition])] = [
            ("第一章：白天前院 (1-1 ~ 1-5)", Array(StageCatalog.adventureStages[0..<5])),
            ("第二章：黑夜墓地 (2-1 ~ 2-5)", Array(StageCatalog.adventureStages[5..<10])),
            ("第三章：后院泳池 (3-1 ~ 3-5)", Array(StageCatalog.adventureStages[10..<15])),
            ("第四章：迷雾深渊 (4-1 ~ 4-5)", Array(StageCatalog.adventureStages[15..<20])),
            ("第五章：屋顶与僵王决战 (5-1 ~ 5-5)", Array(StageCatalog.adventureStages[20..<25])),
            ("金卡/钻卡专属挑战模式 (8关)", StageCatalog.challengeStages),
            ("随机植物盲盒狂欢模式 (4关)", StageCatalog.blindBoxStages),
            ("泳池无尽生存模式", [StageCatalog.endlessStage])
        ]
        for (gTitle, list) in groups {
            let parent = NSMenuItem(title: gTitle, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: gTitle)
            for st in list {
                let leaf = NSMenuItem(title: "\(st.code) · \(st.titleZh)", action: #selector(jumpMenuStage(_:)), keyEquivalent: "")
                leaf.representedObject = st.id
                leaf.target = self
                sub.addItem(leaf)
            }
            parent.submenu = sub
            stageMenu.addItem(parent)
        }
        stageMenuItem.submenu = stageMenu
        mainMenu.addItem(stageMenuItem)

        NSApp.mainMenu = mainMenu
        refreshControls()
    }

    private func addCheatMenuItem(to menu: NSMenu, title: String, action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = [.command, .option]
        item.target = self
        menu.addItem(item)
        return item
    }

    // MARK: - Actions

    @objc private func openTrainerFromMenu() { toggleWindow() }
    @objc private func toggleInfSun() { gameController.mutateCheats { $0.infiniteSun.toggle() }; refreshControls() }
    @objc private func toggleInfCoins() { gameController.mutateCheats { $0.infiniteCoins.toggle() }; refreshControls() }
    @objc private func toggleInfDiamonds() { gameController.mutateCheats { $0.infiniteDiamonds.toggle() }; refreshControls() }
    @objc private func toggleNoCooldown() { gameController.mutateCheats { $0.noCooldown.toggle() }; refreshControls() }
    @objc private func toggleAutoCollect() { gameController.mutateCheats { $0.autoCollect.toggle() }; refreshControls() }
    @objc private func toggleOneHitKill() { gameController.mutateCheats { $0.oneHitKill.toggle() }; refreshControls() }
    @objc private func toggleInvincible() { gameController.mutateCheats { $0.invinciblePlants.toggle() }; refreshControls() }
    @objc private func toggleUnlockAll() { gameController.mutateCheats { $0.unlockAllGoldCards.toggle() }; refreshControls() }

    @objc private func speedChanged() {
        let sp = speedSegment.selectedSegment + 1
        gameController.mutateCheats { $0.speedMultiplier = sp }
        refreshControls()
    }

    @objc private func selectSpeedMenu(_ sender: NSMenuItem) {
        let sp = max(1, min(3, sender.tag))
        gameController.mutateCheats { $0.speedMultiplier = sp }
        refreshControls()
    }

    @objc private func enableGodPreset() {
        gameController.mutateCheats { c in
            c.infiniteSun = true
            c.infiniteCoins = true
            c.infiniteDiamonds = true
            c.noCooldown = true
            c.autoCollect = true
            c.invinciblePlants = true
            c.unlockAllGoldCards = true
        }
        refreshControls()
    }

    @objc private func resetClassicRules() {
        gameController.mutateCheats { $0.resetAll() }
        refreshControls()
    }

    @objc private func nukeAllZombies() {
        gameController.engine.triggerInstantClearAllZombies()
        refreshControls()
    }

    @objc private func grantBonusSun() {
        gameController.engine.earnedSun = min(99990, gameController.engine.earnedSun + 2000)
        refreshControls()
    }

    @objc private func summonNextWave() {
        gameController.engine.forceNextWave()
        refreshControls()
    }

    @objc private func openAlmanacNow() {
        gameController.route = .almanac
        refreshControls()
    }

    @objc private func goMainMenu() { gameController.route = .mainMenu; refreshControls() }
    @objc private func goAdventure() { gameController.selectedModeFilter = .adventure; gameController.route = .stageSelect; refreshControls() }
    @objc private func goChallenge() { gameController.selectedModeFilter = .challenge; gameController.route = .stageSelect; refreshControls() }
    @objc private func goBlindBox() { gameController.selectedModeFilter = .blindBox; gameController.route = .stageSelect; refreshControls() }
    @objc private func goEndless() { gameController.enterEndlessMode(); refreshControls() }
    @objc private func goShop() { gameController.route = .shop; refreshControls() }

    @objc private func toggleMuteAudio() {
        HybridAudioEngine.shared.isMuted.toggle()
        refreshControls()
    }

    @objc private func prevStageMenu() { gameController.advanceToAdjacentStage(delta: -1); refreshControls() }
    @objc private func nextStageMenu() { gameController.advanceToAdjacentStage(delta: 1); refreshControls() }

    @objc private func jumpSelectedPopupStage() {
        guard let sid = stagePopup.selectedItem?.representedObject as? String,
              let st = StageCatalog.stage(byID: sid) else { return }
        gameController.warpDirectlyToStage(st, skipSeedChooser: true)
        refreshControls()
    }

    @objc private func quickStageClicked(_ sender: NSButton) {
        guard let sid = sender.identifier?.rawValue,
              let st = StageCatalog.stage(byID: sid) else { return }
        gameController.warpDirectlyToStage(st, skipSeedChooser: true)
        refreshControls()
    }

    @objc private func jumpMenuStage(_ sender: NSMenuItem) {
        guard let sid = sender.representedObject as? String,
              let st = StageCatalog.stage(byID: sid) else { return }
        gameController.warpDirectlyToStage(st, skipSeedChooser: true)
        refreshControls()
    }
}
