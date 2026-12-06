import AppKit
import CoreGraphics
import Foundation
import ImageIO
import FusionCore
import FusionAssets
import FusionAudio

// MARK: - Retina 60/120Hz Lawn Battle Canvas & @2x Offscreen Snapshot Renderer

@MainActor
public final class LawnBattleCanvasView: NSView {
    public static let designSize = CGSize(width: 1280, height: 800)

    public let session: GameSessionController
    private var trackingAreaRef: NSTrackingArea?

    private var cardRects: [(id: String, rect: CGRect)] = []
    private var shovelRect: CGRect = .zero
    private var gloveRect: CGRect = .zero
    private var almanacBtnRect: CGRect = .zero
    private var deckBtnRect: CGRect = .zero
    private var trainerBtnRect: CGRect = .zero
    private var modeBtnRect: CGRect = .zero
    private var restartBtnRect: CGRect = .zero
    private var buffPillHitRect: CGRect = .zero
    private var isHoveringBuffPill: Bool = false
    private var speedBtnRects: [(GameSpeedMultiplier, CGRect)] = []
    private var nextLevelBtnRect: CGRect = .zero
    private var retryBtnRect: CGRect = .zero
    private var bannerDeckBtnRect: CGRect = .zero
    private var bannerHubBtnRect: CGRect = .zero
    private var buffCardRects: [(String, CGRect)] = []
    private var hubModeRects: [(LevelSpec, CGRect)] = []
    private var deckOverlaySlotRects: [(Int, CGRect)] = []
    private var deckOverlayPoolRects: [(String, CGRect)] = []
    private var deckOverlayPrevRect: CGRect = .zero
    private var deckOverlayNextRect: CGRect = .zero
    private var deckOverlayApplyRect: CGRect = .zero
    private var deckOverlayRestartRect: CGRect = .zero

    public init(session: GameSessionController, frame: NSRect = NSRect(origin: .zero, size: LawnBattleCanvasView.designSize)) {
        self.session = session
        super.init(frame: frame)
        self.wantsLayer = true
        self.layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    private func toDesignPoint(_ viewPoint: NSPoint) -> CGPoint {
        guard bounds.width > 1, bounds.height > 1 else { return .zero }
        let sx = Self.designSize.width / bounds.width
        let sy = Self.designSize.height / bounds.height
        return CGPoint(x: viewPoint.x * sx, y: viewPoint.y * sy)
    }

    private func lawnGridRect(rows: Int) -> CGRect {
        if rows == 6 {
            return CGRect(x: 150, y: 55, width: 964, height: 561)
        } else {
            return CGRect(x: 150, y: 72, width: 964, height: 544)
        }
    }

    private func cellRect(row: Int, col: Int, totalRows: Int) -> CGRect {
        let grid = lawnGridRect(rows: totalRows)
        let cw = grid.width / 9.0
        let ch = grid.height / CGFloat(totalRows)
        let x = grid.minX + CGFloat(col) * cw
        let y = grid.maxY - CGFloat(row + 1) * ch
        return CGRect(x: x, y: y, width: cw, height: ch)
    }

    private func gridCoord(at designPt: CGPoint, totalRows: Int) -> (row: Int, col: Int)? {
        let grid = lawnGridRect(rows: totalRows)
        guard grid.contains(designPt) else { return nil }
        let col = min(8, max(0, Int((designPt.x - grid.minX) / (grid.width / 9.0))))
        let fromTop = grid.maxY - designPt.y
        let row = min(totalRows - 1, max(0, Int(fromTop / (grid.height / CGFloat(totalRows)))))
        return (row, col)
    }

    public override func mouseMoved(with event: NSEvent) {
        let pt = toDesignPoint(convert(event.locationInWindow, from: nil))
        let hoverBuff = buffPillHitRect.width > 1 && buffPillHitRect.contains(pt)
        if isHoveringBuffPill != hoverBuff {
            isHoveringBuffPill = hoverBuff
            needsDisplay = true
        }
        let nextHover = gridCoord(at: pt, totalRows: session.engine.rows)
        if session.hoveredCell?.row != nextHover?.row || session.hoveredCell?.col != nextHover?.col {
            session.hoveredCell = nextHover
        }
    }

    public override func mouseExited(with event: NSEvent) {
        if session.hoveredCell != nil {
            session.hoveredCell = nil
        }
    }

    public override func rightMouseDown(with event: NSEvent) {
        session.activeTool = .none
    }

    public override func mouseDown(with event: NSEvent) {
        let pt = toDesignPoint(convert(event.locationInWindow, from: nil))

        if session.showDeckEditorOverlay {
            for (slotIdx, r) in deckOverlaySlotRects where r.contains(pt) {
                if slotIdx < session.engine.seedDeck.count {
                    let removedId = session.engine.seedDeck[slotIdx]
                    session.engine.removeCardFromDeck(at: slotIdx)
                    if !session.engine.seedDeck.contains(removedId), session.activeTool == .seedCard(removedId) {
                        session.activeTool = .none
                    }
                }
                session.onStateChanged?()
                return
            }
            for (pid, r) in deckOverlayPoolRects where r.contains(pt) {
                let added = session.engine.toggleCardInDeck(pid)
                if !added && !session.engine.seedDeck.contains(pid), session.activeTool == .seedCard(pid) {
                    session.activeTool = .none
                }
                session.onStateChanged?()
                return
            }
            let poolCount = PlantCatalog.basePlants.count + PlantCatalog.tier1And2Fusions.count
                + (session.engine.ultimatesUnlockedInMatch ? PlantCatalog.ultimateFusions.count : 0)
            let maxOverlayPage = max(0, (poolCount + 31) / 32 - 1)
            if deckOverlayPrevRect.contains(pt) && session.deckEditorPage > 0 {
                session.deckEditorPage = min(maxOverlayPage, session.deckEditorPage) - 1
                return
            }
            if deckOverlayNextRect.contains(pt) && session.deckEditorPage < maxOverlayPage {
                session.deckEditorPage += 1
                return
            }
            if deckOverlayApplyRect.contains(pt) {
                session.showDeckEditorOverlay = false
                session.showToast("🃏 新卡组已实时应用（当前战局无损继续）！")
                return
            }
            if deckOverlayRestartRect.contains(pt) {
                let savedDeck = session.engine.seedDeck
                session.showDeckEditorOverlay = false
                session.restartCurrentLevel()
                while session.engine.seedDeck.count > 1 { session.engine.removeCardFromDeck(at: 0) }
                for pid in savedDeck { _ = session.engine.addCustomCardToDeck(pid) }
                if savedDeck.first != session.engine.seedDeck.first { session.engine.removeCardFromDeck(at: 0) }
                session.onStateChanged?()
                session.showToast("🔄 已携带自选卡组重开本关！")
                return
            }
            if deckBtnRect.contains(pt) {
                session.showDeckEditorOverlay = false
                return
            }
            return
        }

        if session.showModeHubOverlay {
            for (lvl, rect) in hubModeRects where rect.contains(pt) {
                session.jumpToLevel(lvl)
                return
            }
            if modeBtnRect.contains(pt) {
                session.showModeHubOverlay = false
                return
            }
            session.showModeHubOverlay = false
            return
        }

        if session.engine.phase == .choosingOdysseyBuff {
            for (bid, rect) in buffCardRects where rect.contains(pt) {
                session.engine.selectOdysseyBuff(bid)
                session.showToast("✨ 已激活旅行词条！")
                needsDisplay = true
                return
            }
            return
        }

        if session.engine.phase == .victory || session.engine.phase == .defeat {
            if nextLevelBtnRect.contains(pt), session.engine.phase == .victory {
                let modeLevels = LevelCatalog.levels(for: session.engine.level.mode)
                if let curIdx = modeLevels.firstIndex(where: { $0.id == session.engine.level.id }),
                   curIdx + 1 < modeLevels.count {
                    session.jumpToLevel(modeLevels[curIdx + 1])
                } else {
                    session.jumpToLevel(session.engine.level)
                }
                return
            }
            if retryBtnRect.contains(pt) {
                session.restartCurrentLevel()
                return
            }
            if bannerDeckBtnRect.contains(pt) {
                if session.engine.level.subMode == .iZombie {
                    session.showToast("⚠️ 我是僵尸模式使用固定僵尸进攻卡组")
                } else {
                    session.showDeckEditorOverlay = true
                }
                return
            }
            if bannerHubBtnRect.contains(pt) {
                session.showModeHubOverlay = true
                return
            }
        }

        if buffPillHitRect.width > 1 && buffPillHitRect.contains(pt) {
            if session.engine.activeOdysseyBuffs.isEmpty {
                session.engine.triggerOdysseyBuffDraft()
                session.onStateChanged?()
            } else {
                session.showBuffPopover.toggle()
            }
            return
        }
        if almanacBtnRect.contains(pt) {
            session.onOpenAlmanacRequested?(nil)
            return
        }
        if deckBtnRect.contains(pt) {
            if session.engine.level.subMode == .iZombie {
                session.showToast("⚠️ 我是僵尸模式使用固定僵尸进攻卡组")
            } else {
                session.showDeckEditorOverlay.toggle()
            }
            return
        }
        if trainerBtnRect.contains(pt) {
            session.onOpenTrainerRequested?()
            return
        }
        if modeBtnRect.contains(pt) {
            session.showModeHubOverlay.toggle()
            return
        }
        if restartBtnRect.contains(pt) {
            session.restartCurrentLevel()
            return
        }
        for (spd, rect) in speedBtnRects where rect.contains(pt) {
            session.updateTrainer { $0.speedMultiplier = spd }
            return
        }
        if shovelRect.contains(pt) {
            session.toggleShovel()
            return
        }
        if gloveRect.contains(pt) {
            session.toggleGlove()
            return
        }
        for (cid, rect) in cardRects where rect.contains(pt) {
            session.selectSeedCard(cid)
            return
        }

        let isCobAiming: Bool = { if case .cobAim = session.activeTool { return true }; return false }()
        if !isCobAiming {
            let grid = lawnGridRect(rows: session.engine.rows)
            let cw = grid.width / 9.0
            let ch = grid.height / CGFloat(session.engine.rows)
            for drop in session.engine.drops {
                let dx = grid.minX + CGFloat(drop.xCol + 0.5) * cw
                let dy = grid.maxY - CGFloat(drop.row) * ch - ch * 0.5
                if hypot(pt.x - dx, pt.y - dy) <= 44 {
                    session.engine.collectDrop(id: drop.id)
                    for cue in session.engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
                    needsDisplay = true
                    return
                }
            }
        }

        if let (r, c) = gridCoord(at: pt, totalRows: session.engine.rows) {
            session.handleCellClick(row: r, col: c)
        }
    }

    public override func keyDown(with event: NSEvent) {
        guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return }
        switch chars {
        case "s": session.toggleShovel()
        case "g": session.toggleGlove()
        case "b": session.onOpenAlmanacRequested?(nil)
        case "k": session.onOpenTrainerRequested?()
        case "d":
            if session.engine.level.subMode != .iZombie { session.showDeckEditorOverlay.toggle() }
        case "m": session.showModeHubOverlay.toggle()
        case "\u{1b}":
            session.activeTool = .none
            session.showModeHubOverlay = false
            session.showDeckEditorOverlay = false
            session.showBuffPopover = false
        case "1", "2", "3", "4", "5", "6", "7", "8", "9":
            if let idx = Int(chars), idx - 1 < session.engine.seedDeck.count {
                session.selectSeedCard(session.engine.seedDeck[idx - 1])
            }
        case "0":
            if session.engine.seedDeck.count >= 10 {
                session.selectSeedCard(session.engine.seedDeck[9])
            }
        case "-":
            if session.engine.seedDeck.count >= 11 {
                session.selectSeedCard(session.engine.seedDeck[10])
            }
        case "=":
            if session.engine.seedDeck.count >= 12 {
                session.selectSeedCard(session.engine.seedDeck[11])
            }
        case "r":
            session.restartCurrentLevel()
        case "[":
            session.updateTrainer { $0.speedMultiplier = .x1 }
        case "]":
            session.updateTrainer { $0.speedMultiplier = .x2 }
        case "\\":
            session.updateTrainer { $0.speedMultiplier = .x3 }
        default:
            super.keyDown(with: event)
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        let sx = bounds.width / Self.designSize.width
        let sy = bounds.height / Self.designSize.height
        ctx.scaleBy(x: sx, y: sy)
        renderScene(in: ctx)
        ctx.restoreGState()
    }

    public func exportOffscreenPNG(to url: URL, scale: Int = 2) throws {
        let s = max(1, scale)
        let w = Int(Self.designSize.width) * s
        let h = Int(Self.designSize.height) * s
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let bmpCtx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "LawnBattleCanvasView", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate offscreen bitmap"])
        }
        let prevCtx = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bmpCtx, flipped: false)
        defer { NSGraphicsContext.current = prevCtx }

