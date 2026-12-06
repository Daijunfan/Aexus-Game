import AppKit
import CoreGraphics
import Foundation
import FusionCore
import FusionAssets
import FusionAudio

@MainActor
public final class LawnBattleView: NSView {
    public let engine: BattleEngine
    public var onOpenAlmanac: ((String?) -> Void)?
    public var onOpenTrainer: (() -> Void)?
    public var onSelectModeQuick: ((GameMode) -> Void)?

    public var hoverCell: (row: Int, col: Int)? = nil {
        didSet { needsDisplay = true }
    }
    public var animationClock: Double = 0

    // Interactive hit regions cached during draw (exposed read-only for 1024x680 non-overlap layout verification)
    public private(set) var deckCardRects: [NSRect] = []
    public private(set) var shovelRect: NSRect = .zero
    public private(set) var gloveRect: NSRect = .zero
    public private(set) var almanacBtnRect: NSRect = .zero
    public private(set) var trainerBtnRect: NSRect = .zero
    private var speedBtnRects: [(Int, NSRect)] = []
    private var modeTabRects: [(GameMode, NSRect)] = []
    private var modifierCardRects: [(String, NSRect)] = []
    private var outcomeRestartRect: NSRect = .zero
    private var outcomeNextStageRect: NSRect = .zero

    public override var isFlipped: Bool { true }
    public override var acceptsFirstResponder: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public init(frame: NSRect = NSRect(x: 0, y: 0, width: 1280, height: 800), engine: BattleEngine) {
        self.engine = engine
        super.init(frame: frame)
        self.wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for ta in trackingAreas { removeTrackingArea(ta) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    // MARK: - Grid Geometry (Pixel-Aligned to Authentic PopCap 1400x600 Backgrounds)
    public var playfieldRect: NSRect {
        let topY: CGFloat = 104
        let bottomH: CGFloat = 42
        return NSRect(x: 0, y: topY, width: bounds.width, height: max(200, bounds.height - topY - bottomH))
    }

    public var lawnRect: NSRect {
        let pf = playfieldRect
        // PopCap background crop x = 160..1035 (width 875); grass columns 0..8 span x = 253..997
        let leftFrac: CGFloat = (253.0 - 160.0) / 875.0
        let widthFrac: CGFloat = (997.0 - 253.0) / 875.0
        let isSixRow = engine.stage.scene.rowCount == 6
        // In PopCap 600px height: 5-row grass spans y = 76..576; 6-row Pool/Fog spans y = 82..592 (rows 2..3 = 252..422 exact pool water!)
        let topFrac: CGFloat = isSixRow ? (82.0 / 600.0) : (76.0 / 600.0)
        let heightFrac: CGFloat = isSixRow ? (510.0 / 600.0) : (500.0 / 600.0)
        return NSRect(
            x: pf.minX + pf.width * leftFrac,
            y: pf.minY + pf.height * topFrac,
            width: pf.width * widthFrac,
            height: pf.height * heightFrac
        )
    }

    public func cellRect(row: Int, col: Int) -> NSRect {
        let lr = lawnRect
        let rows = CGFloat(max(1, engine.stage.scene.rowCount))
        let cols = CGFloat(max(1, engine.stage.scene.colCount))
        let cw = lr.width / cols
        let ch = lr.height / rows
        return NSRect(x: lr.minX + CGFloat(col) * cw, y: lr.minY + CGFloat(row) * ch, width: cw, height: ch)
    }

    public func gridCoord(at pt: NSPoint) -> (row: Int, col: Int)? {
        let lr = lawnRect
        guard lr.contains(pt) else { return nil }
        let rows = engine.stage.scene.rowCount
        let cols = engine.stage.scene.colCount
        let c = Int((pt.x - lr.minX) / (lr.width / CGFloat(cols)))
        let r = Int((pt.y - lr.minY) / (lr.height / CGFloat(rows)))
        guard r >= 0, r < rows, c >= 0, c < cols else { return nil }
        return (r, c)
    }

    // MARK: - Input Handling
    public override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        hoverCell = gridCoord(at: pt)
    }

    public override func mouseExited(with event: NSEvent) {
        hoverCell = nil
    }

    public override func rightMouseDown(with event: NSEvent) {
        engine.selectedDeckIndex = nil
        engine.isShovelSelected = false
        engine.isGloveSelected = false
        engine.glovePickedSource = nil
        FusionSoundEngine.shared.play(.buttonClick)
        needsDisplay = true
    }

    public override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)

        // Outcome overlay buttons (modal over lawn)
        if engine.outcome != .ongoing {
            if outcomeRestartRect.contains(pt) {
                engine.switchStage(engine.stage)
                FusionSoundEngine.shared.play(.buttonClick)
                needsDisplay = true
                return
            }
            if engine.outcome == .victory && outcomeNextStageRect.contains(pt) {
                if let idx = ZombieAndStageCatalog.allStages.firstIndex(where: { $0.id == engine.stage.id }),
                   idx + 1 < ZombieAndStageCatalog.allStages.count {
                    engine.switchStage(ZombieAndStageCatalog.allStages[idx + 1])
                } else {
                    engine.switchStage(engine.stage)
                }
                FusionSoundEngine.shared.play(.buttonClick)
                needsDisplay = true
                return
            }
            return
        }

        // Pending Odyssey Modifier 3-Choice Cards (block accidental click-through onto lawn while drafting!)
        if !engine.pendingModifierChoices.isEmpty {
            for (modId, rect) in modifierCardRects where rect.contains(pt) {
                engine.selectModifier(modId)
                FusionSoundEngine.shared.play(.fusionUltimate)
                needsDisplay = true
                return
            }
            if almanacBtnRect.contains(pt) {
                onOpenAlmanac?(nil)
                return
            }
            if trainerBtnRect.contains(pt) {
                onOpenTrainer?()
                return
            }
            return
        }

        // Top HUD Quick Buttons
        if almanacBtnRect.contains(pt) {
            let focusPlant: String? = hoverCell.flatMap { engine.grid[$0.row][$0.col].mainPlantId }
            onOpenAlmanac?(focusPlant)
            FusionSoundEngine.shared.play(.buttonClick)
            return
        }
        if trainerBtnRect.contains(pt) {
            onOpenTrainer?()
            FusionSoundEngine.shared.play(.buttonClick)
            return
        }
        for (spd, rect) in speedBtnRects where rect.contains(pt) {
            engine.trainer.gameSpeedMultiplier = spd
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }
        for (mode, rect) in modeTabRects where rect.contains(pt) {
            onSelectModeQuick?(mode)
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }

        // Shovel & Fusion Glove
        if shovelRect.contains(pt) {
            guard engine.stage.puzzleSubmode != .iZombieAttack else {
                FusionSoundEngine.shared.play(.buzzer)
                return
            }
            engine.isShovelSelected.toggle()
            engine.selectedDeckIndex = nil
            engine.isGloveSelected = false
            engine.glovePickedSource = nil
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }
        if gloveRect.contains(pt) {
            guard engine.stage.puzzleSubmode != .iZombieAttack else {
                FusionSoundEngine.shared.play(.buzzer)
                return
            }
            if engine.gloveCooldown <= 0 || engine.trainer.noCooldown {
                engine.isGloveSelected.toggle()
                engine.selectedDeckIndex = nil
                engine.isShovelSelected = false
                engine.glovePickedSource = nil
                FusionSoundEngine.shared.play(.buttonClick)
            } else {
                FusionSoundEngine.shared.play(.buzzer)
            }
            needsDisplay = true
            return
        }

        // Deck Seed Cards
        for (idx, rect) in deckCardRects.enumerated() where rect.contains(pt) {
            if engine.selectedDeckIndex == idx {
                engine.selectedDeckIndex = nil
            } else {
                engine.selectedDeckIndex = idx
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }

        // Lawn Click (Collectible / Plant / Real-Time Fusion / Glove / I, Zombie)
        if let (r, c) = gridCoord(at: pt) {
            _ = engine.performActionAt(row: r, col: c)
            needsDisplay = true
        }
    }

