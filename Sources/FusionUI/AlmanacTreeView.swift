import AppKit
import CoreGraphics
import Foundation
import FusionCore
import FusionAssets
import FusionAudio

public enum AlmanacFilterTab: Int, CaseIterable, Sendable {
    case ultimate = 0
    case tier1And2 = 1
    case baseAndCatalyst = 2
    case all = 3

    public var titleCN: String {
        switch self {
        case .ultimate: return "★ 究极进化 (\(PlantCatalog.ultimateFusions.count))"
        case .tier1And2: return "一阶/二阶融合 (\(PlantCatalog.tier1And2Fusions.count))"
        case .baseAndCatalyst: return "基础与金属底材 (\(PlantCatalog.basePlants.count + PlantCatalog.catalystItems.count))"
        case .all: return "全部图鉴 (\(PlantCatalog.allPlants.count))"
        }
    }
}

@MainActor
public final class AlmanacTreeView: NSView {
    public let engine: BattleEngine
    public var selectedFilter: AlmanacFilterTab = .ultimate {
        didSet {
            pageOffset = 0
            let list = filteredPlants
            if !list.contains(where: { $0.id == selectedPlantId }), let first = list.first {
                selectedPlantId = first.id
            }
            needsDisplay = true
        }
    }
    public var selectedPlantId: String = "ultimate_obsidian_tall_nut" {
        didSet { needsDisplay = true }
    }
    public var pageOffset: Int = 0

    private var tabRects: [(AlmanacFilterTab, NSRect)] = []
    private var gridItemRects: [(String, NSRect)] = []
    private var treeNodeRects: [(String, NSRect)] = []
    private var prevPageRect: NSRect = .zero
    private var nextPageRect: NSRect = .zero

    public override var isFlipped: Bool { true }
    public override var acceptsFirstResponder: Bool { true }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public init(frame: NSRect = NSRect(x: 0, y: 0, width: 1140, height: 740), engine: BattleEngine, initialPlantId: String? = nil) {
        self.engine = engine
        if let pid = initialPlantId, let spec = PlantCatalog.byId[pid] {
            self.selectedPlantId = pid
            switch spec.tier {
            case .ultimate: self.selectedFilter = .ultimate
            case .tier1, .tier2: self.selectedFilter = .tier1And2
            case .base, .catalyst: self.selectedFilter = .baseAndCatalyst
            }
        }
        super.init(frame: frame)
        self.wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public var filteredPlants: [PlantSpec] {
        switch selectedFilter {
        case .ultimate: return PlantCatalog.ultimateFusions
        case .tier1And2: return PlantCatalog.tier1And2Fusions
        case .baseAndCatalyst: return PlantCatalog.basePlants + PlantCatalog.catalystItems
        case .all: return PlantCatalog.allPlants
        }
    }

    public override func scrollWheel(with event: NSEvent) {
        let total = filteredPlants.count
        let perPage = 20
        guard total > perPage else { return }
        if event.scrollingDeltaY < -2 {
            pageOffset = min((total - 1) / perPage, pageOffset + 1)
            needsDisplay = true
        } else if event.scrollingDeltaY > 2 {
            pageOffset = max(0, pageOffset - 1)
            needsDisplay = true
        }
    }

    public override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        for (tab, rect) in tabRects where rect.contains(pt) {
            selectedFilter = tab
            FusionSoundEngine.shared.play(.buttonClick)
            return
        }
        if prevPageRect.contains(pt) && pageOffset > 0 {
            pageOffset -= 1
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }
        let maxPage = max(0, (filteredPlants.count - 1) / 20)
        if nextPageRect.contains(pt) && pageOffset < maxPage {
            pageOffset += 1
            FusionSoundEngine.shared.play(.buttonClick)
            needsDisplay = true
            return
        }
        for (pid, rect) in gridItemRects where rect.contains(pt) {
            selectedPlantId = pid
            FusionSoundEngine.shared.play(.buttonClick)
            return
        }
        for (pid, rect) in treeNodeRects where rect.contains(pt) {
            focusOnPlant(pid)
            FusionSoundEngine.shared.play(.fusionEmerald)
            return
        }
    }

