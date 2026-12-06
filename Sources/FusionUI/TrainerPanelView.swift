import AppKit
import CoreGraphics
import Foundation
import FusionCore
import FusionStorage
import FusionAudio

@MainActor
public final class TrainerPanelView: NSView {
    public let engine: BattleEngine
    public let saveStore: FusionSaveStore?
    public var onStageSelected: ((StageSpec) -> Void)?
    public var onTrainerMutated: (() -> Void)?

    public var selectedModeTab: GameMode = .adventure {
        didSet { needsDisplay = true }
    }

    private var toggleRects: [(Int, NSRect)] = []
    private var speedRects: [(Int, NSRect)] = []
    private var quickCmdRects: [(Int, NSRect)] = []
    private var modeTabRects: [(GameMode, NSRect)] = []
    private var stageItemRects: [(StageSpec, NSRect)] = []

    public override var isFlipped: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public init(frame: NSRect = NSRect(x: 0, y: 0, width: 980, height: 700), engine: BattleEngine, saveStore: FusionSaveStore? = nil) {
        self.engine = engine
        self.saveStore = saveStore
        self.selectedModeTab = engine.stage.mode
        super.init(frame: frame)
        self.wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)

        for (idx, rect) in toggleRects where rect.contains(pt) {
            switch idx {
            case 0: engine.trainer.infiniteSun.toggle()
            case 1: engine.trainer.infiniteCoins.toggle()
            case 2: engine.trainer.infiniteDiamonds.toggle()
            case 3: engine.trainer.noCooldown.toggle()
            case 4: engine.trainer.unlockAllUltimateRecipes.toggle()
            case 5: engine.trainer.invinciblePlants.toggle()
            case 6: engine.trainer.oneHitKill.toggle()
            case 7: engine.trainer.autoCollect.toggle()
            case 8: engine.trainer.resetAll()
            default: break
            }
            FusionSoundEngine.shared.play(.buttonClick)
            onTrainerMutated?()
            needsDisplay = true
            return
        }

        for (spd, rect) in speedRects where rect.contains(pt) {
            engine.trainer.gameSpeedMultiplier = spd
            FusionSoundEngine.shared.play(.buttonClick)
            onTrainerMutated?()
            needsDisplay = true
            return
        }

        for (cmd, rect) in quickCmdRects where rect.contains(pt) {
            switch cmd {
            case 0: engine.sun += 2000
            case 1: engine.spawnCatalystSupplyDrop()
            case 2: engine.offerModifierDraft()
            case 3: engine.triggerImmediateWave()
            case 4: engine.clearAllEnemyZombies()
            default: break
            }
            FusionSoundEngine.shared.play(.collectSun)
            onTrainerMutated?()
            needsDisplay = true
            return
        }

        for (mode, rect) in modeTabRects where rect.contains(pt) {
            selectedModeTab = mode
            FusionSoundEngine.shared.play(.buttonClick)
            return
        }

        for (stageSpec, rect) in stageItemRects where rect.contains(pt) {
            engine.switchStage(stageSpec)
            saveStore?.recordStageJump(stageSpec.id)
            onStageSelected?(stageSpec)
            FusionSoundEngine.shared.play(.fusionEmerald)
            needsDisplay = true
            return
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        toggleRects.removeAll()
        speedRects.removeAll()
        quickCmdRects.removeAll()
        modeTabRects.removeAll()
        stageItemRects.removeAll()

        NSColor(calibratedRed: 0.10, green: 0.11, blue: 0.14, alpha: 1.0).setFill()
        bounds.fill()

        // Top Title Header
        let header = NSRect(x: 16, y: 14, width: bounds.width - 32, height: 56)
        NSColor(calibratedRed: 0.20, green: 0.13, blue: 0.24, alpha: 0.98).setFill()
        let hp = NSBezierPath(roundedRect: header, xRadius: 12, yRadius: 12)
        hp.fill()
        NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.28, alpha: 0.90).setStroke()
        hp.lineWidth = 2.0
        hp.stroke()

