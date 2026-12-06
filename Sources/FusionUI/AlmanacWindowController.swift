import AppKit
import CoreGraphics
import Foundation
import ImageIO
import FusionCore
import FusionAssets

// MARK: - 融合配方图鉴与树状查询窗 (Almanac & Interactive Multi-Tier Synthesis Tree Inspector)

public enum AlmanacCategoryFilter: Int, CaseIterable, Sendable {
    case ultimates = 0
    case fusions = 1
    case basePlants = 2
    case zombies = 3

    public var title: String {
        switch self {
        case .ultimates: return "★ 究极植物 (\(PlantCatalog.ultimateFusions.count))"
        case .fusions: return "✦ 一阶/二阶融合 (\(PlantCatalog.tier1And2Fusions.count))"
        case .basePlants: return "🌱 基础与配件 (\(PlantCatalog.basePlants.count))"
        case .zombies: return "🧟 经典与融合僵尸 (\(ZombieCatalog.allZombies.count))"
        }
    }
}

@MainActor
public final class AlmanacTreeCanvasView: NSView {
    public static let designSize = CGSize(width: 1160, height: 760)

    public let session: GameSessionController
    public var selectedCategory: AlmanacCategoryFilter = .ultimates {
        didSet {
            pageIndex = 0
            treeNodeRects.removeAll()
            selectFirstInCategory()
            needsDisplay = true
        }
    }
    public var selectedEntryId: String = "ultimate_cherrizilla" {
        didSet { needsDisplay = true }
    }
    public var pageIndex: Int = 0 {
        didSet { needsDisplay = true }
    }

    private var tabRects: [(AlmanacCategoryFilter, CGRect)] = []
    private var entryCardRects: [(String, CGRect)] = []
    private var treeNodeRects: [(String, CGRect)] = []
    private var prevPageRect: CGRect = .zero
    private var nextPageRect: CGRect = .zero

