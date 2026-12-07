import AppKit
import MarioCore
import MarioLevels
import MarioCombatCatalog

@MainActor
enum ArcadeUIInk {
    static let windowBg = hex(0x141211)
    static let cardBg = hex(0x1F1B19)
    static let cardHover = hex(0x2A2421)
    static let keycapBg = hex(0x110F0E)
    static let border = hex(0x3D322D)
    static let textPrimary = hex(0xFFF5EB)
    static let textSecondary = hex(0xC2B2A6)
    static let textMuted = hex(0x8C7D73)
    static let coral = hex(0xFF5A45)
    static let gold = hex(0xF0C36D)
    static let emerald = hex(0x3CD070)
    static let cyan = hex(0x4CC9F0)
    static let royalBlue = hex(0x5A8DEE)

    static func hex(_ rgb: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        NSColor(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    static func accent(_ hexString: String) -> NSColor {
        let trimmed = hexString.hasPrefix("#") ? String(hexString.dropFirst()) : hexString
        guard trimmed.count == 6, let val = UInt32(trimmed, radix: 16) else { return coral }
        return hex(val)
    }

    static func drawText(
        _ text: String,
        in rect: NSRect,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment = .left,
        wraps: Bool = false,
        kern: CGFloat = 0
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        if wraps { style.lineSpacing = 3 }
        (text as NSString).draw(in: rect, withAttributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
            .kern: kern
        ])
    }
}

// MARK: - Non-Activating Floating NSPanel Base (Zero Gameplay Freeze / Zero Focus Steal)

@MainActor
class NonFreezingCompanionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect, title: String) {
        super.init(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.title = title
        self.isFloatingPanel = true
        self.becomesKeyOnlyIfNeeded = true
        self.hidesOnDeactivate = true
        self.isReleasedWhenClosed = false
        self.level = .floating
        self.backgroundColor = ArcadeUIInk.windowBg
        self.appearance = NSAppearance(named: .darkAqua)
        self.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }

    func showBeside(mainWindow: NSWindow?) {
        if let main = mainWindow, let screen = main.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            let panelSize = frame.size
            var originX = main.frame.maxX + 12
            if originX + panelSize.width > visible.maxX {
                originX = main.frame.minX - panelSize.width - 12
            }
            if originX < visible.minX {
                originX = visible.maxX - panelSize.width - 16
            }
            let originY = min(
                visible.maxY - panelSize.height,
                max(visible.minY + 12, main.frame.midY - panelSize.height * 0.5)
            )
            setFrameOrigin(NSPoint(x: round(originX), y: round(originY)))
        }
        orderFront(nil)
    }
}

// MARK: - Custom Non-Focus-Stealing Controls

@MainActor
final class NonStealingSwitchRow: NSControl {
    let titleText: String
    let hotkeyText: String
    let accentColor: NSColor
    var isOn: Bool = false { didSet { needsDisplay = true } }
    var onToggle: (() -> Void)?
    private var hovering = false
    private var trackArea: NSTrackingArea?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }

    init(title: String, hotkey: String, accent: NSColor = ArcadeUIInk.emerald) {
        self.titleText = title
        self.hotkeyText = hotkey
        self.accentColor = accent
        super.init(frame: .zero)
        refusesFirstResponder = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackArea { removeTrackingArea(trackArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackArea = area
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; needsDisplay = true }

    override func mouseDown(with event: NSEvent) {
        onToggle?()
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 1, dy: 1)
        let bg = hovering ? ArcadeUIInk.cardHover : ArcadeUIInk.cardBg
        bg.setFill()
        let path = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
        path.fill()
        (isOn ? accentColor.withAlphaComponent(0.55) : ArcadeUIInk.border).setStroke()
        path.lineWidth = isOn ? 1.2 : 0.8
        path.stroke()

        // Hotkey pill on left
        let hkW = max(36, CGFloat(hotkeyText.count) * 6.8 + 10)
        let hkRect = NSRect(x: r.minX + 8, y: (r.height - 18) * 0.5 + r.minY, width: hkW, height: 18)
        ArcadeUIInk.keycapBg.setFill()
        NSBezierPath(roundedRect: hkRect, xRadius: 4, yRadius: 4).fill()
        ArcadeUIInk.border.setStroke()
        NSBezierPath(roundedRect: hkRect, xRadius: 4, yRadius: 4).stroke()
        ArcadeUIInk.drawText(
            hotkeyText,
            in: hkRect.insetBy(dx: 2, dy: 2),
            font: .monospacedSystemFont(ofSize: 10, weight: .semibold),
            color: isOn ? ArcadeUIInk.gold : ArcadeUIInk.textSecondary,
            alignment: .center
        )

        // Title
        let textX = hkRect.maxX + 8
        let switchW: CGFloat = 36
        ArcadeUIInk.drawText(
            titleText,
            in: NSRect(x: textX, y: (r.height - 17) * 0.5 + r.minY, width: max(40, r.maxX - textX - switchW - 16), height: 18),
            font: .systemFont(ofSize: 12.5, weight: isOn ? .semibold : .medium),
            color: isOn ? ArcadeUIInk.textPrimary : ArcadeUIInk.textSecondary
        )

        // Switch pill on right
        let track = NSRect(x: r.maxX - switchW - 10, y: (r.height - 18) * 0.5 + r.minY, width: 34, height: 18)
        (isOn ? accentColor.withAlphaComponent(0.35) : ArcadeUIInk.border).setFill()
        NSBezierPath(roundedRect: track, xRadius: 9, yRadius: 9).fill()
        let knobX = isOn ? (track.maxX - 16) : (track.minX + 2)
        let knob = NSRect(x: knobX, y: track.minY + 2, width: 14, height: 14)
        (isOn ? accentColor : ArcadeUIInk.textSecondary).setFill()
        NSBezierPath(ovalIn: knob).fill()
    }
}

