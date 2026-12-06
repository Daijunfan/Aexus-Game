import Foundation
import CoreGraphics
import CoreText
import TempleCore
import TempleLevels

// MARK: - M3 EXCLUSIVE FILE: Sources/TempleRenderer/TempleUIRendererAndIcon.swift
// Authentic 1:1 Visual Remake of Fireboy & Watergirl 1: The Forest Temple (Oslo Albet)
// Covers:
// 1. Title Sanctuary Screen (`renderTitleScreen`) — Dual-tier elemental doorway gallery, flame/ice carved logo with diamond 'i', Roman small-caps gold title, guardian heroes & stone PLAY plaque.
// 2. 32-Node Branching Temple Map (`renderTempleMapScreen`) — Olive-ochre temple wall, seamless recessed dark-brown stone channels, energized golden conduits, Point-Top Hexagon / Equilateral Triangle / 5-Vertex Brilliant Cut-Diamond silhouettes, slate-grey locked facets, golden frontier 'NEW!' & faceted gem ranks, sculpted '< BACK' chevron.
// 3. In-Game Top Vine-Wrapped Inverted-Trapezoid Timer HUD (`renderInGameHUDAndOverlays`) — Zero playfield obstruction, lush temple vine & leaves, golden Roman serif MM:SS & clean '||' pause glyph.
// 4. Carved Olive-Gold Stone Tablets (`.victory`, `.gameOver`, `.paused`) — Chamfered ancient stone reliefs, brilliant-cut rank diamond award, and 1:1 hit-tested stone buttons.
// 5. Compatibility AppIcon (`renderAppIcon(in:pixelSize:)`) — Full-bleed macOS squircle temple archway emblem.

public enum TempleUIRenderer {

    // MARK: - Canonical Hit-Test Rectangles (1280 x 900 Y-Up Coordinates)

    private enum Layout {
        // Title Screen
        static let titlePlayButton = Rect2D(x: 510, y: 118, width: 260, height: 74)
        static let titleMusicButton = Rect2D(x: 34, y: 28, width: 52, height: 52)
        static let titleSFXButton = Rect2D(x: 98, y: 28, width: 52, height: 52)

        // Temple Map Screen
        static let mapBackButton = Rect2D(x: 32, y: 22, width: 196, height: 58)
        static let mapEnterChamberButton = Rect2D(x: 966, y: 52, width: 282, height: 36)
        static let mapPracticeToggleButton = Rect2D(x: 966, y: 16, width: 282, height: 30)
        static let mapNodeHitSize: Double = 54.0 // <= 64.0 so Tab-cycle skips individual nodes while mouse click is generous

        // In-Game HUD (nested cleanly within Row 27 ceiling stone border y: 864..896)
        static let hudMusicButton = Rect2D(x: 1152, y: 862, width: 34, height: 32)
        static let hudRestartButton = Rect2D(x: 1192, y: 862, width: 34, height: 32)
        static let hudPauseButton = Rect2D(x: 1232, y: 860, width: 38, height: 34)

        // Victory Stone Tablet
        static let victoryTablet = Rect2D(x: 290, y: 136, width: 700, height: 628)
        static let victoryMapButton = Rect2D(x: 330, y: 168, width: 190, height: 54)
        static let victoryRetryButton = Rect2D(x: 540, y: 168, width: 190, height: 54)
        static let victoryNextButton = Rect2D(x: 750, y: 168, width: 200, height: 54)

        // Game Over Stone Tablet
        static let gameOverTablet = Rect2D(x: 330, y: 206, width: 620, height: 488)
        static let gameOverMapButton = Rect2D(x: 374, y: 242, width: 244, height: 56)
        static let gameOverRetryButton = Rect2D(x: 662, y: 242, width: 244, height: 56)

        // Pause Stone Tablet (3x2 grid aligned with TempleWindowController spatial/grid navigation)
        static let pauseTablet = Rect2D(x: 320, y: 148, width: 640, height: 604)
        static let pauseResumeButton = Rect2D(x: 362, y: 548, width: 266, height: 52)
        static let pauseRestartButton = Rect2D(x: 652, y: 548, width: 266, height: 52)
        static let pauseMusicButton = Rect2D(x: 362, y: 482, width: 266, height: 52)
        static let pauseSFXButton = Rect2D(x: 652, y: 482, width: 266, height: 52)
        static let pauseGhostButton = Rect2D(x: 362, y: 416, width: 266, height: 52)
        static let pauseMapButton = Rect2D(x: 652, y: 416, width: 266, height: 52)
    }

    // MARK: - 1. Public Entry Point: Title Screen (`.title`)

    public static func renderTitleScreen(in ctx: CGContext, presentation: AppPresentationState) {
        let t = presentation.animationTime
        ctx.saveGState()

        // 1. Warm Olive-Ochre Multi-Tier Sanctuary Gallery & Alternating Elemental Doors
        drawTitleSanctuaryGallery(in: ctx, animationTime: t)

        // 2. Curved Sunlit Temple Floor & Diagonal Volumetric Skylight Beams
        drawTitleSanctuaryFloorAndBeams(in: ctx, animationTime: t)

        // 3. Guardian Fireboy & Watergirl Standing on the Temple Floor
        drawTitleGuardianHeroes(in: ctx, animationTime: t)

        // 4. Authentic Carved Logo: FIREBOY & WATERGIRL (diamond 'i') / IN / THE FOREST TEMPLE
        drawAuthenticForestTempleLogo(in: ctx, animationTime: t)

        // 5. Central Sculpted Stone PLAY Plaque & Bottom-Left Audio Icon Medallions
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.titlePlayButton,
            title: "PLAY",
            fontSize: 38,
            isPrimaryGold: true,
            isHovered: presentation.hoveredAction == .startGame,
            animationTime: t
        )

        drawAudioIconMedallion(
            in: ctx,
            rect: Layout.titleMusicButton,
            isMusicNote: true,
            isEnabled: presentation.musicEnabled,
            isHovered: presentation.hoveredAction == .toggleMusic
        )
        drawAudioIconMedallion(
            in: ctx,
            rect: Layout.titleSFXButton,
            isMusicNote: false,
            isEnabled: presentation.sfxEnabled,
            isHovered: presentation.hoveredAction == .toggleSFX
        )