    public override func keyDown(with event: NSEvent) {
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if !engine.pendingModifierChoices.isEmpty {
            if let num = Int(chars), num >= 1, num <= engine.pendingModifierChoices.count {
                engine.selectModifier(engine.pendingModifierChoices[num - 1].id)
                needsDisplay = true
            }
            return
        }
        switch chars {
        case "s":
            guard engine.stage.puzzleSubmode != .iZombieAttack else { return }
            engine.isShovelSelected.toggle()
            engine.selectedDeckIndex = nil
            engine.isGloveSelected = false
            engine.glovePickedSource = nil
        case "g":
            guard engine.stage.puzzleSubmode != .iZombieAttack else { return }
            if engine.gloveCooldown <= 0 || engine.trainer.noCooldown {
                engine.isGloveSelected.toggle()
                engine.selectedDeckIndex = nil
                engine.isShovelSelected = false
                engine.glovePickedSource = nil
            }
        case "b":
            onOpenAlmanac?(nil)
        case "k":
            onOpenTrainer?()
        case "m":
            FusionSoundEngine.shared.toggleMute()
        case "1", "2", "3", "4", "5", "6", "7", "8", "9":
            if let num = Int(chars), num - 1 < engine.deckIds.count {
                engine.selectedDeckIndex = num - 1
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "0":
            if 9 < engine.deckIds.count {
                engine.selectedDeckIndex = 9
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "-":
            if 10 < engine.deckIds.count {
                engine.selectedDeckIndex = 10
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "=":
            if 11 < engine.deckIds.count {
                engine.selectedDeckIndex = 11
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "[":
            if 12 < engine.deckIds.count {
                engine.selectedDeckIndex = 12
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "]":
            if 13 < engine.deckIds.count {
                engine.selectedDeckIndex = 13
                engine.isShovelSelected = false
                engine.isGloveSelected = false
                engine.glovePickedSource = nil
            }
        case "r":
            engine.switchStage(engine.stage)
        case "\u{1b}": // Esc cancels selection
            engine.selectedDeckIndex = nil
            engine.isShovelSelected = false
            engine.isGloveSelected = false
            engine.glovePickedSource = nil
        default:
            super.keyDown(with: event)
            return
        }
        needsDisplay = true
    }

    // MARK: - Main Rendering Pipeline
    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let media = FusionMediaStore.shared

        // 1. Authentic PopCap Lawn Background (aligned 1:1 with lawnRect columns & pool lanes)
        NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.10, alpha: 1.0).setFill()
        bounds.fill()
        if let bg = media.backgroundImage(for: engine.stage.scene) {
            let srcCrop = NSRect(x: bg.size.width * (160.0 / 1400.0), y: 0, width: bg.size.width * (875.0 / 1400.0), height: bg.size.height)
            bg.draw(in: playfieldRect, from: srcCrop, operation: .copy, fraction: 1.0, respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)])
        } else {
            NSColor(calibratedRed: 0.18, green: 0.44, blue: 0.16, alpha: 1.0).setFill()
            playfieldRect.fill()
        }

        // Subtle atmospheric tint for Night / Fog
        if engine.stage.scene == .nightGrave5x9 || engine.stage.scene == .fogPool6x9 {
            NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.22, alpha: 0.24).setFill()
            playfieldRect.fill()
        }

        drawLawnGridAndCompatibleFusionRings(ctx: ctx, media: media)
        drawLeftDefenseLine(ctx: ctx, media: media)
        drawPlantsAndShells(ctx: ctx, media: media)
        drawZombies(ctx: ctx, media: media)
        drawProjectilesAndCollectibles(ctx: ctx, media: media)
        drawVisualBursts(ctx: ctx)
        drawFogOverlayIfNeeded(ctx: ctx)
        drawHoveredCellFusionPreviewOverlay(ctx: ctx, media: media)
        drawTopSeedBankAndHUD(ctx: ctx, media: media)
        drawBottomStatusBar(ctx: ctx)

        if !engine.pendingModifierChoices.isEmpty {
            drawModifierDraftOverlay(ctx: ctx)
        }
        if engine.outcome != .ongoing {
            drawOutcomeBanner(ctx: ctx)
        }
    }

    // MARK: - Sub-Renderers
    private func drawLawnGridAndCompatibleFusionRings(ctx: CGContext, media: FusionMediaStore) {
        let rows = engine.stage.scene.rowCount
        let cols = engine.stage.scene.colCount
        let pulse = CGFloat(0.65 + 0.35 * sin(animationClock * 5.2))

        for r in 0..<rows {
            for c in 0..<cols {
                let rect = cellRect(row: r, col: c)
                let isWater = engine.stage.scene.isWaterRow(r)
                let checker = (r + c) % 2 == 0

                // Subtle checkerboard guide so authentic PopCap turf & caustic pool water shine cleanly
                if isWater {
                    let alpha: CGFloat = checker ? 0.10 : 0.03
                    NSColor(calibratedRed: 0.06, green: 0.58, blue: 0.88, alpha: alpha).setFill()
                    rect.insetBy(dx: 1, dy: 1).fill()
                } else if engine.stage.scene == .roofSlope5x9 {
                    let alpha: CGFloat = checker ? 0.10 : 0.04
                    NSColor(calibratedRed: 0.62, green: 0.28, blue: 0.18, alpha: alpha).setFill()
                    rect.insetBy(dx: 1, dy: 1).fill()
                } else {
                    let alpha: CGFloat = checker ? 0.07 : 0.02
                    NSColor(calibratedRed: 0.22, green: 0.68, blue: 0.18, alpha: alpha).setFill()
                    rect.insetBy(dx: 1, dy: 1).fill()
                }

                // Subtle grid border
                NSColor(calibratedWhite: 1.0, alpha: 0.09).setStroke()
                let border = NSBezierPath(rect: rect)
                border.lineWidth = 1.0
                border.stroke()

                let cell = engine.grid[r][c]

                // Ice Trail or Nuclear Frost Radiation Zone
                if cell.iceTrailTimer > 0 {
                    NSColor(calibratedRed: 0.65, green: 0.90, blue: 1.0, alpha: 0.45).setFill()
                    NSBezierPath(roundedRect: rect.insetBy(dx: 3, dy: 6), xRadius: 8, yRadius: 8).fill()
                }
                if cell.radiationTimer > 0 {
                    NSColor(calibratedRed: 0.48, green: 0.92, blue: 1.0, alpha: 0.32 * pulse).setFill()
                    NSBezierPath(ovalIn: rect.insetBy(dx: -6, dy: -4)).fill()
                }

                // Night Tombstone
                if cell.hasTombstone {
                    if let tomb = media.uiImage("tombstone.png") {
                        tomb.draw(in: rect.insetBy(dx: rect.width * 0.14, dy: rect.height * 0.06), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                    } else {
                        NSColor(calibratedWhite: 0.42, alpha: 0.95).setFill()
                        NSBezierPath(roundedRect: rect.insetBy(dx: 18, dy: 10), xRadius: 12, yRadius: 12).fill()
                    }
                }

                // Highlight ALL compatible Fusion cells across the lawn when holding a seed card or Glove plant!
                if case .fuse(let preview) = engine.evaluateHoverAction(row: r, col: c) {
                    let isUltimate = preview.aura == .goldenUltimate
                    let ringColor = isUltimate
                        ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.18, alpha: 0.85)
                        : NSColor(calibratedRed: 0.22, green: 1.0, blue: 0.46, alpha: 0.80)
                    let fillGlow = isUltimate
                        ? NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.12, alpha: 0.22 * pulse)
                        : NSColor(calibratedRed: 0.16, green: 0.95, blue: 0.42, alpha: 0.20 * pulse)

                    let auraOval = NSRect(
                        x: rect.minX + 6,
                        y: rect.maxY - rect.height * 0.44,
                        width: rect.width - 12,
                        height: rect.height * 0.38
                    )
                    fillGlow.setFill()
                    NSBezierPath(ovalIn: auraOval).fill()
                    ringColor.setStroke()
                    let p = NSBezierPath(ovalIn: auraOval)
                    p.lineWidth = isUltimate ? 3.5 : 2.8
                    p.stroke()
                }
            }
        }