@MainActor
final class NonStealingPillButton: NSControl {
    var titleText: String { didSet { needsDisplay = true } }
    var accentColor: NSColor { didSet { needsDisplay = true } }
    var isActiveHighlight: Bool = false { didSet { needsDisplay = true } }
    var filledPrimary: Bool = false { didSet { needsDisplay = true } }
    var themeSwatchColor: NSColor?
    var fontSize: CGFloat = 12
    var onClick: (() -> Void)?
    private var hovering = false
    private var pressed = false
    private var trackArea: NSTrackingArea?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }

    init(title: String, accent: NSColor = ArcadeUIInk.gold, filled: Bool = false, fontSize: CGFloat = 12) {
        self.titleText = title
        self.accentColor = accent
        self.filledPrimary = filled
        self.fontSize = fontSize
        super.init(frame: .zero)
        refusesFirstResponder = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackArea { removeTrackingArea(trackArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackArea = area
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; pressed = false; needsDisplay = true }
    override func mouseDown(with event: NSEvent) {
        pressed = true
        needsDisplay = true
        onClick?()
        pressed = false
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 0.75, dy: 0.75)
        let shape = NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6)

        if filledPrimary {
            (hovering || pressed ? accentColor.blended(withFraction: 0.14, of: .white) ?? accentColor : accentColor).setFill()
            shape.fill()
        } else {
            let base = isActiveHighlight
                ? accentColor.withAlphaComponent(0.18)
                : (hovering || pressed ? ArcadeUIInk.cardHover : ArcadeUIInk.cardBg)
            base.setFill()
            shape.fill()
            (isActiveHighlight || hovering ? accentColor : ArcadeUIInk.border).setStroke()
            shape.lineWidth = isActiveHighlight ? 1.4 : 0.85
            shape.stroke()
        }

        if let swatch = themeSwatchColor {
            swatch.setFill()
            let bar = NSRect(x: r.minX + 3, y: r.minY + 4, width: 3, height: max(4, r.height - 8))
            NSBezierPath(roundedRect: bar, xRadius: 1.5, yRadius: 1.5).fill()
        }

        let fg: NSColor
        if filledPrimary {
            fg = ArcadeUIInk.windowBg
        } else if isActiveHighlight {
            fg = ArcadeUIInk.textPrimary
        } else {
            fg = hovering ? ArcadeUIInk.textPrimary : ArcadeUIInk.textSecondary
        }

        let insetX: CGFloat = themeSwatchColor != nil ? 8 : 4
        ArcadeUIInk.drawText(
            titleText,
            in: NSRect(x: r.minX + insetX, y: (r.height - (fontSize + 5)) * 0.5 + r.minY, width: max(10, r.width - insetX - 4), height: fontSize + 6),
            font: .systemFont(ofSize: fontSize, weight: filledPrimary || isActiveHighlight ? .bold : .semibold),
            color: fg,
            alignment: .center
        )
    }
}