    public init(session: GameSessionController, initialPlantId: String? = nil) {
        self.session = session
        super.init(frame: NSRect(origin: .zero, size: Self.designSize))
        self.wantsLayer = true
        if let pid = initialPlantId {
            jumpToPlant(pid)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public func jumpToPlant(_ id: String) {
        if let p = PlantCatalog.spec(id) {
            let targetCat: AlmanacCategoryFilter
            switch p.tier {
            case .ultimate: targetCat = .ultimates
            case .tier1, .tier2: targetCat = .fusions
            case .base: targetCat = .basePlants
            }
            if selectedCategory != targetCat {
                selectedCategory = targetCat
            }
            selectedEntryId = p.id
            let list = currentEntriesIds()
            if let idx = list.firstIndex(of: id) {
                pageIndex = idx / 20
            } else {
                pageIndex = 0
            }
        } else if ZombieCatalog.spec(id) != nil {
            if selectedCategory != .zombies {
                selectedCategory = .zombies
            }
            selectedEntryId = id
            let list = currentEntriesIds()
            if let idx = list.firstIndex(of: id) {
                pageIndex = idx / 20
            } else {
                pageIndex = 0
            }
        }
        needsDisplay = true
    }

    private func selectFirstInCategory() {
        if let first = currentEntriesIds().first {
            selectedEntryId = first
        }
    }

    private func currentEntriesIds() -> [String] {
        switch selectedCategory {
        case .ultimates: return PlantCatalog.ultimateFusions.map(\.id)
        case .fusions: return PlantCatalog.tier1And2Fusions.map(\.id)
        case .basePlants: return PlantCatalog.basePlants.map(\.id)
        case .zombies: return ZombieCatalog.allZombies.map(\.id)
        }
    }

    public override func keyDown(with event: NSEvent) {
        let totalPages = max(1, (currentEntriesIds().count + 19) / 20)
        switch event.keyCode {
        case 123:
            if pageIndex > 0 { pageIndex -= 1 }
        case 124:
            if pageIndex + 1 < totalPages { pageIndex += 1 }
        case 53:
            window?.orderOut(nil)
        default:
            if let chars = event.charactersIgnoringModifiers {
                switch chars {
                case "1": selectedCategory = .ultimates
                case "2": selectedCategory = .fusions
                case "3": selectedCategory = .basePlants
                case "4": selectedCategory = .zombies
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

        for (cat, r) in tabRects where r.contains(pt) {
            selectedCategory = cat
            return
        }
        for (eid, r) in entryCardRects where r.contains(pt) {
            selectedEntryId = eid
            return
        }
        for (nid, r) in treeNodeRects where r.contains(pt) {
            jumpToPlant(nid)
            return
        }
        let totalPages = max(1, (currentEntriesIds().count + 19) / 20)
        if prevPageRect.contains(pt) && pageIndex > 0 {
            pageIndex -= 1
            return
        }
        if nextPageRect.contains(pt) && pageIndex + 1 < totalPages {
            pageIndex += 1
            return
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.scaleBy(x: bounds.width / Self.designSize.width, y: bounds.height / Self.designSize.height)
        renderAlmanac(in: ctx)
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
            throw NSError(domain: "Almanac", code: 1)
        }
        let prev = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.current = prev }
        ctx.interpolationQuality = .high
        ctx.scaleBy(x: CGFloat(s), y: CGFloat(s))
        renderAlmanac(in: ctx)
        guard let img = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "Almanac", code: 2)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        CGImageDestinationAddImage(dest, img, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "Almanac", code: 3)
        }
    }

    private func renderAlmanac(in ctx: CGContext) {
        let full = CGRect(origin: .zero, size: Self.designSize)
        ctx.setFillColor(CGColor(red: 0.09, green: 0.12, blue: 0.10, alpha: 1.0))
        ctx.fill(full)

        let header = CGRect(x: 18, y: 694, width: 1124, height: 52)
        drawBox(ctx, header, fill: CGColor(red: 0.16, green: 0.22, blue: 0.17, alpha: 1), stroke: CGColor(red: 0.85, green: 0.70, blue: 0.32, alpha: 0.9), radius: 12)
        drawString("📖 植物大战僵尸：融合版 · 全配方树状合成图鉴", at: CGPoint(x: 34, y: 709), size: 20, bold: true, color: .systemYellow)

        let discoveredSet = session.engine.discoveredFusionIds.union(session.profile.discoveredRecipes)
        let discovered = discoveredSet.count
        let totalFusions = FusionRegistry.uniqueFusionResultIds.count
        let pct = Double(discovered) / Double(max(1, totalFusions))
        let progText = "已解锁融合与究极配方进度：\(discovered) / \(totalFusions) (\(Int(pct * 100))%)"
        drawString(progText, at: CGPoint(x: 742, y: 718), size: 13.5, bold: true, color: NSColor(calibratedRed: 0.55, green: 1.0, blue: 0.65, alpha: 1))
        let barBg = CGRect(x: 742, y: 704, width: 374, height: 8)
        drawBox(ctx, barBg, fill: CGColor(red: 0.08, green: 0.10, blue: 0.08, alpha: 1), stroke: CGColor(red: 0.35, green: 0.55, blue: 0.38, alpha: 0.8), lineWidth: 1, radius: 4)
        if pct > 0 {
            let fillBar = CGRect(x: barBg.minX, y: barBg.minY, width: max(8, barBg.width * CGFloat(min(1.0, pct))), height: barBg.height)
            ctx.setFillColor(CGColor(red: 0.30, green: 0.92, blue: 0.48, alpha: 0.95))
            ctx.fill(fillBar)
        }

        tabRects.removeAll()
        var tx: CGFloat = 18
        for cat in AlmanacCategoryFilter.allCases {
            let r = CGRect(x: tx, y: 644, width: 224, height: 38)
            tabRects.append((cat, r))
            let active = (cat == selectedCategory)
            drawBox(ctx, r,
                    fill: active ? CGColor(red: 0.26, green: 0.48, blue: 0.28, alpha: 1) : CGColor(red: 0.14, green: 0.18, blue: 0.15, alpha: 1),
                    stroke: active ? CGColor(red: 1.0, green: 0.85, blue: 0.32, alpha: 1) : CGColor(red: 0.35, green: 0.45, blue: 0.38, alpha: 0.8),
                    radius: 10)
            drawString(cat.title, at: CGPoint(x: r.minX + 18, y: r.minY + 10), size: 13.2, bold: true, color: active ? .systemYellow : .white)
            tx += 234
        }

        let leftPane = CGRect(x: 18, y: 18, width: 454, height: 614)
        drawBox(ctx, leftPane, fill: CGColor(red: 0.12, green: 0.16, blue: 0.13, alpha: 1), stroke: CGColor(red: 0.34, green: 0.48, blue: 0.36, alpha: 0.8), radius: 14)

        entryCardRects.removeAll()
        prevPageRect = .zero
        nextPageRect = .zero

        let allIds = currentEntriesIds()
        let totalPages = max(1, (allIds.count + 19) / 20)
        let clampedPage = min(max(0, pageIndex), totalPages - 1)
        let startIdx = min(clampedPage * 20, max(0, allIds.count - 1))
        let pageSlice = allIds.isEmpty ? [] : Array(allIds[startIdx..<min(allIds.count, startIdx + 20)])

        let cols = 4
        let cardW: CGFloat = 98
        let cardH: CGFloat = 104
        for (i, eid) in pageSlice.enumerated() {
            let row = i / cols
            let col = i % cols
            let cx = leftPane.minX + 16 + CGFloat(col) * (cardW + 10)
            let cy = leftPane.maxY - 20 - CGFloat(row + 1) * (cardH + 8)
            let rect = CGRect(x: cx, y: cy, width: cardW, height: cardH)
            entryCardRects.append((eid, rect))

            let isSel = (eid == selectedEntryId)
            let pSpec = PlantCatalog.spec(eid)
            let isUlt = pSpec?.tier == .ultimate
            drawBox(ctx, rect,
                    fill: isSel ? CGColor(red: 0.28, green: 0.42, blue: 0.24, alpha: 1) : CGColor(red: 0.18, green: 0.22, blue: 0.19, alpha: 1),
                    stroke: isSel ? CGColor(red: 1.0, green: 0.86, blue: 0.28, alpha: 1) : (isUlt ? CGColor(red: 0.85, green: 0.62, blue: 0.22, alpha: 0.85) : CGColor(red: 0.35, green: 0.46, blue: 0.36, alpha: 0.8)),
                    lineWidth: isSel ? 2.8 : 1.4,
                    radius: 10)

            if let img = MediaAtlas.shared.plantImage(eid) ?? MediaAtlas.shared.zombieImage(eid) {
                ctx.draw(img, in: CGRect(x: rect.minX + 12, y: rect.minY + 26, width: cardW - 24, height: cardW - 24))
            }
            if let pSpec, pSpec.tier != .base {
                let isFound = discoveredSet.contains(eid)
                drawString(isFound ? "✓" : "待合",
                           at: CGPoint(x: rect.maxX - (isFound ? 16 : 26), y: rect.maxY - 16),
                           size: 9.5, bold: true,
                           color: isFound ? NSColor(calibratedRed: 0.42, green: 1.0, blue: 0.58, alpha: 1) : NSColor(calibratedWhite: 0.62, alpha: 1))
            }

            let title = pSpec?.name ?? ZombieCatalog.spec(eid)?.name ?? eid
            let cardFontSize: CGFloat = title.count >= 8 ? 9.2 : (title.count == 7 ? 10.0 : 11.0)
            let tw = (title as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: cardFontSize)]).width
            drawString(title, at: CGPoint(x: max(rect.minX + 3, rect.midX - tw * 0.5), y: rect.minY + 6), size: cardFontSize, bold: true, color: isUlt ? .systemYellow : .white)
        }

        if totalPages > 1 {
            let canPrev = clampedPage > 0
            let canNext = clampedPage + 1 < totalPages
            prevPageRect = CGRect(x: leftPane.minX + 80, y: leftPane.minY + 10, width: 96, height: 28)
            nextPageRect = CGRect(x: leftPane.maxX - 176, y: leftPane.minY + 10, width: 96, height: 28)
            drawBox(ctx, prevPageRect,
                    fill: CGColor(red: 0.2, green: 0.28, blue: 0.22, alpha: canPrev ? 1.0 : 0.38),
                    stroke: CGColor(red: 0.5, green: 0.7, blue: 0.5, alpha: canPrev ? 1.0 : 0.35), radius: 8)
            drawString("◀ 上一页", at: CGPoint(x: prevPageRect.minX + 18, y: prevPageRect.minY + 6), size: 12, bold: true, color: canPrev ? .white : .gray)
            drawString("\(clampedPage + 1) / \(totalPages)", at: CGPoint(x: leftPane.midX - 18, y: leftPane.minY + 15), size: 12, bold: true, color: .systemYellow)
            drawBox(ctx, nextPageRect,
                    fill: CGColor(red: 0.2, green: 0.28, blue: 0.22, alpha: canNext ? 1.0 : 0.38),
                    stroke: CGColor(red: 0.5, green: 0.7, blue: 0.5, alpha: canNext ? 1.0 : 0.35), radius: 8)
            drawString("下一页 ▶", at: CGPoint(x: nextPageRect.minX + 18, y: nextPageRect.minY + 6), size: 12, bold: true, color: canNext ? .white : .gray)
        }

        let rightPane = CGRect(x: 488, y: 18, width: 654, height: 614)
        drawBox(ctx, rightPane, fill: CGColor(red: 0.13, green: 0.16, blue: 0.14, alpha: 1), stroke: CGColor(red: 0.78, green: 0.64, blue: 0.28, alpha: 0.85), radius: 14)

        treeNodeRects.removeAll()
        if let pSpec = PlantCatalog.spec(selectedEntryId) {
            renderPlantDetailAndTree(in: ctx, pane: rightPane, spec: pSpec)
        } else if let zSpec = ZombieCatalog.spec(selectedEntryId) {
            renderZombieDetail(in: ctx, pane: rightPane, spec: zSpec)
        }
    }