    public func focusOnPlant(_ pid: String) {
        guard let spec = PlantCatalog.byId[pid] else { return }
        if selectedFilter != .all {
            let targetTab: AlmanacFilterTab
            switch spec.tier {
            case .ultimate: targetTab = .ultimate
            case .tier1, .tier2: targetTab = .tier1And2
            case .base, .catalyst: targetTab = .baseAndCatalyst
            }
            if selectedFilter != targetTab {
                selectedFilter = targetTab
            }
        }
        let list = filteredPlants
        if let idx = list.firstIndex(where: { $0.id == pid }) {
            pageOffset = idx / 20
        }
        selectedPlantId = pid
        needsDisplay = true
    }

    public override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: // Left arrow
            if pageOffset > 0 { pageOffset -= 1; needsDisplay = true }
        case 124: // Right arrow
            let maxP = max(0, (filteredPlants.count - 1) / 20)
            if pageOffset < maxP { pageOffset += 1; needsDisplay = true }
        case 53: // Esc closes Almanac window
            window?.orderOut(nil)
        default:
            super.keyDown(with: event)
        }
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        tabRects.removeAll()
        gridItemRects.removeAll()
        treeNodeRects.removeAll()

        // Rich Suburban Almanac wood & parchment dark-emerald backdrop
        NSColor(calibratedRed: 0.11, green: 0.15, blue: 0.12, alpha: 1.0).setFill()
        bounds.fill()

        // Top Header Banner
        let headerRect = NSRect(x: 16, y: 14, width: bounds.width - 32, height: 64)
        NSColor(calibratedRed: 0.22, green: 0.15, blue: 0.09, alpha: 0.98).setFill()
        let hp = NSBezierPath(roundedRect: headerRect, xRadius: 14, yRadius: 14)
        hp.fill()
        NSColor(calibratedRed: 0.85, green: 0.68, blue: 0.32, alpha: 0.92).setStroke()
        hp.lineWidth = 2.2
        hp.stroke()

        drawText("📖 植物大战僵尸：融合版 · 融合配方图鉴与树状合成图谱", at: NSPoint(x: 32, y: 24), font: .boldSystemFont(ofSize: 19), color: NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.52, alpha: 1))

        let fusionPlants = PlantCatalog.tier1And2Fusions + PlantCatalog.ultimateFusions
        let discoveredFusions = fusionPlants.filter { engine.discoveredPlantIds.contains($0.id) || engine.trainer.unlockAllUltimateRecipes }.count
        let progressRatio = CGFloat(discoveredFusions) / CGFloat(max(1, fusionPlants.count))
        let progText = "已发现融合与究极配方：\(discoveredFusions) / \(fusionPlants.count) (\(Int(round(progressRatio * 100)))%) · 点击任意树节点可双向追溯合成树"
        drawText(progText, at: NSPoint(x: 34, y: 50), font: .systemFont(ofSize: 12.5, weight: .medium), color: NSColor(calibratedRed: 0.62, green: 0.96, blue: 0.72, alpha: 1))

        // Progress Bar on Right of Header
        let pbRect = NSRect(x: bounds.width - 250, y: 34, width: 214, height: 22)
        NSColor(calibratedWhite: 0.08, alpha: 0.88).setFill()
        NSBezierPath(roundedRect: pbRect, xRadius: 11, yRadius: 11).fill()
        NSColor(calibratedRed: 0.24, green: 0.92, blue: 0.50, alpha: 0.95).setFill()
        NSBezierPath(roundedRect: NSRect(x: pbRect.minX + 2, y: pbRect.minY + 2, width: max(12, (pbRect.width - 4) * progressRatio), height: pbRect.height - 4), xRadius: 9, yRadius: 9).fill()
        drawCenteredText("\(discoveredFusions)/\(fusionPlants.count) 配方", in: pbRect, font: .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold), color: .white)

        // Category Filter Tabs
        var tx: CGFloat = 18
        for tab in AlmanacFilterTab.allCases {
            let tr = NSRect(x: tx, y: 88, width: 176, height: 32)
            tabRects.append((tab, tr))
            let sel = selectedFilter == tab
            let bg = sel ? NSColor(calibratedRed: 0.22, green: 0.56, blue: 0.30, alpha: 0.98) : NSColor(calibratedWhite: 0.18, alpha: 0.92)
            bg.setFill()
            let tp = NSBezierPath(roundedRect: tr, xRadius: 8, yRadius: 8)
            tp.fill()
            let border = sel ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.28, alpha: 1) : NSColor(calibratedWhite: 0.4, alpha: 0.5)
            border.setStroke()
            tp.lineWidth = sel ? 2.0 : 1.0
            tp.stroke()
            drawCenteredText(tab.titleCN, in: tr, font: .boldSystemFont(ofSize: 12.5), color: sel ? .white : NSColor(calibratedWhite: 0.85, alpha: 1))
            tx += 184
        }

        // Left Pane: Plant Card Grid (4 columns × 5 rows = 20 per page)
        let leftPane = NSRect(x: 16, y: 128, width: 416, height: bounds.height - 144)
        NSColor(calibratedRed: 0.15, green: 0.19, blue: 0.16, alpha: 0.96).setFill()
        let lp = NSBezierPath(roundedRect: leftPane, xRadius: 12, yRadius: 12)
        lp.fill()
        NSColor(calibratedWhite: 0.35, alpha: 0.55).setStroke()
        lp.stroke()

        let list = filteredPlants
        let perPage = 20
        let maxPage = max(0, (list.count - 1) / perPage)
        let clampedPage = min(maxPage, max(0, pageOffset))
        let sliceStart = clampedPage * perPage
        let sliceEnd = min(list.count, sliceStart + perPage)
        let pageItems = Array(list[sliceStart..<sliceEnd])

        let cols = 4
        let cardW: CGFloat = 92
        let cardH: CGFloat = 102
        let gapX: CGFloat = 10
        let gapY: CGFloat = 10
        for (i, pSpec) in pageItems.enumerated() {
            let r = i / cols
            let c = i % cols
            let cr = NSRect(
                x: leftPane.minX + 10 + CGFloat(c) * (cardW + gapX),
                y: leftPane.minY + 12 + CGFloat(r) * (cardH + gapY),
                width: cardW,
                height: cardH
            )
            gridItemRects.append((pSpec.id, cr))

            let isDiscovered = engine.discoveredPlantIds.contains(pSpec.id) || engine.trainer.unlockAllUltimateRecipes
            let isSelected = pSpec.id == selectedPlantId
            let cardBG: NSColor = {
                switch pSpec.tier {
                case .ultimate: return NSColor(calibratedRed: 0.28, green: 0.19, blue: 0.08, alpha: 0.96)
                case .tier1, .tier2: return NSColor(calibratedRed: 0.12, green: 0.26, blue: 0.18, alpha: 0.96)
                default: return NSColor(calibratedRed: 0.22, green: 0.22, blue: 0.18, alpha: 0.96)
                }
            }()
            cardBG.setFill()
            let cp = NSBezierPath(roundedRect: cr, xRadius: 9, yRadius: 9)
            cp.fill()

            let borderCol: NSColor = isSelected
                ? NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.28, alpha: 1)
                : (pSpec.tier == .ultimate ? NSColor(calibratedRed: 0.95, green: 0.68, blue: 0.18, alpha: 0.72) : NSColor(calibratedWhite: 0.45, alpha: 0.5))
            borderCol.setStroke()
            cp.lineWidth = isSelected ? 3.0 : 1.4
            cp.stroke()

            if let img = FusionMediaStore.shared.plantImage(id: pSpec.id) {
                img.draw(in: NSRect(x: cr.minX + 14, y: cr.minY + 8, width: cr.width - 28, height: 60), from: .zero, operation: .sourceOver, fraction: isDiscovered ? 1.0 : 0.42, respectFlipped: true, hints: nil)
            }
            drawCenteredText(pSpec.nameCN, in: NSRect(x: cr.minX + 2, y: cr.maxY - 34, width: cr.width - 4, height: 16), font: .boldSystemFont(ofSize: 10.5), color: .white)
            let statusBadge = isDiscovered ? "☀️\(pSpec.sunCost) ✓" : "☀️\(pSpec.sunCost) 待合成"
            drawCenteredText(statusBadge, in: NSRect(x: cr.minX + 2, y: cr.maxY - 17, width: cr.width - 4, height: 14), font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold), color: isDiscovered ? NSColor(calibratedRed: 0.55, green: 1.0, blue: 0.68, alpha: 1) : NSColor(calibratedWhite: 0.68, alpha: 1))
        }

        // Pagination footer if multiple pages
        if maxPage > 0 {
            prevPageRect = NSRect(x: leftPane.minX + 60, y: leftPane.maxY - 34, width: 90, height: 26)
            nextPageRect = NSRect(x: leftPane.maxX - 150, y: leftPane.maxY - 34, width: 90, height: 26)
            NSColor(calibratedWhite: 0.24, alpha: 0.95).setFill()
            NSBezierPath(roundedRect: prevPageRect, xRadius: 6, yRadius: 6).fill()
            NSBezierPath(roundedRect: nextPageRect, xRadius: 6, yRadius: 6).fill()
            drawCenteredText("◀ 上一页", in: prevPageRect, font: .boldSystemFont(ofSize: 11), color: clampedPage > 0 ? .white : .gray)
            drawCenteredText("下一页 ▶", in: nextPageRect, font: .boldSystemFont(ofSize: 11), color: clampedPage < maxPage ? .white : .gray)
            drawCenteredText("\(clampedPage + 1) / \(maxPage + 1)", in: NSRect(x: leftPane.midX - 40, y: leftPane.maxY - 34, width: 80, height: 26), font: .monospacedDigitSystemFont(ofSize: 12, weight: .bold), color: .white)
        } else {
            prevPageRect = .zero
            nextPageRect = .zero
        }

        // Right Pane: Detailed Spec + Visual Synthesis Tree Graph!
        let rightPane = NSRect(x: 446, y: 128, width: bounds.width - 462, height: bounds.height - 144)
        drawRightDetailAndSynthesisTree(in: rightPane, ctx: ctx)
    }

    private func drawRightDetailAndSynthesisTree(in pane: NSRect, ctx: CGContext) {
        NSColor(calibratedRed: 0.14, green: 0.17, blue: 0.15, alpha: 0.98).setFill()
        let rp = NSBezierPath(roundedRect: pane, xRadius: 12, yRadius: 12)
        rp.fill()
        NSColor(calibratedRed: 0.72, green: 0.58, blue: 0.28, alpha: 0.75).setStroke()
        rp.lineWidth = 1.8
        rp.stroke()

        guard let summary = FusionRegistry.buildEvolutionSummary(for: selectedPlantId) else { return }
        let spec = summary.targetPlant
        let media = FusionMediaStore.shared

        // 1. Top Plant Hero Card inside Right Pane
        let heroBox = NSRect(x: pane.minX + 16, y: pane.minY + 14, width: 124, height: 124)
        let heroGlow = spec.tier == .ultimate
            ? NSColor(calibratedRed: 0.34, green: 0.22, blue: 0.06, alpha: 0.95)
            : NSColor(calibratedRed: 0.12, green: 0.28, blue: 0.18, alpha: 0.95)
        heroGlow.setFill()
        let hbp = NSBezierPath(roundedRect: heroBox, xRadius: 14, yRadius: 14)
        hbp.fill()
        let accent = spec.tier == .ultimate ? NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.22, alpha: 1) : NSColor(calibratedRed: 0.32, green: 0.96, blue: 0.56, alpha: 1)
        accent.setStroke()
        hbp.lineWidth = 2.4
        hbp.stroke()

        if let pImg = media.plantImage(id: spec.id) {
            pImg.draw(in: heroBox.insetBy(dx: 10, dy: 10), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: [.interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)])
        }

        let infoX = heroBox.maxX + 16
        drawText("\(spec.nameCN)  (\(spec.nameEN))", at: NSPoint(x: infoX, y: pane.minY + 14), font: .boldSystemFont(ofSize: 20), color: accent)

        let statsLine = "[\(spec.tier.badgeCN)]   ☀️ 成本 \(spec.sunCost)   ❤️ 生命 \(spec.maxHP)   ⚔️ 伤害 \(spec.damage)   ⏱ 间隔 \(String(format: "%.1fs", spec.attackInterval))"
        drawText(statsLine, at: NSPoint(x: infoX, y: pane.minY + 44), font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold), color: NSColor(calibratedRed: 0.90, green: 0.96, blue: 0.88, alpha: 1))

        drawWrappedText(spec.summaryCN, in: NSRect(x: infoX, y: pane.minY + 68, width: pane.maxX - infoX - 16, height: 42), font: .systemFont(ofSize: 12.5, weight: .medium), color: .white)
        drawWrappedText("图鉴轶事：\(spec.loreCN)", in: NSRect(x: infoX, y: pane.minY + 112, width: pane.maxX - infoX - 16, height: 34), font: .systemFont(ofSize: 11.5), color: NSColor(calibratedWhite: 0.75, alpha: 1))

        // 2. Exclusive Odyssey Modifiers Banner (if Ultimate)
        var treeTopY = pane.minY + 152
        if !spec.exclusiveModifierIds.isEmpty {
            let modBox = NSRect(x: pane.minX + 16, y: treeTopY, width: pane.width - 32, height: 64)
            NSColor(calibratedRed: 0.24, green: 0.16, blue: 0.06, alpha: 0.92).setFill()
            let mp = NSBezierPath(roundedRect: modBox, xRadius: 10, yRadius: 10)
            mp.fill()
            NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.22, alpha: 0.85).setStroke()
            mp.lineWidth = 1.5
            mp.stroke()

            let mods = spec.exclusiveModifierIds.compactMap { ZombieAndStageCatalog.modifiersById[$0] }
            for (idx, m) in mods.prefix(2).enumerated() {
                let my = modBox.minY + 7 + CGFloat(idx) * 26
                drawText("✦ 专属词条 \(m.nameCN)：\(m.descriptionCN)", at: NSPoint(x: modBox.minX + 12, y: my), font: .systemFont(ofSize: 11.5, weight: .semibold), color: NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.52, alpha: 1))
            }
            treeTopY += 74
        }

        // 3. Visual Tree Graph Canvas (上游合成配方树 DAG)
        let treeHeight: CGFloat = pane.maxY - treeTopY - 102
        let treeBox = NSRect(x: pane.minX + 16, y: treeTopY, width: pane.width - 32, height: treeHeight)
        NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.10, alpha: 0.96).setFill()
        let tbp = NSBezierPath(roundedRect: treeBox, xRadius: 12, yRadius: 12)
        tbp.fill()
        NSColor(calibratedWhite: 0.30, alpha: 0.6).setStroke()
        tbp.stroke()

        drawText("🌿 树状合成路径图谱（点击任意父节点或下游节点跳转查看）", at: NSPoint(x: treeBox.minX + 12, y: treeBox.minY + 8), font: .boldSystemFont(ofSize: 12.5), color: NSColor(calibratedRed: 0.62, green: 0.96, blue: 0.72, alpha: 1))

        let plotArea = NSRect(x: treeBox.minX + 14, y: treeBox.minY + 32, width: treeBox.width - 28, height: treeBox.height - 40)
        drawRecipeTreeRecursive(node: summary.upstreamTree, in: plotArea, ctx: ctx, isRoot: true)

        // 4. Downstream Evolutions Strip (作为底材可继续融合出的高阶/究极植物)
        let downBox = NSRect(x: pane.minX + 16, y: pane.maxY - 88, width: pane.width - 32, height: 76)
        NSColor(calibratedRed: 0.12, green: 0.19, blue: 0.15, alpha: 0.95).setFill()
        let dbp = NSBezierPath(roundedRect: downBox, xRadius: 10, yRadius: 10)
        dbp.fill()
        NSColor(calibratedRed: 0.32, green: 0.88, blue: 0.52, alpha: 0.65).setStroke()
        dbp.stroke()

        drawText("⚡ 可继续叠种进化分支（共 \(summary.downstreamRecipesFromTarget.count) 条）：", at: NSPoint(x: downBox.minX + 12, y: downBox.minY + 7), font: .boldSystemFont(ofSize: 12), color: NSColor(calibratedRed: 0.55, green: 1.0, blue: 0.70, alpha: 1))

        if summary.downstreamRecipesFromTarget.isEmpty {
            drawText("当前植物已达该融合分支最高究极形态（或可通过特定催化卡双向切换亚种）。", at: NSPoint(x: downBox.minX + 14, y: downBox.minY + 36), font: .systemFont(ofSize: 12), color: NSColor(calibratedWhite: 0.78, alpha: 1))
        } else {
            var uniqueResults: [FusionRecipe] = []
            var seen = Set<String>()
            for r in summary.downstreamRecipesFromTarget where !seen.contains(r.resultId) {
                seen.insert(r.resultId)
                uniqueResults.append(r)
            }
            var dx = downBox.minX + 12
            for r in uniqueResults.prefix(4) {
                let partnerId = (r.firstId == spec.id) ? r.secondId : r.firstId
                let partnerName = PlantCatalog.byId[partnerId]?.nameCN ?? partnerId
                let resSpec = PlantCatalog.byId[r.resultId]
                let resName = resSpec?.nameCN ?? r.resultId
                let chipRect = NSRect(x: dx, y: downBox.minY + 28, width: 152, height: 40)
                treeNodeRects.append((r.resultId, chipRect))

                let isUlt = resSpec?.tier == .ultimate
                let chipBG = isUlt ? NSColor(calibratedRed: 0.32, green: 0.22, blue: 0.08, alpha: 0.96) : NSColor(calibratedWhite: 0.20, alpha: 0.96)
                chipBG.setFill()
                let cp = NSBezierPath(roundedRect: chipRect, xRadius: 8, yRadius: 8)
                cp.fill()
                (isUlt ? NSColor.systemYellow : NSColor(calibratedRed: 0.35, green: 0.92, blue: 0.55, alpha: 0.8)).setStroke()
                cp.stroke()

                if let im = media.plantImage(id: r.resultId) {
                    im.draw(in: NSRect(x: chipRect.minX + 4, y: chipRect.minY + 4, width: 32, height: 32), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
                }
                drawText("+ \(partnerName)", at: NSPoint(x: chipRect.minX + 38, y: chipRect.minY + 4), font: .systemFont(ofSize: 10, weight: .medium), color: NSColor(calibratedWhite: 0.82, alpha: 1))
                drawText("➔ \(resName)", at: NSPoint(x: chipRect.minX + 38, y: chipRect.minY + 20), font: .boldSystemFont(ofSize: 11), color: isUlt ? .systemYellow : .white)
                dx += 158
            }
        }
    }

    private func drawRecipeTreeRecursive(node: RecipeTreeNode, in area: NSRect, ctx: CGContext, isRoot: Bool) {
        let maxDepth = computeDepth(node)
        if maxDepth == 1 {
            // Base plant with no upstream parents
            let box = NSRect(x: area.midX - 95, y: area.midY - 34, width: 190, height: 68)
            drawSingleTreeNode(plantId: node.plantId, rect: box, highlight: true)
            drawCenteredText("基础底材植物（可直接选卡种植）", in: NSRect(x: area.minX, y: box.maxY + 8, width: area.width, height: 20), font: .systemFont(ofSize: 12), color: NSColor(calibratedWhite: 0.72, alpha: 1))
            return
        }

        // Layout horizontally from Left (Base Ingredients) -> Middle (Tier 1/2) -> Right (Target Fusion)!
        func placeSubtree(_ current: RecipeTreeNode, colLevel: Int, totalCols: Int, ySlice: NSRect) -> NSPoint {
            let colW = area.width / CGFloat(totalCols)
            let nodeW: CGFloat = min(154, colW - 22)
            let nodeH: CGFloat = 54
            let cx = area.minX + (CGFloat(colLevel) + 0.5) * colW
            let cy = ySlice.midY
            let nodeRect = NSRect(x: cx - nodeW * 0.5, y: cy - nodeH * 0.5, width: nodeW, height: nodeH)

            if current.parents.count == 2 {
                let halfH = ySlice.height * 0.5
                let topSlice = NSRect(x: ySlice.minX, y: ySlice.minY, width: ySlice.width, height: halfH)
                let botSlice = NSRect(x: ySlice.minX, y: ySlice.minY + halfH, width: ySlice.width, height: halfH)
                let p1Anchor = placeSubtree(current.parents[0], colLevel: colLevel - 1, totalCols: totalCols, ySlice: topSlice)
                let p2Anchor = placeSubtree(current.parents[1], colLevel: colLevel - 1, totalCols: totalCols, ySlice: botSlice)

                let leftAttach = NSPoint(x: nodeRect.minX, y: nodeRect.midY)
                let edgeColor = current.tier == .ultimate
                    ? NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.24, alpha: 0.92)
                    : NSColor(calibratedRed: 0.28, green: 0.95, blue: 0.56, alpha: 0.88)
                drawBezierConnector(from: p1Anchor, to: leftAttach, color: edgeColor)
                drawBezierConnector(from: p2Anchor, to: leftAttach, color: edgeColor)

                // Draw '+' join badge at midpoint
                let joinPt = NSPoint(x: (p1Anchor.x + leftAttach.x) * 0.5 - 10, y: cy - 10)
                let joinRect = NSRect(origin: joinPt, size: NSSize(width: 20, height: 20))
                NSColor(calibratedRed: 0.18, green: 0.36, blue: 0.22, alpha: 1.0).setFill()
                NSBezierPath(ovalIn: joinRect).fill()
                edgeColor.setStroke()
                NSBezierPath(ovalIn: joinRect).stroke()
                drawCenteredText("+", in: joinRect, font: .boldSystemFont(ofSize: 13), color: .white)
            }

            drawSingleTreeNode(plantId: current.plantId, rect: nodeRect, highlight: colLevel == totalCols - 1)
            return NSPoint(x: nodeRect.maxX, y: nodeRect.midY)
        }

        let cols = min(3, max(2, maxDepth))
        _ = placeSubtree(node, colLevel: cols - 1, totalCols: cols, ySlice: area)
    }

    private func computeDepth(_ node: RecipeTreeNode) -> Int {
        if node.parents.isEmpty { return 1 }
        return 1 + (node.parents.map { computeDepth($0) }.max() ?? 0)
    }

    private func drawBezierConnector(from p0: NSPoint, to p1: NSPoint, color: NSColor) {
        let path = NSBezierPath()
        path.move(to: p0)
        let midX = (p0.x + p1.x) * 0.5
        path.curve(to: p1, controlPoint1: NSPoint(x: midX, y: p0.y), controlPoint2: NSPoint(x: midX, y: p1.y))
        color.setStroke()
        path.lineWidth = 2.4
        path.stroke()
    }

    private func drawSingleTreeNode(plantId: String, rect: NSRect, highlight: Bool) {
        treeNodeRects.append((plantId, rect))
        let spec = PlantCatalog.byId[plantId]
        let isUlt = spec?.tier == .ultimate
        let bg = highlight
            ? (isUlt ? NSColor(calibratedRed: 0.36, green: 0.24, blue: 0.06, alpha: 0.98) : NSColor(calibratedRed: 0.16, green: 0.36, blue: 0.22, alpha: 0.98))
            : NSColor(calibratedWhite: 0.18, alpha: 0.96)
        bg.setFill()
        let p = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        p.fill()
        let stroke = isUlt
            ? NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.22, alpha: 1)
            : (highlight ? NSColor(calibratedRed: 0.35, green: 1.0, blue: 0.58, alpha: 1) : NSColor(calibratedWhite: 0.55, alpha: 0.75))
        stroke.setStroke()
        p.lineWidth = highlight ? 2.6 : 1.5
        p.stroke()

        if let img = FusionMediaStore.shared.plantImage(id: plantId) {
            img.draw(in: NSRect(x: rect.minX + 6, y: rect.minY + 6, width: 42, height: 42), from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        }
        let name = spec?.nameCN ?? plantId
        let cost = spec?.sunCost ?? 0
        drawText(name, at: NSPoint(x: rect.minX + 52, y: rect.minY + 9), font: .boldSystemFont(ofSize: 11.5), color: isUlt ? .systemYellow : .white)
        drawText("☀️ \(cost) · \(spec?.tier.badgeCN ?? "")", at: NSPoint(x: rect.minX + 52, y: rect.minY + 28), font: .systemFont(ofSize: 10), color: NSColor(calibratedWhite: 0.80, alpha: 1))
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

    private func drawWrappedText(_ text: String, in rect: NSRect, font: NSFont, color: NSColor) {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        style.lineSpacing = 2
        (text as NSString).draw(in: rect, withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    }
}

@MainActor
public final class AlmanacWindowController: NSWindowController {
    public let almanacView: AlmanacTreeView

    public init(engine: BattleEngine) {
        let view = AlmanacTreeView(engine: engine)
        self.almanacView = view
        let panel = NSPanel(
            contentRect: NSRect(x: 160, y: 140, width: 1140, height: 740),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: true
        )
        panel.title = "植物大战僵尸：融合版 — 融合配方图鉴与树状查询"
        panel.isFloatingPanel = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = view
        super.init(window: panel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func presentFocusing(plantId: String?) {
        if let pid = plantId {
            almanacView.focusOnPlant(pid)
        }
        almanacView.needsDisplay = true
        window?.makeKeyAndOrderFront(nil)
    }
}