        // In I, Zombie mode, draw the iconic Crimson Deployment Line between Col 4 and Col 5!
        if engine.stage.puzzleSubmode == .iZombieAttack {
            let lineX = cellRect(row: 0, col: 5).minX
            let lr = lawnRect
            NSColor(calibratedRed: 1.0, green: 0.22, blue: 0.22, alpha: 0.88).setStroke()
            let line = NSBezierPath()
            line.move(to: NSPoint(x: lineX, y: lr.minY))
            line.line(to: NSPoint(x: lineX, y: lr.maxY))
            line.lineWidth = 3.5
            line.setLineDash([10, 6], count: 2, phase: 0)
            line.stroke()
            drawPillText("右侧红线区投放融合僵尸 ➔", at: NSPoint(x: lineX + 12, y: lr.minY + 6), bg: NSColor(calibratedRed: 0.55, green: 0.08, blue: 0.08, alpha: 0.88), fg: .white, fontSize: 12)
        }
    }

    private func drawLeftDefenseLine(ctx: CGContext, media: FusionMediaStore) {
        let rows = engine.stage.scene.rowCount
        for r in 0..<rows {
            let firstCell = cellRect(row: r, col: 0)
            let slotRect = NSRect(x: firstCell.minX - firstCell.width * 0.76, y: firstCell.minY + firstCell.height * 0.16, width: firstCell.width * 0.68, height: firstCell.height * 0.70)

            if engine.stage.puzzleSubmode == .iZombieAttack {
                if r < engine.brainsAvailable.count && engine.brainsAvailable[r] {
                    // Draw juicy pink Brain target at left edge of lane!
                    let brainRect = NSRect(x: firstCell.minX - firstCell.width * 0.62, y: firstCell.minY + firstCell.height * 0.24, width: 54, height: 44)
                    NSColor(calibratedRed: 1.0, green: 0.54, blue: 0.68, alpha: 0.98).setFill()
                    let bp = NSBezierPath(roundedRect: brainRect, xRadius: 18, yRadius: 18)
                    bp.fill()
                    NSColor(calibratedRed: 0.62, green: 0.16, blue: 0.28, alpha: 1.0).setStroke()
                    bp.lineWidth = 2.5
                    bp.stroke()
                    drawCenteredText("🧠", in: brainRect, font: .systemFont(ofSize: 26), color: .white)
                }
            } else if r < engine.lawnMowersAvailable.count && engine.lawnMowersAvailable[r] {
                let imgName: String
                if engine.stage.scene.isWaterRow(r) {
                    imgName = "poolcleaner.png"
                } else if engine.stage.scene == .roofSlope5x9 {
                    imgName = "roofcleaner.png"
                } else {
                    imgName = "lawnmower.png"
                }
                if let img = media.uiImage(imgName) {
                    img.draw(in: slotRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }
            }
        }
    }

    private func drawPlantsAndShells(ctx: CGContext, media: FusionMediaStore) {
        let rows = engine.stage.scene.rowCount
        let cols = engine.stage.scene.colCount

        for r in 0..<rows {
            for c in 0..<cols {
                let cell = engine.grid[r][c]
                let rect = cellRect(row: r, col: c)
                let phase = sin(animationClock * 3.8 + Double(r * 3 + c))
                let altPose = phase > 0.15

                // 1. Carrier (Lily Pad / Flower Pot)
                if let cid = cell.carrierId, let cImg = media.plantImage(id: cid, alternatePose: false) {
                    let cRect = NSRect(
                        x: rect.minX + rect.width * 0.08,
                        y: rect.minY + rect.height * 0.34,
                        width: rect.width * 0.84,
                        height: rect.height * 0.64
                    )
                    cImg.draw(in: cRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }

                // 2. Main Plant
                if let mid = cell.mainPlantId, let spec = PlantCatalog.byId[mid] {
                    let isGlovePicked = (engine.glovePickedSource?.row == r && engine.glovePickedSource?.col == c)
                    let bob = CGFloat(phase * 2.2)
                    let scaleBoost: CGFloat = (spec.tier == .ultimate) ? 1.08 : 0.94
                    let pw = rect.width * scaleBoost
                    let ph = rect.height * scaleBoost
                    let pRect = NSRect(
                        x: rect.midX - pw * 0.5,
                        y: rect.maxY - ph - 4 + bob - (cell.carrierId != nil ? 6 : 0),
                        width: pw,
                        height: ph
                    )

                    // Ultimate golden ground halo under planted Ultimate plants!
                    if spec.tier == .ultimate {
                        let uHalo = NSRect(x: rect.minX + 8, y: rect.maxY - 30, width: rect.width - 16, height: 24)
                        NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.22, alpha: 0.36).setFill()
                        NSBezierPath(ovalIn: uHalo).fill()
                    }

                    if let pImg = media.plantImage(id: mid, alternatePose: altPose) {
                        pImg.draw(in: pRect, from: .zero, operation: .sourceOver, fraction: isGlovePicked ? 0.45 : 1.0, respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)])
                    }

                    // Undying berserk crimson ring for Cherrizilla at 1 HP
                    if cell.undyingTimer > 0 {
                        NSColor(calibratedRed: 1.0, green: 0.16, blue: 0.24, alpha: 0.88).setStroke()
                        let uRing = NSBezierPath(ovalIn: pRect.insetBy(dx: 4, dy: 4))
                        uRing.lineWidth = 3.0
                        uRing.stroke()
                    }

                    // Compact HP bar & Tier star for Ultimates / High-HP shields / Damaged plants
                    if spec.tier == .ultimate || spec.maxHP >= 1500 || cell.mainHP < cell.mainMaxHP * 0.98 {
                        let ratio = CGFloat(max(0, min(1, cell.mainHP / max(1, cell.mainMaxHP))))
                        let barW = rect.width * 0.76
                        let barRect = NSRect(x: rect.midX - barW * 0.5, y: rect.minY + 3, width: barW, height: 6)
                        NSColor(calibratedWhite: 0.08, alpha: 0.78).setFill()
                        NSBezierPath(roundedRect: barRect, xRadius: 3, yRadius: 3).fill()
                        let hpColor: NSColor = spec.tier == .ultimate
                            ? NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.22, alpha: 0.98)
                            : NSColor(calibratedRed: 0.24, green: 0.92, blue: 0.38, alpha: 0.95)
                        hpColor.setFill()
                        NSBezierPath(roundedRect: NSRect(x: barRect.minX, y: barRect.minY, width: barRect.width * ratio, height: barRect.height), xRadius: 3, yRadius: 3).fill()
                    }
                }

                // 3. Pumpkin / Steel / Laser / Mecha Shell Overlay
                if let sid = cell.shellId, let sImg = media.plantImage(id: sid, alternatePose: altPose) {
                    let sRect = NSRect(
                        x: rect.minX + 2,
                        y: rect.maxY - rect.height * 0.66,
                        width: rect.width - 4,
                        height: rect.height * 0.64
                    )
                    sImg.draw(in: sRect, from: .zero, operation: .sourceOver, fraction: 0.88, respectFlipped: true, hints: nil)

                    let sRatio = CGFloat(max(0, min(1, cell.shellHP / max(1, cell.shellMaxHP))))
                    let sbRect = NSRect(x: rect.minX + 12, y: rect.minY + 10, width: rect.width - 24, height: 4)
                    NSColor(calibratedRed: 0.22, green: 0.86, blue: 1.0, alpha: 0.92).setFill()
                    NSBezierPath(roundedRect: NSRect(x: sbRect.minX, y: sbRect.minY, width: sbRect.width * sRatio, height: sbRect.height), xRadius: 2, yRadius: 2).fill()
                }
            }
        }
    }

    private func drawZombies(ctx: CGContext, media: FusionMediaStore) {
        let sorted = engine.zombies.sorted { $0.row < $1.row }
        for z in sorted {
            let baseCell = cellRect(row: z.row, col: 0)
            let xCenter = lawnRect.minX + (CGFloat(z.x) + 0.5) * baseCell.width
            let isGiant = z.specId.contains("gargantuar")
            let scale: CGFloat = isGiant ? 1.38 : 1.06
            let zw = baseCell.width * scale
            let zh = baseCell.height * scale
            let flyOffset: CGFloat = z.specId == "balloon_zombie" ? -26 : 0
            let zRect = NSRect(x: xCenter - zw * 0.5, y: baseCell.maxY - zh - 2 + flyOffset, width: zw, height: zh)

            let alt = sin(z.animPhase * .pi * 2) > 0
            if let zImg = media.zombieImage(id: z.specId, alternatePose: alt) {
                ctx.saveGState()
                if z.isHypnotized {
                    // Flip horizontally so charmed zombies face & march RIGHT!
                    ctx.translateBy(x: zRect.midX, y: zRect.midY)
                    ctx.scaleBy(x: -1, y: 1)
                    ctx.translateBy(x: -zRect.midX, y: -zRect.midY)
                }
                zImg.draw(in: zRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)])
                ctx.restoreGState()
            }

            // Status Tints (Hypnotized / Frozen / Chilled / Burning)
            if z.isHypnotized {
                NSColor(calibratedRed: 0.95, green: 0.32, blue: 1.0, alpha: 0.36).setStroke()
                let hp = NSBezierPath(ovalIn: zRect.insetBy(dx: 8, dy: 8))
                hp.lineWidth = 3.0
                hp.stroke()
            } else if z.freezeTimer > 0 {
                NSColor(calibratedRed: 0.42, green: 0.88, blue: 1.0, alpha: 0.52).setFill()
                NSBezierPath(roundedRect: NSRect(x: zRect.minX + 14, y: zRect.maxY - 26, width: zRect.width - 28, height: 22), xRadius: 6, yRadius: 6).fill()
            } else if z.burnTimer > 0 {
                NSColor(calibratedRed: 1.0, green: 0.38, blue: 0.12, alpha: 0.35).setFill()
                NSBezierPath(ovalIn: zRect.insetBy(dx: 14, dy: 14)).fill()
            }

            // Zombie HP + Armor bar
            let maxTot = max(1.0, z.maxHP + z.maxArmorHP)
            let curTot = max(0.0, z.totalHP)
            if curTot < maxTot * 0.99 || isGiant || z.maxArmorHP >= 1000 {
                let bw: CGFloat = isGiant ? 76 : 52
                let bRect = NSRect(x: zRect.midX - bw * 0.5, y: max(lawnRect.minY, zRect.minY - 6), width: bw, height: 6)
                NSColor(calibratedWhite: 0.08, alpha: 0.80).setFill()
                NSBezierPath(roundedRect: bRect, xRadius: 3, yRadius: 3).fill()
                let fillCol = z.isHypnotized
                    ? NSColor(calibratedRed: 0.95, green: 0.38, blue: 1.0, alpha: 0.95)
                    : (isGiant ? NSColor(calibratedRed: 1.0, green: 0.25, blue: 0.35, alpha: 0.96) : NSColor(calibratedRed: 1.0, green: 0.55, blue: 0.18, alpha: 0.95))
                fillCol.setFill()
                NSBezierPath(roundedRect: NSRect(x: bRect.minX, y: bRect.minY, width: bw * CGFloat(curTot / maxTot), height: 6), xRadius: 3, yRadius: 3).fill()
            }
        }
    }

    private func drawProjectilesAndCollectibles(ctx: CGContext, media: FusionMediaStore) {
        let c0 = cellRect(row: 0, col: 0)
        for p in engine.projectiles {
            let px = lawnRect.minX + CGFloat(p.x) * c0.width
            let py = lawnRect.minY + (CGFloat(p.continuousRow) + 0.42 + CGFloat(p.yOffset)) * c0.height

            let (imgName, fallbackColor, sz): (String?, NSColor, CGFloat) = {
                switch p.kind {
                case .pea: return ("proj_pea.png", NSColor(calibratedRed: 0.35, green: 0.92, blue: 0.28, alpha: 1), 24)
                case .snowPea: return ("proj_snowpea.png", NSColor(calibratedRed: 0.45, green: 0.88, blue: 1.0, alpha: 1), 24)
                case .firePea: return ("proj_firepea.png", NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.12, alpha: 1), 34)
                case .bluePlasmaPea: return ("proj_firepea.png", NSColor(calibratedRed: 0.25, green: 0.72, blue: 1.0, alpha: 1), 36)
                case .cherryBullet: return ("proj_cherry.png", NSColor(calibratedRed: 0.95, green: 0.16, blue: 0.22, alpha: 1), 26)
                case .cherryBombOrb: return ("proj_cherry.png", NSColor(calibratedRed: 1.0, green: 0.22, blue: 0.28, alpha: 1), 38)
                case .cabbage, .solarCabbage: return ("proj_cabbage.png", NSColor(calibratedRed: 0.98, green: 0.84, blue: 0.25, alpha: 1), 30)
                case .kernel: return ("proj_kernel.png", NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.22, alpha: 1), 22)
                case .butter: return ("proj_butter.png", NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.35, alpha: 1), 28)
                case .melon, .fireMelon: return ("proj_melon.png", NSColor(calibratedRed: 0.28, green: 0.82, blue: 0.32, alpha: 1), 38)
                case .winterMelon: return ("proj_wintermelon.png", NSColor(calibratedRed: 0.38, green: 0.82, blue: 1.0, alpha: 1), 38)
                case .star, .plasmaStar: return ("proj_star.png", NSColor(calibratedRed: 0.95, green: 0.55, blue: 1.0, alpha: 1), 28)
                case .homingThorn, .kelpThorn: return ("proj_cactus.png", NSColor(calibratedRed: 0.22, green: 0.95, blue: 0.62, alpha: 1), 26)
                case .icicleSpear: return ("proj_snowpea.png", NSColor(calibratedRed: 0.42, green: 0.95, blue: 1.0, alpha: 1), 28)
                case .solarLance: return ("proj_firepea.png", NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.25, alpha: 1), 34)
                case .miniDoom, .doomNuke, .cobNuke: return ("proj_cob.png", NSColor(calibratedRed: 0.88, green: 0.16, blue: 0.38, alpha: 1), 42)
                default: return (nil, NSColor(calibratedRed: 0.78, green: 0.45, blue: 0.98, alpha: 0.85), 24)
                }
            }()

            let pRect = NSRect(x: px - sz * 0.5, y: py - sz * 0.5, width: sz, height: sz)
            if p.kind == .bluePlasmaPea || p.kind == .solarLance || p.kind == .cherryBombOrb || p.kind == .plasmaStar {
                fallbackColor.withAlphaComponent(0.42).setFill()
                NSBezierPath(ovalIn: pRect.insetBy(dx: -6, dy: -6)).fill()
            }
            if let iname = imgName, let im = media.uiImage(iname) {
                im.draw(in: pRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
            } else {
                fallbackColor.setFill()
                NSBezierPath(ovalIn: pRect).fill()
            }
        }

        // Collectibles (Sun, Coins, Diamonds, Iron Buckets, Football Helmets)
        for item in engine.collectibles {
            let cx = lawnRect.minX + (CGFloat(item.x) + 0.35) * c0.width
            let cy = lawnRect.minY + (CGFloat(item.y) + 0.45) * c0.height
            let r = NSRect(x: cx - 26, y: cy - 26, width: 52, height: 52)
            switch item.kind {
            case .sun:
                if let sImg = media.uiImage("sun.png") {
                    sImg.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                } else {
                    NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.18, alpha: 0.95).setFill()
                    NSBezierPath(ovalIn: r).fill()
                }
            case .silverCoin, .goldCoin:
                let col = item.kind == .goldCoin ? NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.18, alpha: 1) : NSColor(calibratedWhite: 0.86, alpha: 1)
                col.setFill()
                NSBezierPath(ovalIn: r.insetBy(dx: 10, dy: 10)).fill()
            case .diamond:
                if let dImg = media.uiImage("diamond_fx.png") {
                    dImg.draw(in: r.insetBy(dx: 4, dy: 4), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }
            case .ironBucket:
                if let bImg = media.uiImage("bucket_item.png") {
                    NSColor(calibratedRed: 0.35, green: 0.88, blue: 1.0, alpha: 0.35).setFill()
                    NSBezierPath(ovalIn: r).fill()
                    bImg.draw(in: r.insetBy(dx: 4, dy: 4), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }
            case .footballHelmet:
                if let hImg = media.uiImage("helmet_item.png") {
                    NSColor(calibratedRed: 1.0, green: 0.35, blue: 0.35, alpha: 0.38).setFill()
                    NSBezierPath(ovalIn: r).fill()
                    hImg.draw(in: r.insetBy(dx: 4, dy: 4), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }
            }
        }
    }

    private func drawVisualBursts(ctx: CGContext) {
        let c0 = cellRect(row: 0, col: 0)
        for b in engine.visualBursts {
            let t = CGFloat(max(0, min(1, b.age / max(0.05, b.duration))))
            let alpha = 1.0 - t
            let bx = lawnRect.minX + (CGFloat(b.col) + 0.5) * c0.width
            let by = lawnRect.minY + (CGFloat(b.row) + 0.5) * c0.height

            let (outerCol, innerCol, maxR): (NSColor, NSColor, CGFloat) = {
                switch b.kind {
                case .emeraldFusion:
                    return (NSColor(calibratedRed: 0.18, green: 1.0, blue: 0.52, alpha: alpha), NSColor(calibratedRed: 0.82, green: 1.0, blue: 0.55, alpha: alpha), 115)
                case .goldenUltimateFusion:
                    return (NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.16, alpha: alpha), NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.65, alpha: alpha), 165)
                case .cherryExplosion:
                    return (NSColor(calibratedRed: 1.0, green: 0.22, blue: 0.18, alpha: alpha), NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.22, alpha: alpha), 145)
                case .doomExplosion, .meteorStrike:
                    return (NSColor(calibratedRed: 0.78, green: 0.14, blue: 0.52, alpha: alpha), NSColor(calibratedRed: 1.0, green: 0.42, blue: 0.68, alpha: alpha), 210)
                case .jalapenoRowFlame:
                    let rowRect = NSRect(x: lawnRect.minX, y: by - c0.height * 0.36, width: lawnRect.width, height: c0.height * 0.72)
                    NSColor(calibratedRed: 1.0, green: 0.36, blue: 0.08, alpha: alpha * 0.65).setFill()
                    NSBezierPath(roundedRect: rowRect, xRadius: 12, yRadius: 12).fill()
                    return (NSColor(calibratedRed: 1.0, green: 0.48, blue: 0.12, alpha: alpha), .yellow, 90)
                case .cryoNova:
                    return (NSColor(calibratedRed: 0.32, green: 0.88, blue: 1.0, alpha: alpha), .white, 220)
                case .solarBurst, .emeraldStarfall:
                    return (NSColor(calibratedRed: 0.25, green: 1.0, blue: 0.68, alpha: alpha), NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.35, alpha: alpha), 150)
                }
            }()

            let rad = 28 + maxR * t
            let ringRect = NSRect(x: bx - rad, y: by - rad, width: rad * 2, height: rad * 2)
            innerCol.withAlphaComponent(alpha * 0.28).setFill()
            NSBezierPath(ovalIn: ringRect.insetBy(dx: rad * 0.22, dy: rad * 0.22)).fill()
            outerCol.setStroke()
            let rp = NSBezierPath(ovalIn: ringRect)
            rp.lineWidth = 4.5 * alpha + 1.5
            rp.stroke()

            if let label = b.label {
                drawPillText(
                    label,
                    at: NSPoint(x: bx - 68, y: by - 46 - 24 * t),
                    bg: NSColor(calibratedWhite: 0.06, alpha: 0.82 * alpha),
                    fg: innerCol.withAlphaComponent(max(0.2, alpha)),
                    fontSize: 13
                )
            }
        }
    }

    private func drawFogOverlayIfNeeded(ctx: CGContext) {
        guard let fogCol = engine.stage.fogStartCol, engine.fogClearedTimer <= 0 else { return }
        let rows = engine.stage.scene.rowCount
        let cols = engine.stage.scene.colCount

        // Collect Plantern / Lumos clear centers
        var lightCenters: [(Int, Int, Int)] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let mid = engine.grid[r][c].mainPlantId
                let sid = engine.grid[r][c].shellId
                if mid == "plantern" || mid == "lumos_starfruit" || mid == "ultimate_magnetar" || sid == "laser_pumpkin" || sid == "ultimate_mecha_pumpkin" {
                    let rad = (mid == "ultimate_magnetar") ? 9 : 2
                    lightCenters.append((r, c, rad))
                }
            }
        }

        for r in 0..<rows {
            for c in fogCol..<cols {
                let lit = lightCenters.contains { abs($0.0 - r) <= $0.2 && abs($0.1 - c) <= $0.2 }
                if !lit {
                    let rect = cellRect(row: r, col: c).insetBy(dx: -8, dy: -6)
                    NSColor(calibratedRed: 0.78, green: 0.84, blue: 0.92, alpha: 0.68).setFill()
                    NSBezierPath(ovalIn: rect).fill()
                }
            }
        }
    }

    /// Real-time Hover Fusion Aura + Target Plant Ghost Preview + Formula Tooltip Banner!
    private func drawHoveredCellFusionPreviewOverlay(ctx: CGContext, media: FusionMediaStore) {
        guard let (r, c) = hoverCell else { return }
        let rect = cellRect(row: r, col: c)
        let action = engine.evaluateHoverAction(row: r, col: c)

        switch action {
        case .none:
            break
        case .removeWithShovel:
            NSColor(calibratedRed: 1.0, green: 0.25, blue: 0.25, alpha: 0.35).setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 3, dy: 3), xRadius: 10, yRadius: 10).fill()
            drawPillText("点击铲除植物", at: NSPoint(x: rect.minX - 6, y: rect.minY - 28), bg: NSColor(calibratedRed: 0.55, green: 0.1, blue: 0.1, alpha: 0.92), fg: .white, fontSize: 12)

        case .plantNew(let pid, _, _), .placeShell(let pid, _, _), .moveGlovePlant(let pid, _, _, _, _):
            NSColor(calibratedRed: 0.35, green: 0.95, blue: 0.45, alpha: 0.22).setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), xRadius: 10, yRadius: 10).fill()
            if let pImg = media.plantImage(id: pid) {
                pImg.draw(in: rect.insetBy(dx: 8, dy: 6), from: .zero, operation: .sourceOver, fraction: 0.58, respectFlipped: true, hints: nil)
            }

        case .deployZombie(let zid, _, _):
            NSColor(calibratedRed: 1.0, green: 0.32, blue: 0.32, alpha: 0.26).setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), xRadius: 10, yRadius: 10).fill()
            if let zImg = media.zombieImage(id: zid) {
                zImg.draw(in: rect.insetBy(dx: 4, dy: 2), from: .zero, operation: .sourceOver, fraction: 0.65, respectFlipped: true, hints: nil)
            }

        case .fuse(let preview):
            let isUlt = preview.aura == .goldenUltimate
            let primaryColor = isUlt
                ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.18, alpha: 0.98)
                : NSColor(calibratedRed: 0.22, green: 1.0, blue: 0.48, alpha: 0.98)
            let glowFill = isUlt
                ? NSColor(calibratedRed: 1.0, green: 0.76, blue: 0.12, alpha: 0.34)
                : NSColor(calibratedRed: 0.12, green: 0.92, blue: 0.42, alpha: 0.30)

            // Double concentric glowing Fusion Rune Aura!
            let outerAura = rect.insetBy(dx: -8, dy: -6)
            glowFill.setFill()
            NSBezierPath(ovalIn: outerAura).fill()
            primaryColor.setStroke()
            let p1 = NSBezierPath(ovalIn: outerAura)
            p1.lineWidth = 4.2
            p1.stroke()

            let innerAura = rect.insetBy(dx: 4, dy: 4)
            let p2 = NSBezierPath(ovalIn: innerAura)
            p2.lineWidth = 2.4
            p2.setLineDash([6, 4], count: 2, phase: CGFloat(animationClock * 24))
            p2.stroke()

            // Floating Preview Ghost of the Resulting Fused Plant!
            if let resImg = media.plantImage(id: preview.resultPlantId),
               let resSpec = PlantCatalog.byId[preview.resultPlantId] {
                let ghostRect = NSRect(
                    x: rect.minX - 6,
                    y: rect.minY - 22,
                    width: rect.width + 12,
                    height: rect.height + 12
                )
                resImg.draw(in: ghostRect, from: .zero, operation: .sourceOver, fraction: 0.86, respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)])

                // Rich floating Fusion Preview Card right above the hovered cell!
                let cardW: CGFloat = 310
                let cardH: CGFloat = 54
                let cardX = max(lawnRect.minX, min(bounds.width - cardW - 14, rect.midX - cardW * 0.5))
                let cardY = max(114, rect.minY - cardH - 12)
                let cardRect = NSRect(x: cardX, y: cardY, width: cardW, height: cardH)

                let bgCol = isUlt
                    ? NSColor(calibratedRed: 0.22, green: 0.14, blue: 0.04, alpha: 0.94)
                    : NSColor(calibratedRed: 0.06, green: 0.22, blue: 0.12, alpha: 0.94)
                bgCol.setFill()
                let cp = NSBezierPath(roundedRect: cardRect, xRadius: 10, yRadius: 10)
                cp.fill()
                primaryColor.setStroke()
                cp.lineWidth = 2.5
                cp.stroke()

                drawText(preview.formulaText, at: NSPoint(x: cardRect.minX + 10, y: cardRect.minY + 7), font: .boldSystemFont(ofSize: 13), color: primaryColor)
                let statLine = "HP \(resSpec.maxHP) · 伤害 \(resSpec.damage) · 点击立即叠种进化!"
                drawText(statLine, at: NSPoint(x: cardRect.minX + 10, y: cardRect.minY + 29), font: .systemFont(ofSize: 11.5, weight: .medium), color: NSColor(calibratedWhite: 0.92, alpha: 1))
            }
        }
    }

    private func drawTopSeedBankAndHUD(ctx: CGContext, media: FusionMediaStore) {
        deckCardRects.removeAll()
        speedBtnRects.removeAll()
        modeTabRects.removeAll()

        let barRect = NSRect(x: 10, y: 8, width: bounds.width - 20, height: 96)
        NSColor(calibratedRed: 0.24, green: 0.15, blue: 0.08, alpha: 0.95).setFill()
        let bp = NSBezierPath(roundedRect: barRect, xRadius: 14, yRadius: 14)
        bp.fill()
        NSColor(calibratedRed: 0.68, green: 0.48, blue: 0.24, alpha: 0.90).setStroke()
        bp.lineWidth = 2.2
        bp.stroke()

        // 1. Sun Bank Box
        let sunBox = NSRect(x: 20, y: 16, width: 88, height: 80)
        NSColor(calibratedRed: 0.16, green: 0.10, blue: 0.05, alpha: 0.95).setFill()
        NSBezierPath(roundedRect: sunBox, xRadius: 10, yRadius: 10).fill()
        if let sImg = media.uiImage("sun.png") {
            sImg.draw(in: NSRect(x: sunBox.midX - 22, y: sunBox.minY + 4, width: 44, height: 44), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        }
        let sunLabelRect = NSRect(x: sunBox.minX + 4, y: sunBox.maxY - 28, width: sunBox.width - 8, height: 24)
        NSColor(calibratedRed: 0.95, green: 0.88, blue: 0.68, alpha: 1.0).setFill()
        NSBezierPath(roundedRect: sunLabelRect, xRadius: 6, yRadius: 6).fill()
        drawCenteredText("\(engine.sun)", in: sunLabelRect, font: .monospacedDigitSystemFont(ofSize: 15, weight: .bold), color: NSColor(calibratedRed: 0.22, green: 0.12, blue: 0.02, alpha: 1))

        // 2. Seed Packet Cards (up to 12 slots, responsive width so 1024px..5K never overlaps!)
        let rightW: CGFloat = 248
        let rx = bounds.width - rightW - 18
        let cardStartX: CGFloat = 114
        let maxCards = min(14, engine.deckIds.count)
        let cardGap: CGFloat = maxCards > 12 ? 3 : (maxCards > 9 ? 4 : 5)
        let toolsReserve: CGFloat = 128 // Shovel + Glove + margin
        let availDeckW = max(260, rx - cardStartX - toolsReserve)
        let computedW = floor((availDeckW - CGFloat(max(0, maxCards - 1)) * cardGap) / CGFloat(max(1, maxCards)))
        let minCardW: CGFloat = maxCards > 12 ? 32 : (maxCards == 12 ? 38 : 40)
        let cardW: CGFloat = min(64, max(minCardW, computedW))
        let cardH: CGFloat = 80

        for i in 0..<maxCards {
            let cid = engine.deckIds[i]
            let cRect = NSRect(x: cardStartX + CGFloat(i) * (cardW + cardGap), y: 16, width: cardW, height: cardH)
            deckCardRects.append(cRect)

            let isIZombie = engine.stage.puzzleSubmode == .iZombieAttack
            let pSpec = PlantCatalog.byId[cid]
            let zSpec = ZombieAndStageCatalog.zombiesById[cid]
            let cost = isIZombie ? (zSpec?.sunCostIZombie ?? 75) : (pSpec?.sunCost ?? 100)
            let shortName = isIZombie ? (zSpec?.nameCN.prefix(4) ?? "") : (pSpec?.nameCN.prefix(4) ?? "")
            let canAfford = engine.sun >= cost || engine.trainer.infiniteSun
            let cd = i < engine.cardCooldowns.count ? engine.cardCooldowns[i] : 0
            let maxCD = max(0.1, pSpec?.cooldown ?? 7.5)

            // Parchment card background
            if let pkt = media.uiImage("seedpacket.png") {
                pkt.draw(in: cRect, from: .zero, operation: .sourceOver, fraction: canAfford ? 1.0 : 0.55, respectFlipped: true, hints: nil)
            } else {
                NSColor(calibratedRed: 0.86, green: 0.80, blue: 0.62, alpha: canAfford ? 1.0 : 0.55).setFill()
                NSBezierPath(roundedRect: cRect, xRadius: 8, yRadius: 8).fill()
            }

            let iconRect = NSRect(x: cRect.minX + 6, y: cRect.minY + 15, width: cRect.width - 12, height: 44)
            if isIZombie, let zImg = media.zombieImage(id: cid) {
                zImg.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: canAfford ? 1.0 : 0.5, respectFlipped: true, hints: nil)
            } else if let pImg = media.plantImage(id: cid) {
                pImg.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: canAfford ? 1.0 : 0.5, respectFlipped: true, hints: nil)
            }

            drawCenteredText(String(shortName), in: NSRect(x: cRect.minX + 1, y: cRect.minY + 2, width: cRect.width - 2, height: 14), font: .systemFont(ofSize: 9.5, weight: .bold), color: NSColor(calibratedRed: 0.16, green: 0.10, blue: 0.04, alpha: 1))
            drawCenteredText("\(cost)", in: NSRect(x: cRect.minX + 2, y: cRect.maxY - 18, width: cRect.width - 4, height: 16), font: .monospacedDigitSystemFont(ofSize: 12, weight: .heavy), color: canAfford ? NSColor(calibratedRed: 0.12, green: 0.10, blue: 0.04, alpha: 1) : .systemRed)

            // Cooldown sweep
            if cd > 0.02 && !engine.trainer.noCooldown {
                let frac = CGFloat(min(1.0, cd / maxCD))
                NSColor(calibratedWhite: 0.04, alpha: 0.68).setFill()
                NSBezierPath(roundedRect: NSRect(x: cRect.minX, y: cRect.minY, width: cRect.width, height: cRect.height * frac), xRadius: 6, yRadius: 6).fill()
            }

            // Selection glow
            if engine.selectedDeckIndex == i {
                NSColor(calibratedRed: 0.25, green: 1.0, blue: 0.52, alpha: 1.0).setStroke()
                let sp = NSBezierPath(roundedRect: cRect.insetBy(dx: -2, dy: -2), xRadius: 9, yRadius: 9)
                sp.lineWidth = 3.2
                sp.stroke()
            }
        }

        // 3. Shovel & Fusion Glove Tools
        let toolsX = cardStartX + CGFloat(maxCards) * (cardW + cardGap) + 6
        shovelRect = NSRect(x: toolsX, y: 16, width: 54, height: 80)
        gloveRect = NSRect(x: toolsX + 58, y: 16, width: 56, height: 80)

        let isIZombieStage = engine.stage.puzzleSubmode == .iZombieAttack
        drawToolSlot(rect: shovelRect, title: isIZombieStage ? "禁用" : "铁铲[S]", icon: media.uiImage("shovel.png"), active: engine.isShovelSelected && !isIZombieStage, cooldownFrac: isIZombieStage ? 1.0 : 0)
        let gloveCDFrac = isIZombieStage ? 1.0 : (engine.trainer.noCooldown ? 0 : CGFloat(min(1.0, engine.gloveCooldown / 8.0)))
        drawToolSlot(rect: gloveRect, title: isIZombieStage ? "禁用" : (engine.glovePickedSource != nil ? "待叠种" : "手套[G]"), icon: media.uiImage("glove_icon.png"), active: engine.isGloveSelected && !isIZombieStage, cooldownFrac: gloveCDFrac)

        // 4. Right-Side Control Cluster (Almanac, Live Trainer, Speed 1x/2x/3x, Mode Switcher)
        almanacBtnRect = NSRect(x: rx, y: 15, width: 118, height: 36)
        trainerBtnRect = NSRect(x: rx + 124, y: 15, width: 124, height: 36)

        drawActionButton(rect: almanacBtnRect, label: "📖 融合图鉴", bg: NSColor(calibratedRed: 0.14, green: 0.46, blue: 0.26, alpha: 0.96), border: NSColor(calibratedRed: 0.42, green: 0.95, blue: 0.58, alpha: 0.9))
        drawActionButton(rect: trainerBtnRect, label: "⚡ 作弊/选关", bg: NSColor(calibratedRed: 0.52, green: 0.18, blue: 0.14, alpha: 0.96), border: NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.28, alpha: 0.95))

        // Speed 1x / 2x / 3x pills + Coins/Diamonds
        for (idx, spd) in [1, 2, 3].enumerated() {
            let sr = NSRect(x: rx + CGFloat(idx) * 42, y: 58, width: 38, height: 28)
            speedBtnRects.append((spd, sr))
            let isSel = engine.trainer.gameSpeedMultiplier == spd
            let bg = isSel ? NSColor(calibratedRed: 0.95, green: 0.72, blue: 0.16, alpha: 0.98) : NSColor(calibratedWhite: 0.16, alpha: 0.90)
            bg.setFill()
            NSBezierPath(roundedRect: sr, xRadius: 7, yRadius: 7).fill()
            drawCenteredText("\(spd)x", in: sr, font: .boldSystemFont(ofSize: 12), color: isSel ? .black : .white)
        }

        let wealthRect = NSRect(x: rx + 130, y: 58, width: 118, height: 28)
        NSColor(calibratedWhite: 0.12, alpha: 0.88).setFill()
        NSBezierPath(roundedRect: wealthRect, xRadius: 7, yRadius: 7).fill()
        drawCenteredText("🪙\(formatCompact(engine.coins)) 💎\(engine.diamonds)", in: wealthRect, font: .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold), color: NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.45, alpha: 1))
    }

    private func drawToolSlot(rect: NSRect, title: String, icon: NSImage?, active: Bool, cooldownFrac: CGFloat) {
        NSColor(calibratedRed: 0.16, green: 0.11, blue: 0.07, alpha: 0.95).setFill()
        let p = NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9)
        p.fill()
        let stroke = active ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.22, alpha: 1) : NSColor(calibratedWhite: 0.65, alpha: 0.5)
        stroke.setStroke()
        p.lineWidth = active ? 3.0 : 1.4
        p.stroke()

        if let icon {
            icon.draw(in: NSRect(x: rect.minX + 7, y: rect.minY + 6, width: rect.width - 14, height: 48), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        }
        if cooldownFrac > 0.01 {
            NSColor(calibratedWhite: 0.05, alpha: 0.68).setFill()
            NSBezierPath(roundedRect: NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * cooldownFrac), xRadius: 9, yRadius: 9).fill()
        }
        drawCenteredText(title, in: NSRect(x: rect.minX + 2, y: rect.maxY - 20, width: rect.width - 4, height: 16), font: .systemFont(ofSize: 10.5, weight: .bold), color: active ? .systemYellow : .white)
    }

    private func drawBottomStatusBar(ctx: CGContext) {
        modeTabRects.removeAll()
        let bar = NSRect(x: 10, y: bounds.height - 40, width: bounds.width - 20, height: 34)
        NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.10, alpha: 0.90).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 10, yRadius: 10).fill()

        // 4 Quick Mode Pills on Left
        var mx: CGFloat = 18
        for mode in GameMode.allCases {
            let mr = NSRect(x: mx, y: bar.minY + 5, width: 98, height: 24)
            modeTabRects.append((mode, mr))
            let sel = engine.stage.mode == mode
            let bg = sel ? NSColor(calibratedRed: 0.22, green: 0.68, blue: 0.34, alpha: 0.95) : NSColor(calibratedWhite: 0.22, alpha: 0.85)
            bg.setFill()
            NSBezierPath(roundedRect: mr, xRadius: 6, yRadius: 6).fill()
            drawCenteredText(mode.titleCN, in: mr, font: .systemFont(ofSize: 11.5, weight: .bold), color: .white)
            mx += 104
        }

        // Stage title & Wave progress
        let waveStr = engine.stage.endless
            ? "旗帜 \(engine.flagsCompleted) · 波次 \(engine.currentWave)"
            : (engine.stage.puzzleSubmode == .iZombieAttack ? "剩余脑子 \(engine.brainsAvailable.filter { $0 }.count)/\(engine.brainsAvailable.count)" : "波次 \(engine.currentWave)/\(engine.stage.totalWaves) · 旗帜 \(engine.flagsCompleted)/\(engine.stage.flagsCount)")
        let infoText = "【\(engine.stage.code)】\(engine.stage.nameCN)  |  \(waveStr)  |  本局合成 \(engine.totalFusionsPerformed) 次"
        drawText(infoText, at: NSPoint(x: mx + 10, y: bar.minY + 8), font: .systemFont(ofSize: 12, weight: .semibold), color: NSColor(calibratedRed: 0.92, green: 0.96, blue: 0.88, alpha: 1))

        // Active Cheat Indicator Pills on Right
        var badges: [String] = []
        if engine.trainer.infiniteSun { badges.append("无限阳光") }
        if engine.trainer.noCooldown { badges.append("无冷却") }
        if engine.trainer.unlockAllUltimateRecipes { badges.append("全究极解锁") }
        if engine.trainer.invinciblePlants { badges.append("植物无敌") }
        if engine.trainer.oneHitKill { badges.append("一击必杀") }
        if engine.trainer.autoCollect { badges.append("自动收集") }
        if !badges.isEmpty {
            let cheatStr = "作弊激活: " + badges.prefix(4).joined(separator: "·")
            drawPillText(cheatStr, at: NSPoint(x: bounds.width - 285, y: bar.minY + 6), bg: NSColor(calibratedRed: 0.58, green: 0.16, blue: 0.65, alpha: 0.92), fg: .white, fontSize: 11)
        }
    }

    private func drawModifierDraftOverlay(ctx: CGContext) {
        modifierCardRects.removeAll()
        let panelW: CGFloat = 820
        let panelH: CGFloat = 178
        let px = (bounds.width - panelW) * 0.5
        let py: CGFloat = 114
        let pRect = NSRect(x: px, y: py, width: panelW, height: panelH)

        NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.16, alpha: 0.94).setFill()
        let bp = NSBezierPath(roundedRect: pRect, xRadius: 14, yRadius: 14)
        bp.fill()
        NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.25, alpha: 0.95).setStroke()
        bp.lineWidth = 2.5
        bp.stroke()

        drawCenteredText("★ 究极旅行词条三选一强化（点击卡片或按数字键 1/2/3 即刻激活，不中断战斗）★", in: NSRect(x: px, y: py + 8, width: panelW, height: 22), font: .boldSystemFont(ofSize: 13.5), color: NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.35, alpha: 1))

        let cw: CGFloat = 254
        let gap: CGFloat = 14
        let startX = px + (panelW - (cw * 3 + gap * 2)) * 0.5
        for (idx, mod) in engine.pendingModifierChoices.prefix(3).enumerated() {
            let cr = NSRect(x: startX + CGFloat(idx) * (cw + gap), y: py + 36, width: cw, height: 130)
            modifierCardRects.append((mod.id, cr))

            let accent: NSColor = {
                switch mod.category {
                case .ultimateSynergy: return NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.20, alpha: 1)
                case .commonBuff: return NSColor(calibratedRed: 0.28, green: 0.95, blue: 0.58, alpha: 1)
                case .highRiskCurse: return NSColor(calibratedRed: 1.0, green: 0.36, blue: 0.45, alpha: 1)
                }
            }()
            NSColor(calibratedWhite: 0.15, alpha: 0.96).setFill()
            let cp = NSBezierPath(roundedRect: cr, xRadius: 10, yRadius: 10)
            cp.fill()
            accent.setStroke()
            cp.lineWidth = 2.0
            cp.stroke()

            drawText("[\(idx + 1)] \(mod.category.rawValue)", at: NSPoint(x: cr.minX + 10, y: cr.minY + 8), font: .boldSystemFont(ofSize: 11), color: accent)
            drawText(mod.nameCN, at: NSPoint(x: cr.minX + 10, y: cr.minY + 28), font: .boldSystemFont(ofSize: 13.5), color: .white)
            drawWrappedText(mod.descriptionCN, in: NSRect(x: cr.minX + 10, y: cr.minY + 52, width: cr.width - 20, height: 70), font: .systemFont(ofSize: 11.5), color: NSColor(calibratedWhite: 0.88, alpha: 1))
        }
    }

    private func drawOutcomeBanner(ctx: CGContext) {
        let bw: CGFloat = 460
        let bh: CGFloat = 190
        let br = NSRect(x: (bounds.width - bw) * 0.5, y: (bounds.height - bh) * 0.5, width: bw, height: bh)
        NSColor(calibratedWhite: 0.06, alpha: 0.94).setFill()
        let p = NSBezierPath(roundedRect: br, xRadius: 18, yRadius: 18)
        p.fill()
        let win = engine.outcome == .victory
        let border = win ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.24, alpha: 1) : NSColor.systemRed
        border.setStroke()
        p.lineWidth = 3.0
        p.stroke()

        drawCenteredText(win ? "🏆 融合防线大获全胜！" : "🧟 脑子被僵尸吃掉了！", in: NSRect(x: br.minX, y: br.minY + 24, width: bw, height: 34), font: .boldSystemFont(ofSize: 24), color: border)
        drawCenteredText("击败僵尸 \(engine.totalZombiesDefeated) 只 · 完成实时叠种融合 \(engine.totalFusionsPerformed) 次", in: NSRect(x: br.minX, y: br.minY + 70, width: bw, height: 24), font: .systemFont(ofSize: 14), color: .white)

        outcomeRestartRect = NSRect(x: br.midX - (win ? 170 : 75), y: br.maxY - 62, width: 150, height: 40)
        drawActionButton(rect: outcomeRestartRect, label: "重玩本关", bg: NSColor(calibratedWhite: 0.24, alpha: 1), border: .white)
        if win {
            outcomeNextStageRect = NSRect(x: br.midX + 20, y: br.maxY - 62, width: 150, height: 40)
            drawActionButton(rect: outcomeNextStageRect, label: "下一关卡 ➔", bg: NSColor(calibratedRed: 0.18, green: 0.62, blue: 0.30, alpha: 1), border: border)
        } else {
            outcomeNextStageRect = .zero
        }
    }

    // MARK: - Text & Button Drawing Helpers
    private func drawActionButton(rect: NSRect, label: String, bg: NSColor, border: NSColor) {
        bg.setFill()
        let p = NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9)
        p.fill()
        border.setStroke()
        p.lineWidth = 1.8
        p.stroke()
        drawCenteredText(label, in: rect, font: .boldSystemFont(ofSize: 13), color: .white)
    }

    private func drawPillText(_ text: String, at origin: NSPoint, bg: NSColor, fg: NSColor, fontSize: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: fg
        ]
        let sz = (text as NSString).size(withAttributes: attrs)
        let r = NSRect(x: origin.x, y: origin.y, width: sz.width + 16, height: sz.height + 6)
        bg.setFill()
        NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7).fill()
        (text as NSString).draw(at: NSPoint(x: r.minX + 8, y: r.minY + 3), withAttributes: attrs)
    }

    private func drawText(_ text: String, at pt: NSPoint, font: NSFont, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        (text as NSString).draw(at: pt, withAttributes: attrs)
    }

    private func drawCenteredText(_ text: String, in rect: NSRect, font: NSFont, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        let sz = (text as NSString).size(withAttributes: attrs)
        let y = rect.minY + (rect.height - sz.height) * 0.5
        (text as NSString).draw(in: NSRect(x: rect.minX, y: y, width: rect.width, height: sz.height + 2), withAttributes: attrs)
    }

    private func drawWrappedText(_ text: String, in rect: NSRect, font: NSFont, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        style.lineSpacing = 2
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    private func formatCompact(_ n: Int) -> String {
        if n >= 100_000 { return "\(n / 1000)k" }
        return "\(n)"
    }
}