    private func renderPlantDetailAndTree(in ctx: CGContext, pane: CGRect, spec: PlantSpec) {
        let portraitBox = CGRect(x: pane.minX + 20, y: pane.maxY - 168, width: 146, height: 146)
        let isUlt = spec.tier == .ultimate
        drawBox(ctx, portraitBox,
                fill: isUlt ? CGColor(red: 0.24, green: 0.16, blue: 0.06, alpha: 1) : CGColor(red: 0.18, green: 0.26, blue: 0.18, alpha: 1),
                stroke: isUlt ? CGColor(red: 1.0, green: 0.84, blue: 0.25, alpha: 1) : CGColor(red: 0.42, green: 0.85, blue: 0.48, alpha: 1),
                lineWidth: 2.5, radius: 14)
        if let img = MediaAtlas.shared.plantImage(spec.id) {
            ctx.draw(img, in: portraitBox.insetBy(dx: 10, dy: 10))
        }

        let infoX = portraitBox.maxX + 20
        drawString("\(isUlt ? "★ " : "")\(spec.name)  (\(spec.englishName))", at: CGPoint(x: infoX, y: pane.maxY - 48), size: 21, bold: true, color: isUlt ? .systemYellow : .white)
        let statsLine = "品阶: \(spec.tier.badgeText)   |   阳光: \(spec.sunCost)☀️   |   生命: \(spec.maxHP) HP   |   单发伤害: \(spec.damage)×\(spec.shotsPerVolley)"
        drawString(statsLine, at: CGPoint(x: infoX, y: pane.maxY - 76), size: 12.5, bold: true, color: NSColor(calibratedRed: 0.65, green: 0.98, blue: 0.72, alpha: 1))

        drawParagraph(spec.summary, in: CGRect(x: infoX, y: pane.maxY - 134, width: pane.width - 206, height: 50), size: 12.5, color: .white)
        drawParagraph("“\(spec.lore)”", in: CGRect(x: infoX, y: pane.maxY - 172, width: pane.width - 206, height: 34), size: 11.5, color: NSColor(calibratedRed: 0.95, green: 0.86, blue: 0.58, alpha: 1))

        let treeBox = CGRect(x: pane.minX + 20, y: pane.minY + 152, width: pane.width - 40, height: 274)
        drawBox(ctx, treeBox, fill: CGColor(red: 0.09, green: 0.12, blue: 0.11, alpha: 1), stroke: CGColor(red: 0.32, green: 0.48, blue: 0.38, alpha: 0.9), radius: 12)
        drawString("🌿 树状合成路径图谱（点击图中任意植物节点可直接跳转溯源）", at: CGPoint(x: treeBox.minX + 14, y: treeBox.maxY - 26), size: 13, bold: true, color: NSColor(calibratedRed: 0.58, green: 0.96, blue: 0.70, alpha: 1))

        let parents = FusionRegistry.parentRecipes(for: spec.id)
        let children = FusionRegistry.childRecipes(for: spec.id)

        let centerNodeRect = CGRect(x: treeBox.midX - 66, y: treeBox.midY - 52, width: 124, height: 92)
        drawTreePlantNode(in: ctx, plantId: spec.id, rect: centerNodeRect, highlight: true)

        if let primaryRecipe = parents.first {
            let p1 = primaryRecipe.firstPlantId
            let p2 = primaryRecipe.secondPlantId
            let p1Rect = CGRect(x: treeBox.minX + 124, y: treeBox.midY + 10, width: 102, height: 76)
            let p2Rect = CGRect(x: treeBox.minX + 124, y: treeBox.midY - 94, width: 102, height: 76)
            drawConnector(in: ctx, from: CGPoint(x: p1Rect.maxX, y: p1Rect.midY), to: CGPoint(x: centerNodeRect.minX, y: centerNodeRect.midY + 14), gold: isUlt)
            drawConnector(in: ctx, from: CGPoint(x: p2Rect.maxX, y: p2Rect.midY), to: CGPoint(x: centerNodeRect.minX, y: centerNodeRect.midY - 14), gold: isUlt)
            drawTreePlantNode(in: ctx, plantId: p1, rect: p1Rect, highlight: false)
            drawTreePlantNode(in: ctx, plantId: p2, rect: p2Rect, highlight: false)

            if let gp1 = FusionRegistry.parentRecipes(for: p1).first {
                let g1a = CGRect(x: treeBox.minX + 12, y: treeBox.midY + 56, width: 92, height: 42)
                let g1b = CGRect(x: treeBox.minX + 12, y: treeBox.midY + 8, width: 92, height: 42)
                drawConnector(in: ctx, from: CGPoint(x: g1a.maxX, y: g1a.midY), to: CGPoint(x: p1Rect.minX, y: p1Rect.midY + 8), gold: false)
                drawConnector(in: ctx, from: CGPoint(x: g1b.maxX, y: g1b.midY), to: CGPoint(x: p1Rect.minX, y: p1Rect.midY - 8), gold: false)
                drawCompactTreePlantNode(in: ctx, plantId: gp1.firstPlantId, rect: g1a)
                drawCompactTreePlantNode(in: ctx, plantId: gp1.secondPlantId, rect: g1b)
            }
            if let gp2 = FusionRegistry.parentRecipes(for: p2).first {
                let g2a = CGRect(x: treeBox.minX + 12, y: treeBox.midY - 56, width: 92, height: 42)
                let g2b = CGRect(x: treeBox.minX + 12, y: treeBox.midY - 104, width: 92, height: 42)
                drawConnector(in: ctx, from: CGPoint(x: g2a.maxX, y: g2a.midY), to: CGPoint(x: p2Rect.minX, y: p2Rect.midY + 8), gold: false)
                drawConnector(in: ctx, from: CGPoint(x: g2b.maxX, y: g2b.midY), to: CGPoint(x: p2Rect.minX, y: p2Rect.midY - 8), gold: false)
                drawCompactTreePlantNode(in: ctx, plantId: gp2.firstPlantId, rect: g2a)
                drawCompactTreePlantNode(in: ctx, plantId: gp2.secondPlantId, rect: g2b)
            }
        } else {
            drawString("🌱 基础植物 / 原生配件（无需合成，可直接种植或叠种）", at: CGPoint(x: treeBox.minX + 18, y: treeBox.midY - 8), size: 12, bold: false, color: NSColor(calibratedWhite: 0.78, alpha: 1))
        }

        let shownChildren = Array(children.prefix(3))
        if !shownChildren.isEmpty {
            let startY = treeBox.midY + CGFloat(shownChildren.count - 1) * 38.0
            for (idx, chRec) in shownChildren.enumerated() {
                let cy = startY - CGFloat(idx) * 76.0 - 34.0
                let chRect = CGRect(x: treeBox.maxX - 138, y: cy, width: 124, height: 64)
                let partnerId = (chRec.firstPlantId == spec.id) ? chRec.secondPlantId : chRec.firstPlantId
                let partnerName = PlantCatalog.spec(partnerId)?.name ?? partnerId
                drawConnector(in: ctx, from: CGPoint(x: centerNodeRect.maxX, y: centerNodeRect.midY), to: CGPoint(x: chRect.minX, y: chRect.midY), gold: PlantCatalog.spec(chRec.resultPlantId)?.tier == .ultimate)
                drawString("+\(partnerName)", at: CGPoint(x: centerNodeRect.maxX + 12, y: (centerNodeRect.midY + chRect.midY) * 0.5 + 6), size: 10.5, bold: true, color: .systemYellow)
                drawCompactTreePlantNode(in: ctx, plantId: chRec.resultPlantId, rect: chRect)
            }
        } else {
            drawString("👑 已达该分支最高阶形态", at: CGPoint(x: treeBox.maxX - 168, y: treeBox.midY - 8), size: 12, bold: true, color: .systemYellow)
        }

        let modBox = CGRect(x: pane.minX + 20, y: pane.minY + 18, width: pane.width - 40, height: 122)
        drawBox(ctx, modBox, fill: CGColor(red: 0.16, green: 0.14, blue: 0.10, alpha: 1), stroke: CGColor(red: 0.75, green: 0.58, blue: 0.24, alpha: 0.8), radius: 12)

        if !spec.exclusiveBuffIds.isEmpty {
            drawString("⚡️ 究极旅行专属强化词条：", at: CGPoint(x: modBox.minX + 14, y: modBox.maxY - 24), size: 12.8, bold: true, color: .systemYellow)
            var topY = modBox.maxY - 30
            for bid in spec.exclusiveBuffIds.prefix(2) {
                if let bSpec = PlantCatalog.odysseyBuffs.first(where: { $0.id == bid }) {
                    let lineRect = CGRect(x: modBox.minX + 14, y: topY - 40, width: modBox.width - 28, height: 38)
                    drawParagraph("\(bSpec.title)：\(bSpec.description)", in: lineRect, size: 11.0, color: .white)
                    topY -= 43
                }
            }
        } else {
            drawString("💡 实战叠种技巧：", at: CGPoint(x: modBox.minX + 14, y: modBox.maxY - 26), size: 13, bold: true, color: .systemYellow)
            let altText = parents.count > 1
                ? "支持多路径合成：" + parents.map {
                    "\(PlantCatalog.spec($0.firstPlantId)?.name ?? "") + \(PlantCatalog.spec($0.secondPlantId)?.name ?? "")"
                }.joined(separator: "  或  ")
                : "在草坪上选中兼容植物卡片悬停于本植物上方，出现绿色/金色光环即可一键实时叠种进化（亦可用融合手套跨格拖拽合体）！"
            drawParagraph(altText, in: CGRect(x: modBox.minX + 14, y: modBox.minY + 12, width: modBox.width - 28, height: 74), size: 12, color: .white)
        }
    }