        ctx.restoreGState()
    }

    // MARK: - 2. Public Entry Point: 32-Node Branching Temple Map (`.templeMap`)

    public static func renderTempleMapScreen(in ctx: CGContext, presentation: AppPresentationState) {
        let t = presentation.animationTime
        ctx.saveGState()

        // 1. Authentic Warm Olive-Brown Ancient Temple Stone Wall Backdrop (Zero bulky top/bottom bars, 1:1 steam_official_06.jpg)
        drawTempleMapStoneBackdrop(in: ctx, animationTime: t)

        let nodes = TempleLevelRegistry.mapNodes
        let nodeByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.levelID, $0) })
        let baseRadius = computeAdaptiveMapNodeRadius(nodes: nodes)

        // Identify newly unlocked frontier levels (up to 4) for classic "NEW!" golden callout
        var unlockedSet: Set<Int> = []
        var completedSet: Set<Int> = []
        for n in nodes {
            let isCleared = presentation.progressByLevel[n.levelID]?.completed == true
            if isCleared {
                completedSet.insert(n.levelID)
            }
            let isUnl = TempleLevelRegistry.isLevelUnlocked(
                levelID: n.levelID,
                progress: presentation.progressByLevel,
                unlockAllPractice: presentation.unlockAllPractice
            )
            if isUnl {
                unlockedSet.insert(n.levelID)
            }
        }

        // 3. Unified Dark-Brown Recessed Stone Channel & Bezel Layer (Seamless continuous stone carving)
        drawUnifiedMapStoneChannelsAndBezels(
            in: ctx,
            nodes: nodes,
            nodeByID: nodeByID,
            completedSet: completedSet,
            unlockedSet: unlockedSet,
            unlockAllPractice: presentation.unlockAllPractice,
            baseRadius: baseRadius,
            animationTime: t
        )

        // 4. Individual Node Faceted Interiors, Golden Unlocked Frames, Rank Gems & Crisp Numerals
        let frontierNewIDs: [Int] = {
            guard !presentation.unlockAllPractice else { return [] }
            let candidates = nodes
                .map(\.levelID)
                .filter { unlockedSet.contains($0) && !completedSet.contains($0) && $0 > 1 }
                .sorted()
            return Array(candidates.prefix(3))
        }()

        for node in nodes {
            let levelSpec = TempleLevelRegistry.level(id: node.levelID)
            let record = presentation.progressByLevel[node.levelID]
            let isCompleted = completedSet.contains(node.levelID)
            let isUnlocked = unlockedSet.contains(node.levelID)
            let isSelected = (presentation.selectedLevelID == node.levelID)
            let isHovered = (presentation.hoveredLevelID == node.levelID)
                || (presentation.hoveredAction == .selectLevel(node.levelID))

            drawTempleMapNodeInteriorAndBadge(
                in: ctx,
                node: node,
                category: levelSpec.category,
                rank: record?.bestRank ?? .none,
                isUnlocked: isUnlocked,
                isCompleted: isCompleted,
                isSelected: isSelected,
                isHovered: isHovered,
                showNewCallout: frontierNewIDs.first == node.levelID,
                newCalloutOffset: bestNewCalloutOffset(for: node, nodes: nodes, nodeByID: nodeByID, bezelRadius: baseRadius + 5.2),
                baseRadius: baseRadius,
                animationTime: t
            )
        }

        // 5. Bottom-Left Sculpted Golden '< BACK' Chevron & Text (1:1 Original Match)
        drawClassicBackChevronButton(
            in: ctx,
            rect: Layout.mapBackButton,
            isHovered: presentation.hoveredAction == .backToTitle,
            animationTime: t
        )

        // 6. Bottom-Right Low-Intrusion Selected Chamber & Practice Controls
        drawMapCornerChamberControls(
            in: ctx,
            presentation: presentation,
            unlockedSet: unlockedSet,
            completedSet: completedSet,
            animationTime: t
        )

        ctx.restoreGState()
    }

    // MARK: - 3. Public Entry Point: In-Game HUD & Stone Tablet Overlays

    public static func renderInGameHUDAndOverlays(
        in ctx: CGContext,
        world: TempleWorld,
        presentation: AppPresentationState
    ) {
        ctx.saveGState()

        // Always draw the compact vine-wrapped ceiling stone timer plaque & corner controls
        drawVineWrappedTimerHUD(in: ctx, world: world, presentation: presentation)

        switch presentation.screenMode {
        case .playing:
            break
        case .paused(let levelID):
            drawPauseStoneTablet(in: ctx, levelID: levelID, world: world, presentation: presentation)
        case .victory(let levelID):
            drawVictoryStoneTablet(in: ctx, levelID: levelID, world: world, presentation: presentation)
        case .gameOver(let levelID):
            drawGameOverStoneTablet(in: ctx, levelID: levelID, world: world, presentation: presentation)
        case .title, .templeMap:
            break
        }

        ctx.restoreGState()
    }

    // MARK: - 4. Public Entry Point: 1:1 Logical Hit-Testing Regions (`1280 x 900` Y-Up)

    public static func hitRegions(for presentation: AppPresentationState) -> [UIHitRegion] {
        switch presentation.screenMode {
        case .title:
            return [
                UIHitRegion(rect: Layout.titlePlayButton, action: .startGame, label: "Play"),
                UIHitRegion(rect: Layout.titleMusicButton, action: .toggleMusic, label: "Toggle Music"),
                UIHitRegion(rect: Layout.titleSFXButton, action: .toggleSFX, label: "Toggle SFX")
            ]

        case .templeMap:
            var regions: [UIHitRegion] = [
                UIHitRegion(rect: Layout.mapBackButton, action: .backToTitle, label: "Back to Title"),
                UIHitRegion(rect: Layout.mapPracticeToggleButton, action: .toggleUnlockAllPractice, label: "Practice Mode"),
                UIHitRegion(
                    rect: Layout.mapEnterChamberButton,
                    action: .selectLevel(max(1, min(32, presentation.selectedLevelID))),
                    label: "Enter Selected Chamber"
                )
            ]
            let half = Layout.mapNodeHitSize * 0.5
            for node in TempleLevelRegistry.mapNodes {
                let r = Rect2D(
                    x: node.mapPosition.x - half,
                    y: node.mapPosition.y - half,
                    width: Layout.mapNodeHitSize,
                    height: Layout.mapNodeHitSize
                )
                regions.append(
                    UIHitRegion(
                        rect: r,
                        action: .selectLevel(node.levelID),
                        label: "Chamber \(node.levelID)"
                    )
                )
            }
            return regions

        case .playing:
            return [
                UIHitRegion(rect: Layout.hudMusicButton, action: .toggleMusic, label: "Toggle Music"),
                UIHitRegion(rect: Layout.hudRestartButton, action: .restartLevel, label: "Restart Chamber"),
                UIHitRegion(rect: Layout.hudPauseButton, action: .pauseGame, label: "Pause Game")
            ]

        case .paused:
            return [
                UIHitRegion(rect: Layout.pauseResumeButton, action: .resumeGame, label: "Resume"),
                UIHitRegion(rect: Layout.pauseRestartButton, action: .restartLevel, label: "Restart"),
                UIHitRegion(rect: Layout.pauseMusicButton, action: .toggleMusic, label: "Music"),
                UIHitRegion(rect: Layout.pauseSFXButton, action: .toggleSFX, label: "Sound FX"),
                UIHitRegion(rect: Layout.pauseGhostButton, action: .toggleGhost, label: "Ghost Twin"),
                UIHitRegion(rect: Layout.pauseMapButton, action: .returnToMap, label: "Temple Map")
            ]

        case .victory:
            return [
                UIHitRegion(rect: Layout.victoryMapButton, action: .returnToMap, label: "Temple Map"),
                UIHitRegion(rect: Layout.victoryRetryButton, action: .restartLevel, label: "Retry"),
                UIHitRegion(rect: Layout.victoryNextButton, action: .nextLevel, label: "Continue")
            ]

        case .gameOver:
            return [
                UIHitRegion(rect: Layout.gameOverMapButton, action: .returnToMap, label: "Temple Map"),
                UIHitRegion(rect: Layout.gameOverRetryButton, action: .restartLevel, label: "Try Again")
            ]
        }
    }

    // MARK: - 5. Public Entry Point: Compatibility Flagship AppIcon (`renderAppIcon`)

    public static func renderAppIcon(in ctx: CGContext, pixelSize: Double) {
        TempleMasterAppIcon.render(in: ctx, pixelSize: pixelSize)
    }

    // MARK: - Title Screen Sub-Renderers

    private static func drawTitleSanctuaryGallery(in ctx: CGContext, animationTime: Double) {
        let full = CGRect(x: 0, y: 0, width: 1280, height: 900)
        drawVerticalGradient(
            in: ctx,
            rect: full,
            top: srgb(0.33, 0.29, 0.13),
            mid: srgb(0.36, 0.32, 0.15),
            bottom: srgb(0.24, 0.21, 0.09)
        )

        // Horizontal ancient stone courses with staggered vertical mortar seams
        let courseHeights: [CGFloat] = [228, 300, 372, 446, 534, 622, 712, 804, 900]
        var prevY: CGFloat = 228
        for (idx, topY) in courseHeights.enumerated() {
            let band = CGRect(x: 0, y: prevY, width: 1280, height: topY - prevY)
            let shade = (idx % 2 == 0) ? CGFloat(0.015) : CGFloat(-0.012)
            ctx.setFillColor(srgb(0.35 + shade, 0.31 + shade, 0.14 + shade * 0.5, 0.55))
            ctx.fill(band)

            // Mortar groove + warm bevel lip
            ctx.setStrokeColor(srgb(0.14, 0.12, 0.05, 0.85))
            ctx.setLineWidth(2.4)
            ctx.move(to: CGPoint(x: 0, y: topY))
            ctx.addLine(to: CGPoint(x: 1280, y: topY))
            ctx.strokePath()

            ctx.setStrokeColor(srgb(0.49, 0.44, 0.22, 0.36))
            ctx.setLineWidth(1.2)
            ctx.move(to: CGPoint(x: 0, y: topY - 2.0))
            ctx.addLine(to: CGPoint(x: 1280, y: topY - 2.0))
            ctx.strokePath()

            let step: CGFloat = 160
            let offset: CGFloat = (idx % 2 == 0) ? 42 : 122
            var x = offset
            while x < 1280 {
                ctx.setStrokeColor(srgb(0.16, 0.14, 0.06, 0.62))
                ctx.setLineWidth(2.0)
                ctx.move(to: CGPoint(x: x, y: prevY))
                ctx.addLine(to: CGPoint(x: x, y: topY))
                ctx.strokePath()
                x += step
            }
            prevY = topY
        }

        // Upper Balcony Ledge (`y: 640..660`) & 5 Alternating Elemental Sanctuary Doors (`♂` / `♀`)
        let doorCentersX: [CGFloat] = [184, 412, 640, 868, 1096]
        for (idx, cx) in doorCentersX.enumerated() {
            let isFireUpper = (idx % 2 == 0) // Fire, Water, Fire, Water, Fire (exact Steam header pattern!)
            drawSanctuaryBackgroundDoor(
                in: ctx,
                bottomCenter: CGPoint(x: cx, y: 660),
                width: 118,
                height: 220,
                isFireGlyph: isFireUpper,
                glyphVerticalRatio: 0.56,
                animationTime: animationTime
            )

            let isFireLower = !isFireUpper // Water, Fire, Water, Fire, Water on lower gallery!
            drawSanctuaryBackgroundDoor(
                in: ctx,
                bottomCenter: CGPoint(x: cx, y: 230),
                width: 118,
                height: 196,
                isFireGlyph: isFireLower,
                glyphVerticalRatio: 0.44,
                animationTime: animationTime
            )
        }

        // Sculpted stone balcony cornice between upper gallery and title entablature
        let upperLedge = CGRect(x: 0, y: 640, width: 1280, height: 20)
        drawVerticalGradient(
            in: ctx,
            rect: upperLedge,
            top: srgb(0.46, 0.41, 0.20),
            mid: srgb(0.35, 0.31, 0.14),
            bottom: srgb(0.20, 0.17, 0.07)
        )
        ctx.setStrokeColor(srgb(0.10, 0.08, 0.03, 0.92))
        ctx.setLineWidth(2.6)
        ctx.stroke(upperLedge)

        // Mid-wall solid stone entablature behind the title logo (`y: 426..640`) for crisp readability
        let entablature = CGRect(x: 0, y: 426, width: 1280, height: 214)
        drawVerticalGradient(
            in: ctx,
            rect: entablature,
            top: srgb(0.33, 0.29, 0.13, 0.94),
            mid: srgb(0.37, 0.33, 0.15, 0.94),
            bottom: srgb(0.28, 0.25, 0.11, 0.96)
        )
        ctx.setStrokeColor(srgb(0.12, 0.10, 0.04, 0.90))
        ctx.setLineWidth(2.6)
        ctx.move(to: CGPoint(x: 0, y: 530))
        ctx.addLine(to: CGPoint(x: 1280, y: 530))
        ctx.move(to: CGPoint(x: 0, y: 426))
        ctx.addLine(to: CGPoint(x: 1280, y: 426))
        ctx.strokePath()

        // Outer vignette framing the temple chamber
        drawEdgeVignette(in: ctx, rect: full, maxAlpha: 0.52)
    }

    private static func drawSanctuaryBackgroundDoor(
        in ctx: CGContext,
        bottomCenter: CGPoint,
        width: CGFloat,
        height: CGFloat,
        isFireGlyph: Bool,
        glyphVerticalRatio: CGFloat,
        animationTime: Double
    ) {
        let outer = CGRect(x: bottomCenter.x - width * 0.5, y: bottomCenter.y, width: width, height: height)
        let inner = outer.insetBy(dx: 14, dy: 12)
        let innerPanel = CGRect(x: inner.minX, y: outer.minY, width: inner.width, height: height - 14)

        // Outer carved stone jambs & lintel
        drawVerticalGradient(
            in: ctx,
            rect: outer,
            top: srgb(0.47, 0.42, 0.21),
            mid: srgb(0.39, 0.35, 0.17),
            bottom: srgb(0.30, 0.26, 0.12)
        )
        ctx.setStrokeColor(srgb(0.08, 0.07, 0.02, 0.95))
        ctx.setLineWidth(3.0)
        ctx.stroke(outer)

        // Recessed stone door slab
        drawVerticalGradient(
            in: ctx,
            rect: innerPanel,
            top: srgb(0.36, 0.32, 0.16),
            mid: srgb(0.41, 0.36, 0.18),
            bottom: srgb(0.31, 0.27, 0.13)
        )
        ctx.setStrokeColor(srgb(0.08, 0.07, 0.02, 0.95))
        ctx.setLineWidth(2.6)
        ctx.stroke(innerPanel)

        // Glowing Mars (♂ Fire) or Venus (♀ Water) elemental symbol on door slab
        let pulse = 0.86 + 0.14 * CGFloat(sin(animationTime * 2.4 + (isFireGlyph ? 0.0 : 1.7)))
        let symCenter = CGPoint(x: innerPanel.midX, y: innerPanel.minY + innerPanel.height * glyphVerticalRatio)
        let glowColor = isFireGlyph
            ? srgb(1.00, 0.24, 0.06, 0.30 * pulse)
            : srgb(0.18, 0.82, 1.00, 0.30 * pulse)
        drawRadialGlow(in: ctx, center: symCenter, radius: 34, innerColor: glowColor, outerColor: srgb(0, 0, 0, 0))

        ctx.saveGState()
        let runeColor = isFireGlyph
            ? srgb(0.98, 0.16, 0.06, 0.95 * pulse)
            : srgb(0.24, 0.84, 1.00, 0.95 * pulse)
        ctx.setStrokeColor(runeColor)
        ctx.setLineWidth(5.2)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let r: CGFloat = 13.5
        if isFireGlyph {
            let c = CGPoint(x: symCenter.x - 4, y: symCenter.y - 4)
            ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            let p1 = CGPoint(x: c.x + r * 0.72, y: c.y + r * 0.72)
            let p2 = CGPoint(x: c.x + r + 13, y: c.y + r + 13)
            ctx.move(to: p1)
            ctx.addLine(to: p2)
            ctx.move(to: CGPoint(x: p2.x - 11, y: p2.y))
            ctx.addLine(to: p2)
            ctx.addLine(to: CGPoint(x: p2.x, y: p2.y - 11))
            ctx.strokePath()
        } else {
            let c = CGPoint(x: symCenter.x, y: symCenter.y + 7)
            ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.move(to: CGPoint(x: c.x, y: c.y - r))
            ctx.addLine(to: CGPoint(x: c.x, y: c.y - r - 20))
            ctx.move(to: CGPoint(x: c.x - 10, y: c.y - r - 10))
            ctx.addLine(to: CGPoint(x: c.x + 10, y: c.y - r - 10))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawTitleSanctuaryFloorAndBeams(in ctx: CGContext, animationTime: Double) {
        // Diagonal warm golden skylight beams from ceiling
        ctx.saveGState()
        let beamSpecs: [(topX: CGFloat, botX: CGFloat, width: CGFloat, alpha: CGFloat)] = [
            (470, 360, 170, 0.085),
            (640, 640, 240, 0.105),
            (810, 920, 170, 0.085)
        ]
        for b in beamSpecs {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: b.topX - b.width * 0.42, y: 900))
            p.addLine(to: CGPoint(x: b.topX + b.width * 0.42, y: 900))
            p.addLine(to: CGPoint(x: b.botX + b.width * 0.85, y: 120))
            p.addLine(to: CGPoint(x: b.botX - b.width * 0.85, y: 120))
            p.closeSubpath()
            ctx.saveGState()
            ctx.addPath(p)
            ctx.clip()
            drawVerticalGradient(
                in: ctx,
                rect: CGRect(x: 0, y: 120, width: 1280, height: 780),
                top: srgb(1.00, 0.90, 0.48, b.alpha),
                mid: srgb(1.00, 0.84, 0.34, b.alpha * 0.55),
                bottom: srgb(1.00, 0.78, 0.24, 0.0)
            )
            ctx.restoreGState()
        }
        ctx.restoreGState()

        // Gently arched ancient stone sanctuary floor (`y: 0..246`) matching steam_header.jpg
        let floorPath = CGMutablePath()
        floorPath.move(to: CGPoint(x: 0, y: 0))
        floorPath.addLine(to: CGPoint(x: 0, y: 214))
        floorPath.addQuadCurve(to: CGPoint(x: 1280, y: 214), control: CGPoint(x: 640, y: 258))
        floorPath.addLine(to: CGPoint(x: 1280, y: 0))
        floorPath.closeSubpath()

        ctx.saveGState()
        ctx.addPath(floorPath)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: 1280, height: 258),
            top: srgb(0.46, 0.41, 0.22),
            mid: srgb(0.38, 0.34, 0.18),
            bottom: srgb(0.22, 0.19, 0.09)
        )

        // Subtle perspective flagstone joints
        ctx.setStrokeColor(srgb(0.16, 0.14, 0.06, 0.45))
        ctx.setLineWidth(2.0)
        for i in -4...4 where i != 0 {
            let topX = 640 + CGFloat(i) * 128
            let botX = 640 + CGFloat(i) * 196
            ctx.move(to: CGPoint(x: topX, y: 240))
            ctx.addLine(to: CGPoint(x: botX, y: 0))
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Crisp dark stone threshold seam along curved floor rim
        let rimPath = CGMutablePath()
        rimPath.move(to: CGPoint(x: 0, y: 214))
        rimPath.addQuadCurve(to: CGPoint(x: 1280, y: 214), control: CGPoint(x: 640, y: 258))
        ctx.addPath(rimPath)
        ctx.setStrokeColor(srgb(0.08, 0.07, 0.02, 0.95))
        ctx.setLineWidth(4.2)
        ctx.strokePath()

        let hiRim = CGMutablePath()
        hiRim.move(to: CGPoint(x: 0, y: 210))
        hiRim.addQuadCurve(to: CGPoint(x: 1280, y: 210), control: CGPoint(x: 640, y: 254))
        ctx.addPath(hiRim)
        ctx.setStrokeColor(srgb(0.62, 0.56, 0.31, 0.45))
        ctx.setLineWidth(1.8)
        ctx.strokePath()

        // Drifting golden temple dust motes
        for i in 0..<18 {
            let fi = Double(i)
            let x = CGFloat((fi * 73.0 + sin(animationTime * 0.45 + fi) * 26.0).truncatingRemainder(dividingBy: 1240.0)) + 20
            let y = CGFloat(250.0 + ((fi * 47.0 + animationTime * 11.0).truncatingRemainder(dividingBy: 590.0)))
            let a = CGFloat(0.18 + 0.16 * sin(animationTime * 1.9 + fi * 1.3))
            ctx.setFillColor(srgb(1.00, 0.92, 0.56, a))
            ctx.fillEllipse(in: CGRect(x: x - 2.0, y: y - 2.0, width: 4.0, height: 4.0))
        }
    }

    private static func drawTitleGuardianHeroes(in ctx: CGContext, animationTime: Double) {
        let fireFoot = CGPoint(x: 382, y: 128)
        let waterFoot = CGPoint(x: 898, y: 128)

        // Ground contact shadows & subtle elemental floor aura
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: fireFoot.x, y: fireFoot.y + 34),
            radius: 78,
            innerColor: srgb(1.00, 0.34, 0.06, 0.28),
            outerColor: srgb(1.00, 0.24, 0.02, 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: waterFoot.x, y: waterFoot.y + 34),
            radius: 78,
            innerColor: srgb(0.18, 0.78, 1.00, 0.28),
            outerColor: srgb(0.10, 0.56, 1.00, 0.0)
        )

        ctx.setFillColor(srgb(0.05, 0.04, 0.01, 0.55))
        ctx.fillEllipse(in: CGRect(x: fireFoot.x - 36, y: fireFoot.y - 8, width: 72, height: 18))
        ctx.fillEllipse(in: CGRect(x: waterFoot.x - 36, y: waterFoot.y - 8, width: 72, height: 18))

        CharacterAndFXRenderer.drawCharacterPortrait(
            in: ctx,
            element: .fireboy,
            bottomCenter: Vec2(Double(fireFoot.x), Double(fireFoot.y)),
            scale: 2.55,
            facingRight: true,
            animationTime: animationTime
        )
        CharacterAndFXRenderer.drawCharacterPortrait(
            in: ctx,
            element: .watergirl,
            bottomCenter: Vec2(Double(waterFoot.x), Double(waterFoot.y)),
            scale: 2.55,
            facingRight: false,
            animationTime: animationTime
        )
    }

    private static func drawAuthenticForestTempleLogo(in ctx: CGContext, animationTime: Double) {
        // 1. Top Row: FIREBOY  &  WATERGIRL (with iconic diamond tittle above 'I')
        let topLogoY: CGFloat = 692

        // FIREBOY — sculpted flame-textured letters with thick black outline
        drawElementalLogoWord(
            in: ctx,
            word: "FIREBOY",
            center: CGPoint(x: 356, y: topLogoY),
            initialCapSize: 96,
            bodyCapSize: 78,
            kern: 1.8,
            isFire: true,
            diamondOverCharIndex: nil,
            animationTime: animationTime
        )

        // Sculpted Golden '&'
        drawRomanSmallCaps(
            in: ctx,
            text: "&",
            center: CGPoint(x: 598, y: topLogoY - 6),
            capSize: 70,
            smallCapRatio: 1.0,
            kern: 0,
            fillTop: srgb(1.00, 0.96, 0.58),
            fillBottom: srgb(0.90, 0.64, 0.08),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 6.5,
            shadowOffset: CGSize(width: 2.5, height: -4.5)
        )

        // WATERGIRL — sculpted water/ice-textured letters with faceted sky-blue diamond crowning 'I' (index 6)
        drawElementalLogoWord(
            in: ctx,
            word: "WATERGIRL",
            center: CGPoint(x: 868, y: topLogoY),
            initialCapSize: 92,
            bodyCapSize: 74,
            kern: 1.5,
            isFire: false,
            diamondOverCharIndex: 6,
            animationTime: animationTime
        )

        // 2. Middle Row: 'IN'
        drawRomanSmallCaps(
            in: ctx,
            text: "IN",
            center: CGPoint(x: 640, y: 598),
            capSize: 44,
            smallCapRatio: 0.80,
            kern: 2.2,
            fillTop: srgb(1.00, 0.94, 0.56),
            fillBottom: srgb(0.82, 0.58, 0.10),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 5.0,
            shadowOffset: CGSize(width: 2.0, height: -3.5)
        )

        // 3. Majestic Roman Small-Caps 'THE FOREST TEMPLE'
        drawRomanSmallCaps(
            in: ctx,
            text: "THE FOREST TEMPLE",
            center: CGPoint(x: 640, y: 504),
            capSize: 82,
            smallCapRatio: 0.78,
            kern: 2.0,
            fillTop: srgb(1.00, 0.95, 0.60),
            fillBottom: srgb(0.80, 0.54, 0.08),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 6.8,
            shadowOffset: CGSize(width: 2.8, height: -5.0)
        )
    }

    private static func drawElementalLogoWord(
        in ctx: CGContext,
        word: String,
        center: CGPoint,
        initialCapSize: CGFloat,
        bodyCapSize: CGFloat,
        kern: CGFloat,
        isFire: Bool,
        diamondOverCharIndex: Int?,
        animationTime: Double
    ) {
        let chars = Array(word)
        var segs: [(text: String, font: CTFont, kern: CGFloat, yJitter: CGFloat)] = []
        segs.reserveCapacity(chars.count)

        for (idx, ch) in chars.enumerated() {
            let size: CGFloat
            if idx == 0 {
                size = initialCapSize
            } else if diamondOverCharIndex == idx {
                size = bodyCapSize * 0.84 // Slightly shorter 'I' stem to wear the diamond crown cleanly
            } else if !isFire && idx == chars.count - 1 {
                size = bodyCapSize * 1.08 // Classic tall final 'l' silhouette in Watergirl
            } else {
                size = bodyCapSize
            }
            let jitter = CGFloat(sin(Double(idx) * 1.9 + (isFire ? 0.4 : 2.1))) * 1.8
            let font = cachedFont(name: "Palatino-Bold", size: size)
            segs.append((String(ch), font, kern, jitter))
        }

        // Measure total width & track center X of each character
        var totalWidth: CGFloat = 0
        var charInfos: [(line: CTLine, font: CTFont, width: CGFloat, ascent: CGFloat, descent: CGFloat, yJitter: CGFloat)] = []
        for (idx, s) in segs.enumerated() {
            let m = makeSingleFontLine(text: s.text, font: s.font, kern: 0)
            let adv = m.width + (idx < segs.count - 1 ? s.kern : 0)
            charInfos.append((m.line, s.font, adv, m.ascent, m.descent, s.yJitter))
            totalWidth += adv
        }

        let baseAscent = charInfos.first?.ascent ?? initialCapSize * 0.75
        let baseDescent = charInfos.first?.descent ?? initialCapSize * 0.18
        let baselineY = center.y - (baseAscent - baseDescent) * 0.5
        var cursorX = center.x - totalWidth * 0.5
        var diamondCenter: CGPoint?

        let wordPath = CGMutablePath()
        for (idx, info) in charInfos.enumerated() {
            appendGlyphs(from: info.line, font: info.font, origin: CGPoint(x: cursorX, y: baselineY + info.yJitter), to: wordPath)
            if diamondOverCharIndex == idx {
                let charVisualW = info.width - (idx < segs.count - 1 ? kern : 0)
                diamondCenter = CGPoint(
                    x: cursorX + charVisualW * 0.5,
                    y: baselineY + info.yJitter + info.ascent + 13.5
                )
            }
            cursorX += info.width
        }

        let bounds = wordPath.boundingBoxOfPath.insetBy(dx: -8, dy: -8)

        // 1. Deep Sanctuary Drop Shadow
        ctx.saveGState()
        ctx.translateBy(x: 3.5, y: -6.0)
        ctx.addPath(wordPath)
        ctx.setFillColor(srgb(0.03, 0.02, 0.01, 0.78))
        ctx.fillPath()
        ctx.restoreGState()

        // 2. Thick Hand-Inked Black Outer Stroke (drawn behind fill so interior stays bold)
        ctx.saveGState()
        ctx.addPath(wordPath)
        ctx.setStrokeColor(srgb(0.03, 0.02, 0.01, 0.98))
        ctx.setLineWidth(9.2)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Clipped Elemental Flame / Ice-Water Organic Texture Bands inside Glyphs
        ctx.saveGState()
        ctx.addPath(wordPath)
        ctx.clip()

        if isFire {
            drawVerticalGradient(
                in: ctx,
                rect: bounds,
                top: srgb(1.00, 0.88, 0.16),
                mid: srgb(1.00, 0.36, 0.04),
                bottom: srgb(0.90, 0.10, 0.02)
            )
            // Organic licking flame ribbons inside FIREBOY letters (matches steam_header.jpg!)
            for band in 0..<7 {
                let phase = CGFloat(animationTime * 2.2) + CGFloat(band) * 0.95
                let wave = CGMutablePath()
                let baseY = bounds.minY + CGFloat(band) * (bounds.height / 6.2)
                wave.move(to: CGPoint(x: bounds.minX, y: baseY))
                var wx = bounds.minX
                while wx <= bounds.maxX + 24 {
                    let wy = baseY + sin(wx * 0.045 + phase) * 9.5 + cos(wx * 0.09 - phase * 0.7) * 4.5
                    wave.addLine(to: CGPoint(x: wx, y: wy))
                    wx += 18
                }
                wave.addLine(to: CGPoint(x: bounds.maxX + 24, y: baseY + 13))
                wx = bounds.maxX + 24
                while wx >= bounds.minX {
                    let wy = baseY + 11 + sin(wx * 0.045 + phase + 0.8) * 8.5
                    wave.addLine(to: CGPoint(x: wx, y: wy))
                    wx -= 18
                }
                wave.closeSubpath()
                ctx.addPath(wave)
                ctx.setFillColor(band % 2 == 0 ? srgb(1.00, 0.93, 0.26, 0.50) : srgb(0.96, 0.14, 0.03, 0.44))
                ctx.fillPath()
            }
        } else {
            drawVerticalGradient(
                in: ctx,
                rect: bounds,
                top: srgb(0.84, 0.98, 1.00),
                mid: srgb(0.38, 0.84, 1.00),
                bottom: srgb(0.18, 0.64, 0.95)
            )
            // Organic crystalline water ripples inside WATERGIRL letters (matches steam_header.jpg!)
            for band in 0..<7 {
                let phase = CGFloat(animationTime * 1.8) + CGFloat(band) * 1.05
                let wave = CGMutablePath()
                let baseY = bounds.minY + CGFloat(band) * (bounds.height / 6.2)
                wave.move(to: CGPoint(x: bounds.minX, y: baseY))
                var wx = bounds.minX
                while wx <= bounds.maxX + 24 {
                    let wy = baseY + cos(wx * 0.042 + phase) * 8.5 + sin(wx * 0.085 + phase * 0.6) * 4.0
                    wave.addLine(to: CGPoint(x: wx, y: wy))
                    wx += 18
                }
                wave.addLine(to: CGPoint(x: bounds.maxX + 24, y: baseY + 12))
                wx = bounds.maxX + 24
                while wx >= bounds.minX {
                    let wy = baseY + 10 + cos(wx * 0.042 + phase + 0.9) * 8.0
                    wave.addLine(to: CGPoint(x: wx, y: wy))
                    wx -= 18
                }
                wave.closeSubpath()
                ctx.addPath(wave)
                ctx.setFillColor(band % 2 == 0 ? srgb(0.92, 0.99, 1.00, 0.52) : srgb(0.14, 0.56, 0.90, 0.36))
                ctx.fillPath()
            }
        }
        ctx.restoreGState()

        // Crisp inner ink contour
        ctx.saveGState()
        ctx.addPath(wordPath)
        ctx.setStrokeColor(srgb(0.03, 0.02, 0.01, 0.95))
        ctx.setLineWidth(2.6)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // Iconic sky-blue diamond tittle above the 'I' in WATERGIRL (exact steam_header.jpg detail!)
        if let dc = diamondCenter {
            let r: CGFloat = 11.5
            let dPath = CGMutablePath()
            dPath.move(to: CGPoint(x: dc.x, y: dc.y + r * 1.18))
            dPath.addLine(to: CGPoint(x: dc.x + r * 0.95, y: dc.y))
            dPath.addLine(to: CGPoint(x: dc.x, y: dc.y - r * 1.18))
            dPath.addLine(to: CGPoint(x: dc.x - r * 0.95, y: dc.y))
            dPath.closeSubpath()

            ctx.saveGState()
            ctx.addPath(dPath)
            ctx.setStrokeColor(srgb(0.03, 0.02, 0.01, 0.98))
            ctx.setLineWidth(6.2)
            ctx.setLineJoin(.round)
            ctx.strokePath()

            ctx.addPath(dPath)
            ctx.setFillColor(srgb(0.52, 0.88, 1.00))
            ctx.fillPath()

            // Upper-left ice facet highlight
            let hi = CGMutablePath()
            hi.move(to: CGPoint(x: dc.x, y: dc.y + r * 1.05))
            hi.addLine(to: CGPoint(x: dc.x, y: dc.y))
            hi.addLine(to: CGPoint(x: dc.x - r * 0.86, y: dc.y))
            hi.closeSubpath()
            ctx.addPath(hi)
            ctx.setFillColor(srgb(0.88, 0.98, 1.00, 0.90))
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    // MARK: - 32-Node Temple Map Sub-Renderers (`steam_official_06.jpg` & `orig_map.png` 1:1)

    private static func drawTempleMapStoneBackdrop(in ctx: CGContext, animationTime: Double) {
        let full = CGRect(x: 0, y: 0, width: 1280, height: 900)

        // Authentic warm olive-brown ancient stone wall (#66541F center -> #3A2F10 outer)
        drawVerticalGradient(
            in: ctx,
            rect: full,
            top: srgb(0.35, 0.29, 0.11),
            mid: srgb(0.41, 0.34, 0.13),
            bottom: srgb(0.33, 0.27, 0.10)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 640, y: 458),
            radius: 620,
            innerColor: srgb(0.54, 0.45, 0.18, 0.36),
            outerColor: srgb(0.24, 0.19, 0.07, 0.0)
        )

        // Subtle weathered horizontal temple block courses (matches steam_official_06.jpg background texture!)
        let rowH: CGFloat = 64.0
        var rowIdx = 0
        var y: CGFloat = 0
        while y < 900 {
            let band = CGRect(x: 0, y: y, width: 1280, height: rowH)
            let delta = (rowIdx % 2 == 0) ? CGFloat(0.012) : CGFloat(-0.010)
            ctx.setFillColor(srgb(0.40 + delta, 0.33 + delta, 0.12, 0.22))
            ctx.fill(band)

            ctx.setStrokeColor(srgb(0.22, 0.18, 0.06, 0.32))
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: 1280, y: y))
            ctx.strokePath()

            let step: CGFloat = 210
            var x: CGFloat = (rowIdx % 2 == 0) ? 75 : 180
            while x < 1280 {
                ctx.setStrokeColor(srgb(0.22, 0.18, 0.06, 0.22))
                ctx.setLineWidth(1.4)
                ctx.move(to: CGPoint(x: x, y: y))
                ctx.addLine(to: CGPoint(x: x, y: y + rowH))
                ctx.strokePath()
                x += step
            }

            y += rowH
            rowIdx += 1
        }

        // Subtle side stone pilaster reliefs at far left & right margins
        for px in [CGFloat(0), CGFloat(1252)] {
            let pilaster = CGRect(x: px, y: 0, width: 28, height: 900)
            ctx.setFillColor(srgb(0.18, 0.14, 0.05, 0.45))
            ctx.fill(pilaster)
        }

        // Warm dark temple vignette around all 4 edges (exact match to steam_official_06.jpg)
        drawEdgeVignette(in: ctx, rect: full, maxAlpha: 0.46)

        // Subtle ambient temple motes
        for i in 0..<12 {
            let fi = Double(i)
            let mx = CGFloat(120.0 + ((fi * 97.0 + sin(animationTime * 0.4 + fi) * 20.0).truncatingRemainder(dividingBy: 1040.0)))
            let my = CGFloat(90.0 + ((fi * 67.0 + animationTime * 8.0).truncatingRemainder(dividingBy: 720.0)))
            ctx.setFillColor(srgb(1.00, 0.90, 0.48, 0.12))
            ctx.fillEllipse(in: CGRect(x: mx - 1.8, y: my - 1.8, width: 3.6, height: 3.6))
        }
    }

    private static func computeAdaptiveMapNodeRadius(nodes: [TempleMapNodeSpec]) -> CGFloat {
        guard nodes.count > 1 else { return 23.0 }
        var minDist = Double.greatestFiniteMagnitude
        for i in 0..<nodes.count {
            for j in (i + 1)..<nodes.count {
                let d = nodes[i].mapPosition.distance(to: nodes[j].mapPosition)
                if d > 1.0 && d < minDist {
                    minDist = d
                }
            }
        }
        if !minDist.isFinite { return 23.0 }
        return CGFloat(min(23.5, max(17.5, minDist * 0.33)))
    }

    private static func drawUnifiedMapStoneChannelsAndBezels(
        in ctx: CGContext,
        nodes: [TempleMapNodeSpec],
        nodeByID: [Int: TempleMapNodeSpec],
        completedSet: Set<Int>,
        unlockedSet: Set<Int>,
        unlockAllPractice: Bool,
        baseRadius: CGFloat,
        animationTime: Double
    ) {
        let outerPad: CGFloat = 8.2
        let midPad: CGFloat = 5.4

        // Pass 1: Continuous Black Chiseled Outer Silhouette (fuses all channels + node bezels into 1 carved block!)
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.06, 0.05, 0.01, 0.98))
        ctx.setFillColor(srgb(0.06, 0.05, 0.01, 0.98))
        ctx.setLineWidth(19.0)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for node in nodes {
            let childPt = cgPoint(node.mapPosition)
            for pid in node.parentLevelIDs {
                guard let parent = nodeByID[pid] else { continue }
                let parentPt = cgPoint(parent.mapPosition)
                ctx.move(to: parentPt)
                ctx.addLine(to: childPt)
                ctx.strokePath()
            }
        }
        for node in nodes {
            let cat = TempleLevelRegistry.level(id: node.levelID).category
            let outerPoly = makeCanonicalNodePolygon(center: cgPoint(node.mapPosition), radius: baseRadius + outerPad, category: cat)
            ctx.addPath(outerPoly)
            ctx.fillPath()
            ctx.addPath(outerPoly)
            ctx.setLineWidth(3.0)
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Pass 2: Continuous Warm Olive-Tan Outer Stone Rim (#6A5520) + Recessed Dark-Umber Channel (#261E09)
        ctx.saveGState()
        let bezelStone = srgb(0.41, 0.33, 0.12, 1.0)
        ctx.setStrokeColor(bezelStone)
        ctx.setFillColor(bezelStone)
        ctx.setLineWidth(14.0)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for node in nodes {
            let childPt = cgPoint(node.mapPosition)
            for pid in node.parentLevelIDs {
                guard let parent = nodeByID[pid] else { continue }
                let parentPt = cgPoint(parent.mapPosition)
                ctx.move(to: parentPt)
                ctx.addLine(to: childPt)
                ctx.strokePath()
            }
        }
        for node in nodes {
            let cat = TempleLevelRegistry.level(id: node.levelID).category
            let midPoly = makeCanonicalNodePolygon(center: cgPoint(node.mapPosition), radius: baseRadius + midPad, category: cat)
            ctx.addPath(midPoly)
            ctx.fillPath()
        }
        ctx.restoreGState()

        // Pass 3: Recessed Dark Channel Groove along dormant paths + Energized Golden Conduit along active paths!
        ctx.saveGState()
        ctx.setLineCap(.round)
        for node in nodes {
            let childPt = cgPoint(node.mapPosition)
            let childUnlocked = unlockedSet.contains(node.levelID)
            for pid in node.parentLevelIDs {
                guard let parent = nodeByID[pid] else { continue }
                let parentPt = cgPoint(parent.mapPosition)
                let parentCleared = completedSet.contains(pid) || unlockAllPractice

                // Inner recessed stone groove
                ctx.setStrokeColor(srgb(0.15, 0.12, 0.04, 0.98))
                ctx.setLineWidth(7.8)
                ctx.move(to: parentPt)
                ctx.addLine(to: childPt)
                ctx.strokePath()

                if parentCleared && childUnlocked {
                    // Energized golden temple bar (matches 1->2 golden link in orig_map.png!)
                    let shimmer = 0.90 + 0.10 * CGFloat(sin(animationTime * 3.0 + Double(pid)))
                    ctx.setStrokeColor(srgb(0.96, 0.78, 0.16, shimmer))
                    ctx.setLineWidth(5.4)
                    ctx.move(to: parentPt)
                    ctx.addLine(to: childPt)
                    ctx.strokePath()

                    ctx.setStrokeColor(srgb(1.00, 0.95, 0.64, 0.88))
                    ctx.setLineWidth(2.0)
                    ctx.move(to: parentPt)
                    ctx.addLine(to: childPt)
                    ctx.strokePath()
                }
            }
        }
        for node in nodes where !unlockedSet.contains(node.levelID) && !completedSet.contains(node.levelID) {
            let cat = TempleLevelRegistry.level(id: node.levelID).category
            let darkSeat = makeCanonicalNodePolygon(center: cgPoint(node.mapPosition), radius: baseRadius + 2.8, category: cat)
            ctx.addPath(darkSeat)
            ctx.setFillColor(srgb(0.17, 0.13, 0.05, 0.98))
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private static func bestNewCalloutOffset(
        for node: TempleMapNodeSpec,
        nodes: [TempleMapNodeSpec],
        nodeByID: [Int: TempleMapNodeSpec],
        bezelRadius: CGFloat
    ) -> CGPoint {
        let p = node.mapPosition
        var segments: [(Vec2, Vec2)] = []
        for n in nodes {
            for pid in n.parentLevelIDs {
                if let par = nodeByID[pid] {
                    segments.append((par.mapPosition, n.mapPosition))
                }
            }
        }

        func pointToSegmentDist(_ q: Vec2, _ a: Vec2, _ b: Vec2) -> Double {
            let abx = b.x - a.x
            let aby = b.y - a.y
            let lenSq = abx * abx + aby * aby
            guard lenSq > 1e-6 else { return q.distance(to: a) }
            let t = max(0.0, min(1.0, ((q.x - a.x) * abx + (q.y - a.y) * aby) / lenSq))
            let proj = Vec2(a.x + t * abx, a.y + t * aby)
            return q.distance(to: proj)
        }

        // Candidate offsets (prioritizing classic upper-right shoulder like Node 2 in orig_map.png!)
        let r = Double(bezelRadius + 20.0)
        let candidates: [(dx: Double, dy: Double, bonus: Double)] = [
            (r * 0.94, r * 0.38, 4.0),
            (-r * 0.94, r * 0.38, 2.0),
            (r * 1.02, 0.0, 1.5),
            (-r * 1.02, 0.0, 1.5),
            (r * 0.88, -r * 0.44, 0.5),
            (-r * 0.88, -r * 0.44, 0.5),
            (0.0, r * 0.92, 0.0)
        ]

        var bestOffset = CGPoint(x: CGFloat(r * 0.94), y: CGFloat(r * 0.38))
        var bestScore = -Double.greatestFiniteMagnitude
        for c in candidates {
            let centerQ = Vec2(p.x + c.dx, p.y + c.dy)
            let leftQ = Vec2(centerQ.x - 16.0, centerQ.y)
            let rightQ = Vec2(centerQ.x + 16.0, centerQ.y)

            var minClear = Double.greatestFiniteMagnitude
            for (sa, sb) in segments {
                let dSeg = min(
                    pointToSegmentDist(centerQ, sa, sb),
                    min(pointToSegmentDist(leftQ, sa, sb), pointToSegmentDist(rightQ, sa, sb))
                ) - 9.5
                if dSeg < minClear { minClear = dSeg }
            }
            for other in nodes where other.levelID != node.levelID {
                let dNode = min(
                    centerQ.distance(to: other.mapPosition),
                    min(leftQ.distance(to: other.mapPosition), rightQ.distance(to: other.mapPosition))
                ) - Double(bezelRadius + 4.0)
                if dNode < minClear { minClear = dNode }
            }
            let score = minClear + c.bonus
            if score > bestScore {
                bestScore = score
                bestOffset = CGPoint(x: CGFloat(c.dx), y: CGFloat(c.dy))
            }
        }
        return bestOffset
    }

    private static func drawTempleMapNodeInteriorAndBadge(
        in ctx: CGContext,
        node: TempleMapNodeSpec,
        category: TempleLevelCategory,
        rank: LevelGradeRank,
        isUnlocked: Bool,
        isCompleted: Bool,
        isSelected: Bool,
        isHovered: Bool,
        showNewCallout: Bool,
        newCalloutOffset: CGPoint,
        baseRadius: CGFloat,
        animationTime: Double
    ) {
        let center = cgPoint(node.mapPosition)
        let bezelRadius = baseRadius + 5.2
        let coreRadius = baseRadius - 1.2

        // Hover / Selection warm golden temple aura
        if isSelected || isHovered {
            let pulse = 1.0 + 0.08 * CGFloat(sin(animationTime * 4.5))
            drawRadialGlow(
                in: ctx,
                center: center,
                radius: (bezelRadius + 18) * pulse,
                innerColor: srgb(1.00, 0.86, 0.30, isHovered ? 0.56 : 0.42),
                outerColor: srgb(1.00, 0.72, 0.12, 0.0)
            )
        }

        // 1. Unlocked or Completed Sculpted Golden Outer Bezel (matches Node 1 in steam_official_06.jpg & Node 1/2 in orig_map.png!)
        if isUnlocked || isCompleted {
            let goldPoly = makeCanonicalNodePolygon(center: center, radius: bezelRadius, category: category)
            let box = goldPoly.boundingBoxOfPath
            ctx.saveGState()
            ctx.addPath(goldPoly)
            ctx.clip()
            drawVerticalGradient(
                in: ctx,
                rect: box,
                top: srgb(1.00, 0.92, 0.46),
                mid: srgb(0.92, 0.72, 0.14),
                bottom: srgb(0.62, 0.44, 0.06)
            )
            ctx.restoreGState()

            ctx.addPath(goldPoly)
            ctx.setStrokeColor(srgb(0.08, 0.06, 0.01, 0.96))
            ctx.setLineWidth(2.2)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        } else {
            // Subtle bevel highlight on locked dark-brown stone bezel
            let stoneRim = makeCanonicalNodePolygon(center: center, radius: bezelRadius - 0.8, category: category)
            ctx.addPath(stoneRim)
            ctx.setStrokeColor(srgb(0.39, 0.31, 0.12, 0.75))
            ctx.setLineWidth(1.4)
            ctx.strokePath()
        }

        // Selected / Hovered crisp outer focus ring
        if isSelected || isHovered {
            let selRing = makeCanonicalNodePolygon(center: center, radius: bezelRadius + 3.2, category: category)
            ctx.addPath(selRing)
            ctx.setStrokeColor(isHovered ? srgb(1.00, 0.97, 0.76, 0.96) : srgb(1.00, 0.88, 0.42, 0.88))
            ctx.setLineWidth(2.4)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }

        // 2. Inner Core: Multi-Faceted Slate-Grey Stone (when not completed) OR Gleaming Rank Gem (when completed)!
        let corePoly = makeCanonicalNodePolygon(center: center, radius: coreRadius, category: category)
        ctx.saveGState()
        ctx.addPath(corePoly)
        ctx.setFillColor(srgb(0.08, 0.07, 0.03, 0.98))
        ctx.fillPath()

        let gemPalette: NodeFacetPalette
        if isCompleted {
            switch rank {
            case .rankA:
                gemPalette = (category == .greenDiamond) ? .royalEmerald : .emerald
            case .rankB:
                gemPalette = .sapphire
            case .rankC, .none:
                gemPalette = .amberRuby // Matches Node 1 orange-amber gem in orig_map.png!
            }
        } else {
            gemPalette = .slateStone // Authentic faceted grey stone interior from steam_official_06.jpg!
        }

        drawFacetedNodeCore(
            in: ctx,
            center: center,
            radius: coreRadius - 1.2,
            category: category,
            palette: gemPalette
        )

        ctx.addPath(corePoly)
        ctx.setStrokeColor(srgb(0.05, 0.04, 0.01, 0.98))
        ctx.setLineWidth(2.2)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Crisp Black-Outlined White Serif Level Numeral (adjusted to optical polygon centroid!)
        let textCenterY: CGFloat
        switch category {
        case .standard:
            textCenterY = center.y
        case .simultaneous:
            textCenterY = center.y - baseRadius * 0.16 // Equilateral triangle centroid sits lower than circumcenter
        case .greenDiamond:
            textCenterY = center.y + baseRadius * 0.06 // Cut-diamond widest girdle sits slightly above midpoint
        }

        let numText = "\(node.levelID)"
        let numFontSize: CGFloat = (node.levelID >= 10) ? max(13.8, baseRadius * 0.68) : max(15.6, baseRadius * 0.78)
        drawOutlinedSerifText(
            in: ctx,
            text: numText,
            center: CGPoint(x: center.x, y: textCenterY),
            fontSize: numFontSize,
            fillTop: srgb(1.00, 1.00, 1.00),
            fillBottom: isUnlocked ? srgb(0.98, 0.94, 0.80) : srgb(0.88, 0.90, 0.93),
            strokeColor: srgb(0.02, 0.02, 0.01, 0.98),
            strokeWidth: 3.6
        )

        // 4. Classic Golden 'NEW!' Callout on Newly Unlocked Frontier Nodes (matches Node 2 'NEW!' in orig_map.png!)
        if showNewCallout {
            drawRomanSmallCaps(
                in: ctx,
                text: "NEW!",
                center: CGPoint(x: center.x + newCalloutOffset.x, y: center.y + newCalloutOffset.y),
                capSize: 13.8,
                smallCapRatio: 0.78,
                kern: 0.5,
                fillTop: srgb(1.00, 0.96, 0.62),
                fillBottom: srgb(0.88, 0.66, 0.14),
                strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
                strokeWidth: 2.8,
                shadowOffset: CGSize(width: 1.0, height: -1.6)
            )
        }
    }

    /// Canonical 3-Category Polygon Silhouette matching `steam_official_06.jpg` & `orig_map.png`:
    /// - `.standard`: Point-Top Regular Hexagon (`⬡`)
    /// - `.simultaneous`: Equilateral Upward-Pointing Triangle (`△`, flat horizontal base, top apex)
    /// - `.greenDiamond`: 5-Vertex Brilliant Cut-Diamond Silhouette (wide flat horizontal top table, angled crown shoulders, sharp bottom point)
    private static func makeCanonicalNodePolygon(
        center: CGPoint,
        radius: CGFloat,
        category: TempleLevelCategory
    ) -> CGPath {
        let path = CGMutablePath()
        switch category {
        case .standard:
            for i in 0..<6 {
                let angle = (.pi / 2.0) - CGFloat(i) * (.pi / 3.0)
                let pt = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()

        case .simultaneous:
            let r = radius * 1.14
            let top = CGPoint(x: center.x, y: center.y + r * 0.98)
            let botRight = CGPoint(x: center.x + r * 0.92, y: center.y - r * 0.68)
            let botLeft = CGPoint(x: center.x - r * 0.92, y: center.y - r * 0.68)
            path.move(to: top)
            path.addLine(to: botRight)
            path.addLine(to: botLeft)
            path.closeSubpath()

        case .greenDiamond:
            let r = radius * 1.04
            let topLeft = CGPoint(x: center.x - r * 0.60, y: center.y + r * 0.74)
            let topRight = CGPoint(x: center.x + r * 0.60, y: center.y + r * 0.74)
            let girdleRight = CGPoint(x: center.x + r * 1.06, y: center.y + r * 0.26)
            let culetBottom = CGPoint(x: center.x, y: center.y - r * 1.04)
            let girdleLeft = CGPoint(x: center.x - r * 1.06, y: center.y + r * 0.26)
            path.move(to: topLeft)
            path.addLine(to: topRight)
            path.addLine(to: girdleRight)
            path.addLine(to: culetBottom)
            path.addLine(to: girdleLeft)
            path.closeSubpath()
        }
        return path
    }

    private enum NodeFacetPalette {
        case slateStone
        case emerald
        case royalEmerald
        case sapphire
        case amberRuby

        var colors: (table: CGColor, upperLeft: CGColor, upperRight: CGColor, lowerLeft: CGColor, lowerRight: CGColor, glint: CGColor) {
            switch self {
            case .slateStone:
                return (
                    srgb(0.49, 0.52, 0.55),
                    srgb(0.62, 0.65, 0.68),
                    srgb(0.43, 0.46, 0.49),
                    srgb(0.35, 0.38, 0.40),
                    srgb(0.27, 0.29, 0.31),
                    srgb(0.76, 0.79, 0.82, 0.55)
                )
            case .emerald:
                return (
                    srgb(0.32, 0.94, 0.48),
                    srgb(0.62, 1.00, 0.72),
                    srgb(0.16, 0.80, 0.34),
                    srgb(0.09, 0.62, 0.24),
                    srgb(0.04, 0.42, 0.15),
                    srgb(0.92, 1.00, 0.94, 0.85)
                )
            case .royalEmerald:
                return (
                    srgb(0.38, 0.98, 0.62),
                    srgb(0.74, 1.00, 0.84),
                    srgb(0.18, 0.86, 0.48),
                    srgb(0.10, 0.66, 0.34),
                    srgb(0.05, 0.45, 0.22),
                    srgb(0.96, 1.00, 0.96, 0.92)
                )
            case .sapphire:
                return (
                    srgb(0.34, 0.82, 1.00),
                    srgb(0.68, 0.94, 1.00),
                    srgb(0.16, 0.66, 0.96),
                    srgb(0.10, 0.48, 0.82),
                    srgb(0.05, 0.30, 0.60),
                    srgb(0.92, 0.99, 1.00, 0.85)
                )
            case .amberRuby:
                return (
                    srgb(1.00, 0.58, 0.14),
                    srgb(1.00, 0.80, 0.36),
                    srgb(0.94, 0.42, 0.08),
                    srgb(0.78, 0.28, 0.04),
                    srgb(0.54, 0.16, 0.02),
                    srgb(1.00, 0.94, 0.74, 0.85)
                )
            }
        }
    }

    private static func drawFacetedNodeCore(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        category: TempleLevelCategory,
        palette: NodeFacetPalette
    ) {
        let c = palette.colors
        ctx.saveGState()
        let outer = makeCanonicalNodePolygon(center: center, radius: radius, category: category)
        ctx.addPath(outer)
        ctx.clip()

        switch category {
        case .standard:
            var verts: [CGPoint] = []
            for i in 0..<6 {
                let a = (.pi / 2.0) - CGFloat(i) * (.pi / 3.0)
                verts.append(CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius))
            }
            let facetColors = [c.upperRight, c.lowerRight, c.lowerRight, c.lowerLeft, c.upperLeft, c.upperLeft]
            for i in 0..<6 {
                let p = CGMutablePath()
                p.move(to: center)
                p.addLine(to: verts[i])
                p.addLine(to: verts[(i + 1) % 6])
                p.closeSubpath()
                ctx.addPath(p)
                ctx.setFillColor(facetColors[i])
                ctx.fillPath()
            }
            let table = makeCanonicalNodePolygon(center: center, radius: radius * 0.54, category: .standard)
            ctx.addPath(table)
            ctx.setFillColor(c.table)
            ctx.fillPath()
            ctx.addPath(table)
            ctx.setStrokeColor(c.glint)
            ctx.setLineWidth(1.0)
            ctx.strokePath()

        case .simultaneous:
            let r = radius * 1.14
            let vTop = CGPoint(x: center.x, y: center.y + r * 0.98)
            let vBR = CGPoint(x: center.x + r * 0.92, y: center.y - r * 0.68)
            let vBL = CGPoint(x: center.x - r * 0.92, y: center.y - r * 0.68)
            let hub = CGPoint(x: center.x, y: center.y - r * 0.12)

            fillTriangle(in: ctx, vTop, vBR, hub, color: c.upperRight)
            fillTriangle(in: ctx, vBR, vBL, hub, color: c.lowerRight)
            fillTriangle(in: ctx, vBL, vTop, hub, color: c.upperLeft)

            let innerR = radius * 0.50
            let inner = makeCanonicalNodePolygon(center: CGPoint(x: center.x, y: center.y - r * 0.04), radius: innerR, category: .simultaneous)
            ctx.addPath(inner)
            ctx.setFillColor(c.table)
            ctx.fillPath()
            ctx.addPath(inner)
            ctx.setStrokeColor(c.glint)
            ctx.setLineWidth(1.0)
            ctx.strokePath()

        case .greenDiamond:
            let r = radius * 1.04
            let tl = CGPoint(x: center.x - r * 0.60, y: center.y + r * 0.74)
            let tr = CGPoint(x: center.x + r * 0.60, y: center.y + r * 0.74)
            let gr = CGPoint(x: center.x + r * 1.06, y: center.y + r * 0.26)
            let cb = CGPoint(x: center.x, y: center.y - r * 1.04)
            let gl = CGPoint(x: center.x - r * 1.06, y: center.y + r * 0.26)

            let itl = CGPoint(x: center.x - r * 0.36, y: center.y + r * 0.50)
            let itr = CGPoint(x: center.x + r * 0.36, y: center.y + r * 0.50)
            let igr = CGPoint(x: center.x + r * 0.52, y: center.y + r * 0.22)
            let igl = CGPoint(x: center.x - r * 0.52, y: center.y + r * 0.22)

            // Crown facets
            fillQuad(in: ctx, tl, tr, itr, itl, color: c.upperLeft)
            fillQuad(in: ctx, tr, gr, igr, itr, color: c.upperRight)
            fillQuad(in: ctx, gl, tl, itl, igl, color: c.upperLeft)
            // Pavilion facets
            fillTriangle(in: ctx, gl, igl, cb, color: c.lowerLeft)
            fillTriangle(in: ctx, igl, igr, cb, color: c.table)
            fillTriangle(in: ctx, igr, gr, cb, color: c.lowerRight)
            // Flat top table
            fillQuad(in: ctx, itl, itr, igr, igl, color: c.table)

            ctx.setStrokeColor(c.glint)
            ctx.setLineWidth(1.0)
            ctx.move(to: itl)
            ctx.addLine(to: itr)
            ctx.addLine(to: igr)
            ctx.addLine(to: cb)
            ctx.move(to: igr)
            ctx.addLine(to: igl)
            ctx.addLine(to: itl)
            ctx.move(to: igl)
            ctx.addLine(to: cb)
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    private static func drawClassicBackChevronButton(
        in ctx: CGContext,
        rect: Rect2D,
        isHovered: Bool,
        animationTime: Double
    ) {
        let r = cgRect(rect)
        if isHovered {
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: r.midX - 10, y: r.midY),
                radius: 96,
                innerColor: srgb(1.00, 0.86, 0.32, 0.34),
                outerColor: srgb(1.00, 0.72, 0.12, 0.0)
            )
        }

        // Sculpted 3D Golden '<' Chevron (exact match to orig_map.png & steam_official_06.jpg!)
        let chev = CGMutablePath()
        let cx = r.minX + 12
        let cy = r.midY
        chev.move(to: CGPoint(x: cx + 38, y: cy + 28))
        chev.addLine(to: CGPoint(x: cx + 2, y: cy))
        chev.addLine(to: CGPoint(x: cx + 38, y: cy - 28))
        chev.addLine(to: CGPoint(x: cx + 44, y: cy - 20))
        chev.addLine(to: CGPoint(x: cx + 18, y: cy))
        chev.addLine(to: CGPoint(x: cx + 44, y: cy + 20))
        chev.closeSubpath()

        ctx.saveGState()
        ctx.translateBy(x: 2.2, y: -3.2)
        ctx.addPath(chev)
        ctx.setFillColor(srgb(0.04, 0.03, 0.01, 0.78))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(chev)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.98))
        ctx.setLineWidth(6.0)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(chev)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: chev.boundingBoxOfPath,
            top: isHovered ? srgb(1.00, 0.98, 0.74) : srgb(1.00, 0.92, 0.44),
            mid: srgb(0.94, 0.72, 0.12),
            bottom: srgb(0.72, 0.48, 0.04)
        )
        ctx.restoreGState()

        // 'BACK' in classic golden Roman Small-Caps right next to chevron
        drawRomanSmallCaps(
            in: ctx,
            text: "BACK",
            center: CGPoint(x: r.minX + 126, y: cy - 1),
            capSize: 38,
            smallCapRatio: 0.78,
            kern: 1.4,
            fillTop: isHovered ? srgb(1.00, 0.98, 0.78) : srgb(0.98, 0.90, 0.46),
            fillBottom: srgb(0.78, 0.56, 0.10),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 4.8,
            shadowOffset: CGSize(width: 2.0, height: -3.0),
            pulse: isHovered ? (1.0 + 0.02 * CGFloat(sin(animationTime * 6.0))) : 1.0
        )
    }

    private static func drawMapCornerChamberControls(
        in ctx: CGContext,
        presentation: AppPresentationState,
        unlockedSet: Set<Int>,
        completedSet: Set<Int>,
        animationTime: Double
    ) {
        let selID = max(1, min(32, presentation.hoveredLevelID ?? presentation.selectedLevelID))
        let isUnlocked = unlockedSet.contains(selID)
        let isCleared = completedSet.contains(selID)
        let record = presentation.progressByLevel[selID]

        // Pure Unframed Carved Gold Wall Inscriptions at Bottom-Right (1:1 match to 'LEVEL NUMBERS' in steam_official_06.jpg & orig_map.png!)
        let enterRect = cgRect(Layout.mapEnterChamberButton)
        let enterHovered = (presentation.hoveredAction == .selectLevel(presentation.selectedLevelID))
        if enterHovered {
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: enterRect.midX, y: enterRect.midY),
                radius: 120,
                innerColor: srgb(1.00, 0.86, 0.30, 0.28),
                outerColor: srgb(1.00, 0.72, 0.12, 0.0)
            )
        }

        let enterLabel: String
        if isCleared, let bestRank = record?.bestRank, bestRank != .none {
            enterLabel = String(format: "LEVEL %02d  •  RANK %@", selID, bestRank.rawValue)
        } else if isUnlocked {
            enterLabel = String(format: "ENTER LEVEL %02d", selID)
        } else {
            enterLabel = String(format: "LEVEL %02d  •  LOCKED", selID)
        }

        drawRomanSmallCaps(
            in: ctx,
            text: enterLabel,
            center: CGPoint(x: enterRect.midX, y: enterRect.midY),
            capSize: 21.5,
            smallCapRatio: 0.78,
            kern: 1.1,
            maxWidth: enterRect.width - 8,
            fillTop: enterHovered ? srgb(1.00, 0.99, 0.82) : (isUnlocked ? srgb(0.98, 0.90, 0.46) : srgb(0.68, 0.64, 0.50)),
            fillBottom: isUnlocked ? srgb(0.78, 0.56, 0.10) : srgb(0.46, 0.42, 0.32),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 3.8,
            shadowOffset: CGSize(width: 1.6, height: -2.4),
            pulse: enterHovered ? (1.0 + 0.02 * CGFloat(sin(animationTime * 6.0))) : 1.0
        )

        // Subtle lower carved olive-gold practice inscription
        let pracRect = cgRect(Layout.mapPracticeToggleButton)
        let pracHovered = (presentation.hoveredAction == .toggleUnlockAllPractice)
        let pracLabel = presentation.unlockAllPractice ? "PRACTICE ALL: ON" : "PRACTICE ALL: OFF"
        drawRomanSmallCaps(
            in: ctx,
            text: pracLabel,
            center: CGPoint(x: pracRect.midX, y: pracRect.midY),
            capSize: 15.0,
            smallCapRatio: 0.80,
            kern: 0.9,
            maxWidth: pracRect.width - 8,
            fillTop: pracHovered ? srgb(1.00, 0.96, 0.72) : srgb(0.78, 0.70, 0.38, 0.88),
            fillBottom: presentation.unlockAllPractice ? srgb(0.38, 0.88, 0.44) : srgb(0.56, 0.44, 0.16, 0.88),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.92),
            strokeWidth: 2.8,
            shadowOffset: CGSize(width: 1.2, height: -1.8)
        )
    }

    // MARK: - In-Game HUD: Authentic Vine-Wrapped Inverted-Trapezoid Ceiling Timer (`steam_official_01.jpg`)

    private static func drawVineWrappedTimerHUD(
        in ctx: CGContext,
        world: TempleWorld,
        presentation: AppPresentationState
    ) {
        ctx.saveGState()

        // 1. Inverted-Trapezoid Olive-Tan Stone Timer Plaque hanging from y = 900 down to y = 855
        // (Row 27 solid ceiling stone is y: 864..896 -> zero gameplay obstruction!)
        let topHalfW: CGFloat = 78.0
        let botHalfW: CGFloat = 57.0
        let topY: CGFloat = 900.0
        let botY: CGFloat = 855.0

        let outerPlaque = CGMutablePath()
        outerPlaque.move(to: CGPoint(x: 640 - topHalfW, y: topY))
        outerPlaque.addLine(to: CGPoint(x: 640 + topHalfW, y: topY))
        outerPlaque.addLine(to: CGPoint(x: 640 + botHalfW, y: botY))
        outerPlaque.addLine(to: CGPoint(x: 640 - botHalfW, y: botY))
        outerPlaque.closeSubpath()

        // Drop shadow onto ceiling masonry
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -3.0)
        ctx.addPath(outerPlaque)
        ctx.setFillColor(srgb(0.02, 0.02, 0.01, 0.65))
        ctx.fillPath()
        ctx.restoreGState()

        // Olive-tan sculpted stone bezel
        ctx.saveGState()
        ctx.addPath(outerPlaque)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 640 - topHalfW, y: botY, width: topHalfW * 2, height: topY - botY),
            top: srgb(0.56, 0.51, 0.28),
            mid: srgb(0.45, 0.41, 0.22),
            bottom: srgb(0.34, 0.30, 0.15)
        )
        ctx.restoreGState()

        ctx.addPath(outerPlaque)
        ctx.setStrokeColor(srgb(0.05, 0.04, 0.01, 0.98))
        ctx.setLineWidth(2.8)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Inner recessed dark stone tablet face
        let innerPlaque = CGMutablePath()
        innerPlaque.move(to: CGPoint(x: 640 - (topHalfW - 10), y: topY))
        innerPlaque.addLine(to: CGPoint(x: 640 + (topHalfW - 10), y: topY))
        innerPlaque.addLine(to: CGPoint(x: 640 + (botHalfW - 8), y: botY + 7))
        innerPlaque.addLine(to: CGPoint(x: 640 - (botHalfW - 8), y: botY + 7))
        innerPlaque.closeSubpath()

        ctx.addPath(innerPlaque)
        ctx.setFillColor(srgb(0.09, 0.08, 0.04, 0.98))
        ctx.fillPath()

        ctx.addPath(innerPlaque)
        ctx.setStrokeColor(srgb(0.66, 0.60, 0.34, 0.85))
        ctx.setLineWidth(1.6)
        ctx.strokePath()

        // 2. Classic Golden Roman Serif Timer Numerals ('00:26' in steam_official_01.jpg!)
        let totalSecs = max(0, Int(world.elapsedSeconds.rounded(.down)))
        let mm = totalSecs / 60
        let ss = totalSecs % 60
        let timerText = String(format: "%02d:%02d", mm, ss)
        drawOutlinedSerifText(
            in: ctx,
            text: timerText,
            center: CGPoint(x: 640, y: 879),
            fontSize: 28.5,
            fillTop: srgb(1.00, 0.93, 0.36),
            fillBottom: srgb(0.90, 0.68, 0.08),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: 3.2
        )

        // 3. Signature Lush Green Jungle Vine & Curled Leaves Wrapping the Stone Timer Plaque!
        drawTimerPlaqueVineWrap(in: ctx)

        // Optional tiny emerald indicator on vine corner for greenDiamond vaults
        let totalGreen = world.gems.filter { $0.spec.kind == .greenEmerald }.count
        if totalGreen > 0 {
            let gotGreen = world.collectedGreenGems >= totalGreen
            drawBrilliantCutGem(
                in: ctx,
                center: CGPoint(x: 702, y: 866),
                radius: 8.0,
                palette: gotGreen ? .emerald : .slateMuted
            )
        }

        // 4. Top-Right Golden '||' Pause Glyph + Subtle Ceiling Stone Retry & Music Icons
        drawCeilingHUDIconButtons(in: ctx, presentation: presentation)

        ctx.restoreGState()
    }

    private static func drawTimerPlaqueVineWrap(in ctx: CGContext) {
        ctx.saveGState()

        // Main sinuous vine stem draping down left bevel, across bottom lip, and up right bevel
        let vine = CGMutablePath()
        vine.move(to: CGPoint(x: 562, y: 900))
        vine.addCurve(
            to: CGPoint(x: 590, y: 853),
            control1: CGPoint(x: 566, y: 878),
            control2: CGPoint(x: 575, y: 856)
        )
        vine.addCurve(
            to: CGPoint(x: 656, y: 855),
            control1: CGPoint(x: 608, y: 849),
            control2: CGPoint(x: 636, y: 858)
        )
        vine.addCurve(
            to: CGPoint(x: 706, y: 900),
            control1: CGPoint(x: 682, y: 853),
            control2: CGPoint(x: 698, y: 876)
        )

        // Black ink outline + vibrant jungle green fill stroke
        ctx.addPath(vine)
        ctx.setStrokeColor(srgb(0.03, 0.08, 0.02, 0.98))
        ctx.setLineWidth(6.2)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(vine)
        ctx.setStrokeColor(srgb(0.14, 0.68, 0.16, 1.0))
        ctx.setLineWidth(3.2)
        ctx.strokePath()

        // Secondary upper-left tendril curl
        let curl = CGMutablePath()
        curl.move(to: CGPoint(x: 572, y: 882))
        curl.addQuadCurve(to: CGPoint(x: 556, y: 872), control: CGPoint(x: 560, y: 884))
        ctx.addPath(curl)
        ctx.setStrokeColor(srgb(0.03, 0.08, 0.02, 0.95))
        ctx.setLineWidth(3.8)
        ctx.strokePath()
        ctx.addPath(curl)
        ctx.setStrokeColor(srgb(0.22, 0.78, 0.22, 1.0))
        ctx.setLineWidth(1.8)
        ctx.strokePath()

        // Pointed lush jungle leaves along the vine (exact match to steam_official_01.jpg!)
        let leaves: [(pt: CGPoint, angle: CGFloat, len: CGFloat)] = [
            (CGPoint(x: 568, y: 889), 2.55, 14.0),
            (CGPoint(x: 580, y: 866), 3.45, 13.5),
            (CGPoint(x: 602, y: 851), -2.20, 14.5),
            (CGPoint(x: 626, y: 853), -0.45, 13.0),
            (CGPoint(x: 693, y: 874), -0.35, 13.5),
            (CGPoint(x: 702, y: 890), 0.55, 13.0)
        ]
        for lf in leaves {
            drawJungleVineLeaf(in: ctx, base: lf.pt, angle: lf.angle, length: lf.len)
        }

        ctx.restoreGState()
    }

    private static func drawJungleVineLeaf(in ctx: CGContext, base: CGPoint, angle: CGFloat, length: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: base.x, y: base.y)
        ctx.rotate(by: angle)

        let w = length * 0.44
        let leaf = CGMutablePath()
        leaf.move(to: .zero)
        leaf.addQuadCurve(to: CGPoint(x: length, y: 0), control: CGPoint(x: length * 0.48, y: w))
        leaf.addQuadCurve(to: .zero, control: CGPoint(x: length * 0.48, y: -w))
        leaf.closeSubpath()

        ctx.addPath(leaf)
        ctx.setFillColor(srgb(0.16, 0.74, 0.18, 1.0))
        ctx.fillPath()

        // Bright sunlit half-leaf highlight
        let hi = CGMutablePath()
        hi.move(to: .zero)
        hi.addQuadCurve(to: CGPoint(x: length * 0.92, y: 0), control: CGPoint(x: length * 0.46, y: w * 0.85))
        hi.closeSubpath()
        ctx.addPath(hi)
        ctx.setFillColor(srgb(0.36, 0.90, 0.28, 0.75))
        ctx.fillPath()

        ctx.addPath(leaf)
        ctx.setStrokeColor(srgb(0.03, 0.08, 0.02, 0.98))
        ctx.setLineWidth(1.9)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawCeilingHUDIconButtons(in ctx: CGContext, presentation: AppPresentationState) {
        // 1. Iconic Golden Double-Bar '||' Pause Emblem at top-right (matches steam_official_01.jpg!)
        let pr = cgRect(Layout.hudPauseButton)
        let pauseHover = (presentation.hoveredAction == .pauseGame)
        if pauseHover {
            drawRadialGlow(in: ctx, center: CGPoint(x: pr.midX, y: pr.midY), radius: 24, innerColor: srgb(1.00, 0.88, 0.34, 0.45), outerColor: srgb(0, 0, 0, 0))
        }
        for dx in [CGFloat(-6.5), CGFloat(6.5)] {
            let bar = CGRect(x: pr.midX + dx - 3.6, y: pr.midY - 11.0, width: 7.2, height: 22.0)
            let barPath = CGPath(roundedRect: bar, cornerWidth: 2.0, cornerHeight: 2.0, transform: nil)
            ctx.addPath(barPath)
            ctx.setStrokeColor(srgb(0.05, 0.04, 0.01, 0.98))
            ctx.setLineWidth(4.0)
            ctx.strokePath()

            ctx.saveGState()
            ctx.addPath(barPath)
            ctx.clip()
            drawVerticalGradient(
                in: ctx,
                rect: bar,
                top: pauseHover ? srgb(1.00, 0.98, 0.72) : srgb(1.00, 0.90, 0.32),
                mid: srgb(0.95, 0.74, 0.12),
                bottom: srgb(0.76, 0.52, 0.06)
            )
            ctx.restoreGState()
        }

        // 2. Subtle Antique-Gold Quick Restart '↻' Glyph inside ceiling border
        let rr = cgRect(Layout.hudRestartButton)
        let restartHover = (presentation.hoveredAction == .restartLevel)
        let rAlpha: CGFloat = restartHover ? 1.0 : 0.72
        ctx.saveGState()
        let rc = CGPoint(x: rr.midX, y: rr.midY)
        let arc = CGMutablePath()
        arc.addArc(center: rc, radius: 7.5, startAngle: 0.45, endAngle: 5.25, clockwise: false)
        ctx.addPath(arc)
        ctx.setStrokeColor(srgb(0.06, 0.05, 0.01, 0.92 * rAlpha))
        ctx.setLineWidth(4.6)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.addPath(arc)
        ctx.setStrokeColor(srgb(0.94, 0.78, 0.28, rAlpha))
        ctx.setLineWidth(2.4)
        ctx.strokePath()

        // Arrowhead on circular retry glyph
        let tip = CGPoint(x: rc.x + cos(0.45) * 7.5, y: rc.y + sin(0.45) * 7.5)
        let head = CGMutablePath()
        head.move(to: CGPoint(x: tip.x + 4.5, y: tip.y + 1.5))
        head.addLine(to: CGPoint(x: tip.x - 1.5, y: tip.y + 5.5))
        head.addLine(to: CGPoint(x: tip.x - 2.5, y: tip.y - 1.5))
        head.closeSubpath()
        ctx.addPath(head)
        ctx.setFillColor(srgb(0.96, 0.82, 0.32, rAlpha))
        ctx.fillPath()
        ctx.restoreGState()

        // 3. Subtle Antique-Gold Quick Music '♫' Glyph inside ceiling border
        let mr = cgRect(Layout.hudMusicButton)
        let musicHover = (presentation.hoveredAction == .toggleMusic)
        drawCompactMusicGlyph(
            in: ctx,
            center: CGPoint(x: mr.midX, y: mr.midY),
            scale: 0.78,
            enabled: presentation.musicEnabled,
            alpha: musicHover ? 1.0 : 0.72
        )
    }

    // MARK: - Modal Carved Stone Tablets (`.victory`, `.gameOver`, `.paused`)

    private static func drawVictoryStoneTablet(
        in ctx: CGContext,
        levelID: Int,
        world: TempleWorld,
        presentation: AppPresentationState
    ) {
        let t = presentation.animationTime
        drawModalVeil(in: ctx)
        drawCarvedTempleStoneTablet(in: ctx, rect: Layout.victoryTablet, headerAccentGold: true)

        let r = cgRect(Layout.victoryTablet)
        let spec = world.level
        let rank = world.computedRank == .none ? .rankC : world.computedRank

        // Header: LEVEL COMPLETE + Chamber Name
        drawRomanSmallCaps(
            in: ctx,
            text: "LEVEL COMPLETE",
            center: CGPoint(x: r.midX, y: r.maxY - 54),
            capSize: 40,
            smallCapRatio: 0.78,
            kern: 1.6,
            fillTop: srgb(1.00, 0.96, 0.62),
            fillBottom: srgb(0.84, 0.58, 0.10),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.98),
            strokeWidth: 5.0,
            shadowOffset: CGSize(width: 2.0, height: -3.2)
        )

        drawRomanSmallCaps(
            in: ctx,
            text: String(format: "CHAMBER %02d — %@", levelID, spec.title.uppercased()),
            center: CGPoint(x: r.midX, y: r.maxY - 98),
            capSize: 18,
            smallCapRatio: 0.80,
            kern: 1.0,
            fillTop: srgb(0.92, 0.86, 0.60),
            fillBottom: srgb(0.72, 0.64, 0.36),
            strokeColor: srgb(0.06, 0.05, 0.01, 0.95),
            strokeWidth: 2.8,
            shadowOffset: CGSize(width: 1.2, height: -1.8)
        )

        // Central Brilliant-Cut Rank Gem Award flanked by Celebrating Fireboy & Watergirl
        let gemCenter = CGPoint(x: r.midX, y: r.midY + 66)
        let gemPalette: BrilliantGemPalette
        switch rank {
        case .rankA: gemPalette = .emerald
        case .rankB: gemPalette = .sapphire
        case .rankC, .none: gemPalette = .amber
        }

        // Rotating golden sunburst behind rank diamond
        ctx.saveGState()
        ctx.translateBy(x: gemCenter.x, y: gemCenter.y)
        ctx.rotate(by: CGFloat(t * 0.42))
        for i in 0..<12 {
            let a = CGFloat(i) * (.pi / 6.0)
            ctx.setStrokeColor(srgb(1.00, 0.88, 0.38, i % 2 == 0 ? 0.32 : 0.18))
            ctx.setLineWidth(i % 2 == 0 ? 4.0 : 2.2)
            ctx.move(to: CGPoint(x: cos(a) * 52, y: sin(a) * 52))
            ctx.addLine(to: CGPoint(x: cos(a) * 96, y: sin(a) * 96))
            ctx.strokePath()
        }
        ctx.restoreGState()

        drawBrilliantCutGem(in: ctx, center: gemCenter, radius: 66, palette: gemPalette)
        drawRomanSmallCaps(
            in: ctx,
            text: rank.rawValue,
            center: CGPoint(x: gemCenter.x, y: gemCenter.y + 4),
            capSize: 44,
            smallCapRatio: 1.0,
            kern: 0,
            fillTop: srgb(1.00, 0.98, 0.82),
            fillBottom: srgb(0.94, 0.74, 0.18),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.98),
            strokeWidth: 5.0,
            shadowOffset: CGSize(width: 1.8, height: -2.6)
        )

        CharacterAndFXRenderer.drawCharacterPortrait(
            in: ctx,
            element: .fireboy,
            bottomCenter: Vec2(Double(r.minX + 148), Double(gemCenter.y - 56)),
            scale: 2.15,
            facingRight: true,
            animationTime: t
        )
        CharacterAndFXRenderer.drawCharacterPortrait(
            in: ctx,
            element: .watergirl,
            bottomCenter: Vec2(Double(r.maxX - 148), Double(gemCenter.y - 56)),
            scale: 2.15,
            facingRight: false,
            animationTime: t
        )

        // Recessed Stone Performance Ledger (Time vs Par & Collected Diamonds)
        let ledger = Rect2D(x: Double(r.minX + 54), y: Double(r.minY + 112), width: Double(r.width - 108), height: 118)
        drawRecessedTabletInset(in: ctx, rect: ledger)

        let lr = cgRect(ledger)
        let clearStr = formatDetailedTime(world.elapsedSeconds)
        let parStr = formatDetailedTime(spec.parTimeA)
        drawOutlinedSerifText(
            in: ctx,
            text: "TIME  \(clearStr)     •     RANK A PAR  \(parStr)",
            center: CGPoint(x: lr.midX, y: lr.maxY - 34),
            fontSize: 20,
            fillTop: srgb(1.00, 0.94, 0.56),
            fillBottom: srgb(0.86, 0.66, 0.16),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.96),
            strokeWidth: 2.8
        )

        let totalFire = world.gems.filter { $0.spec.kind == .fireRed }.count
        let totalWater = world.gems.filter { $0.spec.kind == .waterBlue }.count
        let totalGreen = world.gems.filter { $0.spec.kind == .greenEmerald }.count
        let gemRowY = lr.minY + 36

        if totalGreen > 0 {
            drawVictoryGemCountItem(in: ctx, center: CGPoint(x: lr.midX - 180, y: gemRowY), palette: .ruby, got: world.collectedFireGems, total: totalFire)
            drawVictoryGemCountItem(in: ctx, center: CGPoint(x: lr.midX, y: gemRowY), palette: .emerald, got: world.collectedGreenGems, total: totalGreen)
            drawVictoryGemCountItem(in: ctx, center: CGPoint(x: lr.midX + 180, y: gemRowY), palette: .sapphire, got: world.collectedWaterGems, total: totalWater)
        } else {
            drawVictoryGemCountItem(in: ctx, center: CGPoint(x: lr.midX - 118, y: gemRowY), palette: .ruby, got: world.collectedFireGems, total: totalFire)
            drawVictoryGemCountItem(in: ctx, center: CGPoint(x: lr.midX + 118, y: gemRowY), palette: .sapphire, got: world.collectedWaterGems, total: totalWater)
        }

        // Bottom 3 Chiseled Stone Action Buttons
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.victoryMapButton,
            title: "MAP",
            fontSize: 21,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .returnToMap,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.victoryRetryButton,
            title: "RETRY",
            fontSize: 21,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .restartLevel,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.victoryNextButton,
            title: "CONTINUE",
            fontSize: 21,
            isPrimaryGold: true,
            isHovered: presentation.hoveredAction == .nextLevel || presentation.hoveredAction == nil,
            animationTime: t
        )
    }

    private static func drawVictoryGemCountItem(
        in ctx: CGContext,
        center: CGPoint,
        palette: BrilliantGemPalette,
        got: Int,
        total: Int
    ) {
        drawBrilliantCutGem(in: ctx, center: CGPoint(x: center.x - 32, y: center.y), radius: 16, palette: palette)
        drawOutlinedSerifText(
            in: ctx,
            text: "\(got) / \(total)",
            center: CGPoint(x: center.x + 18, y: center.y - 1),
            fontSize: 20,
            fillTop: srgb(0.98, 0.96, 0.88),
            fillBottom: srgb(0.84, 0.78, 0.60),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.96),
            strokeWidth: 2.8
        )
    }

    private static func drawGameOverStoneTablet(
        in ctx: CGContext,
        levelID: Int,
        world: TempleWorld,
        presentation: AppPresentationState
    ) {
        let t = presentation.animationTime
        drawModalVeil(in: ctx)
        drawCarvedTempleStoneTablet(in: ctx, rect: Layout.gameOverTablet, headerAccentGold: false)

        let r = cgRect(Layout.gameOverTablet)
        let cause = world.fireboy.deathCause ?? world.watergirl.deathCause

        drawRomanSmallCaps(
            in: ctx,
            text: "GAME OVER",
            center: CGPoint(x: r.midX, y: r.maxY - 58),
            capSize: 42,
            smallCapRatio: 0.78,
            kern: 1.8,
            fillTop: srgb(1.00, 0.78, 0.34),
            fillBottom: srgb(0.86, 0.24, 0.08),
            strokeColor: srgb(0.05, 0.03, 0.01, 0.98),
            strokeWidth: 5.2,
            shadowOffset: CGSize(width: 2.0, height: -3.2)
        )

        drawRomanSmallCaps(
            in: ctx,
            text: String(format: "CHAMBER %02d — %@", levelID, world.level.title.uppercased()),
            center: CGPoint(x: r.midX, y: r.maxY - 102),
            capSize: 17.5,
            smallCapRatio: 0.80,
            kern: 0.9,
            fillTop: srgb(0.90, 0.84, 0.58),
            fillBottom: srgb(0.70, 0.62, 0.34),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.95),
            strokeWidth: 2.6,
            shadowOffset: CGSize(width: 1.2, height: -1.8)
        )

        // Carved Elemental Steam Medallion & Concise Lore Message
        let medCenter = CGPoint(x: r.midX, y: r.midY + 34)
        drawCarvedHazardRelief(in: ctx, center: medCenter, radius: 56, cause: cause, animationTime: t)

        let failureLine: String
        if let fCause = world.fireboy.deathCause {
            switch fCause {
            case .waterHazard: failureLine = "NEVER MIX FIRE AND WATER!"
            case .greenGooHazard: failureLine = "GREEN MUD HARMS BOTH HEROES!"
            case .fireHazard: failureLine = "FIREBOY FELL IN THE SANCTUARY!"
            case .crushed: failureLine = "WATCH OUT FOR MOVING STONE GATES!"
            }
        } else if let wCause = world.watergirl.deathCause {
            switch wCause {
            case .fireHazard: failureLine = "NEVER MIX FIRE AND WATER!"
            case .greenGooHazard: failureLine = "GREEN MUD HARMS BOTH HEROES!"
            case .waterHazard: failureLine = "WATERGIRL FELL IN THE SANCTUARY!"
            case .crushed: failureLine = "WATCH OUT FOR MOVING STONE GATES!"
            }
        } else {
            failureLine = "ELEMENTAL HARMONY WAS BROKEN!"
        }

        drawRomanSmallCaps(
            in: ctx,
            text: failureLine,
            center: CGPoint(x: r.midX, y: r.minY + 148),
            capSize: 21,
            smallCapRatio: 0.78,
            kern: 1.0,
            fillTop: srgb(0.98, 0.92, 0.68),
            fillBottom: srgb(0.84, 0.70, 0.34),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.96),
            strokeWidth: 3.0,
            shadowOffset: CGSize(width: 1.2, height: -1.8)
        )

        drawOutlinedSerifText(
            in: ctx,
            text: "PRESS R OR SPACE FOR INSTANT RETRY",
            center: CGPoint(x: r.midX, y: r.minY + 114),
            fontSize: 14.5,
            fillTop: srgb(0.82, 0.76, 0.54),
            fillBottom: srgb(0.66, 0.60, 0.38),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.90),
            strokeWidth: 2.2
        )

        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.gameOverMapButton,
            title: "TEMPLE MAP",
            fontSize: 21,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .returnToMap,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.gameOverRetryButton,
            title: "TRY AGAIN",
            fontSize: 21,
            isPrimaryGold: true,
            isHovered: presentation.hoveredAction == .restartLevel || presentation.hoveredAction == nil,
            animationTime: t
        )
    }

    private static func drawPauseStoneTablet(
        in ctx: CGContext,
        levelID: Int,
        world: TempleWorld,
        presentation: AppPresentationState
    ) {
        let t = presentation.animationTime
        drawModalVeil(in: ctx)
        drawCarvedTempleStoneTablet(in: ctx, rect: Layout.pauseTablet, headerAccentGold: true)

        let r = cgRect(Layout.pauseTablet)
        let totalSecs = max(0, Int(world.elapsedSeconds.rounded(.down)))
        let timeStr = String(format: "%02d:%02d", totalSecs / 60, totalSecs % 60)

        drawRomanSmallCaps(
            in: ctx,
            text: "GAME PAUSED",
            center: CGPoint(x: r.midX, y: r.maxY - 52),
            capSize: 38,
            smallCapRatio: 0.78,
            kern: 1.6,
            fillTop: srgb(1.00, 0.96, 0.62),
            fillBottom: srgb(0.84, 0.58, 0.10),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.98),
            strokeWidth: 4.8,
            shadowOffset: CGSize(width: 2.0, height: -3.0)
        )

        drawRomanSmallCaps(
            in: ctx,
            text: String(format: "CHAMBER %02d — %@   •   %@", levelID, world.level.title.uppercased(), timeStr),
            center: CGPoint(x: r.midX, y: r.maxY - 94),
            capSize: 16.5,
            smallCapRatio: 0.80,
            kern: 0.9,
            fillTop: srgb(0.92, 0.86, 0.60),
            fillBottom: srgb(0.72, 0.64, 0.36),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.95),
            strokeWidth: 2.6,
            shadowOffset: CGSize(width: 1.2, height: -1.6)
        )

        // 3 x 2 Chiseled Stone Button Grid
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseResumeButton,
            title: "RESUME",
            fontSize: 20,
            isPrimaryGold: true,
            isHovered: presentation.hoveredAction == .resumeGame || presentation.hoveredAction == nil,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseRestartButton,
            title: "RESTART",
            fontSize: 20,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .restartLevel,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseMusicButton,
            title: presentation.musicEnabled ? "MUSIC: ON" : "MUSIC: OFF",
            fontSize: 19,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .toggleMusic,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseSFXButton,
            title: presentation.sfxEnabled ? "SOUND: ON" : "SOUND: OFF",
            fontSize: 19,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .toggleSFX,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseGhostButton,
            title: presentation.ghostEnabled ? "GHOST: ON" : "GHOST: OFF",
            fontSize: 19,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .toggleGhost,
            animationTime: t
        )
        drawChiseledStoneButton(
            in: ctx,
            rect: Layout.pauseMapButton,
            title: "END LEVEL",
            fontSize: 19,
            isPrimaryGold: false,
            isHovered: presentation.hoveredAction == .returnToMap,
            animationTime: t
        )

        // Lower Carved Stone Dual-Hero Key Legend Frieze
        let frieze = Rect2D(x: Double(r.minX + 42), y: Double(r.minY + 38), width: Double(r.width - 84), height: 206)
        drawRecessedTabletInset(in: ctx, rect: frieze)
        let fr = cgRect(frieze)

        drawRomanSmallCaps(
            in: ctx,
            text: "TEMPLE CONTROLS",
            center: CGPoint(x: fr.midX, y: fr.maxY - 28),
            capSize: 18,
            smallCapRatio: 0.78,
            kern: 1.1,
            fillTop: srgb(0.98, 0.90, 0.50),
            fillBottom: srgb(0.78, 0.58, 0.14),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.95),
            strokeWidth: 2.6,
            shadowOffset: CGSize(width: 1.0, height: -1.5)
        )

        // Center divider groove
        ctx.setStrokeColor(srgb(0.42, 0.36, 0.16, 0.55))
        ctx.setLineWidth(1.5)
        ctx.move(to: CGPoint(x: fr.midX, y: fr.minY + 44))
        ctx.addLine(to: CGPoint(x: fr.midX, y: fr.maxY - 52))
        ctx.strokePath()

        let leftX = fr.minX + fr.width * 0.25
        let rightX = fr.minX + fr.width * 0.75

        drawRomanSmallCaps(
            in: ctx,
            text: "FIREBOY",
            center: CGPoint(x: leftX, y: fr.maxY - 64),
            capSize: 18,
            smallCapRatio: 0.78,
            kern: 0.8,
            fillTop: srgb(1.00, 0.64, 0.18),
            fillBottom: srgb(0.90, 0.22, 0.06),
            strokeColor: srgb(0.05, 0.03, 0.01, 0.96),
            strokeWidth: 2.6,
            shadowOffset: CGSize(width: 1.0, height: -1.5)
        )
        drawOutlinedSerifText(
            in: ctx,
            text: "ARROW KEYS TO MOVE & JUMP",
            center: CGPoint(x: leftX, y: fr.maxY - 96),
            fontSize: 13.5,
            fillTop: srgb(0.94, 0.90, 0.76),
            fillBottom: srgb(0.76, 0.70, 0.52),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.92),
            strokeWidth: 2.2
        )
        drawOutlinedSerifText(
            in: ctx,
            text: "SAFE IN LAVA • COLLECTS RUBIES",
            center: CGPoint(x: leftX, y: fr.maxY - 122),
            fontSize: 12.0,
            fillTop: srgb(0.84, 0.78, 0.58),
            fillBottom: srgb(0.68, 0.62, 0.42),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.90),
            strokeWidth: 2.0
        )

        drawRomanSmallCaps(
            in: ctx,
            text: "WATERGIRL",
            center: CGPoint(x: rightX, y: fr.maxY - 64),
            capSize: 18,
            smallCapRatio: 0.78,
            kern: 0.8,
            fillTop: srgb(0.66, 0.94, 1.00),
            fillBottom: srgb(0.18, 0.64, 0.96),
            strokeColor: srgb(0.03, 0.04, 0.06, 0.96),
            strokeWidth: 2.6,
            shadowOffset: CGSize(width: 1.0, height: -1.5)
        )
        drawOutlinedSerifText(
            in: ctx,
            text: "A, W, D KEYS TO MOVE & JUMP",
            center: CGPoint(x: rightX, y: fr.maxY - 96),
            fontSize: 13.5,
            fillTop: srgb(0.94, 0.90, 0.76),
            fillBottom: srgb(0.76, 0.70, 0.52),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.92),
            strokeWidth: 2.2
        )
        drawOutlinedSerifText(
            in: ctx,
            text: "SAFE IN WATER • COLLECTS SAPPHIRES",
            center: CGPoint(x: rightX, y: fr.maxY - 122),
            fontSize: 12.0,
            fillTop: srgb(0.84, 0.78, 0.58),
            fillBottom: srgb(0.68, 0.62, 0.42),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.90),
            strokeWidth: 2.0
        )

        drawOutlinedSerifText(
            in: ctx,
            text: "ESC: RESUME   •   R: INSTANT RETRY   •   CMD+M: MUTE",
            center: CGPoint(x: fr.midX, y: fr.minY + 22),
            fontSize: 12.5,
            fillTop: srgb(0.92, 0.84, 0.50),
            fillBottom: srgb(0.74, 0.62, 0.28),
            strokeColor: srgb(0.05, 0.04, 0.01, 0.92),
            strokeWidth: 2.0
        )
    }

    // MARK: - Shared Carved Temple Stone Tablet, Button & Gem Primitives

    private static func drawModalVeil(in ctx: CGContext) {
        ctx.setFillColor(srgb(0.05, 0.04, 0.01, 0.66))
        ctx.fill(CGRect(x: 0, y: 0, width: 1280, height: 900))
    }

    private static func drawCarvedTempleStoneTablet(
        in ctx: CGContext,
        rect: Rect2D,
        headerAccentGold: Bool
    ) {
        let r = cgRect(rect)
        let cut: CGFloat = 20.0
        let outer = makeChamferedRectPath(in: r, chamfer: cut)

        // Heavy stone drop shadow
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -10.0)
        ctx.addPath(outer)
        ctx.setFillColor(srgb(0.02, 0.02, 0.00, 0.76))
        ctx.fillPath()
        ctx.restoreGState()

        // Warm olive-brown carved stone slab
        ctx.saveGState()
        ctx.addPath(outer)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: r,
            top: srgb(0.39, 0.34, 0.16),
            mid: srgb(0.31, 0.27, 0.12),
            bottom: srgb(0.22, 0.19, 0.08)
        )

        // Subtle horizontal masonry seams inside tablet frame
        ctx.setStrokeColor(srgb(0.14, 0.12, 0.05, 0.42))
        ctx.setLineWidth(1.6)
        var sy = r.minY + 56
        while sy < r.maxY - 24 {
            ctx.move(to: CGPoint(x: r.minX, y: sy))
            ctx.addLine(to: CGPoint(x: r.maxX, y: sy))
            ctx.strokePath()
            sy += 64
        }
        ctx.restoreGState()

        // Thick hand-inked outer black contour + sunlit inner bevel
        ctx.addPath(outer)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.98))
        ctx.setLineWidth(4.2)
        ctx.strokePath()

        let bevel = makeChamferedRectPath(in: r.insetBy(dx: 4.5, dy: 4.5), chamfer: cut - 2.5)
        ctx.addPath(bevel)
        ctx.setStrokeColor(headerAccentGold ? srgb(0.76, 0.66, 0.28, 0.72) : srgb(0.68, 0.44, 0.22, 0.68))
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        // Inner recessed sanctuary chamber frame
        let innerRect = r.insetBy(dx: 16, dy: 16)
        let inner = makeChamferedRectPath(in: innerRect, chamfer: 13.0)
        ctx.saveGState()
        ctx.addPath(inner)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: innerRect,
            top: srgb(0.24, 0.21, 0.09, 0.96),
            mid: srgb(0.19, 0.17, 0.07, 0.97),
            bottom: srgb(0.14, 0.12, 0.05, 0.98)
        )
        ctx.restoreGState()

        ctx.addPath(inner)
        ctx.setStrokeColor(srgb(0.06, 0.05, 0.01, 0.95))
        ctx.setLineWidth(2.6)
        ctx.strokePath()

        // Organic jungle vine accents draping on upper-left & upper-right tablet corners
        drawTempleVineGarland(
            in: ctx,
            points: [
                CGPoint(x: r.minX + 18, y: r.maxY - 8),
                CGPoint(x: r.minX + 68, y: r.maxY - 2),
                CGPoint(x: r.minX + 118, y: r.maxY - 12)
            ],
            leafScale: 0.95
        )
        drawTempleVineGarland(
            in: ctx,
            points: [
                CGPoint(x: r.maxX - 18, y: r.maxY - 8),
                CGPoint(x: r.maxX - 68, y: r.maxY - 2),
                CGPoint(x: r.maxX - 118, y: r.maxY - 12)
            ],
            leafScale: 0.95
        )
    }

    private static func drawTempleVineGarland(in ctx: CGContext, points: [CGPoint], leafScale: CGFloat) {
        guard points.count >= 3 else { return }
        ctx.saveGState()
        let p = CGMutablePath()
        p.move(to: points[0])
        p.addQuadCurve(to: points[2], control: points[1])

        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.03, 0.08, 0.02, 0.96))
        ctx.setLineWidth(5.0 * leafScale)
        ctx.setLineCap(.round)
        ctx.strokePath()

        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.16, 0.72, 0.18, 1.0))
        ctx.setLineWidth(2.6 * leafScale)
        ctx.strokePath()

        drawJungleVineLeaf(in: ctx, base: points[0], angle: -0.6, length: 13.0 * leafScale)
        drawJungleVineLeaf(in: ctx, base: points[1], angle: 0.45, length: 14.0 * leafScale)
        drawJungleVineLeaf(in: ctx, base: points[2], angle: -0.35, length: 12.0 * leafScale)
        ctx.restoreGState()
    }

    private static func drawRecessedTabletInset(in ctx: CGContext, rect: Rect2D) {
        let r = cgRect(rect)
        let p = makeChamferedRectPath(in: r, chamfer: 10.0)
        ctx.addPath(p)
        ctx.setFillColor(srgb(0.11, 0.10, 0.04, 0.95))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.54, 0.46, 0.22, 0.62))
        ctx.setLineWidth(1.6)
        ctx.strokePath()
    }

    private static func drawChiseledStoneButton(
        in ctx: CGContext,
        rect: Rect2D,
        title: String,
        fontSize: CGFloat,
        isPrimaryGold: Bool,
        isHovered: Bool,
        animationTime: Double
    ) {
        let r = cgRect(rect)
        let chamfer: CGFloat = min(10.0, r.height * 0.22)
        let outer = makeChamferedRectPath(in: r, chamfer: chamfer)

        if isHovered {
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: r.midX, y: r.midY),
                radius: max(r.width, r.height) * 0.68,
                innerColor: srgb(1.00, 0.86, 0.30, 0.32),
                outerColor: srgb(1.00, 0.72, 0.12, 0.0)
            )
        }

        // Drop shadow
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -3.5)
        ctx.addPath(outer)
        ctx.setFillColor(srgb(0.03, 0.02, 0.00, 0.72))
        ctx.fillPath()
        ctx.restoreGState()

        // Stone / Sculpted Gold-Bezel + Deep Sanctuary Obsidian-Olive Face
        ctx.saveGState()
        ctx.addPath(outer)
        ctx.clip()
        if isPrimaryGold {
            // Gleaming sculpted antique temple gold outer bezel
            drawVerticalGradient(
                in: ctx,
                rect: r,
                top: isHovered ? srgb(1.00, 0.94, 0.56) : srgb(0.95, 0.80, 0.30),
                mid: isHovered ? srgb(0.90, 0.68, 0.16) : srgb(0.78, 0.56, 0.12),
                bottom: srgb(0.48, 0.33, 0.06)
            )
        } else {
            drawVerticalGradient(
                in: ctx,
                rect: r,
                top: isHovered ? srgb(0.52, 0.46, 0.22) : srgb(0.42, 0.36, 0.17),
                mid: isHovered ? srgb(0.39, 0.34, 0.15) : srgb(0.30, 0.26, 0.12),
                bottom: srgb(0.20, 0.17, 0.07)
            )
        }
        ctx.restoreGState()

        // Deep recessed ancient olive-obsidian face so bright gold Roman Small-Caps pop with high contrast!
        let recessedRect = r.insetBy(dx: isPrimaryGold ? 4.6 : 3.4, dy: isPrimaryGold ? 4.6 : 3.4)
        let recessedPath = makeChamferedRectPath(in: recessedRect, chamfer: max(3.0, chamfer - 2.6))
        ctx.saveGState()
        ctx.addPath(recessedPath)
        ctx.clip()
        if isPrimaryGold {
            drawVerticalGradient(
                in: ctx,
                rect: recessedRect,
                top: isHovered ? srgb(0.27, 0.23, 0.10) : srgb(0.21, 0.18, 0.08),
                mid: isHovered ? srgb(0.20, 0.17, 0.07) : srgb(0.15, 0.13, 0.05),
                bottom: srgb(0.11, 0.09, 0.03)
            )
        } else {
            drawVerticalGradient(
                in: ctx,
                rect: recessedRect,
                top: isHovered ? srgb(0.32, 0.28, 0.13) : srgb(0.25, 0.22, 0.10),
                mid: isHovered ? srgb(0.25, 0.21, 0.10) : srgb(0.19, 0.17, 0.07),
                bottom: srgb(0.14, 0.12, 0.05)
            )
        }
        ctx.restoreGState()

        // Black chiseled outer & inner borders + golden rim highlight
        ctx.addPath(outer)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.98))
        ctx.setLineWidth(3.0)
        ctx.strokePath()

        ctx.addPath(recessedPath)
        let rimColor: CGColor
        if isHovered {
            let shimmer = 0.88 + 0.12 * CGFloat(sin(animationTime * 6.0))
            rimColor = srgb(1.00, 0.94, 0.54, shimmer)
        } else if isPrimaryGold {
            rimColor = srgb(0.08, 0.06, 0.02, 0.92)
        } else {
            rimColor = srgb(0.62, 0.54, 0.26, 0.62)
        }
        ctx.setStrokeColor(rimColor)
        ctx.setLineWidth(isHovered ? 2.0 : 1.6)
        ctx.strokePath()

        // Roman Small-Caps Chiseled Label
        drawRomanSmallCaps(
            in: ctx,
            text: title,
            center: CGPoint(x: r.midX, y: r.midY),
            capSize: fontSize,
            smallCapRatio: 0.80,
            kern: 1.0,
            maxWidth: r.width - 22,
            fillTop: isHovered ? srgb(1.00, 0.99, 0.82) : srgb(1.00, 0.93, 0.54),
            fillBottom: isHovered ? srgb(0.96, 0.78, 0.24) : srgb(0.82, 0.60, 0.12),
            strokeColor: srgb(0.04, 0.03, 0.01, 0.98),
            strokeWidth: max(2.8, fontSize * 0.13),
            shadowOffset: CGSize(width: 1.4, height: -2.0)
        )
    }

    private static func drawAudioIconMedallion(
        in ctx: CGContext,
        rect: Rect2D,
        isMusicNote: Bool,
        isEnabled: Bool,
        isHovered: Bool
    ) {
        let r = cgRect(rect)
        let outer = makeChamferedRectPath(in: r, chamfer: 9.0)

        ctx.saveGState()
        ctx.translateBy(x: 0, y: -2.5)
        ctx.addPath(outer)
        ctx.setFillColor(srgb(0.03, 0.02, 0.00, 0.65))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(outer)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: r,
            top: isHovered ? srgb(0.52, 0.46, 0.22) : srgb(0.40, 0.35, 0.16),
            mid: srgb(0.30, 0.26, 0.12),
            bottom: srgb(0.19, 0.16, 0.07)
        )
        ctx.restoreGState()

        ctx.addPath(outer)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.96))
        ctx.setLineWidth(2.8)
        ctx.strokePath()

        let inner = makeChamferedRectPath(in: r.insetBy(dx: 3.0, dy: 3.0), chamfer: 7.0)
        ctx.addPath(inner)
        ctx.setStrokeColor(isHovered ? srgb(1.00, 0.90, 0.44, 0.92) : srgb(0.72, 0.62, 0.28, 0.68))
        ctx.setLineWidth(1.5)
        ctx.strokePath()

        let c = CGPoint(x: r.midX, y: r.midY)
        if isMusicNote {
            drawCompactMusicGlyph(in: ctx, center: c, scale: 1.0, enabled: isEnabled, alpha: 1.0)
        } else {
            drawCompactSpeakerGlyph(in: ctx, center: c, enabled: isEnabled)
        }
    }

    private static func drawCompactMusicGlyph(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat,
        enabled: Bool,
        alpha: CGFloat
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        let gold = enabled ? srgb(0.98, 0.84, 0.28, alpha) : srgb(0.58, 0.54, 0.44, alpha * 0.85)
        let dark = srgb(0.05, 0.04, 0.01, 0.95 * alpha)

        // Beamed double eighth-note '♫'
        ctx.setFillColor(dark)
        ctx.fillEllipse(in: CGRect(x: -11.5, y: -10.5, width: 10.0, height: 7.8))
        ctx.fillEllipse(in: CGRect(x: 1.5, y: -8.5, width: 10.0, height: 7.8))

        ctx.setStrokeColor(dark)
        ctx.setLineWidth(5.0)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: -3.0, y: -6.5))
        ctx.addLine(to: CGPoint(x: -3.0, y: 8.0))
        ctx.addLine(to: CGPoint(x: 10.0, y: 10.5))
        ctx.addLine(to: CGPoint(x: 10.0, y: -4.5))
        ctx.strokePath()

        ctx.setFillColor(gold)
        ctx.fillEllipse(in: CGRect(x: -10.2, y: -9.3, width: 7.6, height: 5.6))
        ctx.fillEllipse(in: CGRect(x: 2.8, y: -7.3, width: 7.6, height: 5.6))

        ctx.setStrokeColor(gold)
        ctx.setLineWidth(2.6)
        ctx.move(to: CGPoint(x: -3.0, y: -6.5))
        ctx.addLine(to: CGPoint(x: -3.0, y: 8.0))
        ctx.addLine(to: CGPoint(x: 10.0, y: 10.5))
        ctx.addLine(to: CGPoint(x: 10.0, y: -4.5))
        ctx.strokePath()

        if !enabled {
            ctx.setStrokeColor(srgb(0.92, 0.22, 0.14, 0.95 * alpha))
            ctx.setLineWidth(3.2)
            ctx.move(to: CGPoint(x: -12, y: 11))
            ctx.addLine(to: CGPoint(x: 12, y: -11))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawCompactSpeakerGlyph(in ctx: CGContext, center: CGPoint, enabled: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)

        let gold = enabled ? srgb(0.98, 0.84, 0.28, 1.0) : srgb(0.58, 0.54, 0.44, 0.85)
        let cone = CGMutablePath()
        cone.move(to: CGPoint(x: -11, y: -4.5))
        cone.addLine(to: CGPoint(x: -5, y: -4.5))
        cone.addLine(to: CGPoint(x: 2.5, y: -10.5))
        cone.addLine(to: CGPoint(x: 2.5, y: 10.5))
        cone.addLine(to: CGPoint(x: -5, y: 4.5))
        cone.addLine(to: CGPoint(x: -11, y: 4.5))
        cone.closeSubpath()

        ctx.addPath(cone)
        ctx.setStrokeColor(srgb(0.05, 0.04, 0.01, 0.95))
        ctx.setLineWidth(3.8)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(cone)
        ctx.setFillColor(gold)
        ctx.fillPath()

        if enabled {
            for r in [CGFloat(6.5), CGFloat(11.0)] {
                let wave = CGMutablePath()
                wave.addArc(center: CGPoint(x: 2.0, y: 0), radius: r, startAngle: -0.65, endAngle: 0.65, clockwise: false)
                ctx.addPath(wave)
                ctx.setStrokeColor(gold)
                ctx.setLineWidth(2.2)
                ctx.setLineCap(.round)
                ctx.strokePath()
            }
        } else {
            ctx.setStrokeColor(srgb(0.92, 0.22, 0.14, 0.95))
            ctx.setLineWidth(3.2)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: -12, y: 11))
            ctx.addLine(to: CGPoint(x: 12, y: -11))
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    private enum BrilliantGemPalette {
        case ruby
        case sapphire
        case emerald
        case amber
        case slateMuted

        var colors: (table: CGColor, crownL: CGColor, crownR: CGColor, pavL: CGColor, pavR: CGColor, glint: CGColor) {
            switch self {
            case .ruby:
                return (
                    srgb(1.00, 0.34, 0.26),
                    srgb(1.00, 0.64, 0.56),
                    srgb(0.88, 0.12, 0.10),
                    srgb(0.72, 0.06, 0.08),
                    srgb(0.46, 0.02, 0.04),
                    srgb(1.00, 0.92, 0.90, 0.92)
                )
            case .sapphire:
                return (
                    srgb(0.32, 0.84, 1.00),
                    srgb(0.72, 0.96, 1.00),
                    srgb(0.14, 0.64, 0.96),
                    srgb(0.08, 0.44, 0.80),
                    srgb(0.04, 0.24, 0.54),
                    srgb(0.92, 0.99, 1.00, 0.92)
                )
            case .emerald:
                return (
                    srgb(0.28, 0.96, 0.48),
                    srgb(0.68, 1.00, 0.76),
                    srgb(0.14, 0.80, 0.34),
                    srgb(0.08, 0.58, 0.22),
                    srgb(0.04, 0.36, 0.13),
                    srgb(0.92, 1.00, 0.94, 0.92)
                )
            case .amber:
                return (
                    srgb(1.00, 0.72, 0.20),
                    srgb(1.00, 0.90, 0.52),
                    srgb(0.94, 0.52, 0.08),
                    srgb(0.78, 0.36, 0.04),
                    srgb(0.52, 0.20, 0.02),
                    srgb(1.00, 0.96, 0.80, 0.92)
                )
            case .slateMuted:
                return (
                    srgb(0.46, 0.52, 0.46),
                    srgb(0.58, 0.64, 0.58),
                    srgb(0.36, 0.42, 0.36),
                    srgb(0.28, 0.32, 0.28),
                    srgb(0.20, 0.24, 0.20),
                    srgb(0.74, 0.80, 0.74, 0.55)
                )
            }
        }
    }

    private static func drawBrilliantCutGem(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        palette: BrilliantGemPalette
    ) {
        let c = palette.colors
        let tl = CGPoint(x: center.x - radius * 0.58, y: center.y + radius * 0.72)
        let tr = CGPoint(x: center.x + radius * 0.58, y: center.y + radius * 0.72)
        let gr = CGPoint(x: center.x + radius * 1.02, y: center.y + radius * 0.24)
        let cb = CGPoint(x: center.x, y: center.y - radius * 0.96)
        let gl = CGPoint(x: center.x - radius * 1.02, y: center.y + radius * 0.24)

        let outer = CGMutablePath()
        outer.move(to: tl)
        outer.addLine(to: tr)
        outer.addLine(to: gr)
        outer.addLine(to: cb)
        outer.addLine(to: gl)
        outer.closeSubpath()

        let itl = CGPoint(x: center.x - radius * 0.34, y: center.y + radius * 0.48)
        let itr = CGPoint(x: center.x + radius * 0.34, y: center.y + radius * 0.48)
        let igr = CGPoint(x: center.x + radius * 0.50, y: center.y + radius * 0.20)
        let igl = CGPoint(x: center.x - radius * 0.50, y: center.y + radius * 0.20)

        ctx.saveGState()
        fillQuad(in: ctx, tl, tr, itr, itl, color: c.crownL)
        fillQuad(in: ctx, tr, gr, igr, itr, color: c.crownR)
        fillQuad(in: ctx, gl, tl, itl, igl, color: c.crownL)
        fillTriangle(in: ctx, gl, igl, cb, color: c.pavL)
        fillTriangle(in: ctx, igl, igr, cb, color: c.table)
        fillTriangle(in: ctx, igr, gr, cb, color: c.pavR)
        fillQuad(in: ctx, itl, itr, igr, igl, color: c.table)

        ctx.setStrokeColor(c.glint)
        ctx.setLineWidth(max(1.0, radius * 0.045))
        ctx.move(to: itl)
        ctx.addLine(to: itr)
        ctx.addLine(to: igr)
        ctx.addLine(to: igl)
        ctx.closePath()
        ctx.strokePath()

        ctx.addPath(outer)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.98))
        ctx.setLineWidth(max(2.0, radius * 0.085))
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawCarvedHazardRelief(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        cause: CharacterDeathCause?,
        animationTime: Double
    ) {
        ctx.saveGState()
        let disc = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.setFillColor(srgb(0.11, 0.10, 0.04, 0.98))
        ctx.fillEllipse(in: disc)

        ctx.saveGState()
        ctx.addEllipse(in: disc.insetBy(dx: 5, dy: 5))
        ctx.clip()

        let poolColor: CGColor
        let crestColor: CGColor
        switch cause {
        case .greenGooHazard:
            poolColor = srgb(0.18, 0.84, 0.26, 0.88)
            crestColor = srgb(0.68, 1.00, 0.44, 0.95)
        case .waterHazard:
            poolColor = srgb(0.14, 0.68, 0.96, 0.88)
            crestColor = srgb(0.76, 0.96, 1.00, 0.95)
        default:
            poolColor = srgb(0.94, 0.32, 0.06, 0.88)
            crestColor = srgb(1.00, 0.86, 0.28, 0.95)
        }

        let liquidTopY = center.y - radius * 0.28
        ctx.setFillColor(poolColor)
        ctx.fill(CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 0.72))

        ctx.setStrokeColor(crestColor)
        ctx.setLineWidth(3.0)
        ctx.move(to: CGPoint(x: center.x - radius, y: liquidTopY))
        ctx.addQuadCurve(
            to: CGPoint(x: center.x + radius, y: liquidTopY),
            control: CGPoint(x: center.x, y: liquidTopY + CGFloat(sin(animationTime * 4.0)) * 5.0)
        )
        ctx.strokePath()

        // Rising steam clouds
        let drift = CGFloat(sin(animationTime * 3.2)) * 4.0
        ctx.setFillColor(srgb(0.88, 0.90, 0.86, 0.72))
        ctx.fillEllipse(in: CGRect(x: center.x - 24 + drift, y: center.y - 8, width: 24, height: 20))
        ctx.fillEllipse(in: CGRect(x: center.x + 2 - drift, y: center.y - 4, width: 22, height: 20))
        ctx.setFillColor(srgb(0.98, 0.98, 0.96, 0.88))
        ctx.fillEllipse(in: CGRect(x: center.x - 13, y: center.y + 8, width: 26, height: 22))
        ctx.restoreGState()

        ctx.setStrokeColor(srgb(0.76, 0.62, 0.24, 0.90))
        ctx.setLineWidth(3.2)
        ctx.strokeEllipse(in: disc)
        ctx.setStrokeColor(srgb(0.04, 0.03, 0.01, 0.98))
        ctx.setLineWidth(2.4)
        ctx.strokeEllipse(in: disc.insetBy(dx: -2, dy: -2))
        ctx.restoreGState()
    }

    // MARK: - Vector Roman Small-Caps & Outlined Serif Typography Engine (Zero Missing Glyphs)

    private static func drawRomanSmallCaps(
        in ctx: CGContext,
        text: String,
        center: CGPoint,
        capSize: CGFloat,
        smallCapRatio: CGFloat,
        kern: CGFloat,
        maxWidth: CGFloat? = nil,
        fillTop: CGColor,
        fillBottom: CGColor,
        strokeColor: CGColor,
        strokeWidth: CGFloat,
        shadowOffset: CGSize,
        pulse: CGFloat = 1.0
    ) {
        guard !text.isEmpty else { return }

        // Build word-initial full caps + body small caps (authentic Oslo Albet Trajan/Roman style!)
        var rawSegs: [(str: String, isFullCap: Bool)] = []
        var prevWasSpaceOrPunct = true
        for ch in text {
            if ch == " " || ch == "—" || ch == "•" || ch == ":" || ch == "/" {
                rawSegs.append((String(ch), false))
                prevWasSpaceOrPunct = true
            } else if ch.isNumber {
                rawSegs.append((String(ch), true))
                prevWasSpaceOrPunct = false
            } else {
                let up = String(ch).uppercased()
                rawSegs.append((up, prevWasSpaceOrPunct))
                prevWasSpaceOrPunct = false
            }
        }

        func measureAt(baseCap: CGFloat, baseKern: CGFloat) -> (
            totalW: CGFloat,
            capAscent: CGFloat,
            capDescent: CGFloat,
            items: [(line: CTLine, font: CTFont, adv: CGFloat)]
        ) {
            let fullFont = cachedFont(name: "Palatino-Bold", size: baseCap)
            let smallFont = cachedFont(name: "Palatino-Bold", size: baseCap * smallCapRatio)
            var items: [(line: CTLine, font: CTFont, adv: CGFloat)] = []
            items.reserveCapacity(rawSegs.count)
            var totalW: CGFloat = 0
            var capAsc: CGFloat = baseCap * 0.74
            var capDesc: CGFloat = baseCap * 0.18

            for (idx, seg) in rawSegs.enumerated() {
                let font = seg.isFullCap ? fullFont : smallFont
                let m = makeSingleFontLine(text: seg.str, font: font, kern: 0)
                if seg.isFullCap {
                    capAsc = max(capAsc, m.ascent)
                    capDesc = max(capDesc, m.descent)
                }
                let extraKern = (idx < rawSegs.count - 1) ? baseKern : 0
                let adv = m.width + extraKern
                items.append((m.line, font, adv))
                totalW += adv
            }
            return (totalW, capAsc, capDesc, items)
        }

        var effCap = capSize * pulse
        var effKern = kern * pulse
        var measured = measureAt(baseCap: effCap, baseKern: effKern)
        if let maxW = maxWidth, maxW > 12, measured.totalW > maxW, measured.totalW > 0.1 {
            let scale = max(0.48, (maxW / measured.totalW) * 0.96)
            effCap *= scale
            effKern *= scale
            measured = measureAt(baseCap: effCap, baseKern: effKern)
        }

        let baselineY = center.y - (measured.capAscent - measured.capDescent) * 0.5
        var cursorX = center.x - measured.totalW * 0.5
        let combined = CGMutablePath()
        for item in measured.items {
            appendGlyphs(from: item.line, font: item.font, origin: CGPoint(x: cursorX, y: baselineY), to: combined)
            cursorX += item.adv
        }

        let bounds = combined.boundingBoxOfPath
        guard !bounds.isEmpty && !bounds.isNull else { return }

        // 1. Drop shadow
        ctx.saveGState()
        ctx.translateBy(x: shadowOffset.width, y: shadowOffset.height)
        ctx.addPath(combined)
        ctx.setFillColor(srgb(0.03, 0.02, 0.00, 0.76))
        ctx.fillPath()
        ctx.restoreGState()

        // 2. Crisp dark outer outline
        ctx.saveGState()
        ctx.addPath(combined)
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(strokeWidth)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Vertical metallic gold / stone gradient fill
        ctx.saveGState()
        ctx.addPath(combined)
        ctx.clip()
        drawTwoStopGradient(in: ctx, rect: bounds.insetBy(dx: -2, dy: -2), top: fillTop, bottom: fillBottom)
        ctx.restoreGState()
    }

    private static func drawOutlinedSerifText(
        in ctx: CGContext,
        text: String,
        center: CGPoint,
        fontSize: CGFloat,
        fillTop: CGColor,
        fillBottom: CGColor,
        strokeColor: CGColor,
        strokeWidth: CGFloat
    ) {
        guard !text.isEmpty else { return }
        let font = cachedFont(name: "TimesNewRomanPS-BoldMT", size: fontSize)
        let m = makeSingleFontLine(text: text, font: font, kern: 0.4)
        let origin = CGPoint(
            x: center.x - m.width * 0.5,
            y: center.y - (m.ascent - m.descent) * 0.5
        )
        let path = CGMutablePath()
        appendGlyphs(from: m.line, font: font, origin: origin, to: path)
        let bounds = path.boundingBoxOfPath
        guard !bounds.isEmpty && !bounds.isNull else { return }

        ctx.saveGState()
        ctx.translateBy(x: 1.0, y: -1.8)
        ctx.addPath(path)
        ctx.setFillColor(srgb(0.02, 0.02, 0.00, 0.72))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(strokeWidth)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        drawTwoStopGradient(in: ctx, rect: bounds.insetBy(dx: -1, dy: -1), top: fillTop, bottom: fillBottom)
        ctx.restoreGState()
    }

    private static func makeSingleFontLine(
        text: String,
        font: CTFont,
        kern: CGFloat
    ) -> (line: CTLine, width: CGFloat, ascent: CGFloat, descent: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTKernAttributeName as String): NSNumber(value: Double(kern))
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr as CFAttributedString)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let typoW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let trailingW = CGFloat(CTLineGetTrailingWhitespaceWidth(line))
        let width = (text == " ") ? max(CTFontGetSize(font) * 0.36, typoW + trailingW) : (typoW + trailingW)
        return (line, width, ascent, descent)
    }

    private static func appendGlyphs(
        from line: CTLine,
        font: CTFont,
        origin: CGPoint,
        to target: CGMutablePath
    ) {
        let cfRuns = CTLineGetGlyphRuns(line)
        let runCount = CFArrayGetCount(cfRuns)
        for rIdx in 0..<runCount {
            guard let rawPtr = CFArrayGetValueAtIndex(cfRuns, rIdx) else { continue }
            let run = unsafeBitCast(rawPtr, to: CTRun.self)
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = Array(repeating: CGGlyph(), count: count)
            var positions = Array(repeating: CGPoint.zero, count: count)
            CTRunGetGlyphs(run, CFRangeMake(0, count), &glyphs)
            CTRunGetPositions(run, CFRangeMake(0, count), &positions)
            for i in 0..<count {
                if let gp = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    let t = CGAffineTransform(translationX: origin.x + positions[i].x, y: origin.y + positions[i].y)
                    target.addPath(gp, transform: t)
                }
            }
        }
    }

    private static func cachedFont(name: String, size: CGFloat) -> CTFont {
        CTFontCreateWithName(name as CFString, max(6.0, size), nil)
    }

    // MARK: - Low-Level Geometry, Color & Gradient Helpers

    private static let sharedSRGBSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    @inline(__always)
    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    @inline(__always)
    private static func cgPoint(_ v: Vec2) -> CGPoint {
        CGPoint(x: v.x, y: v.y)
    }

    @inline(__always)
    private static func cgRect(_ r: Rect2D) -> CGRect {
        CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
    }

    private static func formatDetailedTime(_ seconds: Double) -> String {
        let clamped = max(0.0, seconds)
        let whole = Int(clamped)
        let tenths = Int(((clamped - Double(whole)) * 10.0).rounded(.down)) % 10
        return String(format: "%02d:%02d.%d", whole / 60, whole % 60, tenths)
    }

    private static func fillTriangle(in ctx: CGContext, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint, color: CGColor) {
        let p = CGMutablePath()
        p.move(to: a)
        p.addLine(to: b)
        p.addLine(to: c)
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

    private static func fillQuad(in ctx: CGContext, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, color: CGColor) {
        let p = CGMutablePath()
        p.move(to: a)
        p.addLine(to: b)
        p.addLine(to: c)
        p.addLine(to: d)
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

    private static func makeChamferedRectPath(in rect: CGRect, chamfer: CGFloat) -> CGPath {
        let c = min(chamfer, min(rect.width, rect.height) * 0.45)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: rect.minX + c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - c))
        p.closeSubpath()
        return p
    }

    private static func drawTwoStopGradient(in ctx: CGContext, rect: CGRect, top: CGColor, bottom: CGColor) {
        guard let grad = CGGradient(
            colorsSpace: sharedSRGBSpace,
            colors: [top, bottom] as CFArray,
            locations: [0.0, 1.0]
        ) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private static func drawVerticalGradient(
        in ctx: CGContext,
        rect: CGRect,
        top: CGColor,
        mid: CGColor,
        bottom: CGColor
    ) {
        guard let grad = CGGradient(
            colorsSpace: sharedSRGBSpace,
            colors: [top, mid, bottom] as CFArray,
            locations: [0.0, 0.52, 1.0]
        ) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private static func drawRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        innerColor: CGColor,
        outerColor: CGColor
    ) {
        guard radius > 0.5,
              let grad = CGGradient(
                  colorsSpace: sharedSRGBSpace,
                  colors: [innerColor, outerColor] as CFArray,
                  locations: [0.0, 1.0]
              ) else { return }
        ctx.saveGState()
        ctx.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: [.drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private static func drawEdgeVignette(in ctx: CGContext, rect: CGRect, maxAlpha: CGFloat) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerR = hypot(rect.width * 0.58, rect.height * 0.58)
        let innerR = min(rect.width, rect.height) * 0.34
        guard let grad = CGGradient(
            colorsSpace: sharedSRGBSpace,
            colors: [srgb(0, 0, 0, 0.0), srgb(0.05, 0.04, 0.01, maxAlpha)] as CFArray,
            locations: [0.0, 1.0]
        ) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: innerR,
            endCenter: center,
            endRadius: outerR,
            options: [.drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }
}
