import AppKit
import CoreGraphics
import Foundation
import ImageIO
import FusionCore
import FusionAssets

// MARK: - 免重启实时作弊、自由选关、词条开关与编组换卡控制窗

public enum TrainerBottomSubTab: Int, CaseIterable, Sendable {
    case stageSelect = 0
    case odysseyBuffs = 1
    case liveDeck = 2

    public var label: String {
        switch self {
        case .stageSelect: return "🎮 50关自由选关"
        case .odysseyBuffs: return "✨ 旅行词条开关"
        case .liveDeck: return "🃏 实时编组换卡"
        }
    }
}

private final class KeyableTrainerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
public final class TrainerControlView: NSView {
    public static let designSize = CGSize(width: 980, height: 700)

    public let session: GameSessionController
    public var bottomSubTab: TrainerBottomSubTab = .stageSelect {
        didSet { needsDisplay = true }
    }
    public var selectedModeTab: GameModeKind = .adventure {
        didSet { needsDisplay = true }
    }
    public var deckPoolPage: Int = 0 {
        didSet { needsDisplay = true }
    }

    private var cheatToggleRects: [(String, CGRect)] = []
    private var speedRects: [(GameSpeedMultiplier, CGRect)] = []
    private var actionBtnRects: [(String, CGRect)] = []
    private var subTabRects: [(TrainerBottomSubTab, CGRect)] = []
    private var modeTabRects: [(GameModeKind, CGRect)] = []
    private var stageBtnRects: [(LevelSpec, CGRect)] = []
    private var buffToggleRects: [(String, CGRect)] = []
    private var deckSlotRects: [(Int, CGRect)] = []
    private var poolCardRects: [(String, CGRect)] = []
    private var prevPoolRect: CGRect = .zero
    private var nextPoolRect: CGRect = .zero