    private func renderZombieDetail(in ctx: CGContext, pane: CGRect, spec: ZombieSpec) {
        let portraitBox = CGRect(x: pane.minX + 24, y: pane.maxY - 210, width: 176, height: 176)
        drawBox(ctx, portraitBox, fill: CGColor(red: 0.18, green: 0.14, blue: 0.22, alpha: 1), stroke: CGColor(red: 0.88, green: 0.36, blue: 0.48, alpha: 1), lineWidth: 2.5, radius: 14)
        if let img = MediaAtlas.shared.zombieImage(spec.id) {
            ctx.draw(img, in: portraitBox.insetBy(dx: 12, dy: 12))
        }
        let infoX = portraitBox.maxX + 24
        drawString("\(spec.isFusionZombie ? "🔥 融合僵尸 · " : "")\(spec.name) (\(spec.englishName))", at: CGPoint(x: infoX, y: pane.maxY - 58), size: 21, bold: true, color: spec.isFusionZombie ? .systemOrange : .white)
        drawString("本体生命: \(spec.baseHP) HP   |   护甲: \(spec.armorHP) HP   |   总耐久: \(spec.totalHP) HP", at: CGPoint(x: infoX, y: pane.maxY - 92), size: 13.5, bold: true, color: NSColor.systemCyan)
        drawString("移速: \(String(format: "%.2f", spec.speedTilesPerSec)) 格/秒   |   我是僵尸部署费: \(spec.iZombieSunCost)☀️", at: CGPoint(x: infoX, y: pane.maxY - 120), size: 13, bold: false, color: .systemYellow)
        drawParagraph(spec.summary, in: CGRect(x: infoX, y: pane.maxY - 205, width: pane.width - 244, height: 70), size: 13.5, color: .white)
    }

