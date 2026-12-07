import AppKit
import CoreGraphics
import Foundation
import PvZ2Core

private struct BackdropCacheKey: Hashable {
    let stageID: String
    let pixelWidth: Int
    let pixelHeight: Int
}

public enum WorldAndBattleRenderer {
    nonisolated(unsafe) private static var backdropCache: [BackdropCacheKey: CGImage] = [:]

    /// Renders the complete 1440x900 logical scene into `ctx` (scaled by `pixelScale`, e.g. 2.0 for 2880x1800 @2x Retina).
    public static func render(
        ctx: CGContext,
        engine: GameEngine,
        pixelWidth: Int,
        pixelHeight: Int,
        showTrainerCardPreview: Bool = false
    ) {
        ctx.saveGState()
        // Configure top-left (0, 0) Y-down 1440x900 logical coordinate system
        let sx = CGFloat(pixelWidth) / CGFloat(PvZ2Constants.logicalWidth)
        let sy = CGFloat(pixelHeight) / CGFloat(PvZ2Constants.logicalHeight)
        ctx.translateBy(x: 0, y: CGFloat(pixelHeight))
        ctx.scaleBy(x: sx, y: -sy)

        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx

        switch engine.screen {
        case .worldMap:
            renderWorldMap(ctx: ctx, engine: engine)
            if engine.showingAlmanacLab {
                renderAlmanacUpgradeLab(ctx: ctx, engine: engine)
            }
        case .seedSelection:
            renderBattlefieldBackdropAndGrid(ctx: ctx, engine: engine)
            renderSeedSelectionOverlay(ctx: ctx, engine: engine)
        case .battle, .victory, .defeat:
            renderBattlefieldBackdropAndGrid(ctx: ctx, engine: engine)
            renderBattleEntities(ctx: ctx, engine: engine)
            renderBattleHUD(ctx: ctx, engine: engine)
            if engine.isPaused && engine.screen == .battle {
                renderPauseBanner(ctx: ctx)
            }
            if engine.screen == .victory || engine.screen == .defeat {
                renderOutcomeOverlay(ctx: ctx, engine: engine)
            }
        }

        if showTrainerCardPreview {
            renderFloatingTrainerPreviewCard(ctx: ctx, engine: engine)
        }

        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    // MARK: - 1. Spacetime World Map & 6 Floating Era Islands
    private static func renderWorldMap(ctx: CGContext, engine: GameEngine) {
        let full = CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight)
        ArtPalette.fillVerticalGradientRect(ctx, rect: full, radius: 0, topHex: 0x0D0628, bottomHex: 0x1D1147)

        // Spacetime vortex rings & stars
        ctx.saveGState()
        for r in stride(from: 120.0, through: 780.0, by: 110.0) {
            ctx.setStrokeColor(ArtPalette.color(0x4CC9F0, alpha: 0.10))
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: CGRect(x: 720 - r, y: 360 - r * 0.55, width: r * 2, height: r * 1.1))
        }
        for i in 0..<75 {
            let sx = CGFloat((i * 197 + 53) % 1420 + 10)
            let sy = CGFloat((i * 131 + 29) % 620 + 70)
            let rad: CGFloat = (i % 5 == 0) ? 2.6 : 1.4
            ctx.setFillColor(ArtPalette.color(i % 3 == 0 ? 0x90E0EF : 0xFFF3B0, alpha: 0.72))
            ctx.fillEllipse(in: CGRect(x: sx, y: sy, width: rad * 2, height: rad * 2))
        }
        ctx.restoreGState()