// MARK: - 1. 1985 Classic Super Mario Bros. Non-Freezing Trainer & 32-Stage Panel

enum ClassicTrainerPanelAction {
    case toggleInfiniteLives
    case toggleKeepBestPowerUp
    case toggleStarmanInvincible
    case toggleContinuousJump
    case toggleFreezeTimer
    case toggleHighJump
    case toggleSuperSpeed
    case fillMaxCoins
    case spawnStarman
    case spawnFireFlower
    case disableAllCheats
    case selectStage(LevelID)
    case previousStage
    case nextStage
}

@MainActor
final class ClassicTrainerContentView: NSView {
    private var switchRows: [NonStealingSwitchRow] = []
    private var actionButtons: [NonStealingPillButton] = []
    private var prevStageBtn: NonStealingPillButton!
    private var nextStageBtn: NonStealingPillButton!
    private var stageButtons: [LevelID: NonStealingPillButton] = [:]

    private var currentConfig = TrainerConfig()
    private var currentLevel: LevelID = .w1_1
    private var currentCoins: Int = 0
    private var currentLives: Int = 3

    var onAction: ((ClassicTrainerPanelAction) -> Void)?

    override var isFlipped: Bool { true }

    init(frame: NSRect, stageCatalog: [StageCatalogEntry]) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = ArcadeUIInk.windowBg.cgColor

        let specs: [(String, String, NSColor, ClassicTrainerPanelAction)] = [
            ("无限生命（掉坑/死亡零扣命 · 99 命）", "F1/⌥1", ArcadeUIInk.emerald, .toggleInfiniteLives),
            ("保持最佳状态（瞬升火力 · 受击不降级）", "F2/⌥2", ArcadeUIInk.coral, .toggleKeepBestPowerUp),
            ("持续闪光无敌星（2C02 炫彩 · 撞敌即死）", "F3/⌥3", ArcadeUIInk.gold, .toggleStarmanInvincible),
            ("无限空中连跳（空中随时再跳起飞）", "F4/⌥4", ArcadeUIInk.cyan, .toggleContinuousJump),
            ("锁定关卡倒计时（冻结时间与催促音）", "F5/⌥5", ArcadeUIInk.gold, .toggleFreezeTimer),
            ("超级高跳倍率（1.3× 腾空高度强化）", "⌥6", ArcadeUIInk.gold, .toggleHighJump),
            ("极速冲刺倍率（1.6× 疾跑移速强化）", "⌥7", ArcadeUIInk.coral, .toggleSuperSpeed)
        ]

        for spec in specs {
            let row = NonStealingSwitchRow(title: spec.0, hotkey: spec.1, accent: spec.2)
            let act = spec.3
            row.onToggle = { [weak self] in self?.onAction?(act) }
            switchRows.append(row)
            addSubview(row)
        }

        let actSpecs: [(String, NSColor, Bool, ClassicTrainerPanelAction)] = [
            ("一键满金币 ×99  [⌥8]", ArcadeUIInk.gold, false, .fillMaxCoins),
            ("召唤无敌星 ★  [⌥9]", ArcadeUIInk.gold, false, .spawnStarman),
            ("召唤火球花 ✿  [⌥0]", ArcadeUIInk.coral, false, .spawnFireFlower),
            ("全部关闭 · 还原 1985 原版  [⌘0]", ArcadeUIInk.coral, false, .disableAllCheats)
        ]
        for spec in actSpecs {
            let btn = NonStealingPillButton(title: spec.0, accent: spec.1, filled: spec.2, fontSize: 11.5)
            let act = spec.3
            btn.onClick = { [weak self] in self?.onAction?(act) }
            actionButtons.append(btn)
            addSubview(btn)
        }

        prevStageBtn = NonStealingPillButton(title: "◀ 上一关 ⌘[", accent: ArcadeUIInk.gold, fontSize: 11)
        prevStageBtn.onClick = { [weak self] in self?.onAction?(.previousStage) }
        addSubview(prevStageBtn)

        nextStageBtn = NonStealingPillButton(title: "下一关 ⌘] ▶", accent: ArcadeUIInk.gold, fontSize: 11)
        nextStageBtn.onClick = { [weak self] in self?.onAction?(.nextStage) }
        addSubview(nextStageBtn)

        var catalogByID: [LevelID: StageCatalogEntry] = [:]
        for entry in stageCatalog { catalogByID[entry.levelID] = entry }