    private func drawTreePlantNode(in ctx: CGContext, plantId: String, rect: CGRect, highlight: Bool) {
        treeNodeRects.append((plantId, rect))
        let pSpec = PlantCatalog.spec(plantId)
        let isUlt = pSpec?.tier == .ultimate
        drawBox(ctx, rect,
                fill: highlight ? CGColor(red: 0.26, green: 0.38, blue: 0.22, alpha: 1) : CGColor(red: 0.16, green: 0.22, blue: 0.18, alpha: 1),
                stroke: highlight ? CGColor(red: 1.0, green: 0.88, blue: 0.30, alpha: 1) : (isUlt ? CGColor(red: 1, green: 0.78, blue: 0.2, alpha: 0.9) : CGColor(red: 0.42, green: 0.78, blue: 0.48, alpha: 0.9)),
                lineWidth: highlight ? 3.0 : 1.8, radius: 10)
        if let img = MediaAtlas.shared.plantImage(plantId) {
            ctx.draw(img, in: CGRect(x: rect.midX - 28, y: rect.minY + 22, width: 56, height: 56))
        }
        let nm = pSpec?.name ?? plantId
        let fSize: CGFloat = nm.count > 7 ? 9.2 : 10.2
        let font = NSFont.boldSystemFont(ofSize: fSize)
        let tw = (nm as NSString).size(withAttributes: [.font: font]).width
        drawString(nm, at: CGPoint(x: max(rect.minX + 4, rect.midX - tw * 0.5), y: rect.minY + 5), size: fSize, bold: true, color: isUlt ? .systemYellow : .white)
    }