        // Top Header Bar
        ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: 16, y: 12, width: 1408, height: 58), radius: 18, topHex: 0x24174E, bottomHex: 0x150D33, strokeHex: 0x48CAE4, lineWidth: 2.0)
        ArtPalette.drawText("PLANTS vs. ZOMBIES 2 · 时空奇妙之旅", in: CGRect(x: 34, y: 23, width: 520, height: 36), size: 25, weight: .heavy, hex: 0xFFD60A)

        // Currency pills
        drawCurrencyPill(ctx, rect: CGRect(x: 610, y: 20, width: 185, height: 42), iconHex: 0xFFD60A, prefix: "金币", value: engine.trainer.infiniteCoins ? "∞ 999990" : "\(engine.profile.coins)")
        drawCurrencyPill(ctx, rect: CGRect(x: 808, y: 20, width: 185, height: 42), iconHex: 0x00F5FF, prefix: "钻石", value: engine.trainer.infiniteGems ? "∞ 99990" : "\(engine.profile.gems)")

        // Trainer & Almanac buttons
        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.trainerTopButtonRect, radius: 14, topHex: 0x7209B7, bottomHex: 0x3A0CA3, strokeHex: 0xF72585, lineWidth: 2.2)
        ArtPalette.drawText("⚡ 实时作弊/选关", in: HUDHitMap.trainerTopButtonRect.offsetBy(dx: 0, dy: 11), size: 16, weight: .bold, hex: 0xFFFFFF, align: .center)

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.almanacButtonRect, radius: 14, topHex: 0x52B788, bottomHex: 0x1B4332, strokeHex: 0x95D5B2, lineWidth: 2.2)
        ArtPalette.drawText("🌿 植物升阶工坊 (1-5阶)", in: HUDHitMap.almanacButtonRect.offsetBy(dx: 0, dy: 11), size: 15, weight: .bold, hex: 0xFFFFFF, align: .center)

        // Spacetime Path connecting 6 Era Islands
        let eras = EraID.allCases
        ctx.saveGState()
        ctx.setStrokeColor(ArtPalette.color(0x4CC9F0, alpha: 0.55))
        ctx.setLineWidth(5.0)
        ctx.setLineDash(phase: 0, lengths: [12, 8])
        ctx.beginPath()
        for i in eras.indices {
            let r = HUDHitMap.eraIslandRect(index: i)
            let pt = CGPoint(x: r.midX, y: r.midY)
            if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Render all 6 Floating Era Islands
        for (idx, era) in eras.enumerated() {
            let rect = HUDHitMap.eraIslandRect(index: idx)
            let isSelected = (engine.selectedEra == era)
            let unlocked = engine.profile.isEraUnlocked(era, trainer: engine.trainer)
            drawEraIsland(ctx: ctx, era: era, rect: rect, selected: isSelected, unlocked: unlocked, clearedCount: WorldCampaign.stages(for: era).filter { engine.profile.clearedStageIDs.contains($0.id) }.count)
        }

        // Penny Time-Travel RV next to selected island!
        let selRect = HUDHitMap.eraIslandRect(index: engine.selectedEra.index)
        drawPennyTimeRV(ctx: ctx, center: CGPoint(x: selRect.maxX - 18, y: selRect.minY - 12))

        // Bottom Selected Era Stage Panel (Days 1..5 + Day 6 Boss!)
        let panelRect = CGRect(x: 34, y: 598, width: 1372, height: 282)
        ArtPalette.fillVerticalGradientRect(ctx, rect: panelRect, radius: 24, topHex: 0x1E1646, bottomHex: 0x100B29, strokeHex: 0xFFD60A, lineWidth: 2.6)

        let era = engine.selectedEra
        ArtPalette.drawText("\(era.chineseTitle) (\(era.englishTitle) · \(era.yearLabel))", in: CGRect(x: 62, y: 614, width: 620, height: 34), size: 24, weight: .heavy, hex: 0xFFD60A)
        ArtPalette.drawText("时代专属机制：\(era.mechanicSummary)", in: CGRect(x: 62, y: 646, width: 1050, height: 24), size: 15, weight: .semibold, hex: 0x90E0EF)

        let eraStages = WorldCampaign.stages(for: era)
        for st in eraStages {
            let card = HUDHitMap.stageNodeRect(stageNumber: st.stageNumber)
            let cleared = engine.profile.clearedStageIDs.contains(st.id)
            let topH: UInt32 = st.isBossStage ? 0x9B2226 : (cleared ? 0x2D6A4F : 0x3A0CA3)
            let botH: UInt32 = st.isBossStage ? 0x540B0E : (cleared ? 0x1B4332 : 0x240046)
            let borderH: UInt32 = st.isBossStage ? 0xFF4D6D : (cleared ? 0x95D5B2 : 0x4CC9F0)
            ArtPalette.fillVerticalGradientRect(ctx, rect: card, radius: 18, topHex: topH, bottomHex: botH, strokeHex: borderH, lineWidth: 2.5)

            let badgeTitle = st.isBossStage ? "☠ 僵王决战" : "第 \(st.stageNumber) 关"
            ArtPalette.drawText(badgeTitle, in: CGRect(x: card.minX + 8, y: card.minY + 12, width: card.width - 16, height: 26), size: 18, weight: .heavy, hex: st.isBossStage ? 0xFFD166 : 0xFFFFFF, align: .center)

            let shortSub = st.title.components(separatedBy: "·").last?.trimmingCharacters(in: .whitespaces) ?? st.title
            ArtPalette.drawText(shortSub, in: CGRect(x: card.minX + 8, y: card.minY + 44, width: card.width - 16, height: 36), size: 12.5, weight: .semibold, hex: 0xE0E1DD, align: .center)

            let statusLabel = cleared ? "★ 已通关 · 点击重战" : "▶ 点击出战"
            ArtPalette.drawText(statusLabel, in: CGRect(x: card.minX + 8, y: card.maxY - 30, width: card.width - 16, height: 20), size: 12.5, weight: .bold, hex: cleared ? 0x9EFF5A : 0xFFD60A, align: .center)
        }

        ArtPalette.drawText("提示：随时可点击任意时代岛屿自由穿越体验，或按 ⌘K 打开独立不暂停游戏的实时作弊与选关控制窗", in: CGRect(x: 62, y: 846, width: 1300, height: 22), size: 13, weight: .medium, hex: 0xADB5BD, align: .center)
    }

    private static func drawEraIsland(ctx: CGContext, era: EraID, rect: CGRect, selected: Bool, unlocked: Bool, clearedCount: Int) {
        ctx.saveGState()
        if selected {
            ctx.setFillColor(ArtPalette.color(0xFFD60A, alpha: 0.24))
            ctx.fillEllipse(in: rect.insetBy(dx: -14, dy: -12))
        }

        let (topH, botH, accentH): (UInt32, UInt32, UInt32) = {
            switch era {
            case .ancientEgypt: return (0xF4A261, 0x9C6644, 0xFFD60A)
            case .pirateSeas: return (0x0096C7, 0x023E8A, 0xFF9F1C)
            case .wildWest: return (0xE76F51, 0x7F4F24, 0xFFE169)
            case .kongfuWorld: return (0x52B788, 0x1B4332, 0x39FF14)
            case .farFuture: return (0x4361EE, 0x1D1E4E, 0x00F5FF)
            case .darkAges: return (0x5A189A, 0x240046, 0xE0AAFF)
            }
        }()

        // Floating rock base + island surface
        ArtPalette.fillVerticalGradientRect(ctx, rect: rect, radius: 28, topHex: topH, bottomHex: botH, strokeHex: selected ? 0xFFD60A : accentH, lineWidth: selected ? 3.8 : 2.2)

        // Era Landmark Miniature Iconography!
        let cx = rect.midX
        let cy = rect.midY - 12
        switch era {
        case .ancientEgypt:
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cx - 44, y: cy + 26))
            ctx.addLine(to: CGPoint(x: cx, y: cy - 30))
            ctx.addLine(to: CGPoint(x: cx + 44, y: cy + 26))
            ctx.closePath()
            ctx.setFillColor(ArtPalette.color(0xFFD166))
            ctx.fillPath()
            ctx.setStrokeColor(ArtPalette.inkOutline)
            ctx.setLineWidth(2)
            ctx.strokePath()
        case .pirateSeas:
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cx - 36, y: cy + 4, width: 72, height: 22), radius: 10, fillHex: 0x6F4518, strokeHex: 0x1E140C, lineWidth: 2)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cx - 22, y: cy - 30, width: 44, height: 30), radius: 6, fillHex: 0xFFF1E6, strokeHex: 0xE63946, lineWidth: 2)
        case .wildWest:
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cx - 38, y: cy - 18, width: 28, height: 42), radius: 6, fillHex: 0xBC4749, strokeHex: 0x1E140C, lineWidth: 2)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cx + 6, y: cy - 26, width: 26, height: 50), radius: 6, fillHex: 0xD4A373, strokeHex: 0x1E140C, lineWidth: 2)
        case .kongfuWorld:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: cx, y: cy - 2), radius: 26, lightHex: 0x9EFF5A, darkHex: 0x1B4332, strokeHex: 0xFFD60A, lineWidth: 2.2)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: cx - 8, y: cy - 2), radius: 6, lightHex: 0xFFFFFF, darkHex: 0xE9ECEF, lineWidth: 0)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: cx + 8, y: cy - 2), radius: 6, lightHex: 0x111111, darkHex: 0x000000, lineWidth: 0)
        case .farFuture:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: cx, y: cy - 2), radius: 24, lightHex: 0x00F5FF, darkHex: 0x3A0CA3, strokeHex: 0xFFFFFF, lineWidth: 2.0)
            ctx.setStrokeColor(ArtPalette.color(0x39FF14))
            ctx.setLineWidth(3)
            ctx.strokeEllipse(in: CGRect(x: cx - 42, y: cy - 12, width: 84, height: 20))
        case .darkAges:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: cx + 22, y: cy - 18), radius: 16, lightHex: 0xFFF3B0, darkHex: 0xFFD166, lineWidth: 0)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cx - 32, y: cy - 22, width: 42, height: 48), radius: 4, fillHex: 0x343A40, strokeHex: 0xE0AAFF, lineWidth: 2)
        }

        ArtPalette.drawText("\(era.chineseTitle) · \(era.yearLabel)", in: CGRect(x: rect.minX + 8, y: rect.maxY - 50, width: rect.width - 16, height: 24), size: 17, weight: .heavy, hex: 0xFFFFFF, align: .center)
        let progText = unlocked ? "进度 \(clearedCount)/6 关" : "可点击预览 / 作弊一键解锁"
        ArtPalette.drawText(progText, in: CGRect(x: rect.minX + 8, y: rect.maxY - 26, width: rect.width - 16, height: 18), size: 12, weight: .bold, hex: unlocked ? 0x9EFF5A : 0xFFD166, align: .center)
        ctx.restoreGState()
    }

    private static func drawPennyTimeRV(ctx: CGContext, center: CGPoint) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -34, y: -18, width: 68, height: 34), radius: 10, fillHex: 0xF8F9FA, strokeHex: 0x00F5FF, lineWidth: 2.2)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -30, y: -2, width: 60, height: 7), radius: 3, fillHex: 0xE63946)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 8, y: -13, width: 20, height: 12), radius: 4, fillHex: 0x90E0EF, strokeHex: 0x1D3557, lineWidth: 1.4)
        ArtPalette.drawText("潘妮号", in: CGRect(x: -32, y: -36, width: 64, height: 16), size: 11, weight: .heavy, hex: 0x00F5FF, align: .center)
        ctx.restoreGState()
    }

    // MARK: - Plant 1–5 Tier Upgrade Lab Modal
    private static func renderAlmanacUpgradeLab(ctx: CGContext, engine: GameEngine) {
        ctx.setFillColor(ArtPalette.color(0x050510, alpha: 0.78))
        ctx.fill(CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))

        let modal = CGRect(x: 56, y: 64, width: 1328, height: 776)
        ArtPalette.fillVerticalGradientRect(ctx, rect: modal, radius: 26, topHex: 0x1E293B, bottomHex: 0x0F172A, strokeHex: 0x38BDF8, lineWidth: 3.0)

        ArtPalette.drawText("🌿 植物升阶图鉴工坊（全 42 种 PvZ 2 植物 · 纯单机碎片/金币自由升满 5 阶）", in: CGRect(x: 86, y: 86, width: 980, height: 34), size: 23, weight: .heavy, hex: 0xFFD60A)

        ArtPalette.fillRoundedRect(ctx, rect: HUDHitMap.almanacCloseRect, radius: 12, fillHex: 0xE63946, strokeHex: 0xFFFFFF, lineWidth: 1.8)
        ArtPalette.drawText("✕ 关闭", in: HUDHitMap.almanacCloseRect.offsetBy(dx: 0, dy: 9), size: 16, weight: .bold, hex: 0xFFFFFF, align: .center)

        for (idx, spec) in PlantCatalog.all.enumerated() {
            let cell = HUDHitMap.almanacPlantCellRect(index: idx)
            let selected = (engine.inspectedPlant == spec.id)
            let tier = engine.profile.effectiveTier(for: spec.id, trainer: engine.trainer)
            let unlocked = engine.profile.isPlantAvailable(spec.id, trainer: engine.trainer)
            ArtPalette.fillVerticalGradientRect(
                ctx, rect: cell, radius: 14,
                topHex: unlocked ? 0x334155 : 0x1E293B,
                bottomHex: unlocked ? 0x1E293B : 0x0F172A,
                strokeHex: selected ? 0xFFD60A : (tier >= 5 ? 0x00F5D4 : 0x64748B),
                lineWidth: selected ? 3.2 : 1.8
            )
            PlantAndZombieSprites.drawStaticPlantIcon(ctx, kind: spec.id, center: CGPoint(x: cell.midX, y: cell.minY + 42), scale: 0.62, tier: tier)
            let (tLabel, tBg, _) = ArtPalette.tierBadgeInfo(tier: tier)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: cell.minX + 6, y: cell.minY + 6, width: 34, height: 18), radius: 6, fillHex: tBg)
            ArtPalette.drawText(tLabel, in: CGRect(x: cell.minX + 6, y: cell.minY + 7, width: 34, height: 16), size: 10.5, weight: .heavy, hex: 0x111111, align: .center, shadowHex: nil)
            ArtPalette.drawText(spec.chineseName, in: CGRect(x: cell.minX + 4, y: cell.maxY - 22, width: cell.width - 8, height: 18), size: 12, weight: .bold, hex: 0xFFFFFF, align: .center)
        }

        // Right Inspector Card
        let insp = PlantCatalog.spec(for: engine.inspectedPlant)
        let curTier = engine.profile.effectiveTier(for: insp.id, trainer: engine.trainer)
        let shards = engine.profile.plantShards[insp.id] ?? 0
        let card = CGRect(x: 988, y: 156, width: 372, height: 634)
        ArtPalette.fillVerticalGradientRect(ctx, rect: card, radius: 20, topHex: 0x26354D, bottomHex: 0x131C2E, strokeHex: 0xFFD60A, lineWidth: 2.2)

        PlantAndZombieSprites.drawPlant(ctx, kind: insp.id, center: CGPoint(x: card.midX, y: 248), scale: 1.35, tier: curTier, plantFoodActive: curTier >= 5)
        ArtPalette.drawText("\(insp.chineseName) (\(insp.englishName))", in: CGRect(x: card.minX + 18, y: 318, width: card.width - 36, height: 28), size: 21, weight: .heavy, hex: 0xFFD60A, align: .center)
        ArtPalette.drawText("当前品阶：\(curTier) 阶   |   阳光：\(insp.sunCost)   |   碎片：\(shards)", in: CGRect(x: card.minX + 18, y: 352, width: card.width - 36, height: 22), size: 14, weight: .bold, hex: 0x90E0EF, align: .center)
        ArtPalette.drawText("生命：\(Int(insp.scaledHP(tier: curTier)))   伤害：\(Int(insp.scaledDamage(tier: curTier)))   4阶落地大招率：\(Int(insp.autoPlantFoodChanceOnPlant(tier: curTier) * 100))%", in: CGRect(x: card.minX + 18, y: 382, width: card.width - 36, height: 22), size: 13, weight: .semibold, hex: 0xE2E8F0, align: .center)

        ArtPalette.drawText("🍃 能量豆必杀技：\n\(insp.plantFoodSummary)", in: CGRect(x: card.minX + 20, y: 422, width: card.width - 40, height: 86), size: 14, weight: .semibold, hex: 0x9EFF5A)
        ArtPalette.drawText("🌟 5 阶终极质变特效：\n\(insp.tier5UltimateTrait)", in: CGRect(x: card.minX + 20, y: 518, width: card.width - 40, height: 86), size: 14, weight: .semibold, hex: 0xFFD166)

        if curTier < 5 {
            let needShards = PlantSpec.shardCostForNextTier(currentTier: curTier)
            let needCoins = PlantSpec.coinCostForNextTier(currentTier: curTier)
            ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.almanacUpgradeBtnRect, radius: 16, topHex: 0x38B000, bottomHex: 0x1B4332, strokeHex: 0x9EFF5A, lineWidth: 2.5)
            ArtPalette.drawText("⬆️ 升至 \(curTier + 1) 阶 (\(needShards)碎片+\(needCoins)币 或 \(curTier * 15)钻)", in: HUDHitMap.almanacUpgradeBtnRect.offsetBy(dx: 0, dy: 20), size: 14.5, weight: .heavy, hex: 0xFFFFFF, align: .center)
        } else {
            ArtPalette.fillRoundedRect(ctx, rect: HUDHitMap.almanacUpgradeBtnRect, radius: 16, fillHex: 0x0077B6, strokeHex: 0x00F5D4, lineWidth: 2.4)
            ArtPalette.drawText("✦ 已达最高 5 阶终极觉醒形态 ✦", in: HUDHitMap.almanacUpgradeBtnRect.offsetBy(dx: 0, dy: 20), size: 16, weight: .heavy, hex: 0xFFD60A, align: .center)
        }
    }

    // MARK: - 2. Era Battlefields & Terrain Mechanics (120Hz Cached Static Backdrop + Live Mechanics!)
    private static func renderBattlefieldBackdropAndGrid(ctx: CGContext, engine: GameEngine) {
        let wPx = ctx.width
        let hPx = ctx.height
        let cacheKey = BackdropCacheKey(stageID: engine.stage.id, pixelWidth: wPx, pixelHeight: hPx)

        let staticImg: CGImage?
        if let hit = backdropCache[cacheKey] {
            staticImg = hit
        } else {
            let bmp = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            if let sub = CGContext(data: nil, width: wPx, height: hPx, bitsPerComponent: 8, bytesPerRow: ((wPx * 4) + 63) & ~63, space: ArtPalette.srgb, bitmapInfo: bmp) {
                let sx = CGFloat(wPx) / CGFloat(PvZ2Constants.logicalWidth)
                let sy = CGFloat(hPx) / CGFloat(PvZ2Constants.logicalHeight)
                sub.translateBy(x: 0, y: CGFloat(hPx))
                sub.scaleBy(x: sx, y: -sy)
                drawStaticStageLayer(ctx: sub, engine: engine)
                let made = sub.makeImage()
                if let made {
                    if backdropCache.count > 12 { backdropCache.removeAll() }
                    backdropCache[cacheKey] = made
                }
                staticImg = made
            } else {
                staticImg = nil
            }
        }

        if let staticImg {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: CGFloat(PvZ2Constants.logicalHeight))
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(staticImg, in: CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))
            ctx.restoreGState()
        } else {
            drawStaticStageLayer(ctx: ctx, engine: engine)
        }

        // Animated Pirate Seas wave crests over water tiles
        if engine.stage.era == .pirateSeas {
            ctx.saveGState()
            ctx.setStrokeColor(ArtPalette.color(0x90E0EF, alpha: 0.45))
            ctx.setLineWidth(2.2)
            for r in 0..<PvZ2Constants.gridRows {
                for c in 5..<PvZ2Constants.gridCols where engine.isPirateWaterTile(col: c, row: r) {
                    let rect = CGRect(
                        x: PvZ2Constants.gridOriginX + Double(c) * PvZ2Constants.cellWidth,
                        y: PvZ2Constants.gridOriginY + Double(r) * PvZ2Constants.cellHeight,
                        width: PvZ2Constants.cellWidth,
                        height: PvZ2Constants.cellHeight
                    )
                    let waveOff = CGFloat(sin(engine.elapsedBattleTime * 3.0 + Double(c + r))) * 6.0
                    ctx.move(to: CGPoint(x: rect.minX + 14, y: rect.midY + waveOff))
                    ctx.addQuadCurve(to: CGPoint(x: rect.maxX - 14, y: rect.midY + waveOff), control: CGPoint(x: rect.midX, y: rect.midY - 10 + waveOff))
                }
            }
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Kongfu World Glowing Yin-Yang Bagua Taiji Tiles!
        for taiji in engine.taijiTiles {
            let center = CGPoint(x: taiji.coord.center.x, y: taiji.coord.center.y)
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: CGFloat(taiji.pulsePhase * 0.6))
            ArtPalette.fillGlossyCircle(ctx, center: .zero, radius: 44, lightHex: 0x9EFF5A, darkHex: 0x1B4332, strokeHex: 0x39FF14, lineWidth: 3.0)
            ctx.setFillColor(ArtPalette.color(0xFFFFFF, alpha: 0.88))
            ctx.fillEllipse(in: CGRect(x: -20, y: -32, width: 40, height: 32))
            ctx.setFillColor(ArtPalette.color(0x111827, alpha: 0.88))
            ctx.fillEllipse(in: CGRect(x: -20, y: 0, width: 40, height: 32))
            ctx.restoreGState()

            if taiji.qiProgress > 0.01 {
                ctx.saveGState()
                ctx.setStrokeColor(ArtPalette.color(0x39FF14))
                ctx.setLineWidth(5.0)
                ctx.addArc(center: center, radius: 48, startAngle: -.pi * 0.5, endAngle: -.pi * 0.5 + CGFloat(taiji.qiProgress) * .pi * 2.0, clockwise: false)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }

        // Far Future Color-Linked Power Tiles!
        for (coord, group) in engine.powerTiles {
            let rect = CGRect(
                x: PvZ2Constants.gridOriginX + Double(coord.col) * PvZ2Constants.cellWidth + 7,
                y: PvZ2Constants.gridOriginY + Double(coord.row) * PvZ2Constants.cellHeight + 7,
                width: PvZ2Constants.cellWidth - 14,
                height: PvZ2Constants.cellHeight - 14
            )
            let hex: UInt32 = {
                switch group {
                case .alphaGreen: return 0x39FF14
                case .betaRed:    return 0xFF2A55
                case .gammaCyan:  return 0x00F5FF
                case .deltaGold:  return 0xFFD60A
                }
            }()
            ArtPalette.fillRoundedRect(ctx, rect: rect, radius: 14, fillHex: hex, fillAlpha: 0.24, strokeHex: hex, lineWidth: 3.6)
            ArtPalette.drawText(group.symbolLabel, in: CGRect(x: rect.minX + 6, y: rect.minY + 4, width: 28, height: 22), size: 16, weight: .heavy, hex: hex)
        }

        // Wild West / Kongfu Rail Tracks & Draggable Minecarts!
        for cart in engine.minecarts {
            let x = PvZ2Constants.gridOriginX + (Double(cart.col) + 0.5) * PvZ2Constants.cellWidth
            let topY = PvZ2Constants.gridOriginY + Double(cart.rowStart) * PvZ2Constants.cellHeight + 14
            let botY = PvZ2Constants.gridOriginY + Double(cart.rowEnd + 1) * PvZ2Constants.cellHeight - 14

            ctx.saveGState()
            // Sleepers
            ctx.setStrokeColor(ArtPalette.color(0x582F0E))
            ctx.setLineWidth(5)
            for sy in stride(from: topY, through: botY, by: 20) {
                ctx.move(to: CGPoint(x: x - 30, y: sy))
                ctx.addLine(to: CGPoint(x: x + 30, y: sy))
            }
            ctx.strokePath()
            // Twin iron rails
            ctx.setStrokeColor(ArtPalette.color(0xCED4DA))
            ctx.setLineWidth(4)
            for dx in [-22.0, 22.0] {
                ctx.move(to: CGPoint(x: x + dx, y: topY))
                ctx.addLine(to: CGPoint(x: x + dx, y: botY))
            }
            ctx.strokePath()
            ctx.restoreGState()

            // Minecart Carriage
            let mc = cart.worldCenter
            let cartRect = CGRect(x: mc.x - 42, y: mc.y - 40, width: 84, height: 80)
            let isDragged = (engine.draggedMinecartID == cart.id)
            ArtPalette.fillVerticalGradientRect(
                ctx, rect: cartRect, radius: 14,
                topHex: 0x6C757D, bottomHex: 0x343A40,
                strokeHex: isDragged ? 0x39FF14 : 0xFFD166,
                lineWidth: isDragged ? 3.8 : 2.5
            )
            ArtPalette.drawText("↕滑轨", in: CGRect(x: cartRect.minX, y: cartRect.maxY - 20, width: cartRect.width, height: 16), size: 11, weight: .bold, hex: 0xFFD166, align: .center)
        }
    }

    // MARK: - 3. Battle Entities, FX, and HUD
    private static func renderBattleEntities(ctx: CGContext, engine: GameEngine) {
        // Hazards on floor (Lava Pool & Boss Missile Red Crosshairs)
        for hz in engine.hazards {
            switch hz.kind {
            case .lavaPool, .dragonFireRow:
                ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: hz.pos.x, y: hz.pos.y + 8), radius: 44, lightHex: 0xFFD60A, darkHex: 0xD00000, strokeHex: 0xFF6B00, lineWidth: 2.5)
            case .missileCrosshair:
                let c = CGPoint(x: hz.pos.x, y: hz.pos.y)
                ctx.saveGState()
                ctx.setStrokeColor(ArtPalette.color(0xFF1E42))
                ctx.setLineWidth(3.6)
                ctx.strokeEllipse(in: CGRect(x: c.x - 38, y: c.y - 38, width: 76, height: 76))
                ctx.move(to: CGPoint(x: c.x - 46, y: c.y)); ctx.addLine(to: CGPoint(x: c.x + 46, y: c.y))
                ctx.move(to: CGPoint(x: c.x, y: c.y - 46)); ctx.addLine(to: CGPoint(x: c.x, y: c.y + 46))
                ctx.strokePath()
                ctx.restoreGState()
            case .lightningStormCloud:
                break
            }
        }

        // Graves (Normal, Sun-Rune, Plant-Food-Rune!)
        for g in engine.graves {
            let c = g.coord.center
            let rect = CGRect(x: c.x - 34, y: c.y - 44, width: 68, height: 86)
            ArtPalette.fillVerticalGradientRect(ctx, rect: rect, radius: 22, topHex: 0x6C757D, bottomHex: 0x343A40, strokeHex: 0x1E140C, lineWidth: 2.5)
            if g.kind == .sunRune {
                ArtPalette.drawSunIcon(ctx, center: CGPoint(x: c.x, y: c.y - 6), radius: 14, isGold: true)
            } else if g.kind == .plantFoodRune {
                ArtPalette.drawGlowingPlantFoodLeaf(ctx, center: CGPoint(x: c.x, y: c.y - 6), radius: 14)
            }
        }

        // Kongfu Weapon Stands!
        for w in engine.weaponStands {
            let c = w.coord.center
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: c.x - 32, y: c.y - 36, width: 64, height: 72), radius: 10, topHex: 0x9B2226, bottomHex: 0x3D2314, strokeHex: 0xFFD166, lineWidth: 2.2)
            ArtPalette.drawText(String(w.kind.chineseName.prefix(4)), in: CGRect(x: c.x - 30, y: c.y - 10, width: 60, height: 20), size: 11.5, weight: .heavy, hex: 0xFFD60A, align: .center)
        }

        // Lawn Mowers
        for m in engine.mowers where !m.consumed {
            let y = PvZ2Constants.gridOriginY + (Double(m.row) + 0.5) * PvZ2Constants.cellHeight
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: m.x - 28, y: y - 22, width: 56, height: 44), radius: 12, topHex: 0xFFD60A, bottomHex: 0xE63946, strokeHex: 0x1E140C, lineWidth: 2.2)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: m.x - 14, y: y + 20), radius: 9, lightHex: 0x495057, darkHex: 0x111111)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: m.x + 14, y: y + 20), radius: 9, lightHex: 0x495057, darkHex: 0x111111)
        }

        // Plants + Infi-nut 5-Row Holographic Barrier!
        for p in engine.plants {
            if p.holoProjectorColumnShieldHP > 0 {
                let wallRect = CGRect(
                    x: p.pos.x + 26,
                    y: PvZ2Constants.gridOriginY + 4,
                    width: 18,
                    height: Double(PvZ2Constants.gridRows) * PvZ2Constants.cellHeight - 8
                )
                ArtPalette.fillVerticalGradientRect(ctx, rect: wallRect, radius: 9, topHex: 0x00F5FF, bottomHex: 0x0077B6, strokeHex: 0xFFFFFF, lineWidth: 2.2)
            }
            PlantAndZombieSprites.drawPlant(
                ctx,
                kind: p.kind,
                center: CGPoint(x: p.pos.x, y: p.pos.y),
                scale: 1.0,
                tier: p.tier,
                isSheep: p.isSheep,
                armorHP: p.armorHP,
                plantFoodActive: p.plantFoodTimer > 0 || p.plantFoodBurstShotsLeft > 0,
                isHologramDown: p.isHologramDown,
                bluePlasmaTorch: p.bluePlasmaTorch,
                isReadyManual: p.armingTimer <= 0.01,
                phase: engine.elapsedBattleTime
            )
        }

        // Zombies & Era Bosses (sorted by row)
        for z in engine.zombies.sorted(by: { $0.row < $1.row }) {
            PlantAndZombieSprites.drawZombie(ctx, zombie: z, phase: engine.elapsedBattleTime)
        }

        // Projectiles
        for proj in engine.projectiles {
            let arcLift = proj.arcHeight > 0 ? sin(proj.arcProgress * .pi) * proj.arcHeight : 0
            let pt = CGPoint(x: proj.pos.x, y: proj.pos.y - arcLift)
            let (rad, lHex, dHex): (CGFloat, UInt32, UInt32) = {
                switch proj.style {
                case .pea: return (9, 0xB5E48C, 0x38B000)
                case .snowPea: return (9, 0xCAF0F8, 0x0096C7)
                case .firePea: return (11, 0xFFD60A, 0xFF4500)
                case .plasmaPea: return (12, 0x90E0EF, 0x3A0CA3)
                case .boomerang: return (12, 0xFFD166, 0x00B4D8)
                case .cabbage: return (14, 0x95D5B2, 0x2D6A4F)
                case .kernel: return (8, 0xFFE169, 0xCA6702)
                case .butter: return (13, 0xFFF3B0, 0xFFB703)
                case .melon: return (18, 0x52B788, 0x1B4332)
                case .winterMelon: return (18, 0x90E0EF, 0x023E8A)
                case .coconutBall: return (22, 0x495057, 0x111111)
                case .citronPlasma: return (16, 0x90E0EF, 0xFB5607)
                case .megaCitronOrb: return (32, 0xFFFFFF, 0x00F5FF)
                case .spore: return (8, 0xE0AAFF, 0x7209B7)
                case .rainbowPrism: return (14, 0xFF70A6, 0x00F5FF)
                }
            }()
            ArtPalette.fillGlossyCircle(ctx, center: pt, radius: rad, lightHex: lHex, darkHex: dHex, strokeHex: proj.isReflectedToPlants ? 0xFF0055 : 0x1E140C, lineWidth: 1.8)
        }

        // Lightning Storm Clouds
        for hz in engine.hazards where hz.kind == .lightningStormCloud {
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: hz.pos.x, y: hz.pos.y - 38), radius: 28, lightHex: 0x90E0EF, darkHex: 0x1D3557, strokeHex: 0x00F5FF, lineWidth: 2.0)
        }

        // Visual FX Events (Lasers, 3x3 Dragon Fire, Power Tile Links, Tactical Cuke!)
        for fx in engine.fxEvents {
            let alpha = CGFloat(max(0.08, 1.0 - fx.age / max(0.05, fx.duration)))
            ctx.saveGState()
            switch fx.kind {
            case .laserBeamRow, .hyperLaserRow:
                let thickness: CGFloat = fx.kind == .hyperLaserRow ? 26 : 9
                ctx.setStrokeColor(ArtPalette.color(fx.colorHex, alpha: alpha))
                ctx.setLineWidth(thickness)
                ctx.move(to: CGPoint(x: fx.pos.x, y: fx.pos.y))
                ctx.addLine(to: CGPoint(x: fx.endPos.x, y: fx.endPos.y))
                ctx.strokePath()
                ctx.setStrokeColor(ArtPalette.color(0xFFFFFF, alpha: alpha))
                ctx.setLineWidth(thickness * 0.38)
                ctx.move(to: CGPoint(x: fx.pos.x, y: fx.pos.y))
                ctx.addLine(to: CGPoint(x: fx.endPos.x, y: fx.endPos.y))
                ctx.strokePath()
            case .flame3x3:
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: fx.pos.x - 140, y: fx.pos.y - 155, width: 280, height: 310), radius: 36, fillHex: fx.colorHex, fillAlpha: alpha * 0.58, strokeHex: 0xFFD60A, lineWidth: 3)
            case .fireGourdRow, .swordWaveRow, .qigongWave:
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: min(fx.pos.x, fx.endPos.x), y: fx.pos.y - 26, width: abs(fx.endPos.x - fx.pos.x), height: 52), radius: 20, fillHex: fx.colorHex, fillAlpha: alpha * 0.65, strokeHex: 0xFFFFFF, lineWidth: 2)
            case .powerTileLink, .lightningChain:
                ctx.setStrokeColor(ArtPalette.color(fx.colorHex, alpha: alpha))
                ctx.setLineWidth(6.0)
                ctx.move(to: CGPoint(x: fx.pos.x, y: fx.pos.y))
                ctx.addQuadCurve(to: CGPoint(x: fx.endPos.x, y: fx.endPos.y), control: CGPoint(x: (fx.pos.x + fx.endPos.x) * 0.5, y: min(fx.pos.y, fx.endPos.y) - 34))
                ctx.strokePath()
            case .tacticalCukeMushroom:
                ctx.setFillColor(ArtPalette.color(0x39FF14, alpha: alpha * 0.35))
                ctx.fill(CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))
                ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: fx.pos.x, y: fx.pos.y - 60), radius: 165, lightHex: 0xB9FBC0, darkHex: 0x2DC653, strokeHex: 0xFFFFFF, lineWidth: 4)
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: fx.pos.x - 45, y: fx.pos.y + 30, width: 90, height: 145), radius: 28, fillHex: 0x52B788, strokeHex: 0xFFFFFF, lineWidth: 3)
            case .frostNovaScreen:
                ctx.setFillColor(ArtPalette.color(0x90E0EF, alpha: alpha * 0.36))
                ctx.fill(CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))
            case .explosionCircle, .healAura, .waterSplash:
                ctx.setFillColor(ArtPalette.color(fx.colorHex, alpha: alpha * 0.55))
                ctx.fillEllipse(in: CGRect(x: fx.pos.x - 75, y: fx.pos.y - 75, width: 150, height: 150))
            case .floatingBanner:
                break
            }
            if !fx.label.isEmpty {
                let p = CGFloat(fx.age / max(0.05, fx.duration))
                let y = fx.pos.y - p * 22.0
                ArtPalette.drawText(fx.label, in: CGRect(x: fx.pos.x - 140, y: y - 14, width: 280, height: 28), size: 17, weight: .heavy, hex: fx.colorHex, alpha: alpha, align: .center)
            }
            ctx.restoreGState()
        }

        // Collectibles (Sun, Gold Sun, Plant Food, Coins, Gems + Ra Red Pull Beam!)
        for d in engine.drops where !d.collected {
            let pt = CGPoint(x: d.pos.x, y: d.pos.y)
            if let raID = d.beingPulledByRaID, let ra = engine.zombies.first(where: { $0.id == raID }) {
                ctx.setStrokeColor(ArtPalette.color(0xFF2A00, alpha: 0.78))
                ctx.setLineWidth(3.2)
                ctx.move(to: pt)
                ctx.addLine(to: CGPoint(x: ra.pos.x - 28, y: ra.pos.y - 20))
                ctx.strokePath()
            }
            switch d.kind {
            case .sun:
                ArtPalette.drawSunIcon(ctx, center: pt, radius: 22, isGold: false)
            case .goldSun:
                ArtPalette.drawSunIcon(ctx, center: pt, radius: 27, isGold: true)
            case .plantFood:
                ArtPalette.drawGlowingPlantFoodLeaf(ctx, center: pt, radius: 20)
            case .silverCoin:
                ArtPalette.fillGlossyCircle(ctx, center: pt, radius: 14, lightHex: 0xF8F9FA, darkHex: 0xADB5BD)
            case .goldCoin:
                ArtPalette.fillGlossyCircle(ctx, center: pt, radius: 16, lightHex: 0xFFF3B0, darkHex: 0xF48C06)
            case .gem:
                ArtPalette.fillGlossyCircle(ctx, center: pt, radius: 17, lightHex: 0x90E0EF, darkHex: 0x0077B6, strokeHex: 0xFFFFFF)
            }
        }
    }

    private static func renderBattleHUD(ctx: CGContext, engine: GameEngine) {
        // 1. Top-Left Sun Counter Pill
        let sunPill = CGRect(x: 16, y: 14, width: 158, height: 74)
        ArtPalette.fillVerticalGradientRect(ctx, rect: sunPill, radius: 20, topHex: 0x5C3A21, bottomHex: 0x2E1C0E, strokeHex: 0xFFD60A, lineWidth: 2.8)
        ArtPalette.drawSunIcon(ctx, center: CGPoint(x: 48, y: 51), radius: 21, isGold: true)
        ArtPalette.drawText("\(engine.sun)", in: CGRect(x: 74, y: 34, width: 94, height: 34), size: 25, weight: .heavy, hex: 0xFFF3B0, align: .center)

        // 2. Left Vertical Seed Packet Column (Up to 8 PvZ 2 Beveled Seed Packets!)
        for (idx, slot) in engine.seedSlots.enumerated() {
            let rect = HUDHitMap.seedSlotRect(index: idx)
            let spec = PlantCatalog.spec(for: slot.plant)
            let tier = engine.profile.effectiveTier(for: slot.plant, trainer: engine.trainer)
            let canAfford = engine.trainer.infiniteSun || engine.sun >= spec.sunCost
            let ready = (engine.trainer.noSeedCooldown || slot.isReady) && canAfford
            let isSelected = (engine.selectedSeedIndex == idx)

            ArtPalette.fillVerticalGradientRect(
                ctx, rect: rect, radius: 13,
                topHex: ready ? 0xD8E2DC : 0x6C757D,
                bottomHex: ready ? 0x95B8D1 : 0x343A40,
                strokeHex: isSelected ? 0x39FF14 : (ready ? 0x5C3A21 : 0x212529),
                lineWidth: isSelected ? 3.8 : 2.2
            )

            PlantAndZombieSprites.drawStaticPlantIcon(ctx, kind: slot.plant, center: CGPoint(x: rect.minX + 46, y: rect.midY + 4), scale: 0.62, tier: tier)

            let (tText, tBg, _) = ArtPalette.tierBadgeInfo(tier: tier)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: rect.minX + 6, y: rect.minY + 6, width: 32, height: 17), radius: 5, fillHex: tBg)
            ArtPalette.drawText(tText, in: CGRect(x: rect.minX + 6, y: rect.minY + 7, width: 32, height: 15), size: 10, weight: .heavy, hex: 0x111111, align: .center, shadowHex: nil)

            ArtPalette.drawText(spec.chineseName, in: CGRect(x: rect.minX + 74, y: rect.minY + 12, width: 66, height: 34), size: 12.5, weight: .heavy, hex: 0x1B1B1E, align: .right, shadowHex: nil)

            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: rect.maxX - 58, y: rect.maxY - 28, width: 52, height: 22), radius: 7, fillHex: 0x2E1C0E)
            ArtPalette.drawText("\(spec.sunCost)", in: CGRect(x: rect.maxX - 58, y: rect.maxY - 26, width: 52, height: 18), size: 13.5, weight: .heavy, hex: canAfford ? 0xFFD60A : 0xFF4D6D, align: .center)

            // Cooldown Recharge Curtain
            if !engine.trainer.noSeedCooldown && slot.cooldownRemaining > 0.01 {
                let frac = CGFloat(min(1.0, slot.cooldownRemaining / max(0.1, slot.cooldownTotal)))
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * frac), radius: 12, fillHex: 0x000000, fillAlpha: 0.58)
            }
        }

        // 3. Top Wave / Boss HP Bar + Coins/Gems + Speed + Trainer + Pause
        let topBar = CGRect(x: 196, y: 14, width: 560, height: 46)
        ArtPalette.fillVerticalGradientRect(ctx, rect: topBar, radius: 15, topHex: 0x2B2D42, bottomHex: 0x141622, strokeHex: 0x8D99AE, lineWidth: 2.0)
        ArtPalette.drawText(engine.stage.displayCode, in: CGRect(x: 210, y: 25, width: 170, height: 24), size: 16, weight: .heavy, hex: 0xFFD60A)

        if let boss = engine.zombies.first(where: { $0.kind.isBoss }) {
            let ratio = max(0, min(1, boss.hp / max(1, boss.maxHP)))
            let hpBg = CGRect(x: 384, y: 24, width: 354, height: 24)
            ArtPalette.fillRoundedRect(ctx, rect: hpBg, radius: 10, fillHex: 0x111111, strokeHex: 0xFF4D6D, lineWidth: 1.8)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: hpBg.minX + 2, y: hpBg.minY + 2, width: CGFloat(350.0 * ratio), height: 20), radius: 8, fillHex: 0xE63946)
            ArtPalette.drawText("僵王机甲 HP \(Int(max(0, boss.hp))) / \(Int(boss.maxHP))", in: hpBg.offsetBy(dx: 0, dy: 3), size: 12.5, weight: .heavy, hex: 0xFFFFFF, align: .center)
        } else {
            let totalWaves = max(1, engine.stage.waves.count)
            let progress = max(0, min(1, Double(max(0, engine.currentWaveIndex + 1)) / Double(totalWaves)))
            let progBg = CGRect(x: 390, y: 26, width: 346, height: 20)
            ArtPalette.fillRoundedRect(ctx, rect: progBg, radius: 9, fillHex: 0x111111, strokeHex: 0x52B788, lineWidth: 1.6)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: progBg.minX + 2, y: progBg.minY + 2, width: CGFloat(342.0 * progress), height: 16), radius: 7, fillHex: 0x38B000)
            ArtPalette.drawText("尸潮波次 \(max(0, engine.currentWaveIndex + 1))/\(totalWaves)", in: progBg.offsetBy(dx: 0, dy: 1), size: 11.5, weight: .bold, hex: 0xFFFFFF, align: .center)
        }

        drawCurrencyPill(ctx, rect: CGRect(x: 768, y: 16, width: 175, height: 42), iconHex: 0xFFD60A, prefix: "币", value: engine.trainer.infiniteCoins ? "∞" : "\(engine.profile.coins)")
        drawCurrencyPill(ctx, rect: CGRect(x: 950, y: 16, width: 168, height: 42), iconHex: 0x00F5FF, prefix: "钻", value: engine.trainer.infiniteGems ? "∞" : "\(engine.profile.gems)")

        // Speed 1x/2x/3x, Trainer, Pause
        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.battleSpeedButtonRect, radius: 12, topHex: engine.trainer.speedMultiplier > 1 ? 0xFB8500 : 0x3A506B, bottomHex: 0x1C2541, strokeHex: 0xFFD60A, lineWidth: 2.0)
        ArtPalette.drawText("⏩ \(engine.trainer.speedMultiplier)x", in: HUDHitMap.battleSpeedButtonRect.offsetBy(dx: 0, dy: 10), size: 16, weight: .heavy, hex: 0xFFFFFF, align: .center)

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.battleTrainerButtonRect, radius: 12, topHex: 0x7209B7, bottomHex: 0x3A0CA3, strokeHex: 0xF72585, lineWidth: 2.0)
        ArtPalette.drawText("⚡ 作弊/选关", in: HUDHitMap.battleTrainerButtonRect.offsetBy(dx: 0, dy: 11), size: 14, weight: .heavy, hex: 0xFFFFFF, align: .center)

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.battlePauseButtonRect, radius: 12, topHex: 0x495057, bottomHex: 0x212529, strokeHex: 0xADB5BD, lineWidth: 2.0)
        ArtPalette.drawText(engine.isPaused ? "▶" : "⏸", in: HUDHitMap.battlePauseButtonRect.offsetBy(dx: 0, dy: 9), size: 18, weight: .heavy, hex: 0xFFFFFF, align: .center)

        // 4. Bottom Plant Food Glowing Leaf Capsule Bar + Buy PF + Shovel!
        let pfRect = HUDHitMap.plantFoodBarRect
        ArtPalette.fillVerticalGradientRect(
            ctx, rect: pfRect, radius: 22,
            topHex: engine.plantFoodArmed ? 0x2DC653 : 0x1B4332,
            bottomHex: 0x081C15,
            strokeHex: engine.plantFoodArmed ? 0xFFFFFF : 0x39FF14,
            lineWidth: engine.plantFoodArmed ? 3.8 : 2.6
        )
        for i in 0..<PvZ2Constants.maxPlantFoodSlots {
            let cx = pfRect.minX + 38.0 + Double(i) * 52.0
            let cy = pfRect.midY
            if i < engine.plantFoodCount {
                ArtPalette.drawGlowingPlantFoodLeaf(ctx, center: CGPoint(x: cx, y: cy), radius: 17)
            } else {
                ctx.setFillColor(ArtPalette.color(0x000000, alpha: 0.45))
                ctx.fillEllipse(in: CGRect(x: cx - 15, y: cy - 15, width: 30, height: 30))
            }
        }
        ArtPalette.drawText(engine.plantFoodArmed ? "请点击任意植物释放必杀技!" : "能量豆 (点击或拖拽喂植物)", in: CGRect(x: pfRect.minX, y: pfRect.maxY + 2, width: pfRect.width, height: 18), size: 11.5, weight: .bold, hex: 0x9EFF5A, align: .center)

        // Buy Plant Food with single-player coins
        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.buyPlantFoodRect, radius: 14, topHex: 0x2D6A4F, bottomHex: 0x1B4332, strokeHex: 0xFFD60A, lineWidth: 2.0)
        ArtPalette.drawText("+能量豆\n1000币", in: HUDHitMap.buyPlantFoodRect.offsetBy(dx: 0, dy: 10), size: 12.5, weight: .heavy, hex: 0xFFF3B0, align: .center)

        // Shovel Button
        let shRect = HUDHitMap.shovelButtonRect
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: shRect.midX, y: shRect.midY), radius: 34, lightHex: engine.shovelArmed ? 0xFFD60A : 0xADB5BD, darkHex: 0x495057, strokeHex: engine.shovelArmed ? 0xFF2A55 : 0x1E140C, lineWidth: 2.8)
        ArtPalette.drawText("铲子", in: CGRect(x: shRect.minX, y: shRect.midY - 10, width: shRect.width, height: 20), size: 15, weight: .heavy, hex: 0x111111, align: .center, shadowHex: nil)

        // 5. Bottom-Right Tactical Power-Ups Bar (强力击退 / 闪电手指 / 冰霜冻结 / 战术黄瓜)!
        for (idx, power) in PowerUpKind.allCases.enumerated() {
            let pRect = HUDHitMap.powerUpButtonRect(index: idx)
            let isActive = (engine.activePowerUp == power)
            let (topH, botH, rimH): (UInt32, UInt32, UInt32) = {
                switch power {
                case .powerToss:    return (0x00B4D8, 0x0077B6, 0x90E0EF)
                case .powerZap:     return (0x4361EE, 0x3A0CA3, 0x00F5FF)
                case .powerSnow:    return (0x4CC9F0, 0x023E8A, 0xFFFFFF)
                case .tacticalCuke: return (0x52B788, 0x1B4332, 0x39FF14)
                }
            }()
            ArtPalette.fillVerticalGradientRect(ctx, rect: pRect, radius: 18, topHex: topH, bottomHex: botH, strokeHex: isActive ? 0xFFD60A : rimH, lineWidth: isActive ? 4.0 : 2.4)
            ArtPalette.drawText("[\(power.hotkeyLabel)] \(power.chineseName)", in: CGRect(x: pRect.minX + 4, y: pRect.minY + 14, width: pRect.width - 8, height: 22), size: 13, weight: .heavy, hex: 0xFFFFFF, align: .center)
            let priceText = engine.trainer.noSeedCooldown ? "免费!" : "\(power.coinCost)币"
            ArtPalette.drawText(priceText, in: CGRect(x: pRect.minX + 4, y: pRect.maxY - 28, width: pRect.width - 8, height: 20), size: 12.5, weight: .bold, hex: 0xFFD60A, align: .center)
        }

        // Dramatic Wave / Boss Banner
        if let banner = engine.bannerText {
            let bRect = CGRect(x: 410, y: 74, width: 700, height: 42)
            ArtPalette.fillRoundedRect(ctx, rect: bRect, radius: 14, fillHex: 0x111111, fillAlpha: 0.78, strokeHex: 0xFFD60A, lineWidth: 2.0)
            ArtPalette.drawText(banner, in: bRect.offsetBy(dx: 0, dy: 9), size: 19, weight: .heavy, hex: 0xFFD60A, align: .center)
        }

        // Subtle Active Cheat Pills (bottom-left corner under seed bank)
        if engine.trainer.hasAnyActiveCheat {
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 16, y: 862, width: 226, height: 26), radius: 8, fillHex: 0x3A0CA3, fillAlpha: 0.88, strokeHex: 0x00F5D4, lineWidth: 1.5)
            ArtPalette.drawText("⚡ 实时作弊激活中 (零重启)", in: CGRect(x: 20, y: 866, width: 218, height: 18), size: 11.5, weight: .bold, hex: 0x9EFF5A, align: .center)
        }
    }

    // MARK: - 4. Seed Selection & Penny/Dave Dialogue Screen
    private static func renderSeedSelectionOverlay(ctx: CGContext, engine: GameEngine) {
        ctx.setFillColor(ArtPalette.color(0x090C18, alpha: 0.72))
        ctx.fill(CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))

        // Chosen Loadout on Left
        ArtPalette.drawText("出战卡槽 (\(engine.pendingLoadout.count)/8)", in: CGRect(x: 16, y: 66, width: 156, height: 28), size: 15, weight: .heavy, hex: 0xFFD60A, align: .center)
        for (idx, plant) in engine.pendingLoadout.enumerated() {
            let rect = HUDHitMap.seedSlotRect(index: idx)
            let spec = PlantCatalog.spec(for: plant)
            let tier = engine.profile.effectiveTier(for: plant, trainer: engine.trainer)
            ArtPalette.fillVerticalGradientRect(ctx, rect: rect, radius: 12, topHex: 0xD8E2DC, bottomHex: 0x95B8D1, strokeHex: 0x39FF14, lineWidth: 2.4)
            PlantAndZombieSprites.drawStaticPlantIcon(ctx, kind: plant, center: CGPoint(x: rect.minX + 44, y: rect.midY + 4), scale: 0.58, tier: tier)
            ArtPalette.drawText("\(spec.chineseName)\n\(spec.sunCost)阳", in: CGRect(x: rect.minX + 76, y: rect.minY + 18, width: 62, height: 48), size: 12, weight: .bold, hex: 0x111111, align: .right, shadowHex: nil)
        }

        // Top Crazy Dave & Penny Dialogue Card!
        let dlgRect = CGRect(x: 192, y: 24, width: 1212, height: 186)
        ArtPalette.fillVerticalGradientRect(ctx, rect: dlgRect, radius: 22, topHex: 0x24174E, bottomHex: 0x130C2E, strokeHex: 0x00F5FF, lineWidth: 2.5)

        // Crazy Dave saucepan portrait on left + Penny RV on right!
        drawCrazyDavePortrait(ctx: ctx, center: CGPoint(x: 256, y: 116))
        ArtPalette.drawText("\(engine.stage.era.chineseTitle) · \(engine.stage.title)", in: CGRect(x: 326, y: 38, width: 820, height: 28), size: 21, weight: .heavy, hex: 0xFFD60A)
        ArtPalette.drawText(engine.stage.subtitle, in: CGRect(x: 326, y: 68, width: 860, height: 22), size: 14, weight: .semibold, hex: 0x90E0EF)

        for (dIdx, line) in engine.stage.dialogues.prefix(2).enumerated() {
            let speakerHex: UInt32 = line.speaker == .crazyDave ? 0xFFD166 : (line.speaker == .penny ? 0x00F5FF : 0xFF4D6D)
            ArtPalette.drawText("【\(line.speaker.rawValue)】：\(line.text)", in: CGRect(x: 326, y: 96.0 + Double(dIdx) * 52.0, width: 1056, height: 48), size: 13.5, weight: .bold, hex: speakerHex)
        }

        // Plant Picker Grid (All 42 Plants — clean separation above bottom buttons)
        let pickerPanel = CGRect(x: 184, y: 220, width: 896, height: 552)
        ArtPalette.fillVerticalGradientRect(ctx, rect: pickerPanel, radius: 20, topHex: 0x2B2D42, bottomHex: 0x161A2B, strokeHex: 0x8D99AE, lineWidth: 2.0)

        for (idx, spec) in PlantCatalog.all.enumerated() {
            let rect = HUDHitMap.seedPickerCardRect(index: idx)
            let unlocked = engine.profile.isPlantAvailable(spec.id, trainer: engine.trainer)
            let chosen = engine.pendingLoadout.contains(spec.id)
            let tier = engine.profile.effectiveTier(for: spec.id, trainer: engine.trainer)

            ArtPalette.fillVerticalGradientRect(
                ctx, rect: rect, radius: 11,
                topHex: unlocked ? (chosen ? 0x2D6A4F : 0xCED4DA) : 0x343A40,
                bottomHex: unlocked ? (chosen ? 0x1B4332 : 0x8D99AE) : 0x212529,
                strokeHex: chosen ? 0x39FF14 : 0x1E140C,
                lineWidth: chosen ? 2.8 : 1.6
            )
            PlantAndZombieSprites.drawStaticPlantIcon(ctx, kind: spec.id, center: CGPoint(x: rect.midX, y: rect.minY + 36), scale: 0.52, tier: tier)
            ArtPalette.drawText("\(spec.chineseName) \(spec.sunCost)", in: CGRect(x: rect.minX + 3, y: rect.maxY - 20, width: rect.width - 6, height: 16), size: 11, weight: .bold, hex: unlocked ? (chosen ? 0x9EFF5A : 0x111111) : 0x6C757D, align: .center, shadowHex: nil)
        }

        // Right Zombie Intelligence Panel
        let zPanel = CGRect(x: 1094, y: 224, width: 310, height: 516)
        ArtPalette.fillVerticalGradientRect(ctx, rect: zPanel, radius: 20, topHex: 0x2A1E3F, bottomHex: 0x140E24, strokeHex: 0xFF4D6D, lineWidth: 2.0)
        ArtPalette.drawText("本关敌情侦测", in: CGRect(x: 1110, y: 240, width: 278, height: 28), size: 19, weight: .heavy, hex: 0xFF4D6D, align: .center)

        var uniqueZombies: [ZombieID] = []
        if let b = engine.stage.bossID { uniqueZombies.append(b) }
        for w in engine.stage.waves {
            for e in w.entries where !uniqueZombies.contains(e.zombie) {
                uniqueZombies.append(e.zombie)
            }
        }
        for (k, zid) in uniqueZombies.prefix(6).enumerated() {
            let zSpec = ZombieCatalog.spec(for: zid)
            let rowY = 282.0 + Double(k) * 74.0
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1110, y: rowY, width: 278, height: 64), radius: 12, fillHex: 0x1F1833, strokeHex: 0x4A4E69, lineWidth: 1.4)
            ArtPalette.drawText(zSpec.chineseName, in: CGRect(x: 1122, y: rowY + 8, width: 254, height: 20), size: 14, weight: .heavy, hex: zid.isBoss ? 0xFFD60A : 0xFFFFFF)
            ArtPalette.drawText(zSpec.traitSummary, in: CGRect(x: 1122, y: rowY + 30, width: 254, height: 28), size: 11, weight: .medium, hex: 0xADB5BD)
        }

        // Back & Let's Rock Buttons
        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.seedSelectBackMapRect, radius: 14, topHex: 0x495057, bottomHex: 0x212529, strokeHex: 0xADB5BD, lineWidth: 2.0)
        ArtPalette.drawText("← 时空地图", in: HUDHitMap.seedSelectBackMapRect.offsetBy(dx: 0, dy: 17), size: 16, weight: .bold, hex: 0xFFFFFF, align: .center)

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.letsRockButtonRect, radius: 18, topHex: 0x38B000, bottomHex: 0x1B4332, strokeHex: 0x9EFF5A, lineWidth: 3.2)
        ArtPalette.drawText("🚀 开始战斗！Let's Rock!", in: HUDHitMap.letsRockButtonRect.offsetBy(dx: 0, dy: 23), size: 21, weight: .heavy, hex: 0xFFFFFF, align: .center)
    }

    private static func drawCrazyDavePortrait(ctx: CGContext, center: CGPoint) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ArtPalette.fillGlossyCircle(ctx, center: .zero, radius: 42, lightHex: 0x3A86FF, darkHex: 0x1D3557, strokeHex: 0xFFD60A, lineWidth: 2.8)
        // Face & beard
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 4), radius: 24, lightHex: 0xFFD6A5, darkHex: 0xE09F67)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -22, y: 10, width: 44, height: 22), radius: 10, fillHex: 0x7F4F24, strokeHex: 0x1E140C, lineWidth: 1.8)
        // Iconic Metal Saucepan Hat!
        ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -26, y: -32, width: 52, height: 24), radius: 6, topHex: 0xF8F9FA, bottomHex: 0x8D99AE, strokeHex: 0x1E140C, lineWidth: 2.0)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -44, y: -24, width: 20, height: 7), radius: 3, fillHex: 0x212529)
        ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 0), spacing: 12, radius: 5.5)
        ctx.restoreGState()
    }

    // MARK: - 5. Pause, Victory/Defeat, and Live Trainer Snapshot Preview Card
    private static func renderPauseBanner(ctx: CGContext) {
        let r = CGRect(x: 500, y: 380, width: 440, height: 140)
        ArtPalette.fillVerticalGradientRect(ctx, rect: r, radius: 22, topHex: 0x1E293B, bottomHex: 0x0F172A, strokeHex: 0xFFD60A, lineWidth: 3)
        ArtPalette.drawText("游戏已暂停 (按 P / Esc 继续)", in: CGRect(x: 520, y: 432, width: 400, height: 36), size: 24, weight: .heavy, hex: 0xFFD60A, align: .center)
    }

    private static func renderOutcomeOverlay(ctx: CGContext, engine: GameEngine) {
        ctx.setFillColor(ArtPalette.color(0x050712, alpha: 0.76))
        ctx.fill(CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight))

        let card = CGRect(x: 380, y: 185, width: 680, height: 520)
        let win = (engine.screen == .victory)
        ArtPalette.fillVerticalGradientRect(ctx, rect: card, radius: 28, topHex: win ? 0x1B4332 : 0x540B0E, bottomHex: 0x0D1321, strokeHex: win ? 0x39FF14 : 0xFF4D6D, lineWidth: 3.4)

        ArtPalette.drawText(win ? "🏆 时空战役大捷！" : "🧟 僵尸吃掉了你的脑子！", in: CGRect(x: 410, y: 224, width: 620, height: 42), size: 32, weight: .heavy, hex: win ? 0xFFD60A : 0xFF4D6D, align: .center)
        ArtPalette.drawText("\(engine.stage.era.chineseTitle) · \(engine.stage.title)", in: CGRect(x: 410, y: 278, width: 620, height: 28), size: 18, weight: .bold, hex: 0x90E0EF, align: .center)

        if win {
            ArtPalette.drawText("本关战利品：+\(engine.metrics.coinsEarnedInStage) 金币   |   +\(engine.metrics.gemsEarnedInStage) 钻石   |   击退 \(engine.metrics.zombiesDefeated) 只僵尸", in: CGRect(x: 420, y: 336, width: 600, height: 28), size: 16, weight: .bold, hex: 0x9EFF5A, align: .center)
            if !engine.stage.rewardPlants.isEmpty {
                let names = engine.stage.rewardPlants.map { PlantCatalog.spec(for: $0).chineseName }.joined(separator: "、")
                ArtPalette.drawText("🌱 新解锁植物：\(names)", in: CGRect(x: 420, y: 382, width: 600, height: 28), size: 18, weight: .heavy, hex: 0xFFD166, align: .center)
            }
            let shardNames = engine.metrics.shardsEarnedInStage.map { "\(PlantCatalog.spec(for: $0.key).chineseName)+\($0.value)碎片" }.joined(separator: "  ")
            ArtPalette.drawText("🧩 升阶碎片掉落：\(shardNames)", in: CGRect(x: 420, y: 426, width: 600, height: 48), size: 14, weight: .semibold, hex: 0xE2E8F0, align: .center)
        }

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.outcomeSecondaryRect, radius: 16, topHex: 0x495057, bottomHex: 0x212529, strokeHex: 0xADB5BD, lineWidth: 2.2)
        ArtPalette.drawText("返回时空大地图", in: HUDHitMap.outcomeSecondaryRect.offsetBy(dx: 0, dy: 19), size: 18, weight: .bold, hex: 0xFFFFFF, align: .center)

        ArtPalette.fillVerticalGradientRect(ctx, rect: HUDHitMap.outcomePrimaryRect, radius: 16, topHex: 0x38B000, bottomHex: 0x1B4332, strokeHex: 0x9EFF5A, lineWidth: 2.5)
        ArtPalette.drawText(win ? "下一时空关卡 →" : "立即重整旗鼓", in: HUDHitMap.outcomePrimaryRect.offsetBy(dx: 0, dy: 19), size: 18, weight: .heavy, hex: 0xFFFFFF, align: .center)
    }

    private static func renderFloatingTrainerPreviewCard(ctx: CGContext, engine: GameEngine) {
        let panel = CGRect(x: 928, y: 84, width: 484, height: 676)
        ArtPalette.fillVerticalGradientRect(ctx, rect: panel, radius: 22, topHex: 0x1E1B4B, bottomHex: 0x0F172A, strokeHex: 0xF72585, lineWidth: 3.0)
        ArtPalette.drawText("⚡ PvZ 2 实时修改器 & 全时代直达窗", in: CGRect(x: panel.minX + 20, y: panel.minY + 18, width: panel.width - 40, height: 28), size: 19, weight: .heavy, hex: 0xFFD60A)
        ArtPalette.drawText("独立 AppKit 浮窗 · 绝不冻结 120Hz 战斗 · 零重启即时生效", in: CGRect(x: panel.minX + 20, y: panel.minY + 48, width: panel.width - 40, height: 20), size: 12.5, weight: .semibold, hex: 0x90E0EF)

        let items: [(String, Bool)] = [
            ("☀️ 无限阳光 (Infinite Sun >= 9990)", engine.trainer.infiniteSun),
            ("🪙 无限金币 (Infinite Coins >= 999,990)", engine.trainer.infiniteCoins),
            ("💎 无限钻石 (Infinite Gems >= 99,990)", engine.trainer.infiniteGems),
            ("🍃 无限能量豆 (Infinite Plant Food 5/5)", engine.trainer.infinitePlantFood),
            ("⚡ 全卡片与战术技能零冷却 (Zero Cooldown)", engine.trainer.noSeedCooldown),
            ("🌍 一键解锁全部 6 大时代与 42 种植物", engine.trainer.unlockAllWorlds),
            ("🌟 一键全植物满 5 阶觉醒 (Max Tier 5 Live)", engine.trainer.allPlantsMaxTier),
            ("🛡️ 植物绝对无敌 (免疫啃食/导弹/变羊/气功)", engine.trainer.invinciblePlants),
            ("💥 一击必杀 (One-Hit Kill 瞬秒僵尸与护甲)", engine.trainer.oneHitKill)
        ]

        for (i, row) in items.enumerated() {
            let ry = panel.minY + 84.0 + Double(i) * 44.0
            let rRect = CGRect(x: panel.minX + 18, y: ry, width: panel.width - 36, height: 36)
            ArtPalette.fillRoundedRect(ctx, rect: rRect, radius: 10, fillHex: row.1 ? 0x1B4332 : 0x1E293B, strokeHex: row.1 ? 0x39FF14 : 0x475569, lineWidth: 1.6)
            ArtPalette.drawText(row.0, in: CGRect(x: rRect.minX + 12, y: rRect.minY + 8, width: 350, height: 20), size: 13.5, weight: .bold, hex: 0xFFFFFF)
            ArtPalette.drawText(row.1 ? "ON" : "OFF", in: CGRect(x: rRect.maxX - 66, y: rRect.minY + 8, width: 54, height: 20), size: 13.5, weight: .heavy, hex: row.1 ? 0x9EFF5A : 0x94A3B8, align: .right)
        }

        ArtPalette.drawText("⏩ 战斗倍速：1x  |  2x  |  3x（当前 \(engine.trainer.speedMultiplier)x）", in: CGRect(x: panel.minX + 22, y: panel.minY + 492, width: panel.width - 44, height: 24), size: 14, weight: .heavy, hex: 0xFFD166)
        ArtPalette.drawText("🚀 36 关任意世界关卡直达（埃及 / 海盗 / 西部 / 功夫 / 未来 / 黑暗 Boss）", in: CGRect(x: panel.minX + 22, y: panel.minY + 526, width: panel.width - 44, height: 22), size: 13, weight: .bold, hex: 0x00F5FF)

        for (eIdx, era) in EraID.allCases.enumerated() {
            let col = eIdx % 3
            let row = eIdx / 3
            let bRect = CGRect(x: panel.minX + 20.0 + Double(col) * 150.0, y: panel.minY + 558.0 + Double(row) * 44.0, width: 142, height: 36)
            ArtPalette.fillRoundedRect(ctx, rect: bRect, radius: 9, fillHex: 0x312E81, strokeHex: 0x38BDF8, lineWidth: 1.5)
            ArtPalette.drawText("\(era.chineseTitle) 1..Boss", in: bRect.offsetBy(dx: 0, dy: 9), size: 12, weight: .bold, hex: 0xFFFFFF, align: .center)
        }
    }

    private static func drawStaticStageLayer(ctx: CGContext, engine: GameEngine) {
        let full = CGRect(x: 0, y: 0, width: PvZ2Constants.logicalWidth, height: PvZ2Constants.logicalHeight)
        let era = engine.stage.era

        let (bgTop, bgBot, tileA, tileB, borderHex): (UInt32, UInt32, UInt32, UInt32, UInt32) = {
            switch era {
            case .ancientEgypt: return (0xC9965B, 0x8A5A2B, 0xE7C68E, 0xD9B26F, 0x7F4F24)
            case .pirateSeas:   return (0x0077B6, 0x023E8A, 0xA47148, 0x8B5E34, 0x4A2C11)
            case .wildWest:     return (0xB56547, 0x6F3B27, 0xDDA15E, 0xCB8B47, 0x582F0E)
            case .kongfuWorld:  return (0x2D6A4F, 0x1B4332, 0xB7C9B5, 0x9EB59C, 0x344E41)
            case .farFuture:    return (0x1B263B, 0x0D1B2A, 0x293D5C, 0x20314B, 0x00B4D8)
            case .darkAges:     return (0x1A1433, 0x0D091C, 0x35324A, 0x2B283D, 0x5A189A)
            }
        }()

        ArtPalette.fillVerticalGradientRect(ctx, rect: full, radius: 0, topHex: bgTop, bottomHex: bgBot)
        drawEraPerimeterScenery(ctx: ctx, era: era, phase: 0)

        let patioRect = CGRect(x: 176, y: PvZ2Constants.gridOriginY - 12, width: 78, height: Double(PvZ2Constants.gridRows) * PvZ2Constants.cellHeight + 24)
        ArtPalette.fillRoundedRect(ctx, rect: patioRect, radius: 14, fillHex: borderHex, fillAlpha: 0.78, strokeHex: 0x1E140C, lineWidth: 2.2)

        for r in 0..<PvZ2Constants.gridRows {
            for c in 0..<PvZ2Constants.gridCols {
                let rect = CGRect(
                    x: PvZ2Constants.gridOriginX + Double(c) * PvZ2Constants.cellWidth,
                    y: PvZ2Constants.gridOriginY + Double(r) * PvZ2Constants.cellHeight,
                    width: PvZ2Constants.cellWidth,
                    height: PvZ2Constants.cellHeight
                )
                if engine.isPirateWaterTile(col: c, row: r) {
                    ArtPalette.fillVerticalGradientRect(ctx, rect: rect, radius: 2, topHex: 0x0096C7, bottomHex: 0x03045E, strokeHex: 0x00B4D8, lineWidth: 0.8)
                } else {
                    let isPlankBridge = (era == .pirateSeas && c >= 5)
                    let fill = isPlankBridge ? ((c + r) % 2 == 0 ? 0xBC6C25 : 0x9C581C) : ((c + r) % 2 == 0 ? tileA : tileB)
                    ArtPalette.fillRoundedRect(ctx, rect: rect.insetBy(dx: 1, dy: 1), radius: 4, fillHex: fill, strokeHex: borderHex, lineWidth: isPlankBridge ? 2.6 : 1.0)
                }
            }
        }
    }

    private static func drawEraPerimeterScenery(ctx: CGContext, era: EraID, phase: Double) {
        ctx.saveGState()
        switch era {
        case .ancientEgypt:
            // Golden pyramids & sandstone obelisks on right horizon
            for (px, py, sz) in [(1310.0, 128.0, 56.0), (1385.0, 134.0, 44.0)] {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: px - sz, y: py))
                ctx.addLine(to: CGPoint(x: px, y: py - sz * 0.9))
                ctx.addLine(to: CGPoint(x: px + sz, y: py))
                ctx.closePath()
                ctx.setFillColor(ArtPalette.color(0xFFD166, alpha: 0.72))
                ctx.fillPath()
            }
            for ry in [180.0, 420.0, 660.0] {
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1270, y: ry, width: 32, height: 64), radius: 6, fillHex: 0xE6CCB2, strokeHex: 0x7F4F24, lineWidth: 2)
            }
        case .pirateSeas:
            // Enemy Pirate Galleon wooden hull & cannon ports on far right!
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: 1256, y: 118, width: 174, height: 636), radius: 22, topHex: 0x6F4518, bottomHex: 0x3D2314, strokeHex: 0x1E140C, lineWidth: 3)
            for r in 0..<5 {
                let cy = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 1296, y: cy), radius: 18, lightHex: 0x343A40, darkHex: 0x0B090A, strokeHex: 0xFFD166, lineWidth: 2)
            }
        case .wildWest:
            // Desert saguaro cacti & wooden saloon fence
            for cy in [190.0, 560.0] {
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1320, y: cy, width: 18, height: 68), radius: 8, fillHex: 0x52B788, strokeHex: 0x1B4332, lineWidth: 2)
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1304, y: cy + 18, width: 50, height: 14), radius: 6, fillHex: 0x52B788, strokeHex: 0x1B4332, lineWidth: 2)
            }
        case .kongfuWorld:
            // Crimson martial pillars & misty jade peaks
            for py in [148.0, 410.0, 672.0] {
                ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: 1278, y: py, width: 36, height: 62), radius: 8, topHex: 0xE63946, bottomHex: 0x9B2226, strokeHex: 0xFFD60A, lineWidth: 2)
            }
        case .farFuture:
            // Sci-fi neon reactor conduits along right deck
            for r in 0..<5 {
                let cy = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1268, y: cy - 16, width: 140, height: 32), radius: 10, fillHex: 0x1B263B, strokeHex: 0x00F5FF, lineWidth: 2)
            }
        case .darkAges:
            // Medieval stone battlements & flickering castle wall torches!
            let flicker = CGFloat(sin(phase * 9.0)) * 3.0
            for ty in [175.0, 365.0, 555.0, 710.0] {
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 1288, y: ty, width: 14, height: 36), radius: 4, fillHex: 0x582F0E)
                ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 1295, y: ty - 8 + flicker), radius: 14, lightHex: 0xFFF3B0, darkHex: 0xFF4500, strokeHex: 0xFFD60A, lineWidth: 1.5)
            }
        }
        ctx.restoreGState()
    }

    private static func drawCurrencyPill(_ ctx: CGContext, rect: CGRect, iconHex: UInt32, prefix: String, value: String) {
        ArtPalette.fillRoundedRect(ctx, rect: rect, radius: 13, fillHex: 0x111827, fillAlpha: 0.88, strokeHex: iconHex, lineWidth: 1.8)
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: rect.minX + 20, y: rect.midY), radius: 10, lightHex: 0xFFFFFF, darkHex: iconHex)
        ArtPalette.drawText("\(prefix) \(value)", in: CGRect(x: rect.minX + 34, y: rect.minY + 10, width: rect.width - 42, height: 22), size: 14.5, weight: .heavy, hex: 0xFFFFFF, align: .right)
    }
}