        for lid in LevelID.all32 {
            let cat = catalogByID[lid]?.themeCategory.lowercased() ?? "overworld"
            let swatch: NSColor
            switch cat {
            case "underground": swatch = ArcadeUIInk.cyan
            case "underwater": swatch = ArcadeUIInk.royalBlue
            case "castle": swatch = ArcadeUIInk.coral
            default: swatch = ArcadeUIInk.emerald
            }
            let btn = NonStealingPillButton(title: lid.code, accent: ArcadeUIInk.gold, fontSize: 11.5)
            btn.themeSwatchColor = swatch
            btn.onClick = { [weak self] in self?.onAction?(.selectStage(lid)) }
            stageButtons[lid] = btn
            addSubview(btn)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func sync(config: TrainerConfig, levelID: LevelID, coins: Int, lives: Int) {
        self.currentConfig = config
        self.currentLevel = levelID
        self.currentCoins = coins
        self.currentLives = lives

        let flags = [
            config.infiniteLives,
            config.keepBestPowerUp,
            config.starmanInvincible,
            config.continuousJump,
            config.freezeTimer,
            config.highJump,
            config.superSpeed
        ]
        for (i, flag) in flags.enumerated() where i < switchRows.count {
            switchRows[i].isOn = flag
        }

        for (lid, btn) in stageButtons {
            btn.isActiveHighlight = (lid == levelID)
        }
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let pad: CGFloat = 16
        let w = bounds.width - pad * 2

        // Section 1: 7 switches (y = 66 .. 288)
        var y: CGFloat = 68
        for row in switchRows {
            row.frame = NSRect(x: pad, y: y, width: w, height: 30)
            y += 33
        }

        // Section 2: 4 instant buttons in 2x2 grid (y = 326 .. 388)
        let btnGap: CGFloat = 8
        let halfW = floor((w - btnGap) * 0.5)
        let actTop: CGFloat = 328
        for (idx, btn) in actionButtons.enumerated() {
            let col = idx % 2
            let row = idx / 2
            btn.frame = NSRect(
                x: pad + CGFloat(col) * (halfW + btnGap),
                y: actTop + CGFloat(row) * 32,
                width: halfW,
                height: 27
            )
        }

        // Section 3: 32-Stage Grid (y = 432 .. 648)
        prevStageBtn.frame = NSRect(x: bounds.width - pad - 186, y: 404, width: 89, height: 23)
        nextStageBtn.frame = NSRect(x: bounds.width - pad - 91, y: 404, width: 91, height: 23)

        let stageTop: CGFloat = 434
        let labelColW: CGFloat = 46
        let gridW = w - labelColW
        let cellGapX: CGFloat = 6
        let cellW = floor((gridW - cellGapX * 3) / 4.0)
        let cellH: CGFloat = 24
        let rowPitch: CGFloat = 27

        for world in 1...8 {
            let ry = stageTop + CGFloat(world - 1) * rowPitch
            for stage in 1...4 {
                let lid = LevelID(world: world, stage: stage)
                if let btn = stageButtons[lid] {
                    let cx = pad + labelColW + CGFloat(stage - 1) * (cellW + cellGapX)
                    btn.frame = NSRect(x: cx, y: ry, width: cellW, height: cellH)
                }
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        ArcadeUIInk.windowBg.setFill()
        bounds.fill()

        let pad: CGFloat = 16
        let w = bounds.width - pad * 2

        // Header
        ArcadeUIInk.drawText(
            "1985 经典作弊与 32 关直达器",
            in: NSRect(x: pad, y: 12, width: w - 120, height: 24),
            font: .systemFont(ofSize: 17, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
        ArcadeUIInk.drawText(
            "独立悬浮不冻结游戏  ·  当前 World \(currentLevel.code)  ·  生命 ×\(currentLives)  ·  金币 ×\(currentCoins)",
            in: NSRect(x: pad, y: 36, width: w, height: 16),
            font: .systemFont(ofSize: 11, weight: .medium),
            color: ArcadeUIInk.gold
        )

        let badgeText = currentConfig.hasAnyActive ? "已启用 \(currentConfig.activeCount) 项" : "1985 纯净原版"
        let badgeColor = currentConfig.hasAnyActive ? ArcadeUIInk.emerald : ArcadeUIInk.textMuted
        let badgeRect = NSRect(x: bounds.width - pad - 96, y: 13, width: 96, height: 21)
        badgeColor.withAlphaComponent(0.16).setFill()
        NSBezierPath(roundedRect: badgeRect, xRadius: 5, yRadius: 5).fill()
        badgeColor.withAlphaComponent(0.6).setStroke()
        NSBezierPath(roundedRect: badgeRect, xRadius: 5, yRadius: 5).stroke()
        ArcadeUIInk.drawText(
            badgeText,
            in: badgeRect.insetBy(dx: 4, dy: 3),
            font: .systemFont(ofSize: 10.5, weight: .bold),
            color: badgeColor,
            alignment: .center
        )

        // Section headers
        ArcadeUIInk.drawText(
            "即时道具与金币召唤",
            in: NSRect(x: pad, y: 306, width: 220, height: 17),
            font: .systemFont(ofSize: 12, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )

        ArcadeUIInk.drawText(
            "全 32 关自由选关（保留当前作弊）",
            in: NSRect(x: pad, y: 407, width: 230, height: 17),
            font: .systemFont(ofSize: 12, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )

        // World 1..8 row labels
        let stageTop: CGFloat = 434
        let rowPitch: CGFloat = 27
        for world in 1...8 {
            let ry = stageTop + CGFloat(world - 1) * rowPitch + 4
            let isCurW = (world == currentLevel.world)
            ArcadeUIInk.drawText(
                "W\(world)",
                in: NSRect(x: pad + 2, y: ry, width: 40, height: 16),
                font: .monospacedSystemFont(ofSize: 11.5, weight: isCurW ? .bold : .medium),
                color: isCurW ? ArcadeUIInk.gold : ArcadeUIInk.textMuted
            )
        }

        // Section 4: Controls card at bottom (y = 658 .. 806)
        let ctrlRect = NSRect(x: pad, y: 658, width: w, height: max(120, bounds.height - 672))
        ArcadeUIInk.cardBg.setFill()
        let ctrlShape = NSBezierPath(roundedRect: ctrlRect, xRadius: 8, yRadius: 8)
        ctrlShape.fill()
        ArcadeUIInk.border.setStroke()
        ctrlShape.lineWidth = 0.8
        ctrlShape.stroke()

        ArcadeUIInk.drawText(
            "1985 经典键位与手柄说明（全部作弊关闭时 100% 原版画面与 HUD）",
            in: NSRect(x: ctrlRect.minX + 12, y: ctrlRect.minY + 9, width: ctrlRect.width - 24, height: 16),
            font: .systemFont(ofSize: 11.5, weight: .bold),
            color: ArcadeUIInk.gold
        )

        let leftControls: [(String, String)] = [
            ("移动 / 蹲下进管", "← → ↓ / A D S"),
            ("跳跃 / 水下划水", "Space / Z / K"),
            ("冲刺 / 发射火球", "Shift / X / J"),
            ("纯净暂停 / 菜单", "P  /  Esc")
        ]
        let rightControls: [(String, String)] = [
            ("即时存档 / 读档", "F9 / F8 (⌘S/⇧⌘L)"),
            ("上 / 下一关快切", "⌘[  /  ⌘]"),
            ("返回典藏大厅", "⌘L"),
            ("手柄控制", "十字键 + A 跳 / X 跑")
        ]

        let colW = (ctrlRect.width - 32) * 0.5
        for (i, pair) in leftControls.enumerated() {
            let ry = ctrlRect.minY + 32 + CGFloat(i) * 21
            ArcadeUIInk.drawText(pair.0, in: NSRect(x: ctrlRect.minX + 12, y: ry, width: colW * 0.56, height: 16), font: .systemFont(ofSize: 11, weight: .medium), color: ArcadeUIInk.textSecondary)
            ArcadeUIInk.drawText(pair.1, in: NSRect(x: ctrlRect.minX + 12 + colW * 0.54, y: ry, width: colW * 0.46, height: 16), font: .monospacedSystemFont(ofSize: 10.5, weight: .semibold), color: ArcadeUIInk.textPrimary, alignment: .right)
        }
        for (i, pair) in rightControls.enumerated() {
            let ry = ctrlRect.minY + 32 + CGFloat(i) * 21
            let rx = ctrlRect.minX + 20 + colW
            ArcadeUIInk.drawText(pair.0, in: NSRect(x: rx, y: ry, width: colW * 0.54, height: 16), font: .systemFont(ofSize: 11, weight: .medium), color: ArcadeUIInk.textSecondary)
            ArcadeUIInk.drawText(pair.1, in: NSRect(x: rx + colW * 0.52, y: ry, width: colW * 0.48, height: 16), font: .monospacedSystemFont(ofSize: 10.5, weight: .semibold), color: ArcadeUIInk.textPrimary, alignment: .right)
        }
    }
}

@MainActor
final class ClassicTrainerFloatingPanel: NonFreezingCompanionPanel {
    let bodyView: ClassicTrainerContentView

    init(stageCatalog: [StageCatalogEntry]) {
        let rect = NSRect(x: 0, y: 0, width: 444, height: 804)
        self.bodyView = ClassicTrainerContentView(frame: rect, stageCatalog: stageCatalog)
        super.init(contentRect: rect, title: "作弊与选关 / 键位说明 · 1985 超级马里奥")
        self.contentView = bodyView
        self.minSize = NSSize(width: 444, height: 804)
        self.maxSize = NSSize(width: 480, height: 860)
    }
}

// MARK: - 2. Mario Combat 6-SWF Non-Freezing Controls & Combos Panel

@MainActor
final class CombatMovesContentView: NSView {
    private var edition: GameEdition
    private var invincible: Bool
    private let modeButton = NonStealingPillButton(title: "", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let scrollView = NSScrollView()
    private let textView = NSTextView()

    var onToggleMode: (() -> Void)?

    override var isFlipped: Bool { true }

    init(frame: NSRect, edition: GameEdition, invincible: Bool) {
        self.edition = edition
        self.invincible = invincible
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = ArcadeUIInk.windowBg.cgColor

        modeButton.onClick = { [weak self] in self?.onToggleMode?() }
        addSubview(modeButton)

        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false

        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.textContainerInset = NSSize(width: 2, height: 6)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        scrollView.documentView = textView
        addSubview(scrollView)

        update(edition: edition, invincible: invincible)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(edition: GameEdition, invincible: Bool) {
        self.edition = edition
        self.invincible = invincible
        modeButton.titleText = invincible ? "当前：无敌模式 ✓（点击切回原版）" : "当前：原版模式（点击切换无敌）"
        modeButton.accentColor = invincible ? ArcadeUIInk.gold : ArcadeUIInk.coral
        modeButton.isActiveHighlight = invincible
        textView.textStorage?.setAttributedString(Self.buildAttributedGuide(edition: edition, invincible: invincible))
        needsLayout = true
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let pad: CGFloat = 16
        let w = bounds.width - pad * 2
        modeButton.frame = NSRect(x: pad, y: 62, width: w, height: 28)
        scrollView.frame = NSRect(x: pad, y: 100, width: w, height: max(120, bounds.height - 114))
        let contentW = max(120, scrollView.contentSize.width)
        textView.frame.size.width = contentW
        textView.textContainer?.containerSize = NSSize(width: contentW, height: CGFloat.greatestFiniteMagnitude)
        if let lm = textView.layoutManager, let tc = textView.textContainer {
            lm.ensureLayout(for: tc)
            textView.frame.size.height = max(scrollView.contentSize.height, lm.usedRect(for: tc).height + 16)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        ArcadeUIInk.windowBg.setFill()
        bounds.fill()

        let pad: CGFloat = 16
        let w = bounds.width - pad * 2

        ArcadeUIInk.drawText(
            "\(edition.titleZh)  ·  键位与出招表",
            in: NSRect(x: pad, y: 12, width: w, height: 24),
            font: .systemFont(ofSize: 17, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
        ArcadeUIInk.drawText(
            "独立悬浮不冻结游戏  ·  \(edition.title) (\(edition.year))  ·  \(edition.players > 1 ? "\(edition.players) 人同屏" : "单人闯关")",
            in: NSRect(x: pad, y: 37, width: w, height: 16),
            font: .systemFont(ofSize: 11, weight: .medium),
            color: ArcadeUIInk.emerald
        )
    }

    private static func buildAttributedGuide(edition: GameEdition, invincible: Bool) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let pBody = NSMutableParagraphStyle()
        pBody.lineSpacing = 4
        pBody.paragraphSpacing = 6

        let pHead = NSMutableParagraphStyle()
        pHead.paragraphSpacingBefore = 10
        pHead.paragraphSpacing = 5

        let descAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: ArcadeUIInk.textSecondary,
            .paragraphStyle: pBody
        ]
        let headAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13.5, weight: .bold),
            .foregroundColor: ArcadeUIInk.gold,
            .paragraphStyle: pHead
        ]
        let rowActionAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
            .foregroundColor: ArcadeUIInk.textPrimary,
            .paragraphStyle: pBody
        ]
        let rowKeyAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .bold),
            .foregroundColor: ArcadeUIInk.coral,
            .paragraphStyle: pBody
        ]

        out.append(NSAttributedString(string: "\(edition.description)\n", attributes: descAttr))

        out.append(NSAttributedString(string: "核心键盘按键\n", attributes: headAttr))
        for ctrl in edition.controls {
            out.append(NSAttributedString(string: "• \(ctrl.action)：", attributes: rowActionAttr))
            out.append(NSAttributedString(string: "\(ctrl.key)\n", attributes: rowKeyAttr))
        }

        if !edition.combos.isEmpty {
            out.append(NSAttributedString(string: "必杀连招与实战技巧\n", attributes: headAttr))
            for combo in edition.combos {
                out.append(NSAttributedString(string: "★ \(combo)\n", attributes: rowActionAttr))
            }
        }

        let padLabels = [
            "十字键 / 左摇杆 ←", "十字键 / 左摇杆 →",
            "十字键 / 左摇杆 ↑", "十字键 / 左摇杆 ↓",
            "X 键", "Y / B 键", "Menu 键", "A 键", "LB 肩键", "RB 肩键", "RT 扳机", "LT 扳机"
        ]
        func appendGamepad(_ codes: [String]) {
            for (idx, code) in codes.prefix(padLabels.count).enumerated() where !code.isEmpty {
                out.append(NSAttributedString(string: "• \(padLabels[idx])  →  ", attributes: descAttr))
                out.append(NSAttributedString(string: "\(readableKey(code))\n", attributes: rowKeyAttr))
            }
        }

        out.append(NSAttributedString(string: "手柄映射 · 玩家 1\n", attributes: headAttr))
        appendGamepad(edition.gamepad)
        if edition.gamepad.contains("MouseLeft") || edition.gamepadP2.contains("MouseLeft") {
            out.append(NSAttributedString(string: "• 右摇杆：移动准星瞄准，配合射击键开火\n", attributes: descAttr))
        }
        if !edition.gamepadP2.isEmpty {
            out.append(NSAttributedString(string: "手柄映射 · 玩家 2\n", attributes: headAttr))
            appendGamepad(edition.gamepadP2)
        }

        out.append(NSAttributedString(string: "全局快捷键\n", attributes: headAttr))
        out.append(NSAttributedString(
            string: "⌘L 返回典藏大厅   ·   ⌘G 切换原版/无敌模式\n⌘R 重新开始本作   ·   ⌘⌥M 静音   ·   ⌘/ 开关本窗口\n",
            attributes: descAttr
        ))

        return out
    }

    private static func readableKey(_ code: String) -> String {
        switch code {
        case "ArrowLeft": return "←"
        case "ArrowRight": return "→"
        case "ArrowUp": return "↑"
        case "ArrowDown": return "↓"
        case "Space": return "空格 Space"
        case "MouseLeft": return "鼠标左键"
        case "MouseRight": return "鼠标右键"
        case "Enter": return "回车 Enter"
        case "Backspace": return "退格 Backspace"
        case "Escape": return "Esc"
        default:
            if code.hasPrefix("Key") { return String(code.dropFirst(3)) }
            if code.hasPrefix("Digit") { return String(code.dropFirst(5)) }
            return code
        }
    }
}

@MainActor
final class CombatMovesFloatingPanel: NonFreezingCompanionPanel {
    let bodyView: CombatMovesContentView

    init(edition: GameEdition, invincible: Bool) {
        let rect = NSRect(x: 0, y: 0, width: 416, height: 680)
        self.bodyView = CombatMovesContentView(frame: rect, edition: edition, invincible: invincible)
        super.init(contentRect: rect, title: "键位与出招窗 · \(edition.titleZh)")
        self.contentView = bodyView
        self.minSize = NSSize(width: 380, height: 540)
    }

    func update(edition: GameEdition, invincible: Bool) {
        self.title = "键位与出招窗 · \(edition.titleZh)"
        bodyView.update(edition: edition, invincible: invincible)
    }
}