    private func drawCompactTreePlantNode(in ctx: CGContext, plantId: String, rect: CGRect) {
        treeNodeRects.append((plantId, rect))
        let pSpec = PlantCatalog.spec(plantId)
        let isUlt = pSpec?.tier == .ultimate
        drawBox(ctx, rect,
                fill: CGColor(red: 0.15, green: 0.20, blue: 0.17, alpha: 1),
                stroke: isUlt ? CGColor(red: 1.0, green: 0.80, blue: 0.25, alpha: 0.95) : CGColor(red: 0.38, green: 0.65, blue: 0.44, alpha: 0.85),
                lineWidth: 1.5, radius: 8)
        if let img = MediaAtlas.shared.plantImage(plantId) {
            ctx.draw(img, in: CGRect(x: rect.minX + 4, y: rect.midY - 16, width: 32, height: 32))
        }
        let nm = pSpec?.name ?? plantId
        let fSize: CGFloat = nm.count > 6 ? 9.0 : 10.0
        drawString(nm, at: CGPoint(x: rect.minX + 38, y: rect.midY - 6), size: fSize, bold: true, color: isUlt ? .systemYellow : .white)
    }

    private func drawConnector(in ctx: CGContext, from: CGPoint, to: CGPoint, gold: Bool) {
        ctx.saveGState()
        ctx.setStrokeColor(gold ? CGColor(red: 1.0, green: 0.84, blue: 0.26, alpha: 0.9) : CGColor(red: 0.36, green: 0.92, blue: 0.54, alpha: 0.85))
        ctx.setLineWidth(2.2)
        let midX = (from.x + to.x) * 0.5
        ctx.move(to: from)
        ctx.addCurve(to: to, control1: CGPoint(x: midX, y: from.y), control2: CGPoint(x: midX, y: to.y))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawBox(_ ctx: CGContext, _ rect: CGRect, fill: CGColor, stroke: CGColor, lineWidth: CGFloat = 1.6, radius: CGFloat = 10) {
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(path); ctx.setFillColor(fill); ctx.fillPath()
        ctx.addPath(path); ctx.setStrokeColor(stroke); ctx.setLineWidth(lineWidth); ctx.strokePath()
    }

    private func drawString(_ text: String, at pt: CGPoint, size: CGFloat, bold: Bool, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size),
            .foregroundColor: color
        ]
        (text as NSString).draw(at: pt, withAttributes: attrs)
    }

    private func drawParagraph(_ text: String, in rect: CGRect, size: CGFloat, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }
}

private final class KeyableAlmanacPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
public final class AlmanacWindowController: NSWindowController {
    public let canvasView: AlmanacTreeCanvasView

    public init(session: GameSessionController) {
        let canvas = AlmanacTreeCanvasView(session: session)
        self.canvasView = canvas
        let panel = KeyableAlmanacPanel(
            contentRect: NSRect(x: 140, y: 120, width: 1080, height: 710),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = "融合配方图鉴与树状查询窗 — PvZ Fusion"
        panel.isFloatingPanel = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.isReleasedWhenClosed = false
        panel.contentView = canvas
        panel.initialFirstResponder = canvas
        super.init(window: panel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public func present(focusPlantId: String? = nil) {
        if let pid = focusPlantId {
            canvasView.jumpToPlant(pid)
        }
        canvasView.needsDisplay = true
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(canvasView)
    }
}
