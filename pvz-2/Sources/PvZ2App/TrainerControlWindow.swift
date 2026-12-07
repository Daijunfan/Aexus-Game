import AppKit
import Foundation
import PvZ2Core

/// Independent, non-freezing floating AppKit Trainer & Direct Stage Select Control Window.
/// Opening, moving, or clicking inside this panel NEVER pauses or restarts the 120Hz battle!
@MainActor
public final class TrainerControlWindowController: NSWindowController {
    private unowned let engine: GameEngine
    private let onStateChanged: () -> Void
    private let onStageWarp: (EraID, Int) -> Void

    private var cbInfiniteSun: NSButton!
    private var cbInfiniteCoins: NSButton!
    private var cbInfiniteGems: NSButton!
    private var cbInfinitePF: NSButton!
    private var cbNoCooldown: NSButton!
    private var cbUnlockAll: NSButton!
    private var cbMaxTier5: NSButton!
    private var cbInvincible: NSButton!
    private var cbOneHitKill: NSButton!
    private var speedSegment: NSSegmentedControl!
    private var eraPopup: NSPopUpButton!
    private var stagePopup: NSPopUpButton!
    private var statusLabel: NSTextField!

    public init(
        engine: GameEngine,
        onStateChanged: @escaping () -> Void,
        onStageWarp: @escaping (EraID, Int) -> Void
    ) {
        self.engine = engine
        self.onStateChanged = onStateChanged
        self.onStageWarp = onStageWarp

        let panel = NSPanel(
            contentRect: NSRect(x: 120, y: 140, width: 450, height: 610),
            styleMask: [.titled, .closable, .utilityWindow],
            backing: .buffered,
            defer: true
        )
        panel.title = "⚡ PvZ 2 实时修改器 & 任意时空选关 (零重启)"
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = true
        panel.isReleasedWhenClosed = false
        panel.appearance = NSAppearance(named: .darkAqua)

        super.init(window: panel)
        buildUI(in: panel)
        syncFromEngine()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI(in panel: NSPanel) {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 450, height: 610))
        panel.contentView = root

        let header = NSTextField(labelWithString: "免重启实时作弊控制台（开启/关闭绝不中断当前战斗）")
        header.font = .systemFont(ofSize: 14.5, weight: .bold)
        header.textColor = .systemYellow
        header.frame = NSRect(x: 22, y: 568, width: 406, height: 24)
        root.addSubview(header)

        func makeCheck(_ title: String, y: CGFloat, action: Selector) -> NSButton {
            let btn = NSButton(checkboxWithTitle: title, target: self, action: action)
            btn.font = .systemFont(ofSize: 13.5, weight: .medium)
            btn.frame = NSRect(x: 24, y: y, width: 402, height: 26)
            root.addSubview(btn)
            return btn
        }

