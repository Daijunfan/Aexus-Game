import Foundation
import CoreGraphics
import AppKit
import ImageIO
import PvZHybridCore
import PvZHybridStorage

public enum ScreenRoute: String, Sendable, Equatable {
    case mainMenu
    case stageSelect
    case seedChooser
    case battle
    case almanac
    case shop
}

public struct InteractiveHitZone: Sendable {
    public var id: String
    public var rect: CGRect
    public init(id: String, rect: CGRect) {
        self.id = id
        self.rect = rect
    }
}

public final class HybridBoardRenderer: @unchecked Sendable {
    public static let baseWidth: CGFloat = 1040
    public static let baseHeight: CGFloat = 680

    private let pak = PopCapPakLoader.shared
    private let synth = HybridSpriteSynthesizer.shared
    private var preScaledSceneBG: [String: CGImage] = [:]

    public init() {}

    private func cachedBattleBG(for scene: LawnSceneKind, viewportSize: CGSize) -> CGImage? {
        let pw = max(1040, Int(viewportSize.width.rounded()))
        let ph = max(680, Int(viewportSize.height.rounded()))
        let key = "\(scene.rawValue)_\(pw)x\(ph)"
        if let hit = preScaledSceneBG[key] { return hit }
        guard let raw = pak.image(at: StageCatalog.bgPath(for: scene)) else { return nil }

        // First composite 1400x600 PopCap backdrop + authentic Pool water texture in top-down 1400x600 space
        let cs = CGColorSpaceCreateDeviceRGB()
        var masterBG = raw
        if scene == .pool || scene == .fog {
            if let comp = CGContext(data: nil, width: 1400, height: 600, bitsPerComponent: 8, bytesPerRow: 1400 * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                comp.interpolationQuality = .high
                comp.translateBy(x: 0, y: 600)
                comp.scaleBy(x: 1, y: -1)
                HybridSpriteSynthesizer.drawPartUpright(comp, raw, in: CGRect(x: 0, y: 0, width: 1400, height: 600))
                // Fill any white cutout margin and composite exact PopCap PoolEffectDraw water at (254, 278, 720, 159)
                let baseKey = scene == .fog ? "images/pool_night.jpg" : "images/pool.jpg"
                if let water = pak.image(at: baseKey) {
                    HybridSpriteSynthesizer.drawPartUpright(comp, water, in: CGRect(x: 248, y: 274, width: 732, height: 168))
                    HybridSpriteSynthesizer.drawPartUpright(comp, water, in: CGRect(x: 254, y: 278, width: 720, height: 159))
                }
                if let built = comp.makeImage() {
                    masterBG = built
                }
            }
        }

        // Pre-scale directly to exact viewport pixel size (1040x680 or 2080x1360) for 1:1 blit at 120Hz+
        guard let c = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
            return masterBG
        }
        c.interpolationQuality = .high
        c.translateBy(x: 0, y: CGFloat(ph))
        c.scaleBy(x: CGFloat(pw) / Self.baseWidth, y: -CGFloat(ph) / Self.baseHeight)
        // Dark turf fill behind HUD strips + exact PopCap lawn alignment: u=[260..980] -> x=[184..940], v=[0..600] -> y=[36..648]
        c.setFillColor(CGColor(red: 0.08, green: 0.12, blue: 0.06, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        HybridSpriteSynthesizer.drawPartUpright(c, masterBG, in: CGRect(x: -89, y: 36, width: 1470, height: 612))
        let img = c.makeImage() ?? masterBG
        preScaledSceneBG[key] = img
        return img
    }

    // Board grid metrics in 1040x680 logical space (exact 1:1 mapping of PopCap GridToPixelX / GridToPixelY!)
    public func gridRect(for scene: LawnSceneKind) -> CGRect {
        if scene == .pool || scene == .fog {
            return CGRect(x: 184, y: 118, width: 756, height: 520.2) // 9 cols x 84, 6 rows x 86.7
        } else if scene.isRoof {
            return CGRect(x: 184, y: 108, width: 756, height: 433.5) // 9 cols x 84, 5 flat roof rows x 86.7 (+ left slope)
        } else {
            return CGRect(x: 184, y: 118, width: 756, height: 510.0) // 9 cols x 84, 5 rows x 102.0
        }
    }

    public func roofSlopeOffsetY(for scene: LawnSceneKind, colX: Double) -> CGFloat {
        guard scene.isRoof else { return 0 }
        if colX < 4.5 {
            return CGFloat(4.5 - max(0, colX)) * 20.4
        }
        return 0
    }

    public func boardCell(at point: CGPoint, scene: LawnSceneKind) -> (row: Int, col: Int)? {
        let g = gridRect(for: scene)
        guard point.x >= g.minX && point.x < g.maxX else { return nil }
        let col = Int((point.x - g.minX) / (g.width / 9.0))
        guard col >= 0 && col < 9 else { return nil }
        let slope = roofSlopeOffsetY(for: scene, colX: Double(col) + 0.5)
        let adjY = point.y - slope
        guard adjY >= g.minY && adjY < g.maxY else { return nil }
        let rows = scene.rowCount
        let row = Int((adjY - g.minY) / (g.height / CGFloat(rows)))
        guard row >= 0 && row < rows else { return nil }
        return (row, col)
    }

    // MARK: - Top-Level Render Entry

    @discardableResult
    public func renderFrame(
        in ctx: CGContext,
        viewportSize: CGSize,
        route: ScreenRoute,
        engine: HybridSimulationEngine,
        profile: PlayerProfileSnapshot,
        selectedModeFilter: GameModeKind = .adventure,
        selectedSeedSlot: Int? = nil,
        shovelSelected: Bool = false,
        cobAimingActive: Bool = false,
        hoverPoint: CGPoint? = nil,
        chooserSelection: [HybridPlantID] = [],
        almanacShowingZombies: Bool = false,
        almanacSelectedPlant: HybridPlantID = .peaSunflower,
        almanacSelectedZombie: HybridZombieID = .zomboniGargantuar,
        uiAnimTime: Double = 0
    ) -> [InteractiveHitZone] {
        var zones: [InteractiveHitZone] = []

        ctx.saveGState()
        ctx.interpolationQuality = route == .battle ? .low : .high
        // Top-down logical 1040x680 coordinate space
        ctx.translateBy(x: 0, y: viewportSize.height)
        ctx.scaleBy(
            x: viewportSize.width / Self.baseWidth,
            y: -viewportSize.height / Self.baseHeight
        )

        switch route {
        case .mainMenu:
            drawMainMenu(ctx: ctx, engine: engine, profile: profile, animTime: uiAnimTime, zones: &zones)
        case .stageSelect:
            drawStageSelectScreen(ctx: ctx, mode: selectedModeFilter, profile: profile, cheats: engine.cheats, zones: &zones)
        case .seedChooser:
            drawSeedChooserScreen(ctx: ctx, engine: engine, profile: profile, selected: chooserSelection, zones: &zones)
        case .battle:
            drawBattleScreen(
                ctx: ctx, viewportSize: viewportSize, engine: engine,
                selectedSeedSlot: selectedSeedSlot,
                shovelSelected: shovelSelected,
                cobAimingActive: cobAimingActive,
                hoverPoint: hoverPoint,
                zones: &zones
            )
        case .almanac:
            drawAlmanacScreen(
                ctx: ctx,
                showingZombies: almanacShowingZombies,
                selectedPlant: almanacSelectedPlant,
                selectedZombie: almanacSelectedZombie,
                animTime: uiAnimTime,
                zones: &zones
            )
        case .shop:
            drawShopScreen(ctx: ctx, engine: engine, profile: profile, animTime: uiAnimTime, zones: &zones)
        }

        ctx.restoreGState()
        return zones
    }

    // MARK: - 1. Main Menu Screen

    private func drawMainMenu(
        ctx: CGContext,
        engine: HybridSimulationEngine,
        profile: PlayerProfileSnapshot,
        animTime: Double,
        zones: inout [InteractiveHitZone]
    ) {
        if let bg = pak.image(at: "images/background1.jpg") {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: -140, y: 0, width: 1320, height: 680))
        } else {
            ctx.setFillColor(CGColor(red: 0.16, green: 0.42, blue: 0.14, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        }

        // Subtle atmospheric vignette so tombstone & title pop crisply
        let cs = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(red: 0.04, green: 0.08, blue: 0.03, alpha: 0.15),
                CGColor(red: 0.03, green: 0.05, blue: 0.02, alpha: 0.68)
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 240, y: 340), end: CGPoint(x: 980, y: 340), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }

        // Showcase animated Hybrid Heroes & Zombies on left lawn!
        let showcasePlants: [(HybridPlantID, CGFloat, CGFloat)] = [
            (.peaSunflower, 86, 215),
            (.burgerShooter, 205, 220),
            (.torchNut, 326, 224),
            (.iceCattail, 92, 355),
            (.goldenMelonPult, 206, 355),
            (.frostTallNut, 328, 342),
            (.doomCobCannon, 108, 492),
            (.caishenMarigold, 236, 492),
            (.supremeVipNut, 344, 486)
        ]
        for (idx, (pid, px, py)) in showcasePlants.enumerated() {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.34))
            ctx.fillEllipse(in: CGRect(x: px + 18, y: py + 86, width: 70, height: 20))
            if let img = synth.plantFrame(for: pid, phase: animTime + Double(idx) * 0.35) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, img, in: CGRect(x: px, y: py, width: 106, height: 106))
            }
        }

        // Showcase Hybrid Zombies approaching on mid-lawn
        let showcaseZombies: [(HybridZombieID, CGFloat, CGFloat)] = [
            (.coneheadPeaZombie, 428, 220),
            (.blindBoxZombie, 444, 356),
            (.zomboniGargantuar, 405, 456)
        ]
        for (idx, (zid, zx, zy)) in showcaseZombies.enumerated() {
            let size: CGFloat = zid == .zomboniGargantuar ? 156 : 124
            if let zimg = synth.zombieFrame(for: zid, phase: animTime + Double(idx) * 0.4, hasHelmet: true, hasShield: true, isChilled: false, isHypnotized: false) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, zimg, in: CGRect(x: zx, y: zy, width: size, height: size))
            }
        }

        // Top Wooden Title Banner
        let headerRect = CGRect(x: 42, y: 24, width: 510, height: 132)
        drawOrnatePanel(ctx, rect: headerRect, fill: CGColor(red: 0.22, green: 0.13, blue: 0.05, alpha: 0.92), border: CGColor(red: 1.0, green: 0.82, blue: 0.22, alpha: 1))
        if let pvzLogo = pak.image(at: "images/PvZ_Logo.jpg") {
            HybridSpriteSynthesizer.drawPartUpright(ctx, pvzLogo, in: CGRect(x: 56, y: 34, width: 170, height: 80), alpha: 0.92)
        }
        synth.drawTextTopDown(ctx, text: "植物大战僵尸：杂交版", rect: CGRect(x: 236, y: 38, width: 300, height: 42), font: .systemFont(ofSize: 28, weight: .black), color: NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.28, alpha: 1))
        synth.drawTextTopDown(ctx, text: "PvZ Hybrid · 潜艇伟伟迷风格 macOS 原生典藏版", rect: CGRect(x: 236, y: 80, width: 305, height: 24), font: .systemFont(ofSize: 13.5, weight: .bold), color: NSColor(calibratedRed: 0.72, green: 0.96, blue: 0.56, alpha: 1))
        synth.drawTextTopDown(ctx, text: "40款双效杂交植物 · 22款复合僵尸 · 120Hz 丝滑帧率 · 免重启实时修改器", rect: CGRect(x: 60, y: 120, width: 480, height: 22), font: .systemFont(ofSize: 12.5, weight: .semibold), color: NSColor(calibratedWhite: 0.92, alpha: 1))

        // Player Wallet & Progress Bar
        let walletRect = CGRect(x: 42, y: 616, width: 510, height: 44)
        drawOrnatePanel(ctx, rect: walletRect, fill: CGColor(red: 0.10, green: 0.16, blue: 0.08, alpha: 0.90), border: CGColor(red: 0.48, green: 0.78, blue: 0.30, alpha: 0.9))
        let unlockedCount = engine.cheats.unlockAllGoldCards ? HybridPlantID.allCases.count : profile.unlockedPlants.count
        let walletStr = "💰 金币: \(engine.coins)    💎 蓝钻: \(engine.diamonds)    🌿 已解锁图鉴: \(unlockedCount)/\(HybridPlantID.allCases.count)    🚩 无尽纪录: \(profile.endlessBestFlags) 旗"
        synth.drawTextTopDown(ctx, text: walletStr, rect: CGRect(x: 56, y: 627, width: 486, height: 24), font: .monospacedDigitSystemFont(ofSize: 13, weight: .bold), color: .white)

        // Right Classic Stone Tombstone Mode Selector Column
        let rightPanel = CGRect(x: 594, y: 26, width: 412, height: 632)
        drawOrnatePanel(ctx, rect: rightPanel, fill: CGColor(red: 0.16, green: 0.18, blue: 0.21, alpha: 0.94), border: CGColor(red: 0.62, green: 0.68, blue: 0.74, alpha: 0.95))
        synth.drawTextTopDown(ctx, text: "选择杂交玩法模式", rect: CGRect(x: 614, y: 42, width: 372, height: 32), font: .systemFont(ofSize: 22, weight: .black), color: .white, align: .center)

        let menuItems: [(String, String, String, CGColor)] = [
            ("menu_adventure", "🌻 杂交冒险模式（25关全场景战役）", "白天 · 黑夜 · 泳池 · 浓雾 · 屋顶决战僵王", CGColor(red: 0.25, green: 0.62, blue: 0.18, alpha: 1)),
            ("menu_challenge", "🏆 金卡专属挑战（8大王牌试炼）", "挑战过关解锁汉堡王、毁灭加农炮、财神金盏花", CGColor(red: 0.76, green: 0.52, blue: 0.08, alpha: 1)),
            ("menu_blindbox", "🎁 随机植物盲盒（4大惊喜狂欢）", "开局全靠礼盒机，盲盒植物硬刚盲盒僵尸海！", CGColor(red: 0.68, green: 0.18, blue: 0.56, alpha: 1)),
            ("menu_endless", "🌊 泳池无尽生存（极限阵型大考）", "无限尸潮波次膨胀，红眼巨人与冰车军团试金石", CGColor(red: 0.14, green: 0.48, blue: 0.74, alpha: 1)),
            ("menu_almanac", "📖 杂交博物图鉴（40植物 + 22僵尸）", "完整亲本配方、双特性机制与精准战斗数值", CGColor(red: 0.46, green: 0.32, blue: 0.16, alpha: 1)),
            ("menu_shop", "🛒 戴夫金钻商店（解锁金卡与钻卡）", "使用战斗掉落金币与蓝钻兑换至臻神卡", CGColor(red: 0.18, green: 0.54, blue: 0.48, alpha: 1)),
            ("menu_trainer", "⚡ 免重启修改器 & 自由选关台 (⌘K)", "无限阳光/无冷却/秒杀/无敌/倍速/全关卡直达", CGColor(red: 0.78, green: 0.22, blue: 0.16, alpha: 1))
        ]

        for (i, item) in menuItems.enumerated() {
            let btnRect = CGRect(x: 618, y: 86 + CGFloat(i) * 78, width: 364, height: 66)
            drawOrnatePanel(ctx, rect: btnRect, fill: item.3, border: CGColor(red: 1, green: 0.94, blue: 0.72, alpha: 0.85), radius: 12)
            synth.drawTextTopDown(ctx, text: item.1, rect: CGRect(x: btnRect.minX + 16, y: btnRect.minY + 10, width: btnRect.width - 32, height: 24), font: .systemFont(ofSize: 16.5, weight: .heavy), color: .white)
            synth.drawTextTopDown(ctx, text: item.2, rect: CGRect(x: btnRect.minX + 16, y: btnRect.minY + 37, width: btnRect.width - 32, height: 18), font: .systemFont(ofSize: 12.0, weight: .medium), color: NSColor(calibratedWhite: 0.93, alpha: 1))
            zones.append(InteractiveHitZone(id: item.0, rect: btnRect))
        }
    }

    // MARK: - 2. Stage Select Screen

    private func drawStageSelectScreen(
        ctx: CGContext,
        mode: GameModeKind,
        profile: PlayerProfileSnapshot,
        cheats: LiveCheatState,
        zones: inout [InteractiveHitZone]
    ) {
        if let bg = pak.image(at: "images/Challenge_Background.jpg") {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        } else {
            ctx.setFillColor(CGColor(red: 0.14, green: 0.12, blue: 0.22, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        }

        // Mode switcher tabs at top
        drawTopNavBar(ctx: ctx, title: "\(mode.displayName) · 自由选关", backID: "nav_main_menu", zones: &zones)

        let tabs: [(GameModeKind, String)] = [
            (.adventure, "冒险 25关"),
            (.challenge, "金卡挑战 8关"),
            (.blindBox, "随机盲盒 4关"),
            (.endless, "泳池无尽")
        ]
        for (ti, (m, label)) in tabs.enumerated() {
            let r = CGRect(x: 560 + CGFloat(ti) * 112, y: 18, width: 104, height: 36)
            let active = (m == mode)
            drawOrnatePanel(
                ctx, rect: r,
                fill: active ? CGColor(red: 0.88, green: 0.58, blue: 0.10, alpha: 1) : CGColor(red: 0.20, green: 0.22, blue: 0.28, alpha: 0.9),
                border: CGColor(red: 1, green: 0.9, blue: 0.4, alpha: active ? 1 : 0.4), radius: 8
            )
            synth.drawTextTopDown(ctx, text: label, rect: r.offsetBy(dx: 0, dy: 8), font: .systemFont(ofSize: 13, weight: .bold), color: .white, align: .center)
            zones.append(InteractiveHitZone(id: "mode_tab:\(m.rawValue)", rect: r))
        }

        let stages: [StageDefinition]
        switch mode {
        case .adventure: stages = StageCatalog.adventureStages
        case .challenge: stages = StageCatalog.challengeStages
        case .blindBox: stages = StageCatalog.blindBoxStages
        default: stages = [StageCatalog.endlessStage]
        }

        let cols = mode == .adventure ? 5 : 4
        let cardW: CGFloat = mode == .adventure ? 186 : 232
        let cardH: CGFloat = mode == .adventure ? 104 : 158
        let gapX: CGFloat = 14
        let gapY: CGFloat = 12
        let startX: CGFloat = 34
        let startY: CGFloat = 76

        for (idx, st) in stages.enumerated() {
            let c = idx % cols
            let r = idx / cols
            let rect = CGRect(
                x: startX + CGFloat(c) * (cardW + gapX),
                y: startY + CGFloat(r) * (cardH + gapY),
                width: cardW, height: cardH
            )
            let cleared = profile.completedStageIDs.contains(st.id)
            let sceneFill: CGColor
            switch st.scene {
            case .day: sceneFill = CGColor(red: 0.20, green: 0.48, blue: 0.16, alpha: 0.94)
            case .night: sceneFill = CGColor(red: 0.18, green: 0.16, blue: 0.34, alpha: 0.94)
            case .pool: sceneFill = CGColor(red: 0.12, green: 0.44, blue: 0.56, alpha: 0.94)
            case .fog: sceneFill = CGColor(red: 0.22, green: 0.30, blue: 0.38, alpha: 0.94)
            case .roof: sceneFill = CGColor(red: 0.54, green: 0.26, blue: 0.16, alpha: 0.94)
            case .boss: sceneFill = CGColor(red: 0.46, green: 0.12, blue: 0.26, alpha: 0.96)
            }
            let border = cleared
                ? CGColor(red: 1.0, green: 0.86, blue: 0.22, alpha: 1.0)
                : CGColor(red: 0.78, green: 0.84, blue: 0.78, alpha: 0.75)

            drawOrnatePanel(ctx, rect: rect, fill: sceneFill, border: border, radius: 10)
            let badge = cleared ? "✅ \(st.code)" : st.code
            synth.drawTextTopDown(ctx, text: "\(badge) · \(st.scene.displayName)", rect: CGRect(x: rect.minX + 10, y: rect.minY + 8, width: rect.width - 20, height: 18), font: .systemFont(ofSize: 12, weight: .black), color: NSColor(calibratedRed: 1, green: 0.92, blue: 0.42, alpha: 1))
            synth.drawTextTopDown(ctx, text: st.titleZh, rect: CGRect(x: rect.minX + 10, y: rect.minY + 28, width: rect.width - 20, height: 22), font: .systemFont(ofSize: 13.5, weight: .heavy), color: .white)
            synth.drawTextTopDown(ctx, text: st.subtitleZh, rect: CGRect(x: rect.minX + 10, y: rect.minY + 52, width: rect.width - (st.rewardPlant != nil ? 62 : 16), height: 42), font: .systemFont(ofSize: 11.0, weight: .medium), color: NSColor(calibratedWhite: 0.90, alpha: 1))

            if let reward = st.rewardPlant, let icon = synth.plantFrame(for: reward, phase: 0.2) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, icon, in: CGRect(x: rect.maxX - 54, y: rect.maxY - 54, width: 48, height: 48))
            }
            zones.append(InteractiveHitZone(id: "pick_stage:\(st.id)", rect: rect))
        }
    }

    // MARK: - 3. Seed Chooser Screen

    private func drawSeedChooserScreen(
        ctx: CGContext,
        engine: HybridSimulationEngine,
        profile: PlayerProfileSnapshot,
        selected: [HybridPlantID],
        zones: inout [InteractiveHitZone]
    ) {
        if let bg = pak.image(at: StageCatalog.bgPath(for: engine.stage.scene)) {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: -180, y: 0, width: 1400, height: 680))
        }
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
        ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))

        // Top chosen SeedBank bar
        let barRect = CGRect(x: 24, y: 14, width: 820, height: 92)
        drawOrnatePanel(ctx, rect: barRect, fill: CGColor(red: 0.34, green: 0.20, blue: 0.08, alpha: 0.96), border: CGColor(red: 0.85, green: 0.66, blue: 0.28, alpha: 1))
        let headerTitle = engine.isAwaitingEndlessReseed
            ? "🌊 无尽第 \(engine.currentEndlessFlags) 旗保阵重选卡 (\(selected.count)/\(HybridSimulationEngine.maxSeedBankSlots)) · 全场植物与阳光 100% 保留"
            : "出战卡槽 (\(selected.count)/\(HybridSimulationEngine.maxSeedBankSlots)) · \(engine.stage.code) \(engine.stage.titleZh)"
        synth.drawTextTopDown(ctx, text: headerTitle, rect: CGRect(x: 38, y: 20, width: 780, height: 20), font: .systemFont(ofSize: 13, weight: .heavy), color: NSColor(calibratedRed: 1, green: 0.92, blue: 0.48, alpha: 1))

        for i in 0..<HybridSimulationEngine.maxSeedBankSlots {
            let slotRect = CGRect(x: 36 + CGFloat(i) * 78, y: 42, width: 72, height: 58)
            ctx.setFillColor(CGColor(red: 0.14, green: 0.09, blue: 0.04, alpha: 0.85))
            ctx.fill(slotRect)
            if i < selected.count {
                let pid = selected[i]
                drawMiniSeedCard(ctx: ctx, plantID: pid, rect: slotRect, costOverride: HybridCatalog.plant(pid).sunCost, cooldownRatio: 0, affordable: true, highlighted: false)
                zones.append(InteractiveHitZone(id: "chooser_remove:\(pid.rawValue)", rect: slotRect))
            }
        }

        // Start Rocking & Smart Fill buttons
        let startBtn = CGRect(x: 860, y: 14, width: 156, height: 46)
        drawOrnatePanel(ctx, rect: startBtn, fill: CGColor(red: 0.22, green: 0.68, blue: 0.18, alpha: 1), border: CGColor(red: 1, green: 0.95, blue: 0.55, alpha: 1), radius: 10)
        let startTitle = engine.isAwaitingEndlessReseed ? "🚀 保阵续战!" : "🚀 摇滚开战!"
        synth.drawTextTopDown(ctx, text: startTitle, rect: startBtn.offsetBy(dx: 0, dy: 12), font: .systemFont(ofSize: 16, weight: .black), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "chooser_start", rect: startBtn))

        let autoBtn = CGRect(x: 860, y: 64, width: 156, height: 40)
        drawOrnatePanel(ctx, rect: autoBtn, fill: CGColor(red: 0.72, green: 0.48, blue: 0.10, alpha: 1), border: CGColor(red: 1, green: 0.88, blue: 0.42, alpha: 0.9), radius: 8)
        synth.drawTextTopDown(ctx, text: "✨ 智能推荐配卡", rect: autoBtn.offsetBy(dx: 0, dy: 10), font: .systemFont(ofSize: 13, weight: .bold), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "chooser_autofill", rect: autoBtn))

        // 40 Hybrid Plants Grid (8 cols x 5 rows)
        let panelRect = CGRect(x: 24, y: 116, width: 992, height: 548)
        drawOrnatePanel(ctx, rect: panelRect, fill: CGColor(red: 0.24, green: 0.14, blue: 0.06, alpha: 0.95), border: CGColor(red: 0.78, green: 0.56, blue: 0.22, alpha: 0.95))

        let unlocked = engine.cheats.unlockAllGoldCards ? Set(HybridPlantID.allCases) : profile.unlockedPlants.union(HybridCatalog.starterUnlockedPlants)
        for (idx, spec) in HybridCatalog.allPlants.enumerated() {
            let c = idx % 8
            let r = idx / 8
            let cardRect = CGRect(x: 38 + CGFloat(c) * 121, y: 128 + CGFloat(r) * 106, width: 112, height: 98)
            let isUnlocked = unlocked.contains(spec.id)
            let alreadyPicked = selected.contains(spec.id)
            drawMiniSeedCard(
                ctx: ctx, plantID: spec.id, rect: cardRect,
                costOverride: spec.sunCost,
                cooldownRatio: (!isUnlocked || alreadyPicked) ? 0.65 : 0.0,
                affordable: isUnlocked && !alreadyPicked,
                highlighted: alreadyPicked
            )
            if !isUnlocked {
                synth.drawTextTopDown(ctx, text: "🔒未解锁", rect: CGRect(x: cardRect.minX, y: cardRect.midY - 10, width: cardRect.width, height: 20), font: .systemFont(ofSize: 12, weight: .black), color: .systemYellow, align: .center)
            }
            if isUnlocked {
                zones.append(InteractiveHitZone(id: "chooser_toggle:\(spec.id.rawValue)", rect: cardRect))
            }
        }
    }

    // MARK: - 4. Battle Screen (120Hz High-Fidelity PopCap Lawn + Hybrid Action)

    private func drawBattleScreen(
        ctx: CGContext,
        viewportSize: CGSize,
        engine: HybridSimulationEngine,
        selectedSeedSlot: Int?,
        shovelSelected: Bool,
        cobAimingActive: Bool,
        hoverPoint: CGPoint?,
        zones: inout [InteractiveHitZone]
    ) {
        let scene = engine.stage.scene
        // 1. Original PopCap Lawn + Pool Background pre-scaled 1:1 for 120Hz+ zero-overhead blit!
        if let bg = cachedBattleBG(for: scene, viewportSize: viewportSize) {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        } else {
            ctx.setFillColor(CGColor(red: 0.22, green: 0.56, blue: 0.18, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        }

        let gRect = gridRect(for: scene)
        let cellW = gRect.width / 9.0
        let cellH = gRect.height / CGFloat(scene.rowCount)

        // Authentic PopCap Pool caustic shimmer inside water basin (y: 319..481)
        if scene == .pool || scene == .fog {
            let drift = CGFloat(sin(engine.elapsedTime * 1.8)) * 10.0
            let waveAlpha = CGFloat(scene == .fog ? 0.10 : 0.18) + CGFloat(0.04 * sin(engine.elapsedTime * 3.0))
            if let caustic = pak.image(at: "images/pool_caustic_effect.jpg") {
                ctx.saveGState()
                let basin = CGRect(x: 178, y: 320, width: 756, height: 162)
                ctx.clip(to: basin)
                ctx.setBlendMode(.screen)
                for tileX in 0..<3 {
                    HybridSpriteSynthesizer.drawPartUpright(
                        ctx, caustic,
                        in: CGRect(x: 172 + CGFloat(tileX) * 256 + drift, y: 316, width: 256, height: 170),
                        alpha: waveAlpha
                    )
                }
                ctx.restoreGState()
            }
        }

        // Hover grid highlight when planting / shoveling / aiming Cob
        if let hoverPoint, let (hr, hc) = boardCell(at: hoverPoint, scene: scene) {
            let slopeY = roofSlopeOffsetY(for: scene, colX: Double(hc) + 0.5)
            let isTwinCobSeed: Bool = {
                guard let sIdx = selectedSeedSlot, sIdx < engine.seedSlots.count else { return false }
                return engine.seedSlots[sIdx].plantID == .doomCobCannon
            }()
            let spanW = isTwinCobSeed ? min(cellW * 2, gRect.maxX - (gRect.minX + CGFloat(hc) * cellW)) : cellW
            let hRect = CGRect(x: gRect.minX + CGFloat(hc) * cellW, y: gRect.minY + CGFloat(hr) * cellH + slopeY, width: spanW, height: cellH)
            let valid: Bool
            if let sIdx = selectedSeedSlot, sIdx < engine.seedSlots.count {
                valid = engine.canPlant(engine.seedSlots[sIdx].plantID, row: hr, col: hc)
            } else {
                valid = true
            }
            ctx.setFillColor(valid
                ? CGColor(red: 0.45, green: 1.0, blue: 0.35, alpha: 0.28)
                : CGColor(red: 1.0, green: 0.22, blue: 0.18, alpha: 0.32))
            ctx.fill(hRect.insetBy(dx: 2, dy: 2))
        }

        // 2. Render Lawn Cleaners (Mowers / Pool Cleaners / Roof Cleaners)
        for cleaner in engine.cleaners where !cleaner.consumed {
            let slopeY = roofSlopeOffsetY(for: scene, colX: cleaner.x)
            let cy = gRect.minY + CGFloat(cleaner.row) * cellH + slopeY + cellH * 0.12
            let cx = gRect.minX + CGFloat(cleaner.x) * cellW
            let cleanerImg: CGImage?
            switch cleaner.style {
            case .pool: cleanerImg = pak.image(at: "images/icon_poolcleaner.png") ?? pak.image(at: "reanim/PoolCleaner_body.png")
            case .roof: cleanerImg = pak.image(at: "images/icon_roofcleaner.png")
            case .lawn: cleanerImg = pak.image(at: "reanim/LawnMower_body.png")
            }
            if let cleanerImg {
                HybridSpriteSynthesizer.drawPartUpright(ctx, cleanerImg, in: CGRect(x: cx, y: cy, width: 66, height: 58))
            }
        }

        // 3. Row-by-row depth-sorted rendering of Terrain Hazards, Multi-layer Hybrid Plants, and Hybrid Zombies
        for r in 0..<scene.rowCount {
            for c in 0..<9 {
                let cell = engine.cells[r][c]
                let slopeY = roofSlopeOffsetY(for: scene, colX: Double(c) + 0.5)
                let cellRect = CGRect(
                    x: gRect.minX + CGFloat(c) * cellW,
                    y: gRect.minY + CGFloat(r) * cellH + slopeY,
                    width: cellW, height: cellH
                )

                // Authentic PopCap Doom Crater (25s bare-soil Hypno Doom-shroom crater)
                if cell.craterTimer > 0 {
                    let craterKey = scene.isRoof ? "images/crater_roof_center.png" : (cell.craterTimer < 8.0 ? "images/crater_fading.png" : "images/crater.png")
                    let cAlpha = CGFloat(min(1.0, max(0.35, cell.craterTimer / 4.0)))
                    if let craterTex = pak.image(at: craterKey) ?? pak.image(at: "images/dirtsmall.png") {
                        HybridSpriteSynthesizer.drawPartUpright(
                            ctx, craterTex,
                            in: CGRect(x: cellRect.minX + 2, y: cellRect.minY + cellH * 0.30, width: cellW - 4, height: cellH * 0.62),
                            alpha: cAlpha
                        )
                    }
                }

                // Authentic PopCap Zomboni Ice Trail (images/ice.png + images/ice_cap.png)
                if cell.iceTrailTimer > 0 {
                    let iceAlpha = CGFloat(min(1.0, max(0.35, cell.iceTrailTimer / 3.0)))
                    let leftHasIce = (c > 0 && engine.cells[r][c - 1].iceTrailTimer > 0)
                    let iceRect = CGRect(x: cellRect.minX - 1, y: cellRect.minY + cellH * 0.20, width: cellW + 2, height: cellH * 0.72)
                    if let iceTex = pak.image(at: "images/ice.png") {
                        HybridSpriteSynthesizer.drawPartUpright(ctx, iceTex, in: iceRect, alpha: iceAlpha)
                    } else {
                        ctx.setFillColor(CGColor(red: 0.65, green: 0.92, blue: 1.0, alpha: 0.68))
                        ctx.fill(iceRect)
                    }
                    if !leftHasIce, let capTex = pak.image(at: "images/ice_cap.png") {
                        HybridSpriteSynthesizer.drawPartUpright(ctx, capTex, in: CGRect(x: cellRect.minX - 10, y: iceRect.minY, width: 24, height: iceRect.height), alpha: iceAlpha)
                    }
                }
                // Flame Carpet
                if cell.flameCarpetTimer > 0 {
                    HybridSpriteSynthesizer.drawPartUpright(
                        ctx, pak.image(at: "reanim/Torchwood_fire1a.png"),
                        in: CGRect(x: cellRect.minX + 6, y: cellRect.midY - 12, width: cellW - 12, height: cellH * 0.65),
                        alpha: 0.85
                    )
                }
                // Night Stone Grave (authentic PopCap Tombstones.jpg + Tombstone_mounds.png)
                if cell.hasGrave {
                    drawTombstone(ctx: ctx, in: cellRect, row: r, col: c)
                }

                // Ground contact shadow
                if cell.basePlant != nil || cell.mainPlant != nil || cell.outerPlant != nil || cell.floatingPlant != nil {
                    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.30))
                    ctx.fillEllipse(in: CGRect(x: cellRect.minX + 12, y: cellRect.maxY - 22, width: cellW - 24, height: 18))
                }

                // Base Plant (Pea Lily Pad / Pot Puff-shroom)
                if let base = cell.basePlant, let sprite = synth.plantFrame(for: base.plantID, phase: base.animPhase) {
                    HybridSpriteSynthesizer.drawPartUpright(ctx, sprite, in: CGRect(x: cellRect.minX - 6, y: cellRect.minY + 4, width: cellW + 12, height: cellH + 4))
                }

                // Main Hybrid Plant (1x2 Doom Cob Cannon renders across head+tail from head cell)
                if let main = cell.mainPlant, !main.isCobCannonTail, let sprite = synth.plantFrame(for: main.plantID, phase: main.animPhase) {
                    let yLift: CGFloat = cell.basePlant != nil ? -10 : -6
                    let flashAlpha: CGFloat = main.actionFlashTimer > 0 ? 1.0 : 0.98
                    let isTwinCob = (main.plantID == .doomCobCannon)
                    let drawRect = isTwinCob
                        ? CGRect(x: cellRect.minX - 6, y: cellRect.minY + yLift - 4, width: cellW * 2 + 12, height: cellH + 18)
                        : CGRect(x: cellRect.minX - 10, y: cellRect.minY + yLift, width: cellW + 20, height: cellH + 14)
                    HybridSpriteSynthesizer.drawPartUpright(
                        ctx, sprite, in: drawRect, alpha: flashAlpha,
                        tint: main.chillDebuffTimer > 0 ? CGColor(red: 0.3, green: 0.85, blue: 1, alpha: 1) : nil,
                        tintStrength: main.chillDebuffTimer > 0 ? 0.35 : 0
                    )
                    if main.plantID == .sunPotatoMine && !main.isArmed {
                        synth.drawTextTopDown(ctx, text: "⏳潜伏", rect: CGRect(x: cellRect.minX, y: cellRect.maxY - 20, width: cellW, height: 16), font: .systemFont(ofSize: 10, weight: .bold), color: .systemYellow, align: .center)
                    }
                    if main.hp < main.maxHP * 0.95 {
                        let hpWidth = isTwinCob ? (cellW * 2 - 36) : (cellW - 24)
                        drawMiniHPBar(ctx: ctx, x: cellRect.minX + (isTwinCob ? 18 : 12), y: cellRect.minY + 2, width: hpWidth, ratio: main.hp / max(1, main.maxHP), color: CGColor(red: 0.32, green: 0.94, blue: 0.28, alpha: 1))
                    }
                }

                // Layer 3: Outer Shield Plant (Sun Pumpkin Cactus)
                if let outer = cell.outerPlant, let sprite = synth.plantFrame(for: outer.plantID, phase: outer.animPhase) {
                    let oRect = CGRect(x: cellRect.minX - 10, y: cellRect.minY + 4, width: cellW + 20, height: cellH + 8)
                    HybridSpriteSynthesizer.drawPartUpright(ctx, sprite, in: oRect)
                }

                // Layer 4: Floating Companion Plant (Sun Bean — coexists with base + main + pumpkin!)
                if let floating = cell.floatingPlant, let sprite = synth.plantFrame(for: floating.plantID, phase: floating.animPhase) {
                    let sz: CGFloat = floating.isGrown ? 66 : 56
                    let bobY = CGFloat(sin(floating.animPhase * 1.4) * 3.0)
                    let fRect = CGRect(x: cellRect.minX + 6, y: cellRect.minY - 24 + bobY, width: sz, height: sz)
                    HybridSpriteSynthesizer.drawPartUpright(ctx, sprite, in: fRect)
                }
            }

            // Zombies in row `r` sorted left-to-right
            let rowZombies = engine.zombies.filter { $0.row == r }.sorted { $0.x > $1.x }
            for z in rowZombies {
                let slopeY = roofSlopeOffsetY(for: scene, colX: z.x)
                let zx = gRect.minX + CGFloat(z.x) * cellW
                let zy = gRect.minY + CGFloat(r) * cellH + slopeY

                if z.isUnderground {
                    HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/Zombie_digger_dirt.png") ?? pak.image(at: "images/dirtsmall.png"), in: CGRect(x: zx - 26, y: zy + cellH - 28, width: 56, height: 26))
                    continue
                }

                let isZomboss = (z.zombieID == .hybridZombossMech)
                let isGiant = (z.zombieID == .armoredGargantuar || z.zombieID == .zomboniGargantuar || z.zombieID == .redEyeGargantuar || isZomboss)
                let zw: CGFloat = isZomboss ? 290 : (isGiant ? 168 : 124)
                let zh: CGFloat = isZomboss ? 275 : (isGiant ? 172 : 132)
                let flyLift: CGFloat = z.isFlying ? -32 : (isZomboss ? 38 : 0)

                ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.30))
                ctx.fillEllipse(in: CGRect(x: zx - 28, y: zy + cellH - 18, width: 64, height: 16))

                let effectiveShield = z.zombieID == .frostBobsledSquad ? !z.isBobsledTrooper : (z.shieldHP > 0)
                if let zSprite = synth.zombieFrame(
                    for: z.zombieID, phase: z.animPhase,
                    hasHelmet: z.helmetHP > 0, hasShield: effectiveShield,
                    isChilled: z.chillTimer > 0 || z.freezeTimer > 0,
                    isHypnotized: z.isHypnotized
                ) {
                    ctx.saveGState()
                    let zRect = CGRect(x: zx - zw * 0.48, y: zy + cellH - zh + 10 + flyLift, width: zw, height: zh)
                    if z.isHypnotized || z.hasSurfaced {
                        // Flip horizontally when marching right!
                        ctx.translateBy(x: zRect.midX, y: zRect.midY)
                        ctx.scaleBy(x: -1, y: 1)
                        HybridSpriteSynthesizer.drawPartUpright(ctx, zSprite, in: CGRect(x: -zw * 0.5, y: -zh * 0.5, width: zw, height: zh))
                    } else {
                        HybridSpriteSynthesizer.drawPartUpright(
                            ctx, zSprite, in: zRect,
                            tint: z.hitFlashTimer > 0 ? CGColor(red: 1, green: 1, blue: 1, alpha: 1) : nil,
                            tintStrength: z.hitFlashTimer > 0 ? 0.45 : 0
                        )
                    }
                    ctx.restoreGState()

                    // Freeze Ice Trap overlay
                    if z.freezeTimer > 0 {
                        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/icetrap.png"), in: CGRect(x: zx - 32, y: zy + cellH - 46, width: 68, height: 48), alpha: 0.85)
                    }
                    // Butter stun splat on head
                    if z.butterTimer > 0 {
                        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Cornpult_butter_splat.png"), in: CGRect(x: zx - 22, y: zy - 6, width: 46, height: 34))
                    }

                    // Crisp HP bar on Giants, Boss, or damaged armored hybrids
                    if isGiant || z.totalRemainingHP < z.totalMaxHP * 0.98 {
                        let barColor = z.isHypnotized
                            ? CGColor(red: 0.96, green: 0.35, blue: 0.95, alpha: 1)
                            : CGColor(red: 1.0, green: 0.28, blue: 0.22, alpha: 1)
                        drawMiniHPBar(
                            ctx: ctx, x: zx - 28, y: zy + cellH - zh + 6 + flyLift,
                            width: isGiant ? 76 : 54,
                            ratio: z.totalRemainingHP / z.totalMaxHP,
                            color: barColor
                        )
                    }
                }
            }
        }

        // 4. Fog Layer on Fog Stages (respects Solar Plantern 5x5 reveal & Frost Blover clear!)
        if scene.hasFog && engine.fogBlownAwayTimer <= 0 {
            for r in 0..<scene.rowCount {
                for c in 5..<9 where engine.isCellFogged(row: r, col: c) {
                    let fRect = CGRect(
                        x: gRect.minX + CGFloat(c) * cellW - 22,
                        y: gRect.minY + CGFloat(r) * cellH - 18,
                        width: cellW + 46, height: cellH + 38
                    )
                    if let fogImg = pak.atlasCellImage(at: "images/fog_software.png", col: (r * 3 + c) % 8, row: 0, cols: 8, rows: 1) {
                        HybridSpriteSynthesizer.drawPartUpright(ctx, fogImg, in: fRect, alpha: 0.90)
                    } else {
                        ctx.setFillColor(CGColor(red: 0.82, green: 0.86, blue: 0.92, alpha: 0.82))
                        ctx.fillEllipse(in: fRect)
                    }
                }
            }
        }

        // 5. Projectiles & Effects
        drawProjectilesAndBursts(ctx: ctx, engine: engine, gRect: gRect, cellW: cellW, cellH: cellH)

        // 6. Collectibles (Sun, SmallSun, GiantSun, SilverCoin, GoldCoin, BlueDiamond)
        for item in engine.collectibles {
            let slopeY = roofSlopeOffsetY(for: scene, colX: item.x)
            let cx = gRect.minX + CGFloat(item.x) * cellW
            let cy = gRect.minY + CGFloat(item.y) * cellH + slopeY
            let flyX = item.collected ? cx + (46 - cx) * CGFloat(item.collectAnimProgress) : cx
            let flyY = item.collected ? cy + (36 - cy) * CGFloat(item.collectAnimProgress) : cy
            drawCollectible(ctx: ctx, kind: item.kind, center: CGPoint(x: flyX, y: flyY), time: engine.elapsedTime)
        }

        // 7. Top PopCap HUD: SeedBank, Shovel, Wallet, FlagMeter, Speed & Trainer Controls
        drawBattleHUD(
            ctx: ctx, engine: engine,
            selectedSeedSlot: selectedSeedSlot,
            shovelSelected: shovelSelected,
            cobAimingActive: cobAimingActive,
            zones: &zones
        )

        // 8. Dramatic Wave / Outcome Banner
        if engine.bannerTimer > 0 && !engine.bannerMessage.isEmpty {
            let bRect = CGRect(x: 260, y: 312, width: 560, height: 58)
            drawOrnatePanel(ctx, rect: bRect, fill: CGColor(red: 0.12, green: 0.06, blue: 0.04, alpha: 0.88), border: CGColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 0.95), radius: 14)
            synth.drawTextTopDown(ctx, text: engine.bannerMessage, rect: bRect.offsetBy(dx: 0, dy: 14), font: .systemFont(ofSize: 22, weight: .black), color: NSColor(calibratedRed: 1, green: 0.90, blue: 0.30, alpha: 1), align: .center)
        }

        if engine.outcome != .ongoing {
            drawOutcomeOverlay(ctx: ctx, engine: engine, zones: &zones)
        }
    }

    private func drawProjectilesAndBursts(
        ctx: CGContext,
        engine: HybridSimulationEngine,
        gRect: CGRect,
        cellW: CGFloat,
        cellH: CGFloat
    ) {
        for p in engine.projectiles {
            let slopeY = roofSlopeOffsetY(for: engine.stage.scene, colX: p.x)
            let px = gRect.minX + CGFloat(p.x) * cellW
            let py = gRect.minY + (CGFloat(p.row) + 0.42 + CGFloat(p.yOffset)) * cellH + slopeY

            switch p.kind {
            case .pea:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/ProjectilePea.png"), in: CGRect(x: px - 13, y: py - 13, width: 26, height: 26))
            case .snowPea:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/ProjectileSnowPea.png"), in: CGRect(x: px - 14, y: py - 14, width: 28, height: 28))
            case .firePea:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/FirePea_flame1.png"), in: CGRect(x: px - 28, y: py - 16, width: 44, height: 32))
                ctx.setFillColor(CGColor(red: 1, green: 0.85, blue: 0.2, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: px - 10, y: py - 10, width: 20, height: 20))
            case .plasmaPea:
                ctx.setFillColor(CGColor(red: 0.95, green: 0.22, blue: 0.90, alpha: 0.55))
                ctx.fillEllipse(in: CGRect(x: px - 22, y: py - 16, width: 40, height: 32))
                ctx.setFillColor(CGColor(red: 0.65, green: 0.92, blue: 1.0, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: px - 10, y: py - 10, width: 20, height: 20))
            case .homingIceSpike, .cactusThorn:
                HybridSpriteSynthesizer.drawPartUpright(
                    ctx, pak.image(at: "images/ProjectileCactus.png"),
                    in: CGRect(x: px - 16, y: py - 9, width: 32, height: 18),
                    tint: p.kind == .homingIceSpike ? CGColor(red: 0.25, green: 0.9, blue: 1, alpha: 1) : nil,
                    tintStrength: p.kind == .homingIceSpike ? 0.65 : 0
                )
            case .star:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/Projectile_star.png"), in: CGRect(x: px - 15, y: py - 15, width: 30, height: 30), rotationDeg: CGFloat(engine.elapsedTime * 360))
            case .melon:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Melonpult_melon.png"), in: CGRect(x: px - 22, y: py - 20, width: 44, height: 38), rotationDeg: CGFloat(p.lobProgress * 360))
            case .winterMelon, .enemyIceBall:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/WinterMelon_projectile.png") ?? pak.image(at: "reanim/WinterMelon_melon.png"), in: CGRect(x: px - 22, y: py - 20, width: 44, height: 38), rotationDeg: CGFloat(p.lobProgress * 360))
            case .goldenMelon:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Melonpult_melon.png"), in: CGRect(x: px - 23, y: py - 21, width: 46, height: 40), rotationDeg: CGFloat(p.lobProgress * 360), tint: CGColor(red: 1, green: 0.85, blue: 0.12, alpha: 1), tintStrength: 0.65)
            case .taco:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/Taco.png"), in: CGRect(x: px - 22, y: py - 16, width: 44, height: 32), rotationDeg: CGFloat(p.lobProgress * 420))
            case .butter:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Cornpult_butter.png"), in: CGRect(x: px - 16, y: py - 14, width: 32, height: 28))
            case .doomCobRocket:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/CobCannon_cob.png"), in: CGRect(x: px - 34, y: py - 20, width: 68, height: 40), rotationDeg: p.lobProgress < 0.5 ? -35 : 45, tint: CGColor(red: 0.78, green: 0.12, blue: 0.25, alpha: 1), tintStrength: 0.55)
            case .goldIngot:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: px - 16, y: py - 14, width: 32, height: 26), tint: CGColor(red: 1, green: 0.84, blue: 0.12, alpha: 1), tintStrength: 0.55)
            case .stolenHelmet:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_bucket1.png"), in: CGRect(x: px - 20, y: py - 20, width: 40, height: 40), rotationDeg: CGFloat(engine.elapsedTime * 540))
            case .cherryPea:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/CherryBomb_left1.png"), in: CGRect(x: px - 15, y: py - 15, width: 30, height: 30))
            case .hypnoPea:
                ctx.setFillColor(CGColor(red: 0.96, green: 0.28, blue: 0.92, alpha: 0.95))
                ctx.fillEllipse(in: CGRect(x: px - 12, y: py - 12, width: 24, height: 24))
            case .fumeIceWave:
                ctx.setFillColor(CGColor(red: 0.45, green: 0.92, blue: 1.0, alpha: 0.45))
                ctx.fillEllipse(in: CGRect(x: px - 28, y: py - 16, width: 56, height: 32))
            case .enemyPea:
                HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/ProjectilePea.png"), in: CGRect(x: px - 12, y: py - 12, width: 24, height: 24), tint: CGColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 1), tintStrength: 0.45)
            case .bossFireball:
                if let fb = pak.image(at: "reanim/Zombie_boss_fireball.png") {
                    HybridSpriteSynthesizer.drawPartUpright(ctx, fb, in: CGRect(x: px - 46, y: py - 46, width: 92, height: 92), rotationDeg: CGFloat(engine.elapsedTime * 280))
                } else {
                    ctx.setFillColor(CGColor(red: 1.0, green: 0.32, blue: 0.04, alpha: 0.92))
                    ctx.fillEllipse(in: CGRect(x: px - 42, y: py - 42, width: 84, height: 84))
                }
            case .bossIceball:
                if let ib = pak.image(at: "reanim/Zombie_boss_iceball.png") {
                    HybridSpriteSynthesizer.drawPartUpright(ctx, ib, in: CGRect(x: px - 46, y: py - 46, width: 92, height: 92), rotationDeg: CGFloat(-engine.elapsedTime * 280))
                } else {
                    ctx.setFillColor(CGColor(red: 0.25, green: 0.86, blue: 1.0, alpha: 0.92))
                    ctx.fillEllipse(in: CGRect(x: px - 42, y: py - 42, width: 84, height: 84))
                }
            default:
                ctx.setFillColor(CGColor(red: 0.85, green: 0.48, blue: 1.0, alpha: 0.9))
                ctx.fillEllipse(in: CGRect(x: px - 9, y: py - 9, width: 18, height: 18))
            }
        }

        // Visual Burst Particles & Callout Text
        for fx in engine.effects {
            let p = min(1.0, fx.age / max(0.1, fx.duration))
            let fxX = gRect.minX + CGFloat(fx.x) * cellW
            let fxY = gRect.minY + (CGFloat(fx.row) + 0.5) * cellH
            let alpha = CGFloat(1.0 - p)

            switch fx.style {
            case .doomNuclearCloud, .hypnoDoomCloud:
                let r = CGFloat(55 + p * 95)
                let col = fx.style == .hypnoDoomCloud
                    ? CGColor(red: 0.95, green: 0.25, blue: 0.92, alpha: alpha * 0.68)
                    : CGColor(red: 0.58, green: 0.10, blue: 0.45, alpha: alpha * 0.72)
                ctx.setFillColor(col)
                ctx.fillEllipse(in: CGRect(x: fxX - r, y: fxY - r, width: r * 2, height: r * 2))
            case .fireExplosion, .cherryBlast:
                let r = CGFloat(32 + p * 48)
                ctx.setFillColor(CGColor(red: 1.0, green: 0.45, blue: 0.08, alpha: alpha * 0.72))
                ctx.fillEllipse(in: CGRect(x: fxX - r, y: fxY - r, width: r * 2, height: r * 2))
            case .frostNova:
                let r = CGFloat(36 + p * 60)
                ctx.setFillColor(CGColor(red: 0.30, green: 0.88, blue: 1.0, alpha: alpha * 0.65))
                ctx.fillEllipse(in: CGRect(x: fxX - r, y: fxY - r, width: r * 2, height: r * 2))
            case .laserBeam:
                ctx.setFillColor(CGColor(red: 0.35, green: 0.96, blue: 1.0, alpha: alpha * 0.85))
                ctx.fill(CGRect(x: fxX, y: fxY - 8, width: gRect.maxX - fxX + 40, height: 16))
            default:
                break
            }

            if !fx.text.isEmpty {
                let tRect = CGRect(x: fxX - 110, y: fxY - 38 - CGFloat(p * 26), width: 220, height: 26)
                synth.drawTextTopDown(ctx, text: fx.text, rect: tRect, font: .systemFont(ofSize: 14, weight: .black), color: NSColor(calibratedRed: 1, green: 0.95, blue: 0.42, alpha: alpha), align: .center)
            }
        }
    }

    private func drawBattleHUD(
        ctx: CGContext,
        engine: HybridSimulationEngine,
        selectedSeedSlot: Int?,
        shovelSelected: Bool,
        cobAimingActive: Bool,
        zones: inout [InteractiveHitZone]
    ) {
        // SeedBank tray
        let trayRect = CGRect(x: 10, y: 6, width: 734, height: 88)
        drawOrnatePanel(ctx, rect: trayRect, fill: CGColor(red: 0.36, green: 0.21, blue: 0.08, alpha: 0.96), border: CGColor(red: 0.82, green: 0.62, blue: 0.26, alpha: 1), radius: 10)

        // Sun counter box on left of SeedBank
        let sunBox = CGRect(x: 18, y: 12, width: 74, height: 76)
        drawOrnatePanel(ctx, rect: sunBox, fill: CGColor(red: 0.22, green: 0.13, blue: 0.05, alpha: 0.95), border: CGColor(red: 0.95, green: 0.78, blue: 0.24, alpha: 0.9), radius: 8)
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Sun3.png"), in: CGRect(x: 33, y: 15, width: 44, height: 44))
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Sun1.png"), in: CGRect(x: 39, y: 21, width: 32, height: 32))
        let sunTextRect = CGRect(x: 20, y: 61, width: 70, height: 22)
        ctx.setFillColor(CGColor(red: 0.96, green: 0.92, blue: 0.76, alpha: 1))
        ctx.fill(sunTextRect)
        synth.drawTextTopDown(ctx, text: "\(engine.sun)", rect: sunTextRect.offsetBy(dx: 0, dy: 2), font: .monospacedDigitSystemFont(ofSize: 14.5, weight: .black), color: .black, align: .center)

        // Up to 10 Seed Packet Slots
        for (idx, slot) in engine.seedSlots.enumerated() {
            let sRect = CGRect(x: 98 + CGFloat(idx) * 63, y: 11, width: 59, height: 78)
            let cost = engine.effectiveSunCost(for: slot.plantID)
            let revokedLock = engine.isSlotLockedByRevokedCheat(idx)
            let cdRatio = revokedLock ? 1.0 : (slot.maxCooldown > 0 ? slot.remainingCooldown / slot.maxCooldown : 0)
            let canAfford = !revokedLock && (engine.cheats.infiniteSun || engine.sun >= cost) && cdRatio <= 0.001
            drawMiniSeedCard(
                ctx: ctx, plantID: slot.plantID, rect: sRect,
                costOverride: cost, cooldownRatio: cdRatio,
                affordable: canAfford,
                highlighted: selectedSeedSlot == idx && !revokedLock
            )
            if revokedLock {
                synth.drawTextTopDown(ctx, text: "🔒", rect: CGRect(x: sRect.minX, y: sRect.midY - 10, width: sRect.width, height: 20), font: .systemFont(ofSize: 13, weight: .black), color: .systemYellow, align: .center)
            }
            zones.append(InteractiveHitZone(id: "seed_slot:\(idx)", rect: sRect))
        }

        // Shovel Bank
        let shovelRect = CGRect(x: 750, y: 10, width: 64, height: 80)
        drawOrnatePanel(
            ctx, rect: shovelRect,
            fill: shovelSelected ? CGColor(red: 0.85, green: 0.55, blue: 0.12, alpha: 1) : CGColor(red: 0.32, green: 0.20, blue: 0.09, alpha: 0.95),
            border: CGColor(red: 1, green: 0.86, blue: 0.35, alpha: shovelSelected ? 1 : 0.75), radius: 10
        )
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "images/Shovel.png"), in: CGRect(x: 756, y: 14, width: 52, height: 52))
        synth.drawTextTopDown(ctx, text: "铲子", rect: CGRect(x: 750, y: 66, width: 64, height: 18), font: .systemFont(ofSize: 11.5, weight: .bold), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "hud_shovel", rect: shovelRect))

        // Doom Cob Manual Aim Button if any Doom Cob Cannon is on board
        if engine.countActivePlants(of: .doomCobCannon) > 0 {
            let cobRect = CGRect(x: 820, y: 10, width: 62, height: 80)
            drawOrnatePanel(
                ctx, rect: cobRect,
                fill: cobAimingActive ? CGColor(red: 0.88, green: 0.15, blue: 0.25, alpha: 1) : CGColor(red: 0.34, green: 0.12, blue: 0.26, alpha: 0.95),
                border: CGColor(red: 1, green: 0.45, blue: 0.65, alpha: 1), radius: 10
            )
            synth.drawTextTopDown(ctx, text: "☢️\n核瞄准", rect: cobRect.offsetBy(dx: 0, dy: 14), font: .systemFont(ofSize: 12.5, weight: .black), color: .white, align: .center)
            zones.append(InteractiveHitZone(id: "hud_cob_aim", rect: cobRect))
        }

        // Right Control Cluster: Speed (1x/2x/3x), Live Trainer (⌘K), Menu
        let speedRect = CGRect(x: 888, y: 10, width: 68, height: 38)
        drawOrnatePanel(ctx, rect: speedRect, fill: CGColor(red: 0.16, green: 0.48, blue: 0.68, alpha: 0.95), border: CGColor(red: 0.65, green: 0.92, blue: 1, alpha: 0.9), radius: 8)
        synth.drawTextTopDown(ctx, text: "⏩ \(engine.cheats.speedMultiplier)x", rect: speedRect.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 14, weight: .black), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "hud_speed_cycle", rect: speedRect))

        let trainerRect = CGRect(x: 888, y: 52, width: 142, height: 38)
        drawOrnatePanel(ctx, rect: trainerRect, fill: CGColor(red: 0.78, green: 0.22, blue: 0.14, alpha: 0.96), border: CGColor(red: 1, green: 0.86, blue: 0.35, alpha: 1), radius: 8)
        synth.drawTextTopDown(ctx, text: "⚡ 作弊/选关 (⌘K)", rect: trainerRect.offsetBy(dx: 0, dy: 10), font: .systemFont(ofSize: 13, weight: .black), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "hud_open_trainer", rect: trainerRect))

        let menuRect = CGRect(x: 960, y: 10, width: 70, height: 38)
        drawOrnatePanel(ctx, rect: menuRect, fill: CGColor(red: 0.24, green: 0.28, blue: 0.34, alpha: 0.95), border: CGColor(red: 0.8, green: 0.85, blue: 0.9, alpha: 0.9), radius: 8)
        synth.drawTextTopDown(ctx, text: "菜单", rect: menuRect.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 13.5, weight: .bold), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "nav_main_menu", rect: menuRect))

        // Bottom Status Bar: Coins, Diamonds, Stage Title, Wave / Flag Progress Meter & Active Cheat Pills
        let bottomHUD = CGRect(x: 12, y: 644, width: 1016, height: 30)
        drawOrnatePanel(ctx, rect: bottomHUD, fill: CGColor(red: 0.08, green: 0.12, blue: 0.06, alpha: 0.86), border: CGColor(red: 0.45, green: 0.68, blue: 0.30, alpha: 0.75), radius: 8)

        let waveLabel = engine.stage.mode == .endless
            ? "无尽第 \(engine.currentEndlessFlags) 旗 (波次 \(engine.currentWave))"
            : "波次 \(engine.currentWave)/\(engine.totalWaves)"
        let leftInfo = "💰 \(engine.coins)   💎 \(engine.diamonds)   📍 \(engine.stage.code) \(engine.stage.titleZh)   🚩 \(waveLabel)"
        synth.drawTextTopDown(ctx, text: leftInfo, rect: CGRect(x: 24, y: 650, width: 650, height: 20), font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), color: .white)

        if engine.stage.mode == .endless {
            let rstRect = CGRect(x: 768, y: 647, width: 70, height: 24)
            drawOrnatePanel(ctx, rect: rstRect, fill: CGColor(red: 0.52, green: 0.18, blue: 0.14, alpha: 0.95), border: CGColor(red: 1, green: 0.80, blue: 0.35, alpha: 0.9), radius: 6)
            synth.drawTextTopDown(ctx, text: "🔄重开", rect: rstRect.offsetBy(dx: 0, dy: 4), font: .systemFont(ofSize: 11.5, weight: .bold), color: .white, align: .center)
            zones.append(InteractiveHitZone(id: "hud_endless_restart", rect: rstRect))
        }

        // Wave progress gauge
        let gaugeRect = CGRect(x: 845, y: 651, width: 170, height: 16)
        ctx.setFillColor(CGColor(red: 0.18, green: 0.22, blue: 0.16, alpha: 1))
        ctx.fill(gaugeRect)
        let prog = engine.stage.mode == .endless
            ? CGFloat(engine.currentWave % max(1, engine.stage.wavesPerFlag)) / CGFloat(max(1, engine.stage.wavesPerFlag))
            : CGFloat(engine.currentWave) / CGFloat(max(1, engine.totalWaves))
        ctx.setFillColor(CGColor(red: 0.42, green: 0.92, blue: 0.26, alpha: 1))
        ctx.fill(CGRect(x: gaugeRect.minX, y: gaugeRect.minY, width: gaugeRect.width * min(1, max(0, prog)), height: gaugeRect.height))
        ctx.setStrokeColor(CGColor(red: 1, green: 0.86, blue: 0.32, alpha: 0.9))
        ctx.stroke(gaugeRect)

        // Non-intrusive Cheat Indicator Pills when active
        if engine.cheats.hasAnyActiveCheat {
            var tags: [String] = []
            if engine.cheats.infiniteSun { tags.append("☀️无限") }
            if engine.cheats.noCooldown { tags.append("⚡无CD") }
            if engine.cheats.autoCollect { tags.append("🧲自动拾取") }
            if engine.cheats.oneHitKill { tags.append("💀秒杀") }
            if engine.cheats.invinciblePlants { tags.append("🛡️无敌") }
            let pillStr = tags.joined(separator: " · ")
            synth.drawTextTopDown(ctx, text: pillStr, rect: CGRect(x: 590, y: 650, width: 248, height: 18), font: .systemFont(ofSize: 11.5, weight: .heavy), color: NSColor(calibratedRed: 1, green: 0.88, blue: 0.32, alpha: 1), align: .right)
        }
    }

    // MARK: - 5. Hybrid Almanac Screen (40 Plants + 22 Zombies with Dual-Trait Breakdown)

    private func drawAlmanacScreen(
        ctx: CGContext,
        showingZombies: Bool,
        selectedPlant: HybridPlantID,
        selectedZombie: HybridZombieID,
        animTime: Double,
        zones: inout [InteractiveHitZone]
    ) {
        let bgKey = showingZombies ? "images/Almanac_ZombieBack.jpg" : "images/Almanac_PlantBack.jpg"
        if let bg = pak.image(at: bgKey) {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        }
        ctx.setFillColor(CGColor(red: 0.08, green: 0.06, blue: 0.04, alpha: 0.42))
        ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))

        drawTopNavBar(ctx: ctx, title: "杂交博物图鉴 · Suburban Hybrid Almanac", backID: "nav_main_menu", zones: &zones)

        // Plant / Zombie Tab Switcher
        let pTab = CGRect(x: 680, y: 18, width: 160, height: 38)
        let zTab = CGRect(x: 852, y: 18, width: 160, height: 38)
        drawOrnatePanel(ctx, rect: pTab, fill: !showingZombies ? CGColor(red: 0.22, green: 0.64, blue: 0.18, alpha: 1) : CGColor(red: 0.22, green: 0.22, blue: 0.24, alpha: 0.9), border: CGColor(red: 1, green: 0.9, blue: 0.4, alpha: 1), radius: 8)
        drawOrnatePanel(ctx, rect: zTab, fill: showingZombies ? CGColor(red: 0.56, green: 0.22, blue: 0.68, alpha: 1) : CGColor(red: 0.22, green: 0.22, blue: 0.24, alpha: 0.9), border: CGColor(red: 1, green: 0.9, blue: 0.4, alpha: 1), radius: 8)
        synth.drawTextTopDown(ctx, text: "🌻 杂交植物 (40)", rect: pTab.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 14, weight: .black), color: .white, align: .center)
        synth.drawTextTopDown(ctx, text: "🧟 杂交僵尸 (22)", rect: zTab.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 14, weight: .black), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: "almanac_tab:plants", rect: pTab))
        zones.append(InteractiveHitZone(id: "almanac_tab:zombies", rect: zTab))

        // Left Grid Panel + Right Inspector Card
        let leftRect = CGRect(x: 24, y: 72, width: 626, height: 586)
        let rightRect = CGRect(x: 666, y: 72, width: 350, height: 586)
        drawOrnatePanel(ctx, rect: leftRect, fill: CGColor(red: 0.20, green: 0.13, blue: 0.07, alpha: 0.93), border: CGColor(red: 0.80, green: 0.60, blue: 0.26, alpha: 0.95))
        drawOrnatePanel(ctx, rect: rightRect, fill: CGColor(red: 0.25, green: 0.17, blue: 0.09, alpha: 0.96), border: CGColor(red: 0.95, green: 0.78, blue: 0.30, alpha: 1.0))

        if !showingZombies {
            for (idx, p) in HybridCatalog.allPlants.enumerated() {
                let c = idx % 8
                let r = idx / 8
                let cellR = CGRect(x: 36 + CGFloat(c) * 76, y: 86 + CGFloat(r) * 112, width: 70, height: 102)
                drawMiniSeedCard(
                    ctx: ctx, plantID: p.id, rect: cellR,
                    costOverride: p.sunCost, cooldownRatio: 0,
                    affordable: true, highlighted: p.id == selectedPlant
                )
                zones.append(InteractiveHitZone(id: "almanac_plant:\(p.id.rawValue)", rect: cellR))
            }

            // Right Detail Card for Selected Plant
            let spec = HybridCatalog.plant(selectedPlant)
            let stageRect = CGRect(x: rightRect.minX + 24, y: rightRect.minY + 20, width: rightRect.width - 48, height: 196)
            let groundImg = spec.aquaticOnly ? "images/Almanac_GroundPool.jpg" : "images/Almanac_GroundDay.jpg"
            if let g = pak.image(at: groundImg) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, g, in: stageRect)
            }
            ctx.setStrokeColor(CGColor(red: 1, green: 0.85, blue: 0.28, alpha: 1))
            ctx.setLineWidth(3)
            ctx.stroke(stageRect)
            if let hero = synth.plantFrame(for: spec.id, phase: animTime * 1.4) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, hero, in: CGRect(x: stageRect.midX - 78, y: stageRect.midY - 78, width: 156, height: 156))
            }

            synth.drawTextTopDown(ctx, text: "\(spec.nameZh) · \(spec.tier.displayName)", rect: CGRect(x: rightRect.minX + 20, y: 298, width: rightRect.width - 40, height: 28), font: .systemFont(ofSize: 21, weight: .black), color: NSColor(calibratedRed: 1, green: 0.90, blue: 0.32, alpha: 1), align: .center)
            synth.drawTextTopDown(ctx, text: "🧬 亲本融合：\(spec.parentsZh)", rect: CGRect(x: rightRect.minX + 22, y: 332, width: rightRect.width - 44, height: 22), font: .systemFont(ofSize: 13, weight: .bold), color: NSColor(calibratedRed: 0.65, green: 0.98, blue: 0.58, alpha: 1))

            let statsStr = "☀️ 阳光消耗：\(spec.sunCost)     ⏱️ 冷却：\(String(format: "%.1fs", spec.cooldownSeconds))\n❤️ 生命韧性：\(Int(spec.maxHP))     ⚔️ 攻击威力：\(Int(spec.attackDamage))"
            synth.drawTextTopDown(ctx, text: statsStr, rect: CGRect(x: rightRect.minX + 22, y: 360, width: rightRect.width - 44, height: 44), font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold), color: .white)

            let traitBox = CGRect(x: rightRect.minX + 18, y: 412, width: rightRect.width - 36, height: 112)
            drawOrnatePanel(ctx, rect: traitBox, fill: CGColor(red: 0.12, green: 0.18, blue: 0.10, alpha: 0.92), border: CGColor(red: 0.45, green: 0.82, blue: 0.32, alpha: 0.8), radius: 8)
            synth.drawTextTopDown(ctx, text: "【双效复合机制】\n\(spec.dualTraitSummary)", rect: traitBox.insetBy(dx: 12, dy: 10), font: .systemFont(ofSize: 13, weight: .bold), color: NSColor(calibratedRed: 0.88, green: 1.0, blue: 0.82, alpha: 1))

            synth.drawTextTopDown(ctx, text: spec.almanacLore, rect: CGRect(x: rightRect.minX + 22, y: 536, width: rightRect.width - 44, height: 104), font: .systemFont(ofSize: 12.5, weight: .medium), color: NSColor(calibratedRed: 0.95, green: 0.88, blue: 0.72, alpha: 1))
        } else {
            for (idx, z) in HybridCatalog.allZombies.enumerated() {
                let c = idx % 6
                let r = idx / 6
                let cellR = CGRect(x: 38 + CGFloat(c) * 100, y: 88 + CGFloat(r) * 136, width: 92, height: 124)
                let sel = (z.id == selectedZombie)
                drawOrnatePanel(
                    ctx, rect: cellR,
                    fill: sel ? CGColor(red: 0.48, green: 0.22, blue: 0.58, alpha: 0.95) : CGColor(red: 0.18, green: 0.16, blue: 0.24, alpha: 0.92),
                    border: sel ? CGColor(red: 1, green: 0.88, blue: 0.28, alpha: 1) : CGColor(red: 0.5, green: 0.48, blue: 0.62, alpha: 0.75),
                    radius: 8
                )
                if let zf = synth.zombieFrame(for: z.id, phase: animTime, hasHelmet: true, hasShield: true, isChilled: false, isHypnotized: false) {
                    HybridSpriteSynthesizer.drawPartUpright(ctx, zf, in: CGRect(x: cellR.minX + 6, y: cellR.minY + 4, width: 80, height: 86))
                }
                synth.drawTextTopDown(ctx, text: z.nameZh, rect: CGRect(x: cellR.minX + 2, y: cellR.maxY - 25, width: cellR.width - 4, height: 22), font: .systemFont(ofSize: 10.0, weight: .bold), color: .white, align: .center)
                zones.append(InteractiveHitZone(id: "almanac_zombie:\(z.id.rawValue)", rect: cellR))
            }

            let spec = HybridCatalog.zombie(selectedZombie)
            let stageRect = CGRect(x: rightRect.minX + 24, y: rightRect.minY + 20, width: rightRect.width - 48, height: 196)
            if let g = pak.image(at: spec.aquaticOnly ? "images/Almanac_GroundPool.jpg" : "images/Almanac_GroundNight.jpg") {
                HybridSpriteSynthesizer.drawPartUpright(ctx, g, in: stageRect)
            }
            ctx.setStrokeColor(CGColor(red: 0.88, green: 0.55, blue: 1.0, alpha: 1))
            ctx.setLineWidth(3)
            ctx.stroke(stageRect)
            if let zf = synth.zombieFrame(for: spec.id, phase: animTime * 1.4, hasHelmet: true, hasShield: true, isChilled: false, isHypnotized: false) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, zf, in: CGRect(x: stageRect.midX - 82, y: stageRect.midY - 84, width: 164, height: 168))
            }

            synth.drawTextTopDown(ctx, text: spec.nameZh, rect: CGRect(x: rightRect.minX + 20, y: 298, width: rightRect.width - 40, height: 28), font: .systemFont(ofSize: 21, weight: .black), color: NSColor(calibratedRed: 0.92, green: 0.68, blue: 1, alpha: 1), align: .center)
            synth.drawTextTopDown(ctx, text: "🧬 杂交构成：\(spec.hybridFormulaZh)", rect: CGRect(x: rightRect.minX + 22, y: 332, width: rightRect.width - 44, height: 22), font: .systemFont(ofSize: 13, weight: .bold), color: NSColor(calibratedRed: 1, green: 0.78, blue: 0.42, alpha: 1))

            let totalHP = Int(spec.baseHP + spec.helmetArmorHP + spec.shieldArmorHP)
            let statsStr = "❤️ 本体+护甲总韧性：\(totalHP) (\(Int(spec.baseHP))+\(Int(spec.helmetArmorHP + spec.shieldArmorHP)))\n🏃 推进移速：\(String(format: "%.2f", spec.speedCellsPerSec))格/秒   ⚠️ 威胁权重：\(spec.threatWeight)"
            synth.drawTextTopDown(ctx, text: statsStr, rect: CGRect(x: rightRect.minX + 22, y: 360, width: rightRect.width - 44, height: 44), font: .monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold), color: .white)

            let traitBox = CGRect(x: rightRect.minX + 18, y: 412, width: rightRect.width - 36, height: 112)
            drawOrnatePanel(ctx, rect: traitBox, fill: CGColor(red: 0.18, green: 0.12, blue: 0.24, alpha: 0.92), border: CGColor(red: 0.78, green: 0.42, blue: 0.95, alpha: 0.8), radius: 8)
            synth.drawTextTopDown(ctx, text: "【特殊攻击与亡语】\n\(spec.traitSummary)", rect: traitBox.insetBy(dx: 12, dy: 10), font: .systemFont(ofSize: 13, weight: .bold), color: .white)

            synth.drawTextTopDown(ctx, text: spec.almanacLore, rect: CGRect(x: rightRect.minX + 22, y: 536, width: rightRect.width - 44, height: 104), font: .systemFont(ofSize: 12.5, weight: .medium), color: NSColor(calibratedWhite: 0.90, alpha: 1))
        }
    }

    // MARK: - 6. Crazy Dave's Gold & Diamond Hybrid Shop

    private func drawShopScreen(
        ctx: CGContext,
        engine: HybridSimulationEngine,
        profile: PlayerProfileSnapshot,
        animTime: Double,
        zones: inout [InteractiveHitZone]
    ) {
        if let bg = pak.image(at: "images/Store_Background.jpg") {
            HybridSpriteSynthesizer.drawPartUpright(ctx, bg, in: CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))
        }
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
        ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))

        drawTopNavBar(ctx: ctx, title: "疯狂戴夫的金钻杂交商店 · 💰\(engine.coins)  💎\(engine.diamonds)", backID: "nav_main_menu", zones: &zones)

        // Crazy Dave Reanim on left!
        pak.drawReanim(in: ctx, reanimName: "CrazyDave", layerName: "anim_idle", animProgress: (animTime * 0.4).truncatingRemainder(dividingBy: 1.0), posX: 28, posY: 220, scaleX: 0.95, scaleY: 0.95)
        let bubble = CGRect(x: 24, y: 92, width: 256, height: 108)
        drawOrnatePanel(ctx, rect: bubble, fill: CGColor(red: 1, green: 0.98, blue: 0.90, alpha: 0.96), border: CGColor(red: 0.3, green: 0.2, blue: 0.1, alpha: 1), radius: 14)
        synth.drawTextTopDown(ctx, text: "歪比巴卜！邻居！\n这批金卡和至臻钻卡可是我拿祖传玉米卷换来的宝贝！", rect: bubble.insetBy(dx: 14, dy: 14), font: .systemFont(ofSize: 13.5, weight: .bold), color: .black)

        let shopItems = HybridCatalog.allPlants.filter { $0.tier == .gold || $0.tier == .diamond }
        // Shop ownership strictly checks genuinely earned/purchased plants so temporary unlockAllGoldCards cheat never blocks buying!
        let unlocked = engine.earnedUnlockedPlants
        for (idx, item) in shopItems.enumerated() {
            let c = idx % 4
            let r = idx / 4
            let rect = CGRect(x: 300 + CGFloat(c) * 180, y: 84 + CGFloat(r) * 144, width: 168, height: 132)
            let owned = unlocked.contains(item.id)
            let cardColor = item.tier == .diamond
                ? CGColor(red: 0.10, green: 0.32, blue: 0.44, alpha: 0.95)
                : CGColor(red: 0.40, green: 0.28, blue: 0.08, alpha: 0.95)
            let border = item.tier == .diamond
                ? CGColor(red: 0.35, green: 0.94, blue: 1.0, alpha: 1)
                : CGColor(red: 1.0, green: 0.85, blue: 0.22, alpha: 1)
            drawOrnatePanel(ctx, rect: rect, fill: cardColor, border: border, radius: 10)
            if let icon = synth.plantFrame(for: item.id, phase: animTime) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, icon, in: CGRect(x: rect.midX - 38, y: rect.minY + 6, width: 76, height: 76))
            }
            synth.drawTextTopDown(ctx, text: item.nameZh, rect: CGRect(x: rect.minX + 6, y: rect.minY + 80, width: rect.width - 12, height: 20), font: .systemFont(ofSize: 13.5, weight: .black), color: .white, align: .center)

            let priceLabel: String
            if owned {
                priceLabel = "✅ 已拥有"
            } else if item.shopDiamondPrice > 0 {
                priceLabel = "💎 \(item.shopDiamondPrice) 蓝钻购买"
            } else {
                priceLabel = "💰 \(item.shopCoinPrice) 金币购买"
            }
            synth.drawTextTopDown(ctx, text: priceLabel, rect: CGRect(x: rect.minX + 6, y: rect.minY + 103, width: rect.width - 12, height: 20), font: .systemFont(ofSize: 12, weight: .bold), color: owned ? .systemGreen : .systemYellow, align: .center)
            if !owned {
                zones.append(InteractiveHitZone(id: "shop_buy:\(item.id.rawValue)", rect: rect))
            }
        }
    }

    // MARK: - 7. Offscreen @2x Snapshot & Trainer Showcase Export

    public func renderOffscreenPNG(
        to url: URL,
        scale: Int = 2,
        route: ScreenRoute,
        engine: HybridSimulationEngine,
        profile: PlayerProfileSnapshot,
        almanacShowingZombies: Bool = false,
        almanacSelectedPlant: HybridPlantID = .burgerShooter,
        includeTrainerOverlay: Bool = false
    ) throws {
        let w = Int(Self.baseWidth) * max(1, scale)
        let h = Int(Self.baseHeight) * max(1, scale)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "HybridBoardRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate offscreen bitmap"])
        }

        _ = renderFrame(
            in: ctx,
            viewportSize: CGSize(width: w, height: h),
            route: route,
            engine: engine,
            profile: profile,
            almanacShowingZombies: almanacShowingZombies,
            almanacSelectedPlant: almanacSelectedPlant,
            uiAnimTime: engine.elapsedTime
        )

        if includeTrainerOverlay {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
            drawFloatingTrainerPreviewCard(ctx: ctx, engine: engine)
            ctx.restoreGState()
        }

        guard let cg = ctx.makeImage() else {
            throw NSError(domain: "HybridBoardRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to make CGImage"])
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "HybridBoardRenderer", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cg, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "HybridBoardRenderer", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG"])
        }
    }

    private func drawFloatingTrainerPreviewCard(ctx: CGContext, engine: HybridSimulationEngine) {
        let panel = CGRect(x: 618, y: 102, width: 398, height: 526)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 28, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.65))
        drawOrnatePanel(ctx, rect: panel, fill: CGColor(red: 0.11, green: 0.13, blue: 0.17, alpha: 0.96), border: CGColor(red: 1.0, green: 0.82, blue: 0.28, alpha: 0.98), radius: 14)
        ctx.restoreGState()

        // macOS window traffic lights + title
        for (i, col) in [
            CGColor(red: 1.0, green: 0.37, blue: 0.34, alpha: 1),
            CGColor(red: 1.0, green: 0.74, blue: 0.18, alpha: 1),
            CGColor(red: 0.16, green: 0.78, blue: 0.25, alpha: 1)
        ].enumerated() {
            ctx.setFillColor(col)
            ctx.fillEllipse(in: CGRect(x: panel.minX + 16 + CGFloat(i) * 20, y: panel.minY + 15, width: 12, height: 12))
        }
        synth.drawTextTopDown(ctx, text: "⚡ 杂交版实时修改器 & 自由选关窗（免重启）", rect: CGRect(x: panel.minX + 78, y: panel.minY + 11, width: 306, height: 22), font: .systemFont(ofSize: 13.5, weight: .black), color: .white)

        let toggles: [(String, Bool)] = [
            ("☀️ 无限阳光 (9990)", engine.cheats.infiniteSun),
            ("💰 无限金币 (999,990)", engine.cheats.infiniteCoins),
            ("💎 无限蓝钻 (9,999)", engine.cheats.infiniteDiamonds),
            ("⚡ 全卡片零冷却秒种", engine.cheats.noCooldown),
            ("🧲 自动收集阳光/金币/蓝钻", engine.cheats.autoCollect),
            ("💀 僵尸一击必杀", engine.cheats.oneHitKill),
            ("🛡️ 植物绝对无敌", engine.cheats.invinciblePlants),
            ("👑 40款金钻神卡全解锁", engine.cheats.unlockAllGoldCards)
        ]

        for (i, (label, on)) in toggles.enumerated() {
            let col = i % 2
            let row = i / 2
            let r = CGRect(x: panel.minX + 16 + CGFloat(col) * 186, y: panel.minY + 46 + CGFloat(row) * 46, width: 178, height: 38)
            drawOrnatePanel(
                ctx, rect: r,
                fill: on ? CGColor(red: 0.18, green: 0.56, blue: 0.24, alpha: 0.95) : CGColor(red: 0.20, green: 0.23, blue: 0.29, alpha: 0.95),
                border: on ? CGColor(red: 0.55, green: 0.98, blue: 0.45, alpha: 1) : CGColor(red: 0.4, green: 0.45, blue: 0.52, alpha: 0.8),
                radius: 8
            )
            synth.drawTextTopDown(ctx, text: "\(on ? "● " : "○ ")\(label)", rect: r.insetBy(dx: 8, dy: 10), font: .systemFont(ofSize: 11.5, weight: .bold), color: .white)
        }

        // Speed selector row
        synth.drawTextTopDown(ctx, text: "全局对局倍速（实时热切换不卡顿）：", rect: CGRect(x: panel.minX + 16, y: panel.minY + 236, width: 280, height: 18), font: .systemFont(ofSize: 12, weight: .bold), color: NSColor(calibratedWhite: 0.85, alpha: 1))
        for (i, sp) in [1, 2, 3].enumerated() {
            let sr = CGRect(x: panel.minX + 16 + CGFloat(i) * 124, y: panel.minY + 258, width: 114, height: 32)
            let active = (engine.cheats.speedMultiplier == sp)
            drawOrnatePanel(ctx, rect: sr, fill: active ? CGColor(red: 0.16, green: 0.52, blue: 0.84, alpha: 1) : CGColor(red: 0.2, green: 0.23, blue: 0.28, alpha: 1), border: CGColor(red: 0.65, green: 0.9, blue: 1, alpha: active ? 1 : 0.4), radius: 7)
            synth.drawTextTopDown(ctx, text: "\(sp)x 倍速", rect: sr.offsetBy(dx: 0, dy: 7), font: .systemFont(ofSize: 12.5, weight: .black), color: .white, align: .center)
        }

        // Direct Stage Jump Grid preview
        synth.drawTextTopDown(ctx, text: "全模式 38 关卡一键直达跳关（保留当前作弊状态）：", rect: CGRect(x: panel.minX + 16, y: panel.minY + 302, width: 350, height: 18), font: .systemFont(ofSize: 12, weight: .bold), color: NSColor(calibratedRed: 1, green: 0.88, blue: 0.36, alpha: 1))
        let quickStages = ["1-1 白天", "1-5 总攻", "2-3 迪斯科", "2-5 巨人", "3-3 冰车", "3-5 冰巨", "4-2 防空", "4-5 双巨", "5-4 红眼", "5-5 僵王", "挑战:汉堡", "挑战:核炮", "盲盒:泳池", "盲盒:至臻", "泳池无尽", "全屏天罚"]
        for (idx, name) in quickStages.enumerated() {
            let c = idx % 4
            let r = idx / 4
            let qr = CGRect(x: panel.minX + 16 + CGFloat(c) * 93, y: panel.minY + 326 + CGFloat(r) * 44, width: 87, height: 36)
            drawOrnatePanel(ctx, rect: qr, fill: CGColor(red: 0.24, green: 0.28, blue: 0.36, alpha: 0.95), border: CGColor(red: 0.72, green: 0.78, blue: 0.88, alpha: 0.7), radius: 6)
            synth.drawTextTopDown(ctx, text: name, rect: qr.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 11.0, weight: .bold), color: .white, align: .center)
        }
    }

    // MARK: - Shared UI Chrome Helpers

    private func drawTopNavBar(ctx: CGContext, title: String, backID: String, zones: inout [InteractiveHitZone]) {
        let bar = CGRect(x: 16, y: 12, width: 1008, height: 48)
        drawOrnatePanel(ctx, rect: bar, fill: CGColor(red: 0.16, green: 0.12, blue: 0.08, alpha: 0.94), border: CGColor(red: 0.88, green: 0.70, blue: 0.26, alpha: 0.95), radius: 10)
        let backRect = CGRect(x: 26, y: 18, width: 108, height: 36)
        drawOrnatePanel(ctx, rect: backRect, fill: CGColor(red: 0.56, green: 0.22, blue: 0.14, alpha: 1), border: CGColor(red: 1, green: 0.86, blue: 0.45, alpha: 0.9), radius: 8)
        synth.drawTextTopDown(ctx, text: "← 返回主菜单", rect: backRect.offsetBy(dx: 0, dy: 9), font: .systemFont(ofSize: 12.5, weight: .bold), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: backID, rect: backRect))

        synth.drawTextTopDown(ctx, text: title, rect: CGRect(x: 148, y: 22, width: 520, height: 28), font: .systemFont(ofSize: 19, weight: .black), color: NSColor(calibratedRed: 1, green: 0.90, blue: 0.34, alpha: 1))
    }

    private func drawMiniSeedCard(
        ctx: CGContext,
        plantID: HybridPlantID,
        rect: CGRect,
        costOverride: Int,
        cooldownRatio: Double,
        affordable: Bool,
        highlighted: Bool
    ) {
        if let cardImg = synth.seedCardBaseImage(for: plantID) {
            HybridSpriteSynthesizer.drawPartUpright(ctx, cardImg, in: rect)
        }

        // Sun cost footer strip
        let costRect = CGRect(x: rect.minX + 3, y: rect.maxY - 19, width: rect.width - 6, height: 16)
        ctx.setFillColor(CGColor(red: 0.96, green: 0.93, blue: 0.78, alpha: 0.96))
        ctx.fill(costRect)
        synth.drawTextTopDown(
            ctx, text: "\(costOverride)",
            rect: costRect.offsetBy(dx: 0, dy: 1),
            font: .monospacedDigitSystemFont(ofSize: 11.5, weight: .black),
            color: affordable ? .black : .systemRed,
            align: .center
        )

        if !affordable && cooldownRatio <= 0.001 {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.36))
            ctx.fill(rect)
        }
        if cooldownRatio > 0.001 {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.62))
            ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * CGFloat(min(1, cooldownRatio))))
        }
        if highlighted {
            ctx.setStrokeColor(CGColor(red: 0.35, green: 1.0, blue: 0.35, alpha: 1.0))
            ctx.setLineWidth(3.5)
            ctx.stroke(rect.insetBy(dx: 1, dy: 1))
        }
    }

    private func drawCollectible(ctx: CGContext, kind: CollectibleKind, center: CGPoint, time: Double) {
        let pulse = CGFloat(1.0 + 0.06 * sin(time * 6.0))
        switch kind {
        case .normalSun, .smallSun, .giantSun:
            let baseR: CGFloat = kind == .giantSun ? 34 : (kind == .smallSun ? 20 : 27)
            let r = baseR * pulse
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Sun3.png"), in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2), rotationDeg: CGFloat(time * 45))
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Sun1.png"), in: CGRect(x: center.x - r * 0.65, y: center.y - r * 0.65, width: r * 1.3, height: r * 1.3))
        case .silverCoin:
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/coin_silver_dollar.png"), in: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32))
        case .goldCoin:
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/coin_gold_dollar.png"), in: CGRect(x: center.x - 18, y: center.y - 18, width: 36, height: 36))
        case .blueDiamond:
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: center.x - 22, y: center.y - 18, width: 44, height: 36))
        }
    }

    private func drawTombstone(ctx: CGContext, in cellRect: CGRect, row: Int = 0, col: Int = 0) {
        let look = (row * 7 + col * 3) % 20
        let gCol = look % 5
        let gRow = (row == 0) ? 1 : (2 + (look % 2))
        let stoneRect = CGRect(x: cellRect.minX + 4, y: cellRect.minY + 4, width: cellRect.width - 8, height: cellRect.height - 4)
        if let tile = pak.atlasCellImage(at: "images/tombstones.jpg", col: gCol, row: gRow, cols: 5, rows: 4) {
            HybridSpriteSynthesizer.drawPartUpright(ctx, tile, in: stoneRect)
            if let mTile = pak.atlasCellImage(at: "images/tombstone_mounds.png", col: gCol, row: gRow, cols: 5, rows: 4) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, mTile, in: stoneRect.offsetBy(dx: 0, dy: 4))
            }
            return
        }
        let r = CGRect(x: cellRect.minX + 12, y: cellRect.minY + 12, width: cellRect.width - 24, height: cellRect.height - 16)
        let path = CGPath(roundedRect: r, cornerWidth: 18, cornerHeight: 22, transform: nil)
        ctx.setFillColor(CGColor(red: 0.38, green: 0.40, blue: 0.44, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.16, green: 0.18, blue: 0.20, alpha: 1))
        ctx.setLineWidth(3)
        ctx.addPath(path)
        ctx.drawPath(using: .fillStroke)
    }

    private func drawMiniHPBar(ctx: CGContext, x: CGFloat, y: CGFloat, width: CGFloat, ratio: Double, color: CGColor) {
        let r = CGRect(x: x, y: y, width: width, height: 6)
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.7))
        ctx.fill(r)
        ctx.setFillColor(color)
        ctx.fill(CGRect(x: x + 1, y: y + 1, width: max(0, (width - 2) * CGFloat(min(1, ratio))), height: 4))
    }

    private func drawOutcomeOverlay(ctx: CGContext, engine: HybridSimulationEngine, zones: inout [InteractiveHitZone]) {
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.62))
        ctx.fill(CGRect(x: 0, y: 0, width: Self.baseWidth, height: Self.baseHeight))

        let card = CGRect(x: 280, y: 170, width: 480, height: 320)
        let win = (engine.outcome == .victory)
        drawOrnatePanel(
            ctx, rect: card,
            fill: win ? CGColor(red: 0.16, green: 0.34, blue: 0.14, alpha: 0.97) : CGColor(red: 0.32, green: 0.12, blue: 0.12, alpha: 0.97),
            border: CGColor(red: 1, green: 0.86, blue: 0.28, alpha: 1), radius: 18
        )
        let headline = win ? "🏆 胜利过关！" : "🧟 防线失守！"
        synth.drawTextTopDown(ctx, text: headline, rect: CGRect(x: card.minX, y: card.minY + 26, width: card.width, height: 38), font: .systemFont(ofSize: 30, weight: .black), color: NSColor(calibratedRed: 1, green: 0.9, blue: 0.32, alpha: 1), align: .center)

        if win, let reward = engine.stage.rewardPlant {
            let spec = HybridCatalog.plant(reward)
            if let icon = synth.plantFrame(for: reward, phase: 0.2) {
                HybridSpriteSynthesizer.drawPartUpright(ctx, icon, in: CGRect(x: card.midX - 54, y: card.minY + 72, width: 108, height: 108))
            }
            synth.drawTextTopDown(ctx, text: "新杂交植物解锁：【\(spec.nameZh)】 + 💰\(engine.stage.rewardCoins)", rect: CGRect(x: card.minX + 20, y: card.minY + 186, width: card.width - 40, height: 26), font: .systemFont(ofSize: 15, weight: .bold), color: .white, align: .center)
        } else {
            synth.drawTextTopDown(ctx, text: win ? "获得通关赏金 💰\(engine.stage.rewardCoins)！" : "随时开启 ⚡实时作弊器 或调整杂交阵容再战！", rect: CGRect(x: card.minX + 20, y: card.minY + 135, width: card.width - 40, height: 46), font: .systemFont(ofSize: 15.5, weight: .bold), color: .white, align: .center)
        }

        let nextBtn = CGRect(x: card.minX + 48, y: card.maxY - 72, width: 176, height: 48)
        let menuBtn = CGRect(x: card.maxX - 224, y: card.maxY - 72, width: 176, height: 48)
        drawOrnatePanel(ctx, rect: nextBtn, fill: CGColor(red: 0.22, green: 0.68, blue: 0.20, alpha: 1), border: CGColor(red: 1, green: 0.92, blue: 0.45, alpha: 1), radius: 10)
        drawOrnatePanel(ctx, rect: menuBtn, fill: CGColor(red: 0.36, green: 0.38, blue: 0.44, alpha: 1), border: CGColor(red: 0.9, green: 0.9, blue: 0.95, alpha: 0.9), radius: 10)
        synth.drawTextTopDown(ctx, text: win ? "下一关 ➔" : "重新挑战", rect: nextBtn.offsetBy(dx: 0, dy: 13), font: .systemFont(ofSize: 16, weight: .black), color: .white, align: .center)
        synth.drawTextTopDown(ctx, text: "返回选关", rect: menuBtn.offsetBy(dx: 0, dy: 13), font: .systemFont(ofSize: 16, weight: .bold), color: .white, align: .center)
        zones.append(InteractiveHitZone(id: win ? "outcome_next" : "outcome_retry", rect: nextBtn))
        zones.append(InteractiveHitZone(id: "nav_stage_select", rect: menuBtn))
    }

    private func drawOrnatePanel(
        _ ctx: CGContext,
        rect: CGRect,
        fill: CGColor,
        border: CGColor,
        radius: CGFloat = 12
    ) {
        let p = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(fill)
        ctx.addPath(p)
        ctx.fillPath()
        ctx.setStrokeColor(border)
        ctx.setLineWidth(2.4)
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }
}

extension StageCatalog {
    public static func bgPath(for scene: LawnSceneKind) -> String {
        switch scene {
        case .day: return "images/background1.jpg"
        case .night: return "images/background2.jpg"
        case .pool: return "images/background3.jpg"
        case .fog: return "images/background4.jpg"
        case .roof: return "images/background5.jpg"
        case .boss: return "images/background6boss.jpg"
        }
    }
}