        drawText("⚡ 实时免重启作弊器 & 全模式自由选关中控台（独立窗口 · 不冻结当前战斗）", at: NSPoint(x: 30, y: 22), font: .boldSystemFont(ofSize: 17.5), color: NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.45, alpha: 1))
        drawText("随时开关任意功能，当前草坪植物、波次与究极词条 100% 实时保持绝不重置！", at: NSPoint(x: 30, y: 45), font: .systemFont(ofSize: 12), color: NSColor(calibratedWhite: 0.82, alpha: 1))

        // Section 1: 3x3 Live Cheat Switches
        let toggles: [(String, String, Bool)] = [
            ("无限阳光 (≥9990)", "⌘⌥1", engine.trainer.infiniteSun),
            ("无限金币 (≥999k)", "⌘⌥2", engine.trainer.infiniteCoins),
            ("无限钻石 (≥9999)", "⌘⌥3", engine.trainer.infiniteDiamonds),
            ("卡片与手套零冷却", "⌘⌥4", engine.trainer.noCooldown),
            ("一键解锁全部究极配方", "⌘⌥5", engine.trainer.unlockAllUltimateRecipes),
            ("全场植物绝对无敌", "⌘⌥6", engine.trainer.invinciblePlants),
            ("全屏攻击一击必杀", "⌘⌥7", engine.trainer.oneHitKill),
            ("全自动磁吸收集掉落", "⌘⌥8", engine.trainer.autoCollect),
            ("一键关闭全部作弊", "⌘⌥0", false)
        ]

        let cols = 3
        let cardW: CGFloat = (bounds.width - 56) / 3.0
        let cardH: CGFloat = 48
        for (i, item) in toggles.enumerated() {
            let r = i / cols
            let c = i % cols
            let cr = NSRect(x: 16 + CGFloat(c) * (cardW + 12), y: 82 + CGFloat(r) * (cardH + 10), width: cardW, height: cardH)
            toggleRects.append((i, cr))

            let isReset = (i == 8)
            let isOn = item.2
            let bg = isOn
                ? NSColor(calibratedRed: 0.16, green: 0.44, blue: 0.26, alpha: 0.98)
                : (isReset ? NSColor(calibratedRed: 0.36, green: 0.16, blue: 0.16, alpha: 0.95) : NSColor(calibratedWhite: 0.17, alpha: 0.96))
            bg.setFill()
            let cp = NSBezierPath(roundedRect: cr, xRadius: 10, yRadius: 10)
            cp.fill()
            let border = isOn ? NSColor(calibratedRed: 0.38, green: 1.0, blue: 0.58, alpha: 1) : NSColor(calibratedWhite: 0.35, alpha: 0.65)
            border.setStroke()
            cp.lineWidth = isOn ? 2.2 : 1.2
            cp.stroke()

            let indicator = isReset ? "↺" : (isOn ? "● ON" : "○ OFF")
            let indColor = isReset ? NSColor.systemOrange : (isOn ? NSColor(calibratedRed: 0.45, green: 1.0, blue: 0.65, alpha: 1) : NSColor.lightGray)
            drawText(item.0, at: NSPoint(x: cr.minX + 12, y: cr.minY + 8), font: .boldSystemFont(ofSize: 13), color: .white)
            drawText("快捷键 \(item.1)", at: NSPoint(x: cr.minX + 12, y: cr.minY + 27), font: .systemFont(ofSize: 10.5), color: NSColor(calibratedWhite: 0.72, alpha: 1))
            drawText(indicator, at: NSPoint(x: cr.maxX - 58, y: cr.minY + 15), font: .boldSystemFont(ofSize: 12.5), color: indColor)
        }

        // Section 2: Speed Bar & Instant Battlefield Action Buttons
        let barY: CGFloat = 262
        drawText("战斗倍速：", at: NSPoint(x: 18, y: barY + 8), font: .boldSystemFont(ofSize: 13), color: .white)
        for (idx, spd) in [1, 2, 3].enumerated() {
            let sr = NSRect(x: 92 + CGFloat(idx) * 68, y: barY, width: 62, height: 34)
            speedRects.append((spd, sr))
            let sel = engine.trainer.gameSpeedMultiplier == spd
            (sel ? NSColor(calibratedRed: 0.96, green: 0.74, blue: 0.18, alpha: 1) : NSColor(calibratedWhite: 0.20, alpha: 1)).setFill()
            NSBezierPath(roundedRect: sr, xRadius: 8, yRadius: 8).fill()
            drawCenteredText("\(spd)x 倍速", in: sr, font: .boldSystemFont(ofSize: 12), color: sel ? .black : .white)
        }

        let quickLabels = ["+2000 阳光", "空投铁桶+头盔", "弹出三选一词条", "立即刷下一波", "秒清全场僵尸"]
        var qx: CGFloat = 314
        for (idx, lbl) in quickLabels.enumerated() {
            let qw: CGFloat = 124
            let qr = NSRect(x: qx, y: barY, width: qw, height: 34)
            quickCmdRects.append((idx, qr))
            NSColor(calibratedRed: 0.22, green: 0.26, blue: 0.36, alpha: 0.96).setFill()
            let qp = NSBezierPath(roundedRect: qr, xRadius: 8, yRadius: 8)
            qp.fill()
            NSColor(calibratedRed: 0.55, green: 0.78, blue: 1.0, alpha: 0.8).setStroke()
            qp.stroke()
            drawCenteredText(lbl, in: qr, font: .boldSystemFont(ofSize: 11.5), color: .white)
            qx += qw + 8
        }

        // Section 3: Direct Mode & Stage Selector (47 Stages across 4 Modes!)
        let stagePanel = NSRect(x: 16, y: 310, width: bounds.width - 32, height: bounds.height - 326)
        NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.20, alpha: 0.98).setFill()
        let sp = NSBezierPath(roundedRect: stagePanel, xRadius: 12, yRadius: 12)
        sp.fill()
        NSColor(calibratedWhite: 0.35, alpha: 0.6).setStroke()
        sp.stroke()

        var mx: CGFloat = stagePanel.minX + 14
        for mode in GameMode.allCases {
            let count = ZombieAndStageCatalog.allStages.filter { $0.mode == mode }.count
            let mr = NSRect(x: mx, y: stagePanel.minY + 12, width: 220, height: 34)
            modeTabRects.append((mode, mr))
            let sel = selectedModeTab == mode
            (sel ? NSColor(calibratedRed: 0.22, green: 0.54, blue: 0.32, alpha: 1) : NSColor(calibratedWhite: 0.22, alpha: 1)).setFill()
            let mp = NSBezierPath(roundedRect: mr, xRadius: 8, yRadius: 8)
            mp.fill()
            if sel {
                NSColor.systemYellow.setStroke()
                mp.lineWidth = 2.0
                mp.stroke()
            }
            drawCenteredText("\(mode.titleCN) (\(count)关)", in: mr, font: .boldSystemFont(ofSize: 12.5), color: .white)
            mx += 228
        }

        let stages = ZombieAndStageCatalog.allStages.filter { $0.mode == selectedModeTab }
        let sCols = 5
        let sw: CGFloat = (stagePanel.width - 28 - CGFloat(sCols - 1) * 8) / CGFloat(sCols)
        let sh: CGFloat = 56
        for (idx, st) in stages.enumerated() {
            let r = idx / sCols
            let c = idx % sCols
            let sr = NSRect(
                x: stagePanel.minX + 14 + CGFloat(c) * (sw + 8),
                y: stagePanel.minY + 58 + CGFloat(r) * (sh + 8),
                width: sw,
                height: sh
            )
            stageItemRects.append((st, sr))

            let isCurrent = engine.stage.id == st.id
            let sBG = isCurrent
                ? NSColor(calibratedRed: 0.36, green: 0.26, blue: 0.08, alpha: 0.98)
                : NSColor(calibratedWhite: 0.19, alpha: 0.96)
            sBG.setFill()
            let stp = NSBezierPath(roundedRect: sr, xRadius: 8, yRadius: 8)
            stp.fill()
            let sBorder = isCurrent ? NSColor.systemYellow : NSColor(calibratedWhite: 0.42, alpha: 0.55)
            sBorder.setStroke()
            stp.lineWidth = isCurrent ? 2.4 : 1.1
            stp.stroke()

            drawText("[\(st.code)] \(st.scene.titleCN)", at: NSPoint(x: sr.minX + 8, y: sr.minY + 6), font: .boldSystemFont(ofSize: 11), color: isCurrent ? .systemYellow : NSColor(calibratedRed: 0.58, green: 0.92, blue: 0.68, alpha: 1))
            drawText(String(st.nameCN.prefix(11)), at: NSPoint(x: sr.minX + 8, y: sr.minY + 26), font: .systemFont(ofSize: 11.5, weight: .medium), color: .white)
        }
    }

    private func drawText(_ text: String, at pt: NSPoint, font: NSFont, color: NSColor) {
        (text as NSString).draw(at: pt, withAttributes: [.font: font, .foregroundColor: color])
    }

    private func drawCenteredText(_ text: String, in rect: NSRect, font: NSFont, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        let sz = (text as NSString).size(withAttributes: attrs)
        (text as NSString).draw(in: NSRect(x: rect.minX, y: rect.minY + (rect.height - sz.height) * 0.5, width: rect.width, height: sz.height + 2), withAttributes: attrs)
    }
}

@MainActor
public final class TrainerWindowController: NSWindowController {
    public let trainerView: TrainerPanelView

    public init(engine: BattleEngine, saveStore: FusionSaveStore?) {
        let view = TrainerPanelView(engine: engine, saveStore: saveStore)
        self.trainerView = view
        let panel = NSPanel(
            contentRect: NSRect(x: 200, y: 160, width: 980, height: 700),
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.title = "植物大战僵尸：融合版 — 实时免重启作弊与自由选关控制窗"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.contentView = view
        super.init(window: panel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func presentLive() {
        trainerView.selectedModeTab = trainerView.engine.stage.mode
        trainerView.needsDisplay = true
        window?.orderFront(nil)
    }
}