        bmpCtx.interpolationQuality = .high
        bmpCtx.scaleBy(x: CGFloat(s), y: CGFloat(s))
        renderScene(in: bmpCtx)

        guard let cgImg = bmpCtx.makeImage() else {
            throw NSError(domain: "LawnBattleCanvasView", code: 2, userInfo: [NSLocalizedDescriptionKey: "makeImage failed"])
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "LawnBattleCanvasView", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cgImg, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "LawnBattleCanvasView", code: 4, userInfo: [NSLocalizedDescriptionKey: "PNG finalize failed"])
        }
    }

    private func renderScene(in ctx: CGContext) {
        let engine = session.engine
        let atlas = MediaAtlas.shared
        let fullRect = CGRect(origin: .zero, size: Self.designSize)
        let animSecondary = (Int(engine.tick / 18) % 2 == 1)

        ctx.setFillColor(CGColor(red: 0.07, green: 0.09, blue: 0.07, alpha: 1))
        ctx.fill(fullRect)
        let viewportRect = CGRect(x: 0, y: 42, width: 1280, height: 660)
        if let bg = atlas.sceneBackground(engine.level.scene) {
            let cropRect = CGRect(x: 140, y: 0, width: min(980, CGFloat(bg.width) - 140), height: CGFloat(bg.height))
            if let cropped = bg.cropping(to: cropRect) {
                ctx.draw(cropped, in: viewportRect)
            } else {
                ctx.draw(bg, in: viewportRect)
            }
        } else {
            ctx.setFillColor(CGColor(red: 0.18, green: 0.44, blue: 0.16, alpha: 1))
            ctx.fill(viewportRect)
        }

        drawLawnGridAndTerrain(in: ctx, engine: engine)
        drawLeftDefenseOrBrains(in: ctx, engine: engine, atlas: atlas)

        let activeCandidatePlantId = currentHeldPlantOrZombieId()
        drawCandidateFusionHighlights(in: ctx, engine: engine, heldId: activeCandidatePlantId)
        drawAllLawnCells(in: ctx, engine: engine, atlas: atlas, secondaryPose: animSecondary)
        drawZombies(in: ctx, engine: engine, atlas: atlas, secondaryPose: animSecondary)
        drawProjectiles(in: ctx, engine: engine, atlas: atlas)

        if let fogCol = engine.level.fogStartCol, engine.fogClearedTimer <= 0 {
            drawDynamicFog(in: ctx, engine: engine, fogStartCol: fogCol)
        }

        drawVisualBurstsAndDrops(in: ctx, engine: engine, atlas: atlas)

        if let hov = session.hoveredCell {
            if case .cobAim = session.activeTool {
                drawCobAimCrosshair(in: ctx, engine: engine, row: hov.row, col: hov.col)
            } else if let heldId = activeCandidatePlantId {
                drawHoveredCellPreview(in: ctx, engine: engine, atlas: atlas, heldId: heldId, row: hov.row, col: hov.col)
            }
        }

        drawTopCommandHUD(in: ctx, engine: engine, atlas: atlas)
        drawBottomTelemetryBar(in: ctx, engine: engine)

        if engine.phase == .choosingOdysseyBuff {
            drawOdysseyBuffDraftOverlay(in: ctx, engine: engine)
        } else if engine.phase == .victory || engine.phase == .defeat {
            drawOutcomeBanner(in: ctx, victory: engine.phase == .victory, engine: engine)
        }
        if (isHoveringBuffPill || session.showBuffPopover) && !engine.activeOdysseyBuffs.isEmpty {
            drawActiveBuffPopover(in: ctx, engine: engine)
        }
        if session.showModeHubOverlay {
            drawModeHubOverlay(in: ctx)
        }
        if session.showDeckEditorOverlay {
            drawDeckEditorOverlay(in: ctx, engine: engine, atlas: atlas)
        }
    }

    private func currentHeldPlantOrZombieId() -> String? {
        switch session.activeTool {
        case .seedCard(let cid):
            return cid
        case .glove(let pr, let pc):
            guard let r = pr, let c = pc, r >= 0, r < session.engine.rows, c >= 0, c < 9 else { return nil }
            let cell = session.engine.grid[r][c]
            return cell.mainPlant?.specId ?? cell.shell?.specId ?? cell.carrier?.specId
        case .none, .shovel, .cobAim:
            return nil
        }
    }

    private func drawLawnGridAndTerrain(in ctx: CGContext, engine: BattleEngine) {
        let rows = engine.rows
        for r in 0..<rows {
            let isWater = engine.level.scene.isWaterRow(r)
            for c in 0..<9 {
                let rect = cellRect(row: r, col: c, totalRows: rows)
                if isWater {
                    let wavePhase = sin(Double(engine.tick) * 0.08 + Double(c) * 0.9 + Double(r))
                    ctx.setFillColor(CGColor(red: 0.08, green: 0.48 + CGFloat(wavePhase) * 0.04, blue: 0.78, alpha: 0.28))
                    ctx.fill(rect.insetBy(dx: 1, dy: 1))
                } else {
                    let checker = (r + c).isMultiple(of: 2)
                    ctx.setFillColor(CGColor(red: checker ? 0.15 : 0.05, green: checker ? 0.35 : 0.20, blue: 0.08, alpha: 0.10))
                    ctx.fill(rect)
                }
                ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.08))
                ctx.setLineWidth(1.0)
                ctx.stroke(rect)

                let radT = engine.grid[r][c].radiationTimer
                if radT > 0 {
                    ctx.saveGState()
                    ctx.setFillColor(CGColor(red: 0.24, green: 0.88, blue: 1.0, alpha: 0.26))
                    ctx.fillEllipse(in: rect.insetBy(dx: 4, dy: 8))
                    ctx.setStrokeColor(CGColor(red: 0.68, green: 0.38, blue: 1.0, alpha: 0.80))
                    ctx.setLineWidth(2.5)
                    ctx.strokeEllipse(in: rect.insetBy(dx: 6, dy: 10))
                    ctx.restoreGState()
                }
            }
        }

        if engine.level.subMode == .iZombie {
            let g = lawnGridRect(rows: rows)
            let lineX = g.minX + (g.width / 9.0) * 4.0
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(red: 1.0, green: 0.22, blue: 0.22, alpha: 0.90))
            ctx.setLineWidth(3.5)
            ctx.setLineDash(phase: 0, lengths: [10, 6])
            ctx.move(to: CGPoint(x: lineX, y: g.minY))
            ctx.addLine(to: CGPoint(x: lineX, y: g.maxY))
            ctx.strokePath()
            ctx.restoreGState()
            drawText("⬅ 植物防线  |  僵尸投放区 ➡", at: CGPoint(x: lineX - 110, y: g.maxY + 6), fontSize: 12, bold: true, color: NSColor(calibratedRed: 1, green: 0.85, blue: 0.55, alpha: 1))
        }
    }

    private func drawLeftDefenseOrBrains(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas) {
        for r in 0..<engine.rows {
            let firstCell = cellRect(row: r, col: 0, totalRows: engine.rows)
            let iconRect = CGRect(x: firstCell.minX - 66, y: firstCell.midY - 30, width: 60, height: 60)
            if engine.level.subMode == .iZombie {
                if engine.brainsRemaining[r], let brain = atlas.uiImage("brain.png") {
                    ctx.draw(brain, in: iconRect)
                }
            } else if engine.lawnMowersAvailable[r] {
                let mowerName: String
                if engine.level.scene.isWaterRow(r) {
                    mowerName = "poolcleaner.png"
                } else if engine.level.scene == .roof {
                    mowerName = "roofcleaner.png"
                } else {
                    mowerName = "lawnmower.png"
                }
                if let img = atlas.uiImage(mowerName) {
                    ctx.draw(img, in: iconRect)
                }
            }
        }
    }

    private func activePreviewStatus(engine: BattleEngine, heldId: String, row: Int, col: Int) -> HoverPreviewStatus {
        if case .glove(let pr, let pc) = session.activeTool, let sr = pr, let sc = pc {
            return engine.previewGloveMove(fromRow: sr, fromCol: sc, toRow: row, toCol: col)
        }
        return engine.previewPlacement(cardOrPlantId: heldId, row: row, col: col, ignoreCostAndCD: true)
    }

    private func drawCandidateFusionHighlights(in ctx: CGContext, engine: BattleEngine, heldId: String?) {
        guard let heldId else { return }
        let pulse = CGFloat(0.68 + 0.32 * sin(Double(engine.tick) * 0.16))

        for r in 0..<engine.rows {
            for c in 0..<9 {
                let status = activePreviewStatus(engine: engine, heldId: heldId, row: r, col: c)
                guard case .validFusion(let res) = status else { continue }
                let rect = cellRect(row: r, col: c, totalRows: engine.rows)
                let isUlt = res.isUltimate
                let ringColor = isUlt
                    ? CGColor(red: 1.0, green: 0.84, blue: 0.18, alpha: 0.88 * pulse)
                    : CGColor(red: 0.22, green: 1.0, blue: 0.46, alpha: 0.82 * pulse)
                let fillColor = isUlt
                    ? CGColor(red: 1.0, green: 0.82, blue: 0.16, alpha: 0.22 * pulse)
                    : CGColor(red: 0.18, green: 0.96, blue: 0.42, alpha: 0.18 * pulse)

                ctx.saveGState()
                let padRect = rect.insetBy(dx: 4, dy: 4)
                let path = CGPath(roundedRect: padRect, cornerWidth: 12, cornerHeight: 12, transform: nil)
                ctx.addPath(path)
                ctx.setFillColor(fillColor)
                ctx.fillPath()
                ctx.addPath(path)
                ctx.setStrokeColor(ringColor)
                ctx.setLineWidth(isUlt ? 3.5 : 2.6)
                ctx.strokePath()

                let tagText = isUlt ? "★可究极融合" : "✦可叠种合成"
                drawPill(in: ctx, rect: CGRect(x: rect.minX + 6, y: rect.maxY - 22, width: rect.width - 12, height: 18),
                         fill: isUlt ? NSColor(calibratedRed: 0.48, green: 0.28, blue: 0.02, alpha: 0.88) : NSColor(calibratedRed: 0.06, green: 0.38, blue: 0.14, alpha: 0.86),
                         stroke: isUlt ? NSColor.systemYellow : NSColor.systemGreen,
                         text: tagText, fontSize: 10.5, textColor: .white)
                ctx.restoreGState()
            }
        }
    }

    private func drawAllLawnCells(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas, secondaryPose: Bool) {
        let rows = engine.rows
        for r in 0..<rows {
            for c in 0..<9 {
                let rect = cellRect(row: r, col: c, totalRows: rows)
                let cell = engine.grid[r][c]

                if cell.hasGrave, let graveImg = atlas.uiImage("tombstone.png") {
                    ctx.draw(graveImg, in: rect.insetBy(dx: 10, dy: 4))
                }

                if let car = cell.carrier, let carImg = atlas.plantImage(car.specId, secondaryPose: secondaryPose) {
                    let carRect = CGRect(x: rect.minX + 8, y: rect.minY - 2, width: rect.width - 16, height: rect.height * 0.58)
                    ctx.draw(carImg, in: carRect)
                }

                if let main = cell.mainPlant, let pImg = atlas.plantImage(main.specId, secondaryPose: secondaryPose) {
                    let spec = PlantCatalog.spec(main.specId)
                    let yLift: CGFloat = cell.carrier != nil ? 10 : 2

                    if main.berserkRemaining > 0 {
                        ctx.saveGState()
                        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.20, blue: 0.28, alpha: 0.92))
                        ctx.setLineWidth(4.0)
                        ctx.strokeEllipse(in: rect.insetBy(dx: 4, dy: 6))
                        ctx.restoreGState()
                    }

                    if main.stackCount > 1 {
                        let offsets: [(CGFloat, CGFloat)] = main.stackCount == 2
                            ? [(-14, 4), (14, -4)]
                            : [(-16, 8), (16, 8), (0, -8)]
                        for (ox, oy) in offsets {
                            let sRect = CGRect(x: rect.minX + 12 + ox, y: rect.minY + yLift + oy, width: rect.width - 24, height: rect.height - 18)
                            ctx.draw(pImg, in: sRect)
                        }
                    } else {
                        let pRect = CGRect(x: rect.minX + 4, y: rect.minY + yLift, width: rect.width - 8, height: rect.height - 4)
                        ctx.draw(pImg, in: pRect)
                    }

                    if spec?.tier == .ultimate || main.hp < main.maxHP {
                        let barW = rect.width - 16
                        let barRect = CGRect(x: rect.minX + 8, y: rect.minY + 3, width: barW, height: 6)
                        let frac = CGFloat(max(0, min(1.0, Double(main.hp) / Double(max(1, main.maxHP)))))
                        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.68))
                        ctx.fill(barRect)
                        let hpCol = spec?.tier == .ultimate
                            ? CGColor(red: 1.0, green: 0.80, blue: 0.22, alpha: 0.96)
                            : CGColor(red: 0.24, green: 0.94, blue: 0.42, alpha: 0.95)
                        ctx.setFillColor(hpCol)
                        ctx.fill(CGRect(x: barRect.minX, y: barRect.minY, width: barW * frac, height: barRect.height))
                    }
                    if spec?.tier == .ultimate {
                        drawText("★\(spec?.name.replacingOccurrences(of: "究极", with: "") ?? "")",
                                 at: CGPoint(x: rect.minX + 6, y: rect.minY + 10),
                                 fontSize: 9.5, bold: true,
                                 color: NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.42, alpha: 1.0))
                    }
                }

                if let sh = cell.shell, let shImg = atlas.plantImage(sh.specId, secondaryPose: secondaryPose) {
                    let shRect = CGRect(x: rect.minX + 2, y: rect.minY - 2, width: rect.width - 4, height: rect.height * 0.72)
                    ctx.saveGState()
                    ctx.setAlpha(0.88)
                    ctx.draw(shImg, in: shRect)
                    ctx.restoreGState()
                }

                if case .glove(let pr, let pc) = session.activeTool, pr == r, pc == c {
                    ctx.setStrokeColor(CGColor(red: 1.0, green: 0.92, blue: 0.30, alpha: 0.95))
                    ctx.setLineWidth(3.5)
                    ctx.stroke(rect.insetBy(dx: 3, dy: 3))
                }
            }
        }
    }

    private func drawCobAimCrosshair(in ctx: CGContext, engine: BattleEngine, row: Int, col: Int) {
        ctx.saveGState()
        for rr in max(0, row - 1)...min(engine.rows - 1, row + 1) {
            for cc in max(0, col - 1)...min(8, col + 1) {
                let rRect = cellRect(row: rr, col: cc, totalRows: engine.rows).insetBy(dx: 2, dy: 2)
                ctx.setFillColor(CGColor(red: 1.0, green: 0.25, blue: 0.20, alpha: 0.18))
                ctx.fill(rRect)
                ctx.setStrokeColor(CGColor(red: 1.0, green: 0.35, blue: 0.25, alpha: 0.65))
                ctx.setLineWidth(1.8)
                ctx.stroke(rRect)
            }
        }
        let center = cellRect(row: row, col: col, totalRows: engine.rows)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.90, blue: 0.25, alpha: 0.96))
        ctx.setLineWidth(3.2)
        ctx.strokeEllipse(in: center.insetBy(dx: 8, dy: 8))
        ctx.restoreGState()
        drawPill(in: ctx, rect: CGRect(x: max(14, min(Self.designSize.width - 234, center.midX - 110)), y: min(Self.designSize.height - 132, center.maxY + 8), width: 220, height: 26),
                 fill: NSColor(calibratedRed: 0.45, green: 0.08, blue: 0.12, alpha: 0.95),
                 stroke: .yellow, text: "🎯 点击发射 3×3 冰核重炮", fontSize: 12, textColor: .white)
    }

    private func drawHoveredCellPreview(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas, heldId: String, row: Int, col: Int) {
        let rect = cellRect(row: row, col: col, totalRows: engine.rows)
        let status = activePreviewStatus(engine: engine, heldId: heldId, row: row, col: col)

        switch status {
        case .gloveReturnOrigin:
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(red: 0.35, green: 0.88, blue: 1.0, alpha: 0.92))
            ctx.setLineWidth(3.0)
            ctx.stroke(rect.insetBy(dx: 4, dy: 4))
            ctx.restoreGState()
            drawPill(in: ctx, rect: CGRect(x: max(14, min(Self.designSize.width - 204, rect.midX - 95)), y: min(Self.designSize.height - 132, rect.maxY + 6), width: 190, height: 24),
                     fill: NSColor(calibratedRed: 0.08, green: 0.28, blue: 0.44, alpha: 0.94),
                     stroke: .cyan, text: "🧤 点击放回原位（零冷却）", fontSize: 11.5, textColor: .white)

        case .feedBoost(_, let label):
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 0.95))
            ctx.setLineWidth(3.6)
            ctx.strokeEllipse(in: rect.insetBy(dx: 2, dy: 4))
            ctx.restoreGState()
            drawPill(in: ctx, rect: CGRect(x: max(14, min(Self.designSize.width - 234, rect.midX - 110)), y: min(Self.designSize.height - 132, rect.maxY + 6), width: 220, height: 26),
                     fill: NSColor(calibratedRed: 0.42, green: 0.22, blue: 0.04, alpha: 0.95),
                     stroke: .systemYellow, text: label, fontSize: 11.5, textColor: .white)

        case .validFusion(let res):
            let isUlt = res.isUltimate
            ctx.saveGState()
            let haloColor = isUlt
                ? CGColor(red: 1.0, green: 0.84, blue: 0.16, alpha: 0.96)
                : CGColor(red: 0.20, green: 1.0, blue: 0.50, alpha: 0.96)
            ctx.setShadow(offset: .zero, blur: 18, color: haloColor)
            ctx.setStrokeColor(haloColor)
            ctx.setLineWidth(4.5)
            ctx.strokeEllipse(in: rect.insetBy(dx: -4, dy: 2))
            ctx.setLineWidth(2.2)
            ctx.strokeEllipse(in: rect.insetBy(dx: 6, dy: 10))

            if let targetImg = atlas.plantImage(res.resultSpec.id) {
                ctx.setAlpha(0.86)
                let ghostRect = CGRect(x: rect.minX + 2, y: rect.minY + 18, width: rect.width - 4, height: rect.height)
                ctx.draw(targetImg, in: ghostRect)
            }
            ctx.restoreGState()

            let firstName = PlantCatalog.spec(res.recipe.firstPlantId)?.name ?? res.recipe.firstPlantId
            let secondName = PlantCatalog.spec(res.recipe.secondPlantId)?.name ?? res.recipe.secondPlantId
            let formula = "\(firstName) + \(secondName) ➔ \(isUlt ? "★" : "")\(res.resultSpec.name)"
            let measureFont = NSFont.boldSystemFont(ofSize: 12.5)
            let measuredW = (formula as NSString).size(withAttributes: [.font: measureFont]).width
            let pillW = max(196, measuredW + 34)
            let pillX = min(Self.designSize.width - pillW - 14, max(14, rect.midX - pillW * 0.5))
            let pillY = min(Self.designSize.height - 132, rect.maxY + 8)
            drawPill(
                in: ctx,
                rect: CGRect(x: pillX, y: pillY, width: pillW, height: 28),
                fill: isUlt ? NSColor(calibratedRed: 0.36, green: 0.20, blue: 0.02, alpha: 0.95) : NSColor(calibratedRed: 0.05, green: 0.32, blue: 0.14, alpha: 0.95),
                stroke: isUlt ? NSColor.systemYellow : NSColor.systemGreen,
                text: formula,
                fontSize: 12.5,
                textColor: isUlt ? NSColor(calibratedRed: 1, green: 0.94, blue: 0.55, alpha: 1) : .white
            )

        case .normalPlant(let pid):
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(red: 0.75, green: 1.0, blue: 0.75, alpha: 0.75))
            ctx.setLineWidth(2.5)
            ctx.stroke(rect.insetBy(dx: 3, dy: 3))
            ctx.setAlpha(0.58)
            if let img = atlas.plantImage(pid) ?? atlas.zombieImage(pid) {
                ctx.draw(img, in: rect.insetBy(dx: 6, dy: 4))
            }
            ctx.restoreGState()

        case .stackPlant(let pid, let newCnt):
            ctx.saveGState()
            ctx.setStrokeColor(CGColor(red: 0.45, green: 0.88, blue: 1.0, alpha: 0.90))
            ctx.setLineWidth(3.0)
            ctx.stroke(rect.insetBy(dx: 3, dy: 3))
            ctx.restoreGState()
            let nm = PlantCatalog.spec(pid)?.name ?? pid
            let sText = "同格叠栈 \(nm) (\(newCnt)/3)"
            let sW = max(160, (sText as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11.5)]).width + 26)
            let sX = max(14, min(Self.designSize.width - sW - 14, rect.midX - sW * 0.5))
            drawPill(in: ctx, rect: CGRect(x: sX, y: min(Self.designSize.height - 132, rect.maxY + 6), width: sW, height: 24),
                     fill: NSColor(calibratedRed: 0.08, green: 0.25, blue: 0.42, alpha: 0.92),
                     stroke: .cyan, text: sText, fontSize: 11.5, textColor: .white)

        case .lockedUltimate(let rname):
            ctx.setStrokeColor(CGColor(red: 1.0, green: 0.55, blue: 0.18, alpha: 0.85))
            ctx.setLineWidth(2.8)
            ctx.stroke(rect.insetBy(dx: 3, dy: 3))
            let lText = "🔒 究极【\(rname)】需旅行或作弊解锁"
            let lW = max(224, (lText as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11.5)]).width + 28)
            let lX = max(14, min(Self.designSize.width - lW - 14, rect.midX - lW * 0.5))
            drawPill(in: ctx, rect: CGRect(x: lX, y: min(Self.designSize.height - 132, rect.maxY + 6), width: lW, height: 24),
                     fill: NSColor(calibratedRed: 0.38, green: 0.12, blue: 0.06, alpha: 0.94),
                     stroke: .orange, text: lText, fontSize: 11.5, textColor: .white)

        case .invalidTerrain(let reason):
            ctx.setStrokeColor(CGColor(red: 1.0, green: 0.25, blue: 0.25, alpha: 0.72))
            ctx.setLineWidth(2.2)
            ctx.stroke(rect.insetBy(dx: 4, dy: 4))
            let rW = max(172, (reason as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11.0)]).width + 26)
            let rX = max(14, min(Self.designSize.width - rW - 14, rect.midX - rW * 0.5))
            drawPill(in: ctx, rect: CGRect(x: rX, y: min(Self.designSize.height - 132, rect.maxY + 6), width: rW, height: 22),
                     fill: NSColor(calibratedRed: 0.36, green: 0.06, blue: 0.06, alpha: 0.90),
                     stroke: .red, text: reason, fontSize: 11, textColor: .white)
        case .none:
            break
        }
    }

    private func drawZombies(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas, secondaryPose: Bool) {
        let grid = lawnGridRect(rows: engine.rows)
        let cw = grid.width / 9.0
        let ch = grid.height / CGFloat(engine.rows)

        let sorted = engine.zombies.sorted { $0.row < $1.row }
        for z in sorted {
            guard let zSpec = ZombieCatalog.spec(z.specId),
                  let zImg = atlas.zombieImage(z.specId, secondaryPose: secondaryPose && z.freezeTimer <= 0) else { continue }

            let scale: CGFloat = zSpec.isGiant ? 1.42 : (zSpec.isVehicle ? 1.24 : 1.08)
            let w = cw * scale
            let h = ch * scale * 1.12
            let cx = grid.minX + CGFloat(z.xCol + 0.45) * cw
            let baseY = grid.maxY - CGFloat(z.row + 1) * ch + (zSpec.isFlying ? 24 : 2)
            let zRect = CGRect(x: cx - w * 0.5, y: baseY, width: w, height: h)

            ctx.saveGState()
            if z.isHypnotized {
                ctx.translateBy(x: zRect.midX, y: zRect.midY)
                ctx.scaleBy(x: -1, y: 1)
                ctx.translateBy(x: -zRect.midX, y: -zRect.midY)
            }
            ctx.draw(zImg, in: zRect)
            ctx.restoreGState()

            if z.freezeTimer > 0 {
                ctx.setFillColor(CGColor(red: 0.35, green: 0.88, blue: 1.0, alpha: 0.38))
                ctx.fill(zRect.insetBy(dx: 12, dy: 8))
            } else if z.enflamedTimer > 0 {
                ctx.setStrokeColor(CGColor(red: 1.0, green: 0.42, blue: 0.12, alpha: 0.78))
                ctx.setLineWidth(2.0)
                ctx.strokeEllipse(in: zRect.insetBy(dx: 14, dy: 12))
            }
            if z.isHypnotized {
                drawText("💜魅惑倒戈", at: CGPoint(x: zRect.minX + 10, y: zRect.maxY - 6), fontSize: 10, bold: true, color: .magenta)
            }

            let totalMax = max(1, z.maxHP + z.maxArmorHP)
            let curTotal = max(0, z.hp + z.armorHP)
            let barW: CGFloat = zSpec.isGiant ? 76 : 52
            let barRect = CGRect(x: cx - barW * 0.5, y: zRect.maxY - 4, width: barW, height: 6)
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.72))
            ctx.fill(barRect)
            let frac = CGFloat(Double(curTotal) / Double(totalMax))
            let barCol = z.isHypnotized
                ? CGColor(red: 0.88, green: 0.38, blue: 1.0, alpha: 0.95)
                : (zSpec.isGiant ? CGColor(red: 1.0, green: 0.25, blue: 0.32, alpha: 0.96) : CGColor(red: 0.98, green: 0.56, blue: 0.18, alpha: 0.95))
            ctx.setFillColor(barCol)
            ctx.fill(CGRect(x: barRect.minX, y: barRect.minY, width: barW * frac, height: barRect.height))
        }
    }

    private func drawProjectiles(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas) {
        let grid = lawnGridRect(rows: engine.rows)
        let cw = grid.width / 9.0
        let ch = grid.height / CGFloat(engine.rows)

        for p in engine.projectiles {
            let px = grid.minX + CGFloat(p.xCol + 0.4) * cw
            let py = grid.maxY - (CGFloat(p.row) + CGFloat(p.yOffsetRows) + 0.45) * ch

            if p.element == .laser {
                ctx.saveGState()
                ctx.setStrokeColor(CGColor(red: 0.28, green: 0.96, blue: 1.0, alpha: 0.95))
                ctx.setLineWidth(5.0)
                ctx.move(to: CGPoint(x: px - 26, y: py))
                ctx.addLine(to: CGPoint(x: px + 26, y: py))
                ctx.strokePath()
                ctx.restoreGState()
                continue
            }

            let texName: String
            switch p.element {
            case .ice: texName = "proj_snowpea.png"
            case .fire, .bluePlasma: texName = "proj_firepea.png"
            case .cherry: texName = "proj_cherry.png"
            case .starPlasma: texName = "proj_star.png"
            case .butterKernel: texName = "proj_butter.png"
            case .melon: texName = "proj_melon.png"
            case .spore, .hypno: texName = "proj_spore.png"
            case .solar: texName = "sun.png"
            default: texName = p.isLobbed ? "proj_cabbage.png" : "proj_pea.png"
            }

            let radius: CGFloat = (p.element == .cherry || p.element == .doom || p.element == .melon) ? 18 : 13
            let pRect = CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)
            if p.element == .bluePlasma || p.element == .doom {
                let glow = p.element == .doom
                    ? CGColor(red: 0.95, green: 0.18, blue: 0.38, alpha: 0.82)
                    : CGColor(red: 0.22, green: 0.72, blue: 1.0, alpha: 0.85)
                ctx.setFillColor(glow)
                ctx.fillEllipse(in: pRect.insetBy(dx: -4, dy: -4))
            }
            if let img = atlas.uiImage(texName) {
                ctx.draw(img, in: pRect)
            } else {
                ctx.setFillColor(CGColor(red: 0.4, green: 1.0, blue: 0.4, alpha: 1))
                ctx.fillEllipse(in: pRect)
            }
        }
    }

    private func drawDynamicFog(in ctx: CGContext, engine: BattleEngine, fogStartCol: Int) {
        var lampCenters: [(Int, Int)] = []
        for r in 0..<engine.rows {
            for c in 0..<9 {
                if let m = engine.grid[r][c].mainPlant,
                   ["plantern", "lumos_starfruit", "ultimate_magnetar", "ultimate_selene_cabbage"].contains(m.specId) {
                    lampCenters.append((r, c))
                }
            }
        }
        for r in 0..<engine.rows {
            for c in max(0, fogStartCol)..<9 {
                let isLit = lampCenters.contains { abs($0.0 - r) <= 2 && abs($0.1 - c) <= 2 }
                guard !isLit else { continue }
                let rect = cellRect(row: r, col: c, totalRows: engine.rows).insetBy(dx: -6, dy: -6)
                ctx.setFillColor(CGColor(red: 0.78, green: 0.82, blue: 0.90, alpha: 0.76))
                ctx.fillEllipse(in: rect)
            }
        }
    }

    private func drawVisualBurstsAndDrops(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas) {
        let grid = lawnGridRect(rows: engine.rows)
        let cw = grid.width / 9.0
        let ch = grid.height / CGFloat(engine.rows)

        for b in engine.visualBursts {
            let t = CGFloat(max(0, min(1.0, b.age / max(0.1, b.duration))))
            let alpha = 1.0 - t
            let cx = grid.minX + CGFloat(b.xCol + 0.5) * cw
            let cy = grid.maxY - (CGFloat(b.row) + 0.5) * ch
            let radius = (42 + t * 96)

            let color: CGColor
            switch b.kind {
            case .fusionUltimateGold, .solarBeam:
                color = CGColor(red: 1.0, green: 0.86, blue: 0.22, alpha: alpha)
            case .fusionGreen, .emeraldMeteor, .healPulse:
                color = CGColor(red: 0.24, green: 1.0, blue: 0.54, alpha: alpha)
            case .cherryExplosion, .flameWave:
                color = CGColor(red: 1.0, green: 0.28, blue: 0.20, alpha: alpha)
            case .doomExplosion:
                color = CGColor(red: 0.88, green: 0.22, blue: 0.92, alpha: alpha)
            case .iceNova:
                color = CGColor(red: 0.38, green: 0.90, blue: 1.0, alpha: alpha)
            }

            ctx.saveGState()
            ctx.setStrokeColor(color)
            ctx.setLineWidth(5.0 * alpha + 1.5)
            ctx.strokeEllipse(in: CGRect(x: cx - radius, y: cy - radius * 0.7, width: radius * 2, height: radius * 1.4))
            ctx.restoreGState()

            if let label = b.label {
                drawText(label, at: CGPoint(x: cx - CGFloat(label.count) * 7.0, y: cy + 20 + t * 28),
                         fontSize: 15, bold: true,
                         color: NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.55, alpha: alpha))
            }
        }

        for d in engine.drops {
            let dx = grid.minX + CGFloat(d.xCol + 0.45) * cw
            let dy = grid.maxY - (CGFloat(d.row) + 0.55) * ch
            let rRect = CGRect(x: dx - 26, y: dy - 26, width: 52, height: 52)
            switch d.kind {
            case .sun:
                if let img = atlas.uiImage("sun.png") { ctx.draw(img, in: rRect) }
            case .silverCoin, .goldCoin:
                if let img = atlas.uiImage("coin_gold.png") { ctx.draw(img, in: rRect.insetBy(dx: 6, dy: 6)) }
            case .diamond:
                if let img = atlas.uiImage("diamond.png") { ctx.draw(img, in: rRect.insetBy(dx: 4, dy: 4)) }
            case .ironBucket:
                if let img = atlas.plantImage("iron_bucket") { ctx.draw(img, in: rRect) }
            case .footballHelmet:
                if let img = atlas.plantImage("football_helmet") { ctx.draw(img, in: rRect) }
            }
        }
    }

    private func drawTopCommandHUD(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas) {
        let barRect = CGRect(x: 14, y: 702, width: 1252, height: 88)
        let barPath = CGPath(roundedRect: barRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        ctx.saveGState()
        ctx.addPath(barPath)
        ctx.setFillColor(CGColor(red: 0.16, green: 0.11, blue: 0.07, alpha: 0.92))
        ctx.fillPath()
        ctx.addPath(barPath)
        ctx.setStrokeColor(CGColor(red: 0.72, green: 0.54, blue: 0.26, alpha: 0.85))
        ctx.setLineWidth(2.0)
        ctx.strokePath()
        ctx.restoreGState()

        let sunBox = CGRect(x: 24, y: 710, width: 92, height: 72)
        drawRoundedBox(in: ctx, rect: sunBox, fill: CGColor(red: 0.28, green: 0.20, blue: 0.10, alpha: 1), stroke: CGColor(red: 1.0, green: 0.82, blue: 0.26, alpha: 0.9))
        if let sunImg = atlas.uiImage("sun.png") {
            ctx.draw(sunImg, in: CGRect(x: sunBox.midX - 22, y: sunBox.minY + 26, width: 44, height: 44))
        }
        let sunStr = "\(engine.sun)"
        drawText(sunStr, at: CGPoint(x: sunBox.midX - CGFloat(sunStr.count) * 4.8, y: sunBox.minY + 6), fontSize: 15, bold: true,
                 color: engine.trainer.infiniteSun ? .systemYellow : .white)

        cardRects.removeAll(keepingCapacity: true)
        let maxCards = min(12, engine.seedDeck.count)
        let cardGap: CGFloat = maxCards >= 10 ? 4 : 6
        let cardW: CGFloat = maxCards <= 9 ? 64 : floor((630.0 - CGFloat(maxCards - 1) * cardGap) / CGFloat(maxCards))
        let cardH: CGFloat = 74
        var cursorX: CGFloat = 124

        for i in 0..<maxCards {
            let cid = engine.seedDeck[i]
            let cRect = CGRect(x: cursorX, y: 709, width: cardW, height: cardH)
            cardRects.append((cid, cRect))

            let isSelected = (session.activeTool == .seedCard(cid))
            let cost: Int
            let nameLabel: String
            let cdRem = engine.cardCooldowns[cid] ?? 0
            let cdMax: Double
            let iconImg: CGImage?

            if engine.level.subMode == .iZombie, let zs = ZombieCatalog.spec(cid) {
                cost = zs.iZombieSunCost
                nameLabel = String(zs.name.prefix(4))
                cdMax = 1.0
                iconImg = atlas.zombieImage(cid)
            } else if let ps = PlantCatalog.spec(cid) {
                cost = ps.sunCost
                nameLabel = String(ps.name.prefix(4))
                cdMax = max(0.1, ps.cooldown)
                iconImg = atlas.plantImage(cid)
            } else {
                cost = 0; nameLabel = cid; cdMax = 1; iconImg = nil
            }

            let canAfford = engine.trainer.infiniteSun || engine.sun >= cost
            drawRoundedBox(
                in: ctx,
                rect: cRect,
                fill: isSelected ? CGColor(red: 0.24, green: 0.52, blue: 0.22, alpha: 1) : CGColor(red: 0.84, green: 0.78, blue: 0.62, alpha: canAfford ? 1.0 : 0.52),
                stroke: isSelected ? CGColor(red: 0.35, green: 1.0, blue: 0.50, alpha: 1) : CGColor(red: 0.36, green: 0.26, blue: 0.14, alpha: 0.95),
                lineWidth: isSelected ? 3.0 : 1.5,
                radius: 8
            )
            if let iconImg {
                ctx.draw(iconImg, in: CGRect(x: cRect.minX + 6, y: cRect.minY + 18, width: cardW - 12, height: cardW - 14))
            }
            let lblSize: CGFloat = cardW < 56 ? 8.8 : 9.5
            drawText(nameLabel, at: CGPoint(x: cRect.minX + 4, y: cRect.maxY - 14), fontSize: lblSize, bold: true, color: isSelected ? .white : .black)
            drawText("\(cost)", at: CGPoint(x: cRect.minX + 6, y: cRect.minY + 3), fontSize: 11.5, bold: true,
                     color: canAfford ? (isSelected ? .yellow : NSColor(calibratedRed: 0.12, green: 0.08, blue: 0.02, alpha: 1)) : .systemRed)

            if cdRem > 0.02 && !engine.trainer.noCooldown {
                let frac = CGFloat(min(1.0, cdRem / cdMax))
                ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.62))
                ctx.fill(CGRect(x: cRect.minX, y: cRect.minY, width: cardW, height: cardH * frac))
            }
            cursorX += cardW + cardGap
        }

        let toolAlpha: CGFloat = (engine.level.subMode == .iZombie) ? 0.38 : 1.0
        shovelRect = CGRect(x: 762, y: 711, width: 64, height: 70)
        let shovelActive = (session.activeTool == .shovel)
        drawRoundedBox(in: ctx, rect: shovelRect,
                       fill: shovelActive ? CGColor(red: 0.58, green: 0.22, blue: 0.14, alpha: toolAlpha) : CGColor(red: 0.26, green: 0.20, blue: 0.14, alpha: toolAlpha),
                       stroke: shovelActive ? CGColor(red: 1, green: 0.5, blue: 0.3, alpha: toolAlpha) : CGColor(red: 0.65, green: 0.52, blue: 0.34, alpha: 0.9 * toolAlpha))
        if let shv = atlas.uiImage("shovel.png") {
            ctx.saveGState(); ctx.setAlpha(toolAlpha)
            ctx.draw(shv, in: CGRect(x: shovelRect.minX + 10, y: shovelRect.minY + 18, width: 44, height: 44))
            ctx.restoreGState()
        }
        drawText("铁铲[S]", at: CGPoint(x: shovelRect.minX + 9, y: shovelRect.minY + 4), fontSize: 10.5, bold: true, color: .white.withAlphaComponent(toolAlpha))

        gloveRect = CGRect(x: 832, y: 711, width: 68, height: 70)
        let gloveActive: Bool = { if case .glove = session.activeTool { return true }; return false }()
        drawRoundedBox(in: ctx, rect: gloveRect,
                       fill: gloveActive ? CGColor(red: 0.16, green: 0.48, blue: 0.24, alpha: toolAlpha) : CGColor(red: 0.24, green: 0.22, blue: 0.14, alpha: toolAlpha),
                       stroke: gloveActive ? CGColor(red: 0.35, green: 1.0, blue: 0.55, alpha: toolAlpha) : CGColor(red: 0.95, green: 0.78, blue: 0.28, alpha: 0.9 * toolAlpha))
        if let glv = atlas.uiImage("glove.png") {
            ctx.saveGState(); ctx.setAlpha(toolAlpha)
            ctx.draw(glv, in: CGRect(x: gloveRect.minX + 12, y: gloveRect.minY + 18, width: 44, height: 44))
            ctx.restoreGState()
        }
        let glvText = (engine.gloveCooldown > 0.1 && !engine.trainer.noCooldown) ? String(format: "%.0fs", engine.gloveCooldown) : "手套[G]"
        drawText(glvText, at: CGPoint(x: gloveRect.minX + 10, y: gloveRect.minY + 4), fontSize: 10.5, bold: true, color: NSColor.systemYellow.withAlphaComponent(toolAlpha))

        almanacBtnRect = CGRect(x: 904, y: 748, width: 68, height: 34)
        drawPill(in: ctx, rect: almanacBtnRect,
                 fill: NSColor(calibratedRed: 0.14, green: 0.34, blue: 0.22, alpha: 1),
                 stroke: NSColor(calibratedRed: 0.42, green: 0.92, blue: 0.58, alpha: 1),
                 text: "📖图鉴", fontSize: 11.5, textColor: .white)

        deckBtnRect = CGRect(x: 976, y: 748, width: 68, height: 34)
        drawPill(in: ctx, rect: deckBtnRect,
                 fill: NSColor(calibratedRed: 0.14, green: 0.30, blue: 0.38, alpha: 1),
                 stroke: NSColor(calibratedRed: 0.38, green: 0.88, blue: 0.96, alpha: 1),
                 text: "🃏换卡", fontSize: 11.5, textColor: .white)

        trainerBtnRect = CGRect(x: 1048, y: 748, width: 74, height: 34)
        drawPill(in: ctx, rect: trainerBtnRect,
                 fill: NSColor(calibratedRed: 0.42, green: 0.20, blue: 0.08, alpha: 1),
                 stroke: NSColor(calibratedRed: 1.0, green: 0.76, blue: 0.28, alpha: 1),
                 text: "⚡️作弊", fontSize: 11.5, textColor: NSColor(calibratedRed: 1, green: 0.94, blue: 0.62, alpha: 1))

        modeBtnRect = CGRect(x: 1126, y: 748, width: 66, height: 34)
        drawPill(in: ctx, rect: modeBtnRect,
                 fill: NSColor(calibratedRed: 0.18, green: 0.24, blue: 0.44, alpha: 1),
                 stroke: NSColor(calibratedRed: 0.52, green: 0.76, blue: 1.0, alpha: 1),
                 text: "🎮选关", fontSize: 11.5, textColor: .white)

        restartBtnRect = CGRect(x: 1196, y: 748, width: 62, height: 34)
        drawPill(in: ctx, rect: restartBtnRect,
                 fill: NSColor(calibratedRed: 0.28, green: 0.18, blue: 0.28, alpha: 1),
                 stroke: NSColor(calibratedRed: 0.85, green: 0.58, blue: 0.95, alpha: 1),
                 text: "🔄重开", fontSize: 11.5, textColor: .white)

        speedBtnRects.removeAll(keepingCapacity: true)
        var sx: CGFloat = 908
        for spd in GameSpeedMultiplier.allCases {
            let r = CGRect(x: sx, y: 710, width: 42, height: 30)
            speedBtnRects.append((spd, r))
            let active = engine.trainer.speedMultiplier == spd
            drawPill(in: ctx, rect: r,
                     fill: active ? NSColor(calibratedRed: 0.85, green: 0.56, blue: 0.10, alpha: 1) : NSColor(calibratedRed: 0.22, green: 0.20, blue: 0.18, alpha: 1),
                     stroke: active ? .yellow : .gray,
                     text: spd.label, fontSize: 11.5, textColor: .white)
            sx += 45
        }

        let coinStr = engine.trainer.infiniteCoins ? "∞999K+" : (engine.coins >= 100_000 ? "\(engine.coins / 1000)K" : "\(engine.coins)")
        let diaStr = engine.trainer.infiniteDiamonds ? "∞9999+" : (engine.diamonds >= 10_000 ? "\(engine.diamonds / 1000)K" : "\(engine.diamonds)")
        drawPill(in: ctx, rect: CGRect(x: 1046, y: 710, width: 210, height: 30),
                 fill: NSColor(calibratedRed: 0.12, green: 0.12, blue: 0.14, alpha: 0.95),
                 stroke: NSColor(calibratedWhite: 0.45, alpha: 1),
                 text: "🪙\(coinStr)   💎\(diaStr)", fontSize: 11.5, textColor: NSColor(calibratedRed: 1, green: 0.92, blue: 0.55, alpha: 1))
    }

    private func drawBottomTelemetryBar(in ctx: CGContext, engine: BattleEngine) {
        let bottomRect = CGRect(x: 16, y: 8, width: 1248, height: 34)
        drawRoundedBox(in: ctx, rect: bottomRect, fill: CGColor(red: 0.08, green: 0.10, blue: 0.08, alpha: 0.84), stroke: CGColor(red: 0.42, green: 0.62, blue: 0.36, alpha: 0.65), radius: 10)

        let stageLabel = "【\(engine.level.mode.displayName)】\(engine.level.code) \(engine.level.title) · \(engine.level.scene.displayName)"
        drawText(stageLabel, at: CGPoint(x: 28, y: 17), fontSize: 12.5, bold: true, color: .white)

        let discoveredCount = engine.discoveredFusionIds.union(session.profile.discoveredRecipes).count
        let totalFusionCount = FusionRegistry.uniqueFusionResultIds.count
        let waveInfo: String
        if engine.level.subMode == .iZombie {
            let leftBrains = engine.brainsRemaining.filter { $0 }.count
            waveInfo = "🧠 剩余脑子: \(leftBrains)/\(engine.rows) · 配方进度: \(discoveredCount)/\(totalFusionCount)"
        } else if engine.level.mode == .survival {
            let bestFlags = max(session.profile.endlessBestFlags, engine.survivalFlagsCleared)
            waveInfo = "🚩 第 \(engine.survivalFlagsCleared + 1) 旗 (最高 \(bestFlags) 旗 · 波次 \(engine.currentWave)) · 配方: \(discoveredCount)/\(totalFusionCount)"
        } else if engine.level.mode == .odyssey || !engine.activeOdysseyBuffs.isEmpty {
            waveInfo = "🚩 波次 \(engine.currentWave)/\(engine.level.totalWaves) · ✨词条×\(engine.activeOdysseyBuffs.count)(查看) · 配方 \(discoveredCount)/\(totalFusionCount)"
        } else {
            waveInfo = "🚩 波次 \(engine.currentWave)/\(engine.level.totalWaves) · 配方 \(discoveredCount)/\(totalFusionCount)"
        }
        buffPillHitRect = (engine.level.mode == .odyssey || !engine.activeOdysseyBuffs.isEmpty)
            ? CGRect(x: 510, y: 8, width: 150, height: 34)
            : .zero
        drawText(waveInfo, at: CGPoint(x: 430, y: 17), fontSize: 12, bold: true, color: NSColor(calibratedRed: 0.72, green: 0.98, blue: 0.76, alpha: 1))

        let rightMessage: String
        let rightColor: NSColor
        let badges = engine.trainer.activeBadges
        if !badges.isEmpty {
            rightMessage = "⚡️实时作弊: " + badges.prefix(4).joined(separator: "·") + (badges.count > 4 ? " +\(badges.count - 4)" : "")
            rightColor = .systemYellow
        } else if let toast = session.statusToast, toast.expireAt > ProcessInfo.processInfo.systemUptime {
            rightMessage = toast.text
            rightColor = .systemYellow
        } else {
            rightMessage = "提示：选卡悬停植物预览绿/金融合光环，点击实时叠种进化！"
            rightColor = NSColor(calibratedWhite: 0.86, alpha: 1)
        }
        let rightFont = NSFont.boldSystemFont(ofSize: 11.5)
        let rw = (rightMessage as NSString).size(withAttributes: [.font: rightFont]).width
        drawText(rightMessage, at: CGPoint(x: max(790, 1252 - rw), y: 17), fontSize: 11.5, bold: true, color: rightColor)
    }

    private func drawOdysseyBuffDraftOverlay(in ctx: CGContext, engine: BattleEngine) {
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.72))
        ctx.fill(CGRect(origin: .zero, size: Self.designSize))

        drawText("🌟 究极旅行 · 选择一项强化词条继续征途", at: CGPoint(x: 410, y: 610), fontSize: 26, bold: true, color: .systemYellow)

        buffCardRects.removeAll()
        let cardW: CGFloat = 330
        let cardH: CGFloat = 320
        let totalW = CGFloat(engine.candidateOdysseyBuffs.count) * cardW + CGFloat(max(0, engine.candidateOdysseyBuffs.count - 1)) * 28
        var x = (Self.designSize.width - totalW) * 0.5

        for buff in engine.candidateOdysseyBuffs {
            let r = CGRect(x: x, y: 250, width: cardW, height: cardH)
            buffCardRects.append((buff.id, r))
            let isUlt = buff.category == .ultimate
            drawRoundedBox(
                in: ctx,
                rect: r,
                fill: isUlt ? CGColor(red: 0.24, green: 0.14, blue: 0.04, alpha: 0.96) : CGColor(red: 0.12, green: 0.20, blue: 0.28, alpha: 0.96),
                stroke: isUlt ? CGColor(red: 1.0, green: 0.82, blue: 0.24, alpha: 1) : CGColor(red: 0.38, green: 0.86, blue: 1.0, alpha: 1),
                lineWidth: 3.0,
                radius: 16
            )
            drawText(buff.category.rawValue, at: CGPoint(x: r.minX + 20, y: r.maxY - 38), fontSize: 13, bold: true, color: isUlt ? .systemYellow : .cyan)
            drawText(buff.title, at: CGPoint(x: r.minX + 20, y: r.maxY - 76), fontSize: 17, bold: true, color: .white)
            drawWrappedText(buff.description, in: CGRect(x: r.minX + 20, y: r.minY + 74, width: cardW - 40, height: 150), fontSize: 13.5, color: NSColor(calibratedWhite: 0.92, alpha: 1))
            drawPill(in: ctx, rect: CGRect(x: r.minX + 65, y: r.minY + 20, width: cardW - 130, height: 36),
                     fill: NSColor(calibratedRed: 0.18, green: 0.56, blue: 0.24, alpha: 1),
                     stroke: .green, text: "点击激活词条", fontSize: 14, textColor: .white)
            x += cardW + 28
        }
    }

    private func drawOutcomeBanner(in ctx: CGContext, victory: Bool, engine: BattleEngine) {
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.65))
        ctx.fill(CGRect(origin: .zero, size: Self.designSize))

        let box = CGRect(x: 370, y: 260, width: 540, height: 280)
        drawRoundedBox(
            in: ctx,
            rect: box,
            fill: victory ? CGColor(red: 0.12, green: 0.24, blue: 0.14, alpha: 0.96) : CGColor(red: 0.26, green: 0.10, blue: 0.10, alpha: 0.96),
            stroke: victory ? CGColor(red: 1.0, green: 0.84, blue: 0.26, alpha: 1) : CGColor(red: 1.0, green: 0.32, blue: 0.32, alpha: 1),
            lineWidth: 3.5,
            radius: 20
        )
        drawText(victory ? "🏆 融合防线大获全胜！" : "💀 脑子被僵尸吃掉了！", at: CGPoint(x: box.minX + 130, y: box.maxY - 62), fontSize: 26, bold: true, color: victory ? .systemYellow : .systemRed)
        drawText(engine.level.rewardNote, at: CGPoint(x: box.minX + 60, y: box.maxY - 110), fontSize: 15, bold: false, color: .white)
        drawText("本局完成叠种融合 \(engine.totalFusionsPerformed) 次  ·  歼灭僵尸 \(engine.totalZombiesDefeated) 只",
                 at: CGPoint(x: box.minX + 95, y: box.maxY - 148), fontSize: 14, bold: true, color: NSColor(calibratedRed: 0.72, green: 0.98, blue: 0.78, alpha: 1))

        retryBtnRect = CGRect(x: box.minX + 20, y: box.minY + 34, width: 118, height: 42)
        drawPill(in: ctx, rect: retryBtnRect, fill: NSColor(calibratedRed: 0.26, green: 0.32, blue: 0.48, alpha: 1), stroke: .cyan, text: "🔄 重玩本关", fontSize: 13, textColor: .white)

        bannerDeckBtnRect = CGRect(x: box.minX + 148, y: box.minY + 34, width: 118, height: 42)
        drawPill(in: ctx, rect: bannerDeckBtnRect, fill: NSColor(calibratedRed: 0.14, green: 0.36, blue: 0.42, alpha: 1), stroke: .systemTeal, text: "🃏 重新选卡", fontSize: 13, textColor: .white)

        bannerHubBtnRect = CGRect(x: box.minX + 276, y: box.minY + 34, width: 118, height: 42)
        drawPill(in: ctx, rect: bannerHubBtnRect, fill: NSColor(calibratedRed: 0.28, green: 0.22, blue: 0.42, alpha: 1), stroke: .magenta, text: "🎮 自由选关", fontSize: 13, textColor: .white)

        if victory {
            nextLevelBtnRect = CGRect(x: box.minX + 404, y: box.minY + 34, width: 116, height: 42)
            drawPill(in: ctx, rect: nextLevelBtnRect, fill: NSColor(calibratedRed: 0.18, green: 0.56, blue: 0.24, alpha: 1), stroke: .yellow, text: "下一关 ➔", fontSize: 13, textColor: .white)
        } else {
            nextLevelBtnRect = .zero
        }
    }

    private func drawActiveBuffPopover(in ctx: CGContext, engine: BattleEngine) {
        let activeSpecs = PlantCatalog.odysseyBuffs.filter { engine.activeOdysseyBuffs.contains($0.id) }
        guard !activeSpecs.isEmpty else { return }
        let rowH: CGFloat = 34
        let boxH = CGFloat(min(6, activeSpecs.count)) * rowH + 44
        let box = CGRect(x: 420, y: 46, width: 520, height: boxH)
        drawRoundedBox(in: ctx, rect: box, fill: CGColor(red: 0.12, green: 0.10, blue: 0.06, alpha: 0.96), stroke: CGColor(red: 1.0, green: 0.84, blue: 0.28, alpha: 0.95), lineWidth: 2.2, radius: 12)
        drawText("✨ 当前已生效究极旅行词条（共 \(activeSpecs.count) 项）：", at: CGPoint(x: box.minX + 14, y: box.maxY - 26), fontSize: 13, bold: true, color: .systemYellow)
        var ry = box.maxY - 54
        for b in activeSpecs.prefix(6) {
            drawText("• \(b.title)：\(String(b.description.prefix(26)))", at: CGPoint(x: box.minX + 14, y: ry), fontSize: 11.5, bold: false, color: .white)
            ry -= rowH
        }
    }

    private func drawDeckEditorOverlay(in ctx: CGContext, engine: BattleEngine, atlas: MediaAtlas) {
        ctx.setFillColor(CGColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 0.88))
        ctx.fill(CGRect(origin: .zero, size: Self.designSize))

        let pane = CGRect(x: 90, y: 66, width: 1100, height: 620)
        drawRoundedBox(in: ctx, rect: pane, fill: CGColor(red: 0.11, green: 0.16, blue: 0.15, alpha: 0.98), stroke: CGColor(red: 0.42, green: 0.90, blue: 0.65, alpha: 0.95), lineWidth: 2.5, radius: 18)
        drawText("🃏 免重启实时编组换卡器（点击上排出战卡卸下 · 点击下方卡池自由增删 · 最多 12 槽）", at: CGPoint(x: pane.minX + 24, y: pane.maxY - 38), fontSize: 19, bold: true, color: .systemYellow)

        deckOverlaySlotRects.removeAll()
        var sx = pane.minX + 24
        for (idx, cid) in engine.seedDeck.enumerated() {
            let sr = CGRect(x: sx, y: pane.maxY - 118, width: 82, height: 68)
            deckOverlaySlotRects.append((idx, sr))
            drawRoundedBox(in: ctx, rect: sr, fill: CGColor(red: 0.22, green: 0.38, blue: 0.24, alpha: 1), stroke: CGColor(red: 0.55, green: 1.0, blue: 0.62, alpha: 1), radius: 9)
            if let img = atlas.plantImage(cid) {
                ctx.draw(img, in: CGRect(x: sr.midX - 18, y: sr.minY + 22, width: 36, height: 36))
            }
            let nm = String((PlantCatalog.spec(cid)?.name ?? cid).prefix(5))
            drawText(nm, at: CGPoint(x: sr.minX + 6, y: sr.minY + 5), fontSize: 10.5, bold: true, color: .white)
            sx += 88
        }

        deckOverlayPoolRects.removeAll()
        let pool = PlantCatalog.basePlants + PlantCatalog.tier1And2Fusions + (engine.ultimatesUnlockedInMatch ? PlantCatalog.ultimateFusions : [])
        let perPage = 32
        let totalPages = max(1, (pool.count + perPage - 1) / perPage)
        let pg = min(max(0, session.deckEditorPage), totalPages - 1)
        let slice = Array(pool.dropFirst(pg * perPage).prefix(perPage))

        for (i, sp) in slice.enumerated() {
            let r = i / 8
            let c = i % 8
            let cr = CGRect(x: pane.minX + 24 + CGFloat(c) * 132, y: pane.maxY - 216 - CGFloat(r) * 86, width: 124, height: 76)
            deckOverlayPoolRects.append((sp.id, cr))
            let inDeck = engine.seedDeck.contains(sp.id)
            drawRoundedBox(in: ctx, rect: cr,
                           fill: inDeck ? CGColor(red: 0.18, green: 0.46, blue: 0.24, alpha: 1) : CGColor(red: 0.16, green: 0.20, blue: 0.22, alpha: 1),
                           stroke: inDeck ? CGColor(red: 1.0, green: 0.86, blue: 0.28, alpha: 1) : CGColor(red: 0.35, green: 0.45, blue: 0.44, alpha: 0.85),
                           lineWidth: inDeck ? 2.4 : 1.3, radius: 10)
            if let img = atlas.plantImage(sp.id) {
                ctx.draw(img, in: CGRect(x: cr.minX + 8, y: cr.midY - 22, width: 44, height: 44))
            }
            drawText(String(sp.name.prefix(5)), at: CGPoint(x: cr.minX + 56, y: cr.maxY - 26), fontSize: 11.5, bold: true, color: inDeck ? .systemYellow : .white)
            drawText("\(sp.sunCost)☀️\(inDeck ? " ✓已选" : "")", at: CGPoint(x: cr.minX + 56, y: cr.minY + 12), fontSize: 10.5, bold: false, color: NSColor(calibratedWhite: 0.85, alpha: 1))
        }

        deckOverlayPrevRect = CGRect(x: pane.minX + 24, y: pane.minY + 20, width: 110, height: 38)
        deckOverlayNextRect = CGRect(x: pane.minX + 210, y: pane.minY + 20, width: 110, height: 38)
        drawPill(in: ctx, rect: deckOverlayPrevRect, fill: NSColor(calibratedRed: 0.2, green: 0.28, blue: 0.26, alpha: 1), stroke: .cyan, text: "◀ 上一页", fontSize: 12.5, textColor: .white)
        drawText("\(pg + 1) / \(totalPages)", at: CGPoint(x: pane.minX + 154, y: pane.minY + 31), fontSize: 13, bold: true, color: .systemYellow)
        drawPill(in: ctx, rect: deckOverlayNextRect, fill: NSColor(calibratedRed: 0.2, green: 0.28, blue: 0.26, alpha: 1), stroke: .cyan, text: "下一页 ▶", fontSize: 12.5, textColor: .white)

        deckOverlayApplyRect = CGRect(x: pane.maxX - 444, y: pane.minY + 18, width: 206, height: 42)
        deckOverlayRestartRect = CGRect(x: pane.maxX - 224, y: pane.minY + 18, width: 200, height: 42)
        drawPill(in: ctx, rect: deckOverlayApplyRect, fill: NSColor(calibratedRed: 0.16, green: 0.54, blue: 0.26, alpha: 1), stroke: .yellow, text: "✓ 完成换卡继续战斗", fontSize: 13.5, textColor: .white)
        drawPill(in: ctx, rect: deckOverlayRestartRect, fill: NSColor(calibratedRed: 0.28, green: 0.24, blue: 0.48, alpha: 1), stroke: .magenta, text: "🔄 换卡并重开本关", fontSize: 13.5, textColor: .white)
    }

    private func drawModeHubOverlay(in ctx: CGContext) {
        ctx.setFillColor(CGColor(red: 0.05, green: 0.07, blue: 0.09, alpha: 0.90))
        ctx.fill(CGRect(origin: .zero, size: Self.designSize))

        drawText("《植物大战僵尸：融合版》四大核心玩法大厅", at: CGPoint(x: 375, y: 740), fontSize: 26, bold: true, color: .systemYellow)
        drawText("点击任意模式代表关卡即刻开战（更多全部 50 关卡可在『⚡️作弊/选关』窗自由秒跳）", at: CGPoint(x: 335, y: 708), fontSize: 14, bold: false, color: NSColor(calibratedWhite: 0.85, alpha: 1))

        hubModeRects.removeAll()
        let modes = GameModeKind.allCases
        var colX: CGFloat = 46
        for mode in modes {
            let panel = CGRect(x: colX, y: 70, width: 282, height: 610)
            drawRoundedBox(in: ctx, rect: panel, fill: CGColor(red: 0.13, green: 0.17, blue: 0.15, alpha: 0.96), stroke: CGColor(red: 0.45, green: 0.78, blue: 0.48, alpha: 0.85), lineWidth: 2, radius: 16)
            drawText(mode.displayName, at: CGPoint(x: panel.minX + 18, y: panel.maxY - 38), fontSize: 19, bold: true, color: .systemYellow)
            drawWrappedText(mode.subtitle, in: CGRect(x: panel.minX + 18, y: panel.maxY - 84, width: panel.width - 36, height: 40), fontSize: 12, color: NSColor(calibratedWhite: 0.85, alpha: 1))

            let stages = Array(LevelCatalog.levels(for: mode).prefix(7))
            var sy = panel.maxY - 148
            for st in stages {
                let btn = CGRect(x: panel.minX + 14, y: sy, width: panel.width - 28, height: 54)
                hubModeRects.append((st, btn))
                let isCur = (st.id == session.engine.level.id)
                drawRoundedBox(in: ctx, rect: btn,
                               fill: isCur ? CGColor(red: 0.22, green: 0.48, blue: 0.24, alpha: 1) : CGColor(red: 0.20, green: 0.24, blue: 0.22, alpha: 1),
                               stroke: isCur ? CGColor(red: 1, green: 0.85, blue: 0.3, alpha: 1) : CGColor(red: 0.38, green: 0.48, blue: 0.40, alpha: 0.8),
                               radius: 10)
                drawText("\(st.code)  \(st.title)", at: CGPoint(x: btn.minX + 12, y: btn.maxY - 22), fontSize: 13, bold: true, color: .white)
                drawText("\(st.scene.displayName) · 初始 \(st.initialSun)☀️", at: CGPoint(x: btn.minX + 12, y: btn.minY + 8), fontSize: 11, bold: false, color: NSColor(calibratedWhite: 0.8, alpha: 1))
                sy -= 64
            }
            colX += 302
        }
    }

    private func drawRoundedBox(in ctx: CGContext, rect: CGRect, fill: CGColor, stroke: CGColor, lineWidth: CGFloat = 1.6, radius: CGFloat = 10) {
        let p = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }

    private func drawPill(in ctx: CGContext, rect: CGRect, fill: NSColor, stroke: NSColor, text: String, fontSize: CGFloat, textColor: NSColor) {
        drawRoundedBox(in: ctx, rect: rect, fill: fill.cgColor, stroke: stroke.cgColor, lineWidth: 1.6, radius: rect.height * 0.45)
        let font = NSFont.boldSystemFont(ofSize: fontSize)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
        let size = (text as NSString).size(withAttributes: attrs)
        let pt = CGPoint(x: rect.midX - size.width * 0.5, y: rect.midY - size.height * 0.5)
        (text as NSString).draw(at: pt, withAttributes: attrs)
    }

    private func drawText(_ text: String, at point: CGPoint, fontSize: CGFloat, bold: Bool, color: NSColor) {
        let font = bold ? NSFont.boldSystemFont(ofSize: fontSize) : NSFont.systemFont(ofSize: fontSize)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.75)
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowBlurRadius = 2
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .shadow: shadow
        ]
        (text as NSString).draw(at: point, withAttributes: attrs)
    }

    private func drawWrappedText(_ text: String, in rect: CGRect, fontSize: CGFloat, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }
}