    public init(session: GameSessionController) {
        self.session = session
        self.selectedModeTab = session.engine.level.mode
        super.init(frame: NSRect(origin: .zero, size: Self.designSize))
        self.wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func currentDeckPoolTotalPages() -> Int {
        let count = PlantCatalog.basePlants.count + PlantCatalog.tier1And2Fusions.count
            + (session.engine.ultimatesUnlockedInMatch ? PlantCatalog.ultimateFusions.count : 0)
        return max(1, (count + 23) / 24)
    }

    public override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53:
            window?.orderOut(nil)
        case 123:
            if bottomSubTab == .liveDeck && deckPoolPage > 0 { deckPoolPage -= 1 }
        case 124:
            if bottomSubTab == .liveDeck { deckPoolPage = min(currentDeckPoolTotalPages() - 1, deckPoolPage + 1) }
        default:
            if let ch = event.charactersIgnoringModifiers {
                switch ch {
                case "1": bottomSubTab = .stageSelect
                case "2": bottomSubTab = .odysseyBuffs
                case "3": bottomSubTab = .liveDeck
                default: super.keyDown(with: event)
                }
            } else {
                super.keyDown(with: event)
            }
        }
    }

    public override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let vp = convert(event.locationInWindow, from: nil)
        let sx = Self.designSize.width / max(1, bounds.width)
        let sy = Self.designSize.height / max(1, bounds.height)
        let pt = CGPoint(x: vp.x * sx, y: vp.y * sy)

        for (key, r) in cheatToggleRects where r.contains(pt) {
            session.updateTrainer { t in
                switch key {
                case "sun": t.infiniteSun.toggle()
                case "coins": t.infiniteCoins.toggle()
                case "diamonds": t.infiniteDiamonds.toggle()
                case "nocd": t.noCooldown.toggle()
                case "ultimates": t.unlockAllUltimateRecipes.toggle()
                case "invincible": t.invinciblePlants.toggle()
                case "ohk": t.oneHitKill.toggle()
                case "autocollect": t.autoCollect.toggle()
                default: break
                }
            }
            needsDisplay = true
            return
        }

        for (spd, r) in speedRects where r.contains(pt) {
            session.updateTrainer { $0.speedMultiplier = spd }
            needsDisplay = true
            return
        }

        for (act, r) in actionBtnRects where r.contains(pt) {
            switch act {
            case "god_on":
                session.updateTrainer { $0.enableGodSuite() }
                session.showToast("🌟 已开启全套爽玩作弊（零重启即时生效）！")
            case "reset_off":
                session.updateTrainer { $0.disableAll() }
                session.showToast("↺ 已恢复原版经典数值（当前战局保留）")
            case "add_sun":
                session.engine.sun = min(99_990, session.engine.sun + 2000)
                session.onStateChanged?()
            case "drop_metal":
                if session.engine.level.subMode == .iZombie {
                    session.showToast("⚠️ 当前为我是僵尸模式，请返回植物关卡领取金属配件")
                } else {
                    _ = session.engine.addCustomCardToDeck("iron_bucket")
                    _ = session.engine.addCustomCardToDeck("football_helmet")
                    session.showToast("🪖 已向卡槽投放【铁桶配件】与【橄榄球头盔】！")
                    session.onStateChanged?()
                }
            case "buff_draft":
                session.engine.triggerOdysseyBuffDraft()
                session.onStateChanged?()
            case "clear_zombies":
                session.engine.clearAllHostileZombies()
                session.onStateChanged?()
            default: break
            }
            needsDisplay = true
            return
        }

        for (st, r) in subTabRects where r.contains(pt) {
            bottomSubTab = st
            return
        }

        switch bottomSubTab {
        case .stageSelect:
            for (mode, r) in modeTabRects where r.contains(pt) {
                selectedModeTab = mode
                return
            }
            for (lvl, r) in stageBtnRects where r.contains(pt) {
                session.jumpToLevel(lvl)
                needsDisplay = true
                return
            }
        case .odysseyBuffs:
            for (bid, r) in buffToggleRects where r.contains(pt) {
                session.engine.toggleOdysseyBuff(bid)
                session.onStateChanged?()
                needsDisplay = true
                return
            }
        case .liveDeck:
            for (slotIdx, r) in deckSlotRects where r.contains(pt) {
                if slotIdx < session.engine.seedDeck.count {
                    let removedId = session.engine.seedDeck[slotIdx]
                    session.engine.removeCardFromDeck(at: slotIdx)
                    if !session.engine.seedDeck.contains(removedId), session.activeTool == .seedCard(removedId) {
                        session.activeTool = .none
                    }
                }
                session.onStateChanged?()
                needsDisplay = true
                return
            }
            for (pid, r) in poolCardRects where r.contains(pt) {
                let added = session.engine.toggleCardInDeck(pid)
                if !added && !session.engine.seedDeck.contains(pid), session.activeTool == .seedCard(pid) {
                    session.activeTool = .none
                }
                session.onStateChanged?()
                needsDisplay = true
                return
            }
            let maxPage = currentDeckPoolTotalPages() - 1
            if prevPoolRect.contains(pt) && deckPoolPage > 0 {
                deckPoolPage = min(maxPage, deckPoolPage) - 1
                return
            }
            if nextPoolRect.contains(pt) && deckPoolPage < maxPage {
                deckPoolPage += 1
                return
            }
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.scaleBy(x: bounds.width / Self.designSize.width, y: bounds.height / Self.designSize.height)
        renderTrainer(in: ctx)
        ctx.restoreGState()
    }

    public func exportOffscreenPNG(to url: URL, scale: Int = 2) throws {
        let s = max(1, scale)
        let w = Int(Self.designSize.width) * s
        let h = Int(Self.designSize.height) * s
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "TrainerView", code: 1)
        }
        let prev = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.current = prev }
        ctx.interpolationQuality = .high
        ctx.scaleBy(x: CGFloat(s), y: CGFloat(s))
        renderTrainer(in: ctx)
        guard let img = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "TrainerView", code: 2)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        CGImageDestinationAddImage(dest, img, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "TrainerView", code: 3)
        }
    }

    private func renderTrainer(in ctx: CGContext) {
        let engine = session.engine
        let t = engine.trainer
        ctx.setFillColor(CGColor(red: 0.08, green: 0.10, blue: 0.13, alpha: 1.0))
        ctx.fill(CGRect(origin: .zero, size: Self.designSize))

        let header = CGRect(x: 18, y: 634, width: 944, height: 52)
        drawBox(ctx, header, fill: CGColor(red: 0.16, green: 0.19, blue: 0.25, alpha: 1), stroke: CGColor(red: 1.0, green: 0.78, blue: 0.28, alpha: 0.9), radius: 12)
        drawStr("⚡️ 免重启实时作弊器 · 选关 · 词条 · 实时换卡中心", at: CGPoint(x: 30, y: 650), size: 18, bold: true, color: .systemYellow)
        let liveStatus = "当前: \(engine.level.code) \(engine.level.title) · 帧 #\(engine.tick) · 零重启热生效"
        let lsW = (liveStatus as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11.5)]).width
        drawStr(liveStatus, at: CGPoint(x: header.maxX - lsW - 18, y: 653), size: 11.5, bold: true, color: NSColor(calibratedRed: 0.55, green: 0.98, blue: 0.72, alpha: 1))

        let cheatPane = CGRect(x: 18, y: 368, width: 944, height: 254)
        drawBox(ctx, cheatPane, fill: CGColor(red: 0.11, green: 0.14, blue: 0.18, alpha: 1), stroke: CGColor(red: 0.34, green: 0.46, blue: 0.62, alpha: 0.8), radius: 14)
        drawStr("一、实时热切换作弊开关（随时开随时关 · 零重启保留场上全部植物与进度）", at: CGPoint(x: 32, y: 594), size: 14, bold: true, color: .white)

        cheatToggleRects.removeAll()
        let items: [(String, String, String, Bool)] = [
            ("sun", "☀️ 无限阳光 (≥9990)", "快捷键 ⌥1 · 自由叠种无压力", t.infiniteSun),
            ("coins", "🪙 无限金币 (≥999,990)", "快捷键 ⌥2 · 金豆黄金植物畅玩", t.infiniteCoins),
            ("diamonds", "💎 无限钻石 (≥9,999)", "快捷键 ⌥3 · 词条无限刷新", t.infiniteDiamonds),
            ("nocd", "⚡️ 卡片与手套零冷却", "快捷键 ⌥4 · 连续秒种秒挪移", t.noCooldown),
            ("ultimates", "🔓 解锁全部究极配方", "快捷键 ⌥5 · 任意模式可合16究极", t.unlockAllUltimateRecipes),
            ("invincible", "🛡️ 植物与护罩绝对无敌", "快捷键 ⌥6 · 免疫啃咬与巨人碾压", t.invinciblePlants),
            ("ohk", "💥 全屏攻击一击必杀", "快捷键 ⌥7 · 瞬间贯穿一切护甲巨人", t.oneHitKill),
            ("autocollect", "🧲 全自动收集掉落物", "快捷键 ⌥8 · 秒吸阳光金币与铁桶", t.autoCollect)
        ]

        let cw: CGFloat = 220
        let ch: CGFloat = 68
        for (idx, (key, title, desc, isOn)) in items.enumerated() {
            let row = idx / 4
            let col = idx % 4
            let rx = cheatPane.minX + 16 + CGFloat(col) * (cw + 10)
            let ry = cheatPane.maxY - 40 - CGFloat(row + 1) * (ch + 10)
            let r = CGRect(x: rx, y: ry, width: cw, height: ch)
            cheatToggleRects.append((key, r))

            drawBox(ctx, r,
                    fill: isOn ? CGColor(red: 0.14, green: 0.42, blue: 0.24, alpha: 1) : CGColor(red: 0.16, green: 0.19, blue: 0.24, alpha: 1),
                    stroke: isOn ? CGColor(red: 0.32, green: 1.0, blue: 0.56, alpha: 1) : CGColor(red: 0.32, green: 0.38, blue: 0.46, alpha: 0.9),
                    lineWidth: isOn ? 2.4 : 1.3, radius: 10)
            drawStr(title, at: CGPoint(x: r.minX + 12, y: r.maxY - 24), size: 13, bold: true, color: isOn ? .systemYellow : .white)
            drawStr(desc, at: CGPoint(x: r.minX + 12, y: r.minY + 22), size: 10.5, bold: false, color: NSColor(calibratedWhite: 0.82, alpha: 1))
            drawStr(isOn ? "● 已开启 ON" : "○ 已关闭 OFF", at: CGPoint(x: r.minX + 12, y: r.minY + 5), size: 10.5, bold: true,
                    color: isOn ? NSColor(calibratedRed: 0.4, green: 1.0, blue: 0.6, alpha: 1) : .gray)
        }

        speedRects.removeAll()
        drawStr("战斗倍速:", at: CGPoint(x: 34, y: 386), size: 12.5, bold: true, color: .white)
        var spx: CGFloat = 98
        for spd in GameSpeedMultiplier.allCases {
            let sr = CGRect(x: spx, y: 380, width: 48, height: 30)
            speedRects.append((spd, sr))
            let on = (t.speedMultiplier == spd)
            drawBox(ctx, sr, fill: on ? CGColor(red: 0.85, green: 0.54, blue: 0.12, alpha: 1) : CGColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 1),
                    stroke: on ? CGColor(red: 1, green: 0.9, blue: 0.3, alpha: 1) : CGColor(red: 0.4, green: 0.45, blue: 0.5, alpha: 1), radius: 8)
            drawStr(spd.label, at: CGPoint(x: sr.minX + 15, y: sr.minY + 7), size: 12.5, bold: true, color: .white)
            spx += 54
        }

        actionBtnRects.removeAll()
        let quickBtns: [(String, String, CGColor)] = [
            ("god_on", "🌟 一键全开神装", CGColor(red: 0.56, green: 0.32, blue: 0.08, alpha: 1)),
            ("reset_off", "↺ 全部关闭", CGColor(red: 0.24, green: 0.26, blue: 0.32, alpha: 1)),
            ("add_sun", "+2000 阳光", CGColor(red: 0.44, green: 0.38, blue: 0.10, alpha: 1)),
            ("drop_metal", "🪖 领铁桶与头盔", CGColor(red: 0.20, green: 0.36, blue: 0.46, alpha: 1)),
            ("buff_draft", "✨ 抽旅行词条", CGColor(red: 0.38, green: 0.20, blue: 0.48, alpha: 1)),
            ("clear_zombies", "🧹 清空敌军", CGColor(red: 0.48, green: 0.16, blue: 0.18, alpha: 1))
        ]
        var qx: CGFloat = 266
        for (aid, label, fill) in quickBtns {
            let bw: CGFloat = label.count > 7 ? 114 : 98
            let br = CGRect(x: qx, y: 380, width: bw, height: 30)
            actionBtnRects.append((aid, br))
            drawBox(ctx, br, fill: fill, stroke: CGColor(red: 0.85, green: 0.85, blue: 0.9, alpha: 0.65), radius: 8)
            drawStr(label, at: CGPoint(x: br.minX + 8, y: br.minY + 7), size: 11, bold: true, color: .white)
            qx += bw + 7
        }

        let stagePane = CGRect(x: 18, y: 18, width: 944, height: 336)
        drawBox(ctx, stagePane, fill: CGColor(red: 0.11, green: 0.15, blue: 0.14, alpha: 1), stroke: CGColor(red: 0.38, green: 0.68, blue: 0.48, alpha: 0.85), radius: 14)
        drawStr("二、自由选关 · 词条实时开关 · 战中编组换卡（零重启即时生效）", at: CGPoint(x: 32, y: 324), size: 13.5, bold: true, color: .systemYellow)

        subTabRects.removeAll()
        var stX: CGFloat = 514
        for tab in TrainerBottomSubTab.allCases {
            let tr = CGRect(x: stX, y: 318, width: 140, height: 28)
            subTabRects.append((tab, tr))
            let on = (tab == bottomSubTab)
            drawBox(ctx, tr,
                    fill: on ? CGColor(red: 0.24, green: 0.52, blue: 0.32, alpha: 1) : CGColor(red: 0.16, green: 0.20, blue: 0.22, alpha: 1),
                    stroke: on ? CGColor(red: 1, green: 0.86, blue: 0.3, alpha: 1) : CGColor(red: 0.4, green: 0.5, blue: 0.45, alpha: 0.8),
                    radius: 8)
            drawStr(tab.label, at: CGPoint(x: tr.minX + 12, y: tr.minY + 6), size: 11.5, bold: true, color: on ? .systemYellow : .white)
            stX += 146
        }

        modeTabRects.removeAll()
        stageBtnRects.removeAll()
        buffToggleRects.removeAll()
        deckSlotRects.removeAll()
        poolCardRects.removeAll()
        prevPoolRect = .zero
        nextPoolRect = .zero

        switch bottomSubTab {
        case .stageSelect:
            var mx: CGFloat = 32
            for mode in GameModeKind.allCases {
                let count = LevelCatalog.levels(for: mode).count
                let mr = CGRect(x: mx, y: 276, width: 222, height: 34)
                modeTabRects.append((mode, mr))
                let sel = (mode == selectedModeTab)
                drawBox(ctx, mr,
                        fill: sel ? CGColor(red: 0.20, green: 0.48, blue: 0.28, alpha: 1) : CGColor(red: 0.16, green: 0.20, blue: 0.19, alpha: 1),
                        stroke: sel ? CGColor(red: 1, green: 0.86, blue: 0.28, alpha: 1) : CGColor(red: 0.35, green: 0.45, blue: 0.40, alpha: 0.8),
                        radius: 9)
                drawStr("\(mode.displayName) (\(count)关)", at: CGPoint(x: mr.minX + 16, y: mr.minY + 9), size: 12.5, bold: true, color: sel ? .systemYellow : .white)
                mx += 230
            }

            let stages = LevelCatalog.levels(for: selectedModeTab)
            let sCols = 5
            let sw: CGFloat = 174
            let sh: CGFloat = 41
            for (idx, st) in stages.prefix(25).enumerated() {
                let r = idx / sCols
                let c = idx % sCols
                let sx = stagePane.minX + 16 + CGFloat(c) * (sw + 10)
                let sy = stagePane.maxY - 88 - CGFloat(r + 1) * (sh + 7)
                let rect = CGRect(x: sx, y: sy, width: sw, height: sh)
                stageBtnRects.append((st, rect))

                let isCurrent = (st.id == engine.level.id)
                let isCleared = session.profile.completedLevels.contains(st.id)
                drawBox(ctx, rect,
                        fill: isCurrent ? CGColor(red: 0.26, green: 0.54, blue: 0.28, alpha: 1) : CGColor(red: 0.16, green: 0.21, blue: 0.19, alpha: 1),
                        stroke: isCurrent ? CGColor(red: 1, green: 0.88, blue: 0.28, alpha: 1) : CGColor(red: 0.34, green: 0.48, blue: 0.40, alpha: 0.8),
                        lineWidth: isCurrent ? 2.5 : 1.2, radius: 8)
                let fullStageTitle = "\(st.code) \(st.title)"
                let stFontSize: CGFloat = fullStageTitle.count > 13 ? 10.0 : 11.2
                let clippedTitle = fullStageTitle.count > 15 ? String(fullStageTitle.prefix(14)) + "…" : fullStageTitle
                drawStr(clippedTitle, at: CGPoint(x: rect.minX + 8, y: rect.maxY - 18), size: stFontSize, bold: true, color: isCurrent ? .systemYellow : .white)
                drawStr("\(st.scene.displayName)\(isCleared ? " ✓已通关" : "")", at: CGPoint(x: rect.minX + 8, y: rect.minY + 4), size: 10, bold: false, color: NSColor(calibratedRed: 0.68, green: 0.94, blue: 0.74, alpha: 1))
            }

        case .odysseyBuffs:
            let buffs = PlantCatalog.odysseyBuffs
            let bCols = 4
            let bw: CGFloat = 220
            let bh: CGFloat = 41
            for (idx, b) in buffs.prefix(24).enumerated() {
                let r = idx / bCols
                let c = idx % bCols
                let bx = stagePane.minX + 16 + CGFloat(c) * (bw + 10)
                let by = stagePane.maxY - 46 - CGFloat(r + 1) * (bh + 6)
                let rect = CGRect(x: bx, y: by, width: bw, height: bh)
                buffToggleRects.append((b.id, rect))
                let active = engine.activeOdysseyBuffs.contains(b.id)
                drawBox(ctx, rect,
                        fill: active ? CGColor(red: 0.32, green: 0.24, blue: 0.06, alpha: 1) : CGColor(red: 0.15, green: 0.18, blue: 0.20, alpha: 1),
                        stroke: active ? CGColor(red: 1, green: 0.85, blue: 0.25, alpha: 1) : CGColor(red: 0.35, green: 0.42, blue: 0.46, alpha: 0.8),
                        lineWidth: active ? 2.2 : 1.2, radius: 8)
                drawStr((active ? "✓ " : "○ ") + String(b.title.prefix(13)), at: CGPoint(x: rect.minX + 8, y: rect.maxY - 17), size: 10.8, bold: true, color: active ? .systemYellow : .white)
                drawStr(String(b.description.prefix(17)) + "…", at: CGPoint(x: rect.minX + 8, y: rect.minY + 4), size: 9.5, bold: false, color: NSColor(calibratedWhite: 0.80, alpha: 1))
            }

        case .liveDeck:
            drawStr("当前出战卡槽 (\(engine.seedDeck.count)/12 · 点击卸下):", at: CGPoint(x: 34, y: 288), size: 12, bold: true, color: .white)
            var dx: CGFloat = 34
            for (idx, cid) in engine.seedDeck.enumerated() {
                let dr = CGRect(x: dx, y: 236, width: 68, height: 48)
                deckSlotRects.append((idx, dr))
                drawBox(ctx, dr, fill: CGColor(red: 0.22, green: 0.36, blue: 0.24, alpha: 1), stroke: CGColor(red: 0.5, green: 0.9, blue: 0.55, alpha: 1), radius: 7)
                let nm = String((PlantCatalog.spec(cid)?.name ?? cid).prefix(4))
                drawStr(nm, at: CGPoint(x: dr.minX + 6, y: dr.minY + 6), size: 10, bold: true, color: .white)
                if let img = MediaAtlas.shared.plantImage(cid) {
                    ctx.draw(img, in: CGRect(x: dr.midX - 13, y: dr.minY + 19, width: 26, height: 26))
                }
                dx += 74
            }

            let unlockedPool = PlantCatalog.basePlants + PlantCatalog.tier1And2Fusions + (engine.ultimatesUnlockedInMatch ? PlantCatalog.ultimateFusions : [])
            let perPage = 24
            let totalPages = max(1, (unlockedPool.count + perPage - 1) / perPage)
            let pIdx = min(max(0, deckPoolPage), totalPages - 1)
            let slice = Array(unlockedPool.dropFirst(pIdx * perPage).prefix(perPage))

            for (i, sp) in slice.enumerated() {
                let r = i / 8
                let c = i % 8
                let pr = CGRect(x: 34 + CGFloat(c) * 112, y: 176 - CGFloat(r) * 52, width: 106, height: 46)
                poolCardRects.append((sp.id, pr))
                let inDeck = engine.seedDeck.contains(sp.id)
                drawBox(ctx, pr,
                        fill: inDeck ? CGColor(red: 0.18, green: 0.44, blue: 0.24, alpha: 1) : CGColor(red: 0.16, green: 0.19, blue: 0.20, alpha: 1),
                        stroke: inDeck ? CGColor(red: 0.4, green: 1, blue: 0.55, alpha: 1) : CGColor(red: 0.35, green: 0.42, blue: 0.4, alpha: 0.8), radius: 7)
                if let img = MediaAtlas.shared.plantImage(sp.id) {
                    ctx.draw(img, in: CGRect(x: pr.minX + 5, y: pr.midY - 15, width: 30, height: 30))
                }
                drawStr(String(sp.name.prefix(5)), at: CGPoint(x: pr.minX + 38, y: pr.maxY - 18), size: 10.2, bold: true, color: inDeck ? .systemYellow : .white)
                drawStr("\(sp.sunCost)☀️\(inDeck ? " ✓已带" : "")", at: CGPoint(x: pr.minX + 38, y: pr.minY + 5), size: 9.5, bold: false, color: NSColor(calibratedWhite: 0.82, alpha: 1))
            }

            prevPoolRect = CGRect(x: 360, y: 24, width: 92, height: 26)
            nextPoolRect = CGRect(x: 528, y: 24, width: 92, height: 26)
            drawBox(ctx, prevPoolRect, fill: CGColor(red: 0.2, green: 0.28, blue: 0.24, alpha: 1), stroke: CGColor(red: 0.5, green: 0.7, blue: 0.5, alpha: 1), radius: 7)
            drawStr("◀ 上一页", at: CGPoint(x: prevPoolRect.minX + 18, y: prevPoolRect.minY + 5), size: 11, bold: true, color: .white)
            drawStr("\(pIdx + 1)/\(totalPages)", at: CGPoint(x: 474, y: 29), size: 11.5, bold: true, color: .systemYellow)
            drawBox(ctx, nextPoolRect, fill: CGColor(red: 0.2, green: 0.28, blue: 0.24, alpha: 1), stroke: CGColor(red: 0.5, green: 0.7, blue: 0.5, alpha: 1), radius: 7)
            drawStr("下一页 ▶", at: CGPoint(x: nextPoolRect.minX + 18, y: nextPoolRect.minY + 5), size: 11, bold: true, color: .white)
        }
    }

    private func drawBox(_ ctx: CGContext, _ rect: CGRect, fill: CGColor, stroke: CGColor, lineWidth: CGFloat = 1.5, radius: CGFloat = 10) {
        let p = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(p); ctx.setFillColor(fill); ctx.fillPath()
        ctx.addPath(p); ctx.setStrokeColor(stroke); ctx.setLineWidth(lineWidth); ctx.strokePath()
    }

    private func drawStr(_ text: String, at pt: CGPoint, size: CGFloat, bold: Bool, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size),
            .foregroundColor: color
        ]
        (text as NSString).draw(at: pt, withAttributes: attrs)
    }
}

@MainActor
public final class TrainerWindowController: NSWindowController {
    public let controlView: TrainerControlView

    public init(session: GameSessionController) {
        let view = TrainerControlView(session: session)
        self.controlView = view
        let panel = KeyableTrainerPanel(
            contentRect: NSRect(x: 180, y: 140, width: 940, height: 672),
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "⚡️ 免重启实时作弊器与自由选关 — PvZ Fusion"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.isReleasedWhenClosed = false
        panel.contentView = view
        panel.initialFirstResponder = view
        super.init(window: panel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public func present(subTab: TrainerBottomSubTab? = nil) {
        if let st = subTab {
            controlView.bottomSubTab = st
        }
        controlView.selectedModeTab = controlView.session.engine.level.mode
        controlView.needsDisplay = true
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(controlView)
    }
}