        cbInfiniteSun   = makeCheck("☀️ 无限阳光（实时锁定 ≥ 9990 阳光）  [F1]", y: 530, action: #selector(toggleCheats))
        cbInfiniteCoins = makeCheck("🪙 无限金币（实时锁定 ≥ 999,990 金币，战术技能畅用）  [F2]", y: 498, action: #selector(toggleCheats))
        cbInfiniteGems  = makeCheck("💎 无限钻石（实时锁定 ≥ 99,990 钻石）  [F3]", y: 466, action: #selector(toggleCheats))
        cbInfinitePF    = makeCheck("🍃 无限能量豆（5 格能量豆槽永远自动补满）  [F4]", y: 434, action: #selector(toggleCheats))
        cbNoCooldown    = makeCheck("⚡ 全植物卡片与战术技能零冷却  [F5]", y: 402, action: #selector(toggleCheats))
        cbUnlockAll     = makeCheck("🌍 一键解锁全 6 大时代 36 关与全部 42 种植物  [F6]", y: 370, action: #selector(toggleCheats))
        cbMaxTier5      = makeCheck("🌟 一键全植物满 5 阶终极觉醒（场上植物即时生效）  [F7]", y: 338, action: #selector(toggleCheats))
        cbInvincible    = makeCheck("🛡️ 植物绝对无敌（免疫啃食/导弹/变羊/气功推挤）  [F8]", y: 306, action: #selector(toggleCheats))
        cbOneHitKill    = makeCheck("💥 一击必杀（子弹/技能瞬秒普通僵尸与护甲）  [F9]", y: 274, action: #selector(toggleCheats))

        let speedTitle = NSTextField(labelWithString: "⏩ 实时战斗倍速：")
        speedTitle.font = .systemFont(ofSize: 13.5, weight: .semibold)
        speedTitle.frame = NSRect(x: 24, y: 232, width: 130, height: 24)
        root.addSubview(speedTitle)

        speedSegment = NSSegmentedControl(labels: ["1x 原速", "2x 爽快", "3x 极速"], trackingMode: .selectOne, target: self, action: #selector(changeSpeed))
        speedSegment.frame = NSRect(x: 158, y: 230, width: 266, height: 28)
        root.addSubview(speedSegment)

        // Instant Battle Fun Buttons
        let cukeBtn = NSButton(title: "🥒 立即天降战术黄瓜", target: self, action: #selector(fireFreeCuke))
        cukeBtn.bezelStyle = .rounded
        cukeBtn.frame = NSRect(x: 22, y: 184, width: 196, height: 32)
        root.addSubview(cukeBtn)

        let burstAllBtn = NSButton(title: "🍃 全场植物齐放大招!", target: self, action: #selector(fireAllPlantFood))
        burstAllBtn.bezelStyle = .rounded
        burstAllBtn.frame = NSRect(x: 230, y: 184, width: 196, height: 32)
        root.addSubview(burstAllBtn)

        // Divider + Direct Stage Warp
        let warpTitle = NSTextField(labelWithString: "🚀 任意时空与 Boss 关卡直达（保留当前开启的作弊项）：")
        warpTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        warpTitle.textColor = .systemCyan
        warpTitle.frame = NSRect(x: 24, y: 142, width: 402, height: 22)
        root.addSubview(warpTitle)

        eraPopup = NSPopUpButton(frame: NSRect(x: 22, y: 104, width: 178, height: 30), pullsDown: false)
        for era in EraID.allCases {
            eraPopup.addItem(withTitle: "\(era.chineseTitle) (\(era.yearLabel))")
        }
        root.addSubview(eraPopup)

        stagePopup = NSPopUpButton(frame: NSRect(x: 208, y: 104, width: 120, height: 30), pullsDown: false)
        for s in 1...6 {
            stagePopup.addItem(withTitle: s == 6 ? "第 6 关 · 僵王Boss" : "第 \(s) 关")
        }
        root.addSubview(stagePopup)

        let warpBtn = NSButton(title: "立即穿越!", target: self, action: #selector(performWarp))
        warpBtn.bezelStyle = .rounded
        warpBtn.keyEquivalent = "\r"
        warpBtn.frame = NSRect(x: 336, y: 103, width: 92, height: 32)
        root.addSubview(warpBtn)

        let enableAllBtn = NSButton(title: "🔥 一键全开爽玩模式", target: self, action: #selector(enableAllCheats))
        enableAllBtn.bezelStyle = .rounded
        enableAllBtn.frame = NSRect(x: 22, y: 54, width: 196, height: 32)
        root.addSubview(enableAllBtn)

        let resetBtn = NSButton(title: "↺ 关闭全部作弊项 (⌘0)", target: self, action: #selector(disableAllCheats))
        resetBtn.bezelStyle = .rounded
        resetBtn.frame = NSRect(x: 230, y: 54, width: 196, height: 32)
        root.addSubview(resetBtn)

        statusLabel = NSTextField(labelWithString: "状态：纯净单机平衡模式")
        statusLabel.font = .systemFont(ofSize: 12, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.frame = NSRect(x: 24, y: 18, width: 402, height: 22)
        root.addSubview(statusLabel)
    }

    public func syncFromEngine() {
        let t = engine.trainer
        cbInfiniteSun.state   = t.infiniteSun ? .on : .off
        cbInfiniteCoins.state = t.infiniteCoins ? .on : .off
        cbInfiniteGems.state  = t.infiniteGems ? .on : .off
        cbInfinitePF.state    = t.infinitePlantFood ? .on : .off
        cbNoCooldown.state    = t.noSeedCooldown ? .on : .off
        cbUnlockAll.state     = t.unlockAllWorlds ? .on : .off
        cbMaxTier5.state      = t.allPlantsMaxTier ? .on : .off
        cbInvincible.state    = t.invinciblePlants ? .on : .off
        cbOneHitKill.state    = t.oneHitKill ? .on : .off
        speedSegment.selectedSegment = max(0, min(2, t.speedMultiplier - 1))

        eraPopup.selectItem(at: engine.stage.era.index)
        stagePopup.selectItem(at: max(0, min(5, engine.stage.stageNumber - 1)))

        statusLabel.stringValue = "当前关卡：\(engine.stage.displayCode)  |  状态：\(t.hasAnyActiveCheat ? "实时作弊已生效" : "纯净单机默认平衡")"
    }

    @objc private func toggleCheats() {
        var t = engine.trainer
        t.infiniteSun = (cbInfiniteSun.state == .on)
        t.infiniteCoins = (cbInfiniteCoins.state == .on)
        t.infiniteGems = (cbInfiniteGems.state == .on)
        t.infinitePlantFood = (cbInfinitePF.state == .on)
        t.noSeedCooldown = (cbNoCooldown.state == .on)
        t.unlockAllWorlds = (cbUnlockAll.state == .on)
        t.allPlantsMaxTier = (cbMaxTier5.state == .on)
        t.invinciblePlants = (cbInvincible.state == .on)
        t.oneHitKill = (cbOneHitKill.state == .on)
        engine.trainer = t
        syncFromEngine()
        onStateChanged()
    }

    @objc private func changeSpeed() {
        engine.trainer.speedMultiplier = speedSegment.selectedSegment + 1
        syncFromEngine()
        onStateChanged()
    }

    @objc private func enableAllCheats() {
        var t = engine.trainer
        t.infiniteSun = true
        t.infiniteCoins = true
        t.infiniteGems = true
        t.infinitePlantFood = true
        t.noSeedCooldown = true
        t.unlockAllWorlds = true
        t.allPlantsMaxTier = true
        t.invinciblePlants = true
        t.oneHitKill = true
        engine.trainer = t
        syncFromEngine()
        onStateChanged()
    }

    @objc private func disableAllCheats() {
        engine.trainer.disableAll()
        syncFromEngine()
        onStateChanged()
    }

    @objc private func fireFreeCuke() {
        let saved = engine.trainer.infiniteCoins
        engine.trainer.infiniteCoins = true
        _ = engine.activateTacticalPowerUp(.tacticalCuke)
        engine.trainer.infiniteCoins = saved
        onStateChanged()
    }

    @objc private func fireAllPlantFood() {
        let ids = engine.plants.filter { !$0.isSheep }.map(\.id)
        for pid in ids {
            engine.executePlantUltimate(plantID: pid, allowPowerTileCascade: false, isFreeTierProc: true)
        }
        onStateChanged()
    }

    @objc private func performWarp() {
        let eras = EraID.allCases
        let eIdx = max(0, min(eras.count - 1, eraPopup.indexOfSelectedItem))
        let sNum = max(1, min(6, stagePopup.indexOfSelectedItem + 1))
        onStageWarp(eras[eIdx], sNum)
        syncFromEngine()
    }
}
