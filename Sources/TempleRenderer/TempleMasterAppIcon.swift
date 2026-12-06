import Foundation
import CoreGraphics
import TempleCore

// TRACK M4 EXCLUSIVE FILE: TempleMasterAppIcon.swift
// Native macOS Apple HIG Continuous-Squircle Master AppIcon (1024px -> 16px) & Container Cover Renderer
// Faithful to Oslo Albet's classic "Fireboy & Watergirl 1: The Forest Temple":
// - Exact Apple HIG 824x824 continuous superellipse squircle on a 1024x1024 canvas with pixel-scaled dual drop shadows
// - Deep emerald-moss ancient carved Forest Temple voussoir stone archway, recessed masonry, warm wall torches & vines
// - Authentic Oslo Albet big-head proportions:
//   * Left: Fireboy leaping heroically with unified 5-lock S-curve living flame crown, vermilion-to-gold core glow & bold eyes
//   * Right: Watergirl leaping gracefully with smooth glossy water-drop head, multi-ribbon S-wave ponytail, eyelashes & pearls
// - Central radiant triad of classic brilliant-cut Forest Temple diamonds (Ruby Red, Giant Royal Green Emerald, Sapphire Blue)
// - Bottom recessed stone basins with interwoven molten lava waves & crystal-aqua water waves separated by a carved keystone
// - Multi-resolution optical DetailLevel + 2x supersampling so 1024px, 256px, 64px, 32px, and 16px are all razor-sharp

public enum TempleMasterAppIcon: Sendable {

    // MARK: - Public Contract API

    /// Primary M4 entry point wired by Manager (`TempleMasterCompositor.exportAppIconPNG`).
    /// Renders onto a Y-up `CGContext` of `size x size` pixels (16 ... 2048).
    public static func render(in ctx: CGContext, size: CGFloat) {
        let targetSide = max(16.0, min(2048.0, size))
        let targetPixels = max(16, Int(targetSide.rounded()))
        let detail = DetailLevel(targetPixelSize: targetPixels)

        // 2x supersampling up to 1024px (renders at 2048x2048 for 1024px, 64x64 for 32px, 32x32 for 16px)
        // for cinema-grade subpixel anti-aliasing on curved flame locks, diamond facets, and squircle bevels.
        let supersamplePixels = min(2048, targetPixels * 2)
        if let cgImage = renderSupersampledIconImage(renderPixels: supersamplePixels, detail: detail) {
            ctx.saveGState()
            ctx.clear(CGRect(x: 0, y: 0, width: targetSide, height: targetSide))
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetSide, height: targetSide))
            ctx.restoreGState()
            return
        }

        // Direct fallback onto caller context if offscreen buffer allocation ever fails
        renderDirectDesignCanvas(in: ctx, pixelSize: targetSide, detail: detail)
    }

    /// Convenience overload matching legacy `Double` callers if needed.
    public static func render(in ctx: CGContext, pixelSize: Double) {
        render(in: ctx, size: CGFloat(pixelSize))
    }

    /// Optional 16:10 (`960x600`) App Store / Old Games Hub card cover renderer with 2x supersampled subpixel AA.
    public static func renderEditorialCover(in ctx: CGContext, canvasSize: CGSize) {
        let w = max(64.0, canvasSize.width)
        let h = max(64.0, canvasSize.height)
        let ssW = min(3840, max(128, Int((w * 2.0).rounded())))
        let ssH = min(2400, max(128, Int((h * 2.0).rounded())))
        if let cgImage = renderSupersampledCanvasImage(pixelWidth: ssW, pixelHeight: ssH, drawBlock: { offCtx in
            renderEditorialCoverDirect(in: offCtx, canvasSize: CGSize(width: ssW, height: ssH), targetShortSide: Int(min(w, h)))
        }) {
            ctx.saveGState()
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            ctx.restoreGState()
            return
        }
        renderEditorialCoverDirect(in: ctx, canvasSize: CGSize(width: w, height: h), targetShortSide: Int(min(w, h)))
    }

    private static func renderEditorialCoverDirect(in ctx: CGContext, canvasSize: CGSize, targetShortSide: Int) {
        let w = max(64.0, canvasSize.width)
        let h = max(64.0, canvasSize.height)
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let designW: CGFloat = 960.0
        let designH: CGFloat = 600.0
        ctx.scaleBy(x: w / designW, y: h / designH)

        let fullRect = CGRect(x: 0, y: 0, width: designW, height: designH)
        let detail = DetailLevel(targetPixelSize: targetShortSide)

        drawSanctuaryBackdrop(in: ctx, rect: fullRect, center: CGPoint(x: 480, y: 310), detail: detail)
        drawVoussoirTempleArchway(in: ctx, center: CGPoint(x: 480, y: 292), outerRadius: 382, innerRadius: 314, baseBottomY: 112, detail: detail)
        drawSanctuaryVolumetricGlows(
            in: ctx,
            fireCenter: CGPoint(x: 266, y: 262),
            waterCenter: CGPoint(x: 694, y: 266),
            emeraldCenter: CGPoint(x: 480, y: 492),
            scale: 0.96
        )

        // Twin side-by-side carved Fire (♂) & Water (♀) sanctuary exit doors in central chamber (100% unobstructed!)
        ctx.setFillColor(srgb(0.38, 0.35, 0.20, 0.96))
        ctx.fill(CGRect(x: 382, y: 108, width: 196, height: 14))
        ctx.setStrokeColor(srgb(0.84, 0.74, 0.38, 0.65))
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: 382, y: 108, width: 196, height: 14))
        drawTempleRuneSanctuaryDoor(in: ctx, bottomCenter: CGPoint(x: 434, y: 120), scale: 0.80, isFire: true)
        drawTempleRuneSanctuaryDoor(in: ctx, bottomCenter: CGPoint(x: 526, y: 120), scale: 0.80, isFire: false)

        drawTempleWallTorch(in: ctx, center: CGPoint(x: 84, y: 392), scale: 0.96, detail: detail)
        drawTempleWallTorch(in: ctx, center: CGPoint(x: 876, y: 392), scale: 0.96, detail: detail)

        drawTriElementalDiamonds(
            in: ctx,
            emeraldCenter: CGPoint(x: 480, y: 498),
            emeraldRadius: 64,
            rubyCenter: CGPoint(x: 378, y: 466),
            sapphireCenter: CGPoint(x: 582, y: 466),
            sideRadius: 34,
            detail: detail
        )

        drawElementalPoolsAndKeystone(in: ctx, bounds: CGRect(x: 0, y: 0, width: designW, height: 118), centerX: 480, detail: detail)
        drawHeroicFireboy(in: ctx, pivot: CGPoint(x: 270, y: 266), scale: 0.88, detail: detail)
        drawHeroicWatergirl(in: ctx, pivot: CGPoint(x: 686, y: 270), scale: 0.88, detail: detail)
        drawCanopyMossAndVines(in: ctx, bounds: fullRect, detail: detail)

        // Subtle warm golden-olive temple frame
        ctx.setStrokeColor(srgb(0.80, 0.68, 0.34, 0.62))
        ctx.setLineWidth(4.0)
        ctx.stroke(fullRect.insetBy(dx: 2, dy: 2))
        ctx.restoreGState()
    }

    /// Optional 16:9 (`1600x900`) Old Games Hub Hero Banner renderer with 2x supersampled subpixel AA.
    public static func renderEditorialHeroBanner(in ctx: CGContext, canvasSize: CGSize) {
        let w = max(64.0, canvasSize.width)
        let h = max(64.0, canvasSize.height)
        let ssW = min(4096, max(128, Int((w * 2.0).rounded())))
        let ssH = min(2304, max(128, Int((h * 2.0).rounded())))
        if let cgImage = renderSupersampledCanvasImage(pixelWidth: ssW, pixelHeight: ssH, drawBlock: { offCtx in
            renderEditorialHeroBannerDirect(in: offCtx, canvasSize: CGSize(width: ssW, height: ssH), targetShortSide: Int(min(w, h)))
        }) {
            ctx.saveGState()
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            ctx.restoreGState()
            return
        }
        renderEditorialHeroBannerDirect(in: ctx, canvasSize: CGSize(width: w, height: h), targetShortSide: Int(min(w, h)))
    }

    private static func renderEditorialHeroBannerDirect(in ctx: CGContext, canvasSize: CGSize, targetShortSide: Int) {
        let w = max(64.0, canvasSize.width)
        let h = max(64.0, canvasSize.height)
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let designW: CGFloat = 1600.0
        let designH: CGFloat = 900.0
        ctx.scaleBy(x: w / designW, y: h / designH)

        let fullRect = CGRect(x: 0, y: 0, width: designW, height: designH)
        let stageCenterX: CGFloat = 1136.0
        let detail = DetailLevel(targetPixelSize: targetShortSide)

        drawSanctuaryBackdrop(in: ctx, rect: fullRect, center: CGPoint(x: stageCenterX, y: 455), detail: detail)
        drawVoussoirTempleArchway(in: ctx, center: CGPoint(x: stageCenterX, y: 416), outerRadius: 432, innerRadius: 356, baseBottomY: 204, detail: detail)
        drawSanctuaryVolumetricGlows(
            in: ctx,
            fireCenter: CGPoint(x: 924, y: 404),
            waterCenter: CGPoint(x: 1344, y: 408),
            emeraldCenter: CGPoint(x: stageCenterX, y: 618),
            scale: 1.04
        )

        // Twin side-by-side carved sanctuary doors on central background dais (100% unobstructed inside 3.3:1 Hero crop!)
        ctx.setFillColor(srgb(0.38, 0.35, 0.20, 0.96))
        ctx.fill(CGRect(x: 1036, y: 248, width: 200, height: 14))
        ctx.setStrokeColor(srgb(0.84, 0.74, 0.38, 0.65))
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: 1036, y: 248, width: 200, height: 14))
        drawTempleRuneSanctuaryDoor(in: ctx, bottomCenter: CGPoint(x: 1088, y: 260), scale: 0.80, isFire: true)
        drawTempleRuneSanctuaryDoor(in: ctx, bottomCenter: CGPoint(x: 1184, y: 260), scale: 0.80, isFire: false)

        drawTempleWallTorch(in: ctx, center: CGPoint(x: 736, y: 536), scale: 1.00, detail: detail)
        drawTempleWallTorch(in: ctx, center: CGPoint(x: 1534, y: 536), scale: 1.00, detail: detail)

        // Gems staged cleanly inside y = 556..686 (zero overlap with Fireboy/Watergirl & 100% uncropped in Old Games Hero!)
        drawTriElementalDiamonds(
            in: ctx,
            emeraldCenter: CGPoint(x: stageCenterX, y: 622),
            emeraldRadius: 68,
            rubyCenter: CGPoint(x: 1028, y: 590),
            sapphireCenter: CGPoint(x: 1244, y: 590),
            sideRadius: 36,
            detail: detail
        )

        drawElementalPoolsAndKeystone(in: ctx, bounds: CGRect(x: 680, y: 154, width: 920, height: 108), centerX: stageCenterX, detail: detail)
        // Lower carved stone foundation beneath hero crop band
        ctx.setFillColor(srgb(0.11, 0.11, 0.06, 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: designW, height: 156))

        drawHeroicFireboy(in: ctx, pivot: CGPoint(x: 928, y: 412), scale: 0.92, detail: detail)
        drawHeroicWatergirl(in: ctx, pivot: CGPoint(x: 1332, y: 416), scale: 0.92, detail: detail)

        // Canopy vines anchored at both full-bleed top AND Hero crop ceiling (y = 702)
        drawCanopyMossAndVines(in: ctx, bounds: CGRect(x: 700, y: 200, width: 880, height: 502), detail: detail)

        // Left 48% smooth dark temple scrim for crisp white Hero typography in Old Games Hub
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.05, 0.05, 0.03, 0.94),
                srgb(0.07, 0.07, 0.04, 0.82),
                srgb(0.08, 0.08, 0.04, 0.0)
            ],
            locations: [0.0, 0.36, 0.58],
            start: CGPoint(x: 0, y: 450),
            end: CGPoint(x: designW, y: 450)
        )
        ctx.restoreGState()
    }

    // MARK: - Optical Detail Scaling Across 16px ... 1024px

    private struct DetailLevel: Sendable {
        let targetPixelSize: Int

        var showMicroStoneCracks: Bool { targetPixelSize >= 128 }
        var showArchVoussoirJoints: Bool { targetPixelSize >= 64 }
        var showWallTorches: Bool { targetPixelSize >= 64 }
        var showVinesAndLeaves: Bool { targetPixelSize >= 48 }
        var showSideDiamonds: Bool { targetPixelSize >= 48 }
        var showFineDiamondFacets: Bool { targetPixelSize >= 48 }
        var showSparklesAndEmbers: Bool { targetPixelSize >= 48 }

        /// Boosts silhouette contours at small Dock / Finder / Menu sizes while preserving luminous face fill area.
        var contourBoost: CGFloat {
            if targetPixelSize <= 16 { return 1.85 }
            if targetPixelSize <= 32 { return 1.45 }
            if targetPixelSize <= 64 { return 1.18 }
            return 1.0
        }
    }

    // MARK: - Core 1024x1024 Apple HIG Squircle Compositor

    private static func renderSupersampledCanvasImage(
        pixelWidth: Int,
        pixelHeight: Int,
        drawBlock: (CGContext) -> Void
    ) -> CGImage? {
        let cs = sharedSRGBSpace()
        guard let offscreen = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        drawBlock(offscreen)
        return offscreen.makeImage()
    }

    private static func renderSupersampledIconImage(renderPixels: Int, detail: DetailLevel) -> CGImage? {
        renderSupersampledCanvasImage(pixelWidth: renderPixels, pixelHeight: renderPixels) { offscreen in
            renderDirectDesignCanvas(in: offscreen, pixelSize: CGFloat(renderPixels), detail: detail)
        }
    }

    private static func renderDirectDesignCanvas(in ctx: CGContext, pixelSize: CGFloat, detail: DetailLevel) {
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        ctx.clear(CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))

        let designSize: CGFloat = 1024.0
        let deviceScale = pixelSize / designSize
        ctx.scaleBy(x: deviceScale, y: deviceScale)

        // Exact Apple HIG macOS squircle: 824x824 centered inside 1024x1024 (80.47% span, 100pt margin)
        let squircleRect = CGRect(x: 100.0, y: 100.0, width: 824.0, height: 824.0)
        let squirclePath = makeContinuousSquirclePath(in: squircleRect, cornerSpanRatio: 0.295)

        // 1. Dual-Pass Apple HIG Drop Shadows (strictly scaled to device pixels!)
        drawSquircleDropShadows(in: ctx, squirclePath: squirclePath, deviceScale: deviceScale)

        // 2. Clip to Outer Squircle Chassis
        ctx.saveGState()
        ctx.addPath(squirclePath)
        ctx.clip()

        // Sculpted Ancient Mossy Obsidian-Bronze Outer Frame
        drawSculptedTempleChassis(in: ctx, rect: squircleRect, detail: detail)

        // Inner Recessed Sanctuary Portal (inset 28pt -> 768x768 at 128..896)
        let innerInset: CGFloat = detail.targetPixelSize <= 32 ? 22.0 : 28.0
        let sanctuaryRect = squircleRect.insetBy(dx: innerInset, dy: innerInset)
        let sanctuaryPath = makeContinuousSquirclePath(in: sanctuaryRect, cornerSpanRatio: 0.282)

        // Deep chiseled step shadow into sanctuary recess
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -5.0 * deviceScale),
            blur: max(1.0, 12.0 * deviceScale),
            color: srgb(0.01, 0.02, 0.01, 0.88)
        )
        ctx.addPath(sanctuaryPath)
        ctx.setFillColor(srgb(0.05, 0.08, 0.05, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // 3. Clip to Inner Forest Temple Sanctuary
        ctx.saveGState()
        ctx.addPath(sanctuaryPath)
        ctx.clip()

        // 3A. Deep Vaulted Forest Temple Stone Backdrop & Ashlar Masonry
        drawSanctuaryBackdrop(in: ctx, rect: sanctuaryRect, center: CGPoint(x: 512, y: 512), detail: detail)

        // 3B. Sculpted Voussoir Keystone Archway & Carved Pilasters
        drawVoussoirTempleArchway(
            in: ctx,
            center: CGPoint(x: 512, y: 526),
            outerRadius: 374,
            innerRadius: 304,
            baseBottomY: 224,
            detail: detail
        )

        // 3C. Tri-Elemental Volumetric Sanctuary Blooms (Warm Lava-Gold Left, Ice-Cyan Right, Emerald Crown)
        drawSanctuaryVolumetricGlows(
            in: ctx,
            fireCenter: CGPoint(x: 326, y: 432),
            waterCenter: CGPoint(x: 698, y: 432),
            emeraldCenter: CGPoint(x: 512, y: 744),
            scale: 1.0
        )

        // 3D. Recessed Flickering Wall Torches Centered High on Pilasters (generous clearance above both crowns!)
        if detail.showWallTorches {
            drawTempleWallTorch(in: ctx, center: CGPoint(x: 166, y: 648), scale: 0.86, detail: detail)
            drawTempleWallTorch(in: ctx, center: CGPoint(x: 858, y: 648), scale: 0.86, detail: detail)
        }

        // 3E. Radiant Tri-Color Brilliant-Cut Forest Temple Diamonds (Ruby, Giant Royal Emerald, Sapphire)
        drawTriElementalDiamonds(
            in: ctx,
            emeraldCenter: CGPoint(x: 512, y: 760),
            emeraldRadius: detail.targetPixelSize <= 32 ? 92.0 : 82.0,
            rubyCenter: CGPoint(x: 394, y: 718),
            sapphireCenter: CGPoint(x: 630, y: 718),
            sideRadius: 40.0,
            detail: detail
        )

        // 3F. Bottom Recessed Stone Basins with Molten Lava & Crystal Water Waves + Center Keystone
        let poolBounds = CGRect(
            x: sanctuaryRect.minX,
            y: sanctuaryRect.minY,
            width: sanctuaryRect.width,
            height: 120.0
        )
        drawElementalPoolsAndKeystone(in: ctx, bounds: poolBounds, centerX: 512.0, detail: detail)

        // 3G. Heroic Leaping Fireboy (Left) & Watergirl (Right) — Bold Oslo Albet Close-Mid Framing!
        let charScale: CGFloat = detail.targetPixelSize <= 32 ? 1.15 : 1.08
        drawHeroicFireboy(
            in: ctx,
            pivot: CGPoint(x: 308, y: 420),
            scale: charScale,
            detail: detail
        )
        drawHeroicWatergirl(
            in: ctx,
            pivot: CGPoint(x: 682, y: 428),
            scale: charScale,
            detail: detail
        )

        // 3H. Overhanging Jungle Moss Garlands & Swaying Canopy Vines
        drawCanopyMossAndVines(in: ctx, bounds: sanctuaryRect, detail: detail)

        // Inner ambient shadow vignette around sanctuary recess lip
        ctx.saveGState()
        ctx.addPath(sanctuaryPath)
        ctx.setStrokeColor(srgb(0.05, 0.04, 0.02, 0.65))
        ctx.setLineWidth(7.0 * detail.contourBoost)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.restoreGState() // End sanctuaryPath clip

        // 4. Antique Inlaid Temple Gold Filigree Bezel around Sanctuary Portal
        drawBeveledPathStroke(
            in: ctx,
            path: sanctuaryPath,
            bounds: sanctuaryRect,
            lineWidth: 4.2 * detail.contourBoost,
            topColor: srgb(1.0, 0.91, 0.54, 0.92),
            midColor: srgb(0.68, 0.52, 0.18, 0.80),
            bottomColor: srgb(0.96, 0.78, 0.34, 0.72)
        )

        // 5. Outer Squircle Specular Crown & Warm Golden-Olive Temple Rim
        let outerRimRect = squircleRect.insetBy(dx: 2.2 * detail.contourBoost, dy: 2.2 * detail.contourBoost)
        let outerRimPath = makeContinuousSquirclePath(in: outerRimRect, cornerSpanRatio: 0.295)
        drawBeveledPathStroke(
            in: ctx,
            path: outerRimPath,
            bounds: outerRimRect,
            lineWidth: 4.5 * detail.contourBoost,
            topColor: srgb(0.94, 0.86, 0.52, 0.72),
            midColor: srgb(0.46, 0.42, 0.24, 0.46),
            bottomColor: srgb(0.92, 0.68, 0.32, 0.50)
        )

        ctx.restoreGState() // End outer squircle clip
        ctx.restoreGState()
    }

    // MARK: - Layer 1: Squircle Shadows, Mossy Stone Chassis & Vaulted Archway

    private static func drawSquircleDropShadows(in ctx: CGContext, squirclePath: CGPath, deviceScale: CGFloat) {
        // Deep soft ambient shadow
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -18.0 * deviceScale),
            blur: max(1.2, 32.0 * deviceScale),
            color: srgb(0.01, 0.03, 0.01, 0.42)
        )
        ctx.addPath(squirclePath)
        ctx.setFillColor(srgb(0.07, 0.10, 0.06, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Crisp Dock grounding shadow
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -5.5 * deviceScale),
            blur: max(0.8, 10.0 * deviceScale),
            color: srgb(0.0, 0.01, 0.0, 0.30)
        )
        ctx.addPath(squirclePath)
        ctx.setFillColor(srgb(0.07, 0.10, 0.06, 1.0))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawSculptedTempleChassis(in ctx: CGContext, rect: CGRect, detail: DetailLevel) {
        // Authentic Forest Temple warm olive-ochre carved stone chassis (calibrated to T_M11_02 & official refs)
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.36, 0.34, 0.19, 1.0), // Top sunlit warm olive-ochre crown (#5C5730)
                srgb(0.26, 0.25, 0.14, 1.0), // Mid carved temple olive (#424024)
                srgb(0.17, 0.16, 0.09, 1.0), // Deep ancient olive-umber (#2B2917)
                srgb(0.11, 0.11, 0.06, 1.0)  // Shadowed temple base (#1C1C0F)
            ],
            locations: [0.0, 0.34, 0.76, 1.0],
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY)
        )

        // Bottom-left warm lava bounce & bottom-right cool water bounce along stone bezel
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 270, y: 120),
            innerRadius: 10,
            outerRadius: 290,
            innerColor: srgb(1.0, 0.44, 0.08, 0.34),
            outerColor: srgb(1.0, 0.30, 0.04, 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 754, y: 120),
            innerRadius: 10,
            outerRadius: 290,
            innerColor: srgb(0.08, 0.76, 1.0, 0.34),
            outerColor: srgb(0.04, 0.45, 0.95, 0.0)
        )

        // Chiseled stone block joints on the outer bezel
        if detail.showArchVoussoirJoints {
            ctx.saveGState()
            ctx.setStrokeColor(srgb(0.07, 0.06, 0.03, 0.62))
            ctx.setLineWidth(2.8)
            let ticks: [CGFloat] = [260, 420, 604, 764]
            for pos in ticks {
                ctx.move(to: CGPoint(x: pos, y: rect.maxY))
                ctx.addLine(to: CGPoint(x: pos, y: rect.maxY - 30))
                ctx.move(to: CGPoint(x: pos, y: rect.minY))
                ctx.addLine(to: CGPoint(x: pos, y: rect.minY + 30))
                ctx.move(to: CGPoint(x: rect.minX, y: pos))
                ctx.addLine(to: CGPoint(x: rect.minX + 30, y: pos))
                ctx.move(to: CGPoint(x: rect.maxX, y: pos))
                ctx.addLine(to: CGPoint(x: rect.maxX - 30, y: pos))
            }
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static func drawSanctuaryBackdrop(in ctx: CGContext, rect: CGRect, center: CGPoint, detail: DetailLevel) {
        // Rich warm olive-ochre ancient Forest Temple chamber backdrop with deep dramatic contrast
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.11, 0.11, 0.06, 1.0), // Upper vaulted shadow (#1C1C0F)
                srgb(0.19, 0.18, 0.10, 1.0), // Warm olive-umber ashlar wall (#302E1A)
                srgb(0.24, 0.22, 0.13, 1.0), // Torch-lit sanctuary stone (#3D3821)
                srgb(0.10, 0.10, 0.06, 1.0)  // Lower alcove shadow (#1A1A0F)
            ],
            locations: [0.0, 0.38, 0.72, 1.0],
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY)
        )

        // Warm golden-olive temple sun-shaft descending from keystone crown
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y + 185),
            innerRadius: 20,
            outerRadius: 430,
            innerColor: srgb(0.76, 0.68, 0.34, 0.24),
            outerColor: srgb(0.18, 0.17, 0.09, 0.0)
        )

        // Staggered ancient carved stone ashlar courses in deep background
        if detail.showArchVoussoirJoints {
            ctx.saveGState()
            let rowH: CGFloat = 68.0
            let colW: CGFloat = 124.0
            var rowIdx = 0
            var y = rect.minY + 110.0
            while y < rect.maxY - 20.0 {
                // Deep olive-umber mortar groove + warm ochre top stone bevel highlight
                ctx.setStrokeColor(srgb(0.08, 0.07, 0.04, 0.56))
                ctx.setLineWidth(3.2)
                ctx.move(to: CGPoint(x: rect.minX, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
                ctx.strokePath()

                ctx.setStrokeColor(srgb(0.54, 0.49, 0.29, 0.18))
                ctx.setLineWidth(1.8)
                ctx.move(to: CGPoint(x: rect.minX, y: y - 2.4))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y - 2.4))
                ctx.strokePath()

                let stagger: CGFloat = (rowIdx % 2 == 0) ? 0.0 : (colW * 0.5)
                var x = rect.minX + stagger
                ctx.setStrokeColor(srgb(0.08, 0.07, 0.04, 0.46))
                ctx.setLineWidth(2.8)
                while x < rect.maxX {
                    ctx.move(to: CGPoint(x: x, y: y))
                    ctx.addLine(to: CGPoint(x: x, y: min(rect.maxY, y + rowH)))
                    x += colW
                }
                ctx.strokePath()

                y += rowH
                rowIdx += 1
            }

            // Faint ancient sacred astrolabe rings behind the heroes
            ctx.setStrokeColor(srgb(0.66, 0.60, 0.34, 0.14))
            ctx.setLineWidth(2.4)
            for r in [CGFloat(158), CGFloat(236)] {
                ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            }
            ctx.restoreGState()
        }
    }

    private static func drawVoussoirTempleArchway(
        in ctx: CGContext,
        center: CGPoint,
        outerRadius: CGFloat,
        innerRadius: CGFloat,
        baseBottomY: CGFloat,
        detail: DetailLevel
    ) {
        ctx.saveGState()
        let pierWidth = outerRadius - innerRadius

        // Left & right carved temple pilasters supporting the arch
        let leftPier = CGRect(x: center.x - outerRadius, y: baseBottomY, width: pierWidth, height: center.y - baseBottomY + 4)
        let rightPier = CGRect(x: center.x + innerRadius, y: baseBottomY, width: pierWidth, height: center.y - baseBottomY + 4)

        for pier in [leftPier, rightPier] {
            ctx.saveGState()
            ctx.clip(to: pier)
            drawLinearGradient(
                in: ctx,
                colors: [
                    srgb(0.28, 0.26, 0.15, 0.98),
                    srgb(0.39, 0.36, 0.21, 0.98),
                    srgb(0.21, 0.19, 0.11, 0.98)
                ],
                locations: [0.0, 0.45, 1.0],
                start: CGPoint(x: pier.minX, y: pier.midY),
                end: CGPoint(x: pier.maxX, y: pier.midY)
            )
            ctx.restoreGState()

            ctx.setStrokeColor(srgb(0.08, 0.07, 0.04, 0.78))
            ctx.setLineWidth(3.0)
            ctx.stroke(pier)

            // Carved stone capital moulding at arch springline
            let capRect = CGRect(x: pier.minX - 6, y: center.y - 14, width: pier.width + 12, height: 22)
            ctx.setFillColor(srgb(0.42, 0.39, 0.23, 1.0))
            ctx.fill(capRect)
            ctx.setStrokeColor(srgb(0.82, 0.70, 0.34, 0.62))
            ctx.setLineWidth(2.2)
            ctx.stroke(capRect)

            if detail.showMicroStoneCracks {
                drawCarvedSpiralRune(in: ctx, center: CGPoint(x: pier.midX, y: (baseBottomY + center.y) * 0.5 - 24), size: 32, alpha: 0.42)
                drawCarvedSpiralRune(in: ctx, center: CGPoint(x: pier.midX, y: (baseBottomY + center.y) * 0.5 + 56), size: 32, alpha: 0.42)
            }
        }

        // Semicircular vaulted stone arch band (0 ... pi)
        let archRing = CGMutablePath()
        archRing.addArc(center: center, radius: outerRadius, startAngle: 0, endAngle: .pi, clockwise: false)
        archRing.addLine(to: CGPoint(x: center.x - innerRadius, y: center.y))
        archRing.addArc(center: center, radius: innerRadius, startAngle: .pi, endAngle: 0, clockwise: true)
        archRing.closeSubpath()

        ctx.saveGState()
        ctx.addPath(archRing)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.44, 0.41, 0.24, 0.98),
                srgb(0.32, 0.30, 0.17, 0.98),
                srgb(0.21, 0.20, 0.11, 0.98)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: center.x, y: center.y + outerRadius),
            end: CGPoint(x: center.x, y: center.y)
        )

        // Radial voussoir stone joints
        if detail.showArchVoussoirJoints {
            let segments = 11
            ctx.setStrokeColor(srgb(0.09, 0.08, 0.04, 0.72))
            ctx.setLineWidth(3.2)
            for i in 1..<segments {
                let ang = CGFloat(i) * (.pi / CGFloat(segments))
                ctx.move(to: CGPoint(x: center.x + cos(ang) * innerRadius, y: center.y + sin(ang) * innerRadius))
                ctx.addLine(to: CGPoint(x: center.x + cos(ang) * outerRadius, y: center.y + sin(ang) * outerRadius))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Crisp inner warm gold-olive arch intrados rim
        ctx.beginPath()
        ctx.addArc(center: center, radius: innerRadius, startAngle: 0, endAngle: .pi, clockwise: false)
        ctx.setStrokeColor(srgb(0.84, 0.73, 0.36, 0.68))
        ctx.setLineWidth(3.4 * detail.contourBoost)
        ctx.strokePath()

        ctx.beginPath()
        ctx.addArc(center: center, radius: outerRadius, startAngle: 0, endAngle: .pi, clockwise: false)
        ctx.setStrokeColor(srgb(0.08, 0.07, 0.04, 0.82))
        ctx.setLineWidth(3.5)
        ctx.strokePath()

        // Sculpted Central Crown Keystone at top of arch
        if detail.showArchVoussoirJoints {
            let ksTopY = center.y + outerRadius + 8
            let ksBotY = center.y + innerRadius - 8
            let keystone = CGMutablePath()
            keystone.move(to: CGPoint(x: center.x - 42, y: ksTopY))
            keystone.addLine(to: CGPoint(x: center.x + 42, y: ksTopY))
            keystone.addLine(to: CGPoint(x: center.x + 28, y: ksBotY))
            keystone.addLine(to: CGPoint(x: center.x - 28, y: ksBotY))
            keystone.closeSubpath()

            ctx.saveGState()
            ctx.addPath(keystone)
            ctx.clip()
            drawLinearGradient(
                in: ctx,
                colors: [srgb(0.50, 0.46, 0.27, 1.0), srgb(0.31, 0.28, 0.16, 1.0)],
                locations: [0.0, 1.0],
                start: CGPoint(x: center.x, y: ksTopY),
                end: CGPoint(x: center.x, y: ksBotY)
            )
            ctx.restoreGState()

            ctx.addPath(keystone)
            ctx.setStrokeColor(srgb(0.90, 0.78, 0.38, 0.82))
            ctx.setLineWidth(2.6)
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    private static func drawSanctuaryVolumetricGlows(
        in ctx: CGContext,
        fireCenter: CGPoint,
        waterCenter: CGPoint,
        emeraldCenter: CGPoint,
        scale: CGFloat
    ) {
        // Left blazing molten-amber volumetric aura behind Fireboy
        drawRadialGlow(
            in: ctx,
            center: fireCenter,
            innerRadius: 18 * scale,
            outerRadius: 340 * scale,
            innerColor: srgb(1.0, 0.44, 0.06, 0.66),
            outerColor: srgb(0.86, 0.14, 0.02, 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: fireCenter.x + 10, y: fireCenter.y + 30),
            innerRadius: 8 * scale,
            outerRadius: 190 * scale,
            innerColor: srgb(1.0, 0.80, 0.18, 0.44),
            outerColor: srgb(1.0, 0.45, 0.05, 0.0)
        )

        // Right crystalline sapphire-aqua volumetric aura behind Watergirl
        drawRadialGlow(
            in: ctx,
            center: waterCenter,
            innerRadius: 18 * scale,
            outerRadius: 340 * scale,
            innerColor: srgb(0.06, 0.74, 1.0, 0.66),
            outerColor: srgb(0.02, 0.26, 0.86, 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: waterCenter.x - 10, y: waterCenter.y + 30),
            innerRadius: 8 * scale,
            outerRadius: 190 * scale,
            innerColor: srgb(0.62, 0.96, 1.0, 0.44),
            outerColor: srgb(0.08, 0.68, 1.0, 0.0)
        )

        // Upper-center sacred Forest Emerald caustic halo
        drawRadialGlow(
            in: ctx,
            center: emeraldCenter,
            innerRadius: 14 * scale,
            outerRadius: 235 * scale,
            innerColor: srgb(0.20, 0.98, 0.52, 0.58),
            outerColor: srgb(0.06, 0.62, 0.28, 0.0)
        )
    }

    private static func drawTempleWallTorch(in ctx: CGContext, center: CGPoint, scale: CGFloat, detail: DetailLevel) {
        ctx.saveGState()
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y + 22 * scale),
            innerRadius: 4 * scale,
            outerRadius: 108 * scale,
            innerColor: srgb(1.0, 0.72, 0.22, 0.42),
            outerColor: srgb(0.95, 0.36, 0.04, 0.0)
        )

        // Bronze wall sconce cup & stem
        let cup = CGMutablePath()
        cup.move(to: CGPoint(x: center.x - 12 * scale, y: center.y + 6 * scale))
        cup.addLine(to: CGPoint(x: center.x + 12 * scale, y: center.y + 6 * scale))
        cup.addLine(to: CGPoint(x: center.x + 5 * scale, y: center.y - 28 * scale))
        cup.addLine(to: CGPoint(x: center.x - 5 * scale, y: center.y - 28 * scale))
        cup.closeSubpath()
        ctx.addPath(cup)
        ctx.setFillColor(srgb(0.28, 0.20, 0.11, 1.0))
        ctx.fillPath()

        ctx.setFillColor(srgb(0.76, 0.58, 0.24, 1.0))
        ctx.fill(CGRect(x: center.x - 14 * scale, y: center.y + 3 * scale, width: 28 * scale, height: 5.5 * scale))

        // Layered torch flame
        drawSCurveFlameLock(
            in: ctx,
            base: CGPoint(x: center.x, y: center.y + 8 * scale),
            tip: CGPoint(x: center.x + 3 * scale, y: center.y + 48 * scale),
            halfWidth: 13 * scale,
            bend: -4 * scale,
            color: srgb(0.98, 0.36, 0.06, 0.96)
        )
        drawSCurveFlameLock(
            in: ctx,
            base: CGPoint(x: center.x, y: center.y + 9 * scale),
            tip: CGPoint(x: center.x + 1.5 * scale, y: center.y + 35 * scale),
            halfWidth: 7.5 * scale,
            bend: -2 * scale,
            color: srgb(1.0, 0.90, 0.36, 0.98)
        )
        _ = detail
        ctx.restoreGState()
    }

    /// Authentic Forest Temple carved khaki-olive sanctuary exit door with glowing Fire (`♂`) or Water (`♀`) sigil.
    private static func drawTempleRuneSanctuaryDoor(
        in ctx: CGContext,
        bottomCenter: CGPoint,
        scale: CGFloat,
        isFire: Bool
    ) {
        ctx.saveGState()
        ctx.translateBy(x: bottomCenter.x, y: bottomCenter.y)
        ctx.scaleBy(x: scale, y: scale)

        // Stepped bright warm khaki-limestone door architrave (#ADA068 with crisp #121007 ink contour per WAVE_2_FEEDBACK)
        let frameRect = CGRect(x: -48, y: 0, width: 96, height: 136)
        let framePath = makeTopChamferedPlinthPath(frameRect, chamfer: 14)
        ctx.addPath(framePath)
        ctx.setFillColor(srgb(0.68, 0.63, 0.41, 0.98))
        ctx.fillPath()
        ctx.addPath(framePath)
        ctx.setStrokeColor(srgb(0.07, 0.06, 0.03, 0.96))
        ctx.setLineWidth(3.6)
        ctx.strokePath()

        // Inner recessed dark olive sliding stone slab
        let slabRect = CGRect(x: -33, y: 4, width: 66, height: 110)
        let slabPath = makeTopChamferedPlinthPath(slabRect, chamfer: 8)
        ctx.addPath(slabPath)
        ctx.setFillColor(srgb(0.20, 0.21, 0.12, 0.98))
        ctx.fillPath()
        ctx.addPath(slabPath)
        ctx.setStrokeColor(srgb(0.86, 0.76, 0.42, 0.68))
        ctx.setLineWidth(2.2)
        ctx.strokePath()

        // Bold glowing Fire (♂) or Water (♀) ancient elemental sigil inlaid in slab center
        let sigilColor = isFire ? srgb(1.0, 0.38, 0.12, 1.0) : srgb(0.24, 0.86, 1.0, 1.0)
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 0, y: 58),
            innerRadius: 3,
            outerRadius: 36,
            innerColor: isFire ? srgb(1.0, 0.46, 0.10, 0.62) : srgb(0.16, 0.84, 1.0, 0.62),
            outerColor: srgb(0, 0, 0, 0)
        )
        ctx.setStrokeColor(sigilColor)
        ctx.setLineWidth(5.2)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let ringRect = CGRect(x: -14, y: isFire ? 41 : 51, width: 28, height: 28)
        ctx.strokeEllipse(in: ringRect)
        ctx.beginPath()
        if isFire {
            // Classic Fireboy ♂ spear arrow pointing upper-right
            ctx.move(to: CGPoint(x: 10, y: 65))
            ctx.addLine(to: CGPoint(x: 22, y: 77))
            ctx.move(to: CGPoint(x: 11, y: 77))
            ctx.addLine(to: CGPoint(x: 22, y: 77))
            ctx.addLine(to: CGPoint(x: 22, y: 66))
        } else {
            // Classic Watergirl ♀ cross pointing downward
            ctx.move(to: CGPoint(x: 0, y: 51))
            ctx.addLine(to: CGPoint(x: 0, y: 29))
            ctx.move(to: CGPoint(x: -11, y: 40))
            ctx.addLine(to: CGPoint(x: 11, y: 40))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Layer 2: Authentic Brilliant-Cut Forest Temple Diamonds (Ruby, Emerald, Sapphire)

    private enum JewelPalette {
        case rubyRed
        case royalEmerald
        case sapphireBlue

        var contour: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 0.26, green: 0.02, blue: 0.04, alpha: 0.96)
            case .royalEmerald: return CGColor(srgbRed: 0.02, green: 0.20, blue: 0.09, alpha: 0.96)
            case .sapphireBlue: return CGColor(srgbRed: 0.02, green: 0.11, blue: 0.30, alpha: 0.96)
            }
        }
        var crownLeftHighlight: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 1.00, green: 0.78, blue: 0.74, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.78, green: 1.00, blue: 0.86, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.80, green: 0.97, blue: 1.00, alpha: 1.0)
            }
        }
        var crownCenter: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 1.00, green: 0.38, blue: 0.34, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.32, green: 0.98, blue: 0.60, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.32, green: 0.85, blue: 1.00, alpha: 1.0)
            }
        }
        var crownRight: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 0.88, green: 0.12, blue: 0.16, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.08, green: 0.76, blue: 0.40, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.05, green: 0.54, blue: 0.94, alpha: 1.0)
            }
        }
        var tableTop: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 1.00, green: 0.56, blue: 0.52, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.54, green: 1.00, blue: 0.74, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.58, green: 0.93, blue: 1.00, alpha: 1.0)
            }
        }
        var pavilionLeft: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 0.98, green: 0.22, blue: 0.22, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.16, green: 0.90, blue: 0.48, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.12, green: 0.74, blue: 1.00, alpha: 1.0)
            }
        }
        var pavilionCenter: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 0.82, green: 0.07, blue: 0.12, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.06, green: 0.68, blue: 0.34, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.04, green: 0.46, blue: 0.88, alpha: 1.0)
            }
        }
        var pavilionRight: CGColor {
            switch self {
            case .rubyRed: return CGColor(srgbRed: 0.54, green: 0.03, blue: 0.08, alpha: 1.0)
            case .royalEmerald: return CGColor(srgbRed: 0.03, green: 0.44, blue: 0.21, alpha: 1.0)
            case .sapphireBlue: return CGColor(srgbRed: 0.02, green: 0.27, blue: 0.62, alpha: 1.0)
            }
        }
    }

    private static func drawTriElementalDiamonds(
        in ctx: CGContext,
        emeraldCenter: CGPoint,
        emeraldRadius: CGFloat,
        rubyCenter: CGPoint,
        sapphireCenter: CGPoint,
        sideRadius: CGFloat,
        detail: DetailLevel
    ) {
        // Subtle sacred golden sunburst spokes behind the central Emerald
        if detail.showSparklesAndEmbers {
            ctx.saveGState()
            ctx.translateBy(x: emeraldCenter.x, y: emeraldCenter.y)
            ctx.setStrokeColor(srgb(0.86, 1.0, 0.72, 0.24))
            ctx.setLineWidth(3.2)
            ctx.setLineCap(.round)
            for i in 0..<12 {
                let a = CGFloat(i) * (.pi / 6.0) + 0.26
                let r0 = emeraldRadius * 0.92
                let r1 = emeraldRadius * ((i % 2 == 0) ? 1.42 : 1.20)
                ctx.move(to: CGPoint(x: cos(a) * r0, y: sin(a) * r0))
                ctx.addLine(to: CGPoint(x: cos(a) * r1, y: sin(a) * r1))
            }
            ctx.strokePath()
            ctx.restoreGState()
        }

        if detail.showSideDiamonds {
            drawRadialGlow(
                in: ctx,
                center: rubyCenter,
                innerRadius: 4,
                outerRadius: sideRadius * 2.1,
                innerColor: srgb(1.0, 0.24, 0.20, 0.52),
                outerColor: srgb(1.0, 0.12, 0.08, 0.0)
            )
            drawBrilliantCutDiamond(
                in: ctx,
                center: rubyCenter,
                radius: sideRadius,
                tiltRadians: -0.19,
                palette: .rubyRed,
                detail: detail
            )

            drawRadialGlow(
                in: ctx,
                center: sapphireCenter,
                innerRadius: 4,
                outerRadius: sideRadius * 2.1,
                innerColor: srgb(0.12, 0.78, 1.0, 0.52),
                outerColor: srgb(0.04, 0.42, 1.0, 0.0)
            )
            drawBrilliantCutDiamond(
                in: ctx,
                center: sapphireCenter,
                radius: sideRadius,
                tiltRadians: 0.19,
                palette: .sapphireBlue,
                detail: detail
            )
        }

        // Central Giant Forest Temple Emerald
        drawBrilliantCutDiamond(
            in: ctx,
            center: emeraldCenter,
            radius: emeraldRadius,
            tiltRadians: 0.0,
            palette: .royalEmerald,
            detail: detail
        )
    }

    /// Authentic Forest Temple flat-table brilliant-cut diamond (matches `steam_official_01.jpg` 1:1).
    private static func drawBrilliantCutDiamond(
        in ctx: CGContext,
        center: CGPoint,
        radius r: CGFloat,
        tiltRadians: CGFloat,
        palette: JewelPalette,
        detail: DetailLevel
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        if abs(tiltRadians) > 0.001 {
            ctx.rotate(by: tiltRadians)
        }

        // Canonical Forest Temple diamond vertices:
        // Flat top table, wide faceted girdle, pointed bottom culet
        let tl = CGPoint(x: -0.54 * r, y: 0.66 * r)
        let tr = CGPoint(x: 0.54 * r, y: 0.66 * r)
        let gl = CGPoint(x: -1.00 * r, y: 0.18 * r)
        let gml = CGPoint(x: -0.36 * r, y: 0.18 * r)
        let gmr = CGPoint(x: 0.36 * r, y: 0.18 * r)
        let gr = CGPoint(x: 1.00 * r, y: 0.18 * r)
        let culet = CGPoint(x: 0.0, y: -0.86 * r)

        let outerHull = CGMutablePath()
        outerHull.move(to: tl)
        outerHull.addLine(to: tr)
        outerHull.addLine(to: gr)
        outerHull.addLine(to: culet)
        outerHull.addLine(to: gl)
        outerHull.closeSubpath()

        // Contour-hugging jewel outer bloom + crisp drop shadow behind gem
        let dv = ctx.convertToDeviceSpace(CGSize(width: 1.0, height: 0.0))
        let devUnit = max(0.05, hypot(dv.width, dv.height))
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -0.05 * r * devUnit),
            blur: max(1.0, 0.28 * r * devUnit),
            color: palette.crownCenter
        )
        ctx.addPath(outerHull)
        ctx.setFillColor(palette.pavilionCenter)
        ctx.fillPath()
        ctx.restoreGState()

        if detail.showFineDiamondFacets {
            // 1. Crown Left Facet (gl -> tl -> gml)
            fillPolygon(in: ctx, points: [gl, tl, gml], color: palette.crownLeftHighlight)
            // 2. Crown Center Table Trapezoid (tl -> tr -> gmr -> gml) with luminous axial sheen
            fillPolygon(in: ctx, points: [tl, tr, gmr, gml], color: palette.tableTop)
            // 3. Crown Right Facet (tr -> gr -> gmr)
            fillPolygon(in: ctx, points: [tr, gr, gmr], color: palette.crownRight)
            // 4. Pavilion Left Facet (gl -> gml -> culet)
            fillPolygon(in: ctx, points: [gl, gml, culet], color: palette.pavilionLeft)
            // 5. Pavilion Center Facet (gml -> gmr -> culet) with deep crystal internal fire
            let pavCenter = CGMutablePath()
            pavCenter.move(to: gml)
            pavCenter.addLine(to: gmr)
            pavCenter.addLine(to: culet)
            pavCenter.closeSubpath()
            ctx.saveGState()
            ctx.addPath(pavCenter)
            ctx.clip()
            drawLinearGradient(
                in: ctx,
                colors: [palette.crownCenter, palette.pavilionCenter, palette.pavilionRight],
                locations: [0.0, 0.58, 1.0],
                start: CGPoint(x: 0, y: 0.18 * r),
                end: culet
            )
            ctx.restoreGState()
            // 6. Pavilion Right Facet (gmr -> gr -> culet)
            fillPolygon(in: ctx, points: [gmr, gr, culet], color: palette.pavilionRight)

            // Gleaming inner table reflection slash
            fillPolygon(
                in: ctx,
                points: [
                    CGPoint(x: -0.38 * r, y: 0.56 * r),
                    CGPoint(x: 0.16 * r, y: 0.56 * r),
                    CGPoint(x: -0.04 * r, y: 0.26 * r),
                    CGPoint(x: -0.30 * r, y: 0.26 * r)
                ],
                color: srgb(1.0, 1.0, 1.0, 0.42)
            )

            // Crisp internal white crystal facet ridges
            ctx.setStrokeColor(srgb(1.0, 1.0, 1.0, 0.64))
            ctx.setLineWidth(max(1.4, r * 0.034))
            ctx.setLineJoin(.round)
            ctx.beginPath()
            // Girdle line
            ctx.move(to: gl)
            ctx.addLine(to: gr)
            // Crown-to-culet ribs
            ctx.move(to: tl)
            ctx.addLine(to: gml)
            ctx.addLine(to: culet)
            ctx.move(to: tr)
            ctx.addLine(to: gmr)
            ctx.addLine(to: culet)
            // Inner table gleam
            ctx.move(to: tl)
            ctx.addLine(to: tr)
            ctx.strokePath()
        } else {
            // Simplified high-contrast 2-tone gem for 16px/32px clarity
            fillPolygon(in: ctx, points: [tl, tr, gr, gl], color: palette.tableTop)
            fillPolygon(in: ctx, points: [gl, gr, culet], color: palette.crownCenter)
        }

        // Bold outer jewel contour for unmistakable Dock readability
        ctx.addPath(outerHull)
        ctx.setStrokeColor(palette.contour)
        ctx.setLineWidth(max(2.6, r * 0.068) * detail.contourBoost)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Four-point starlight specular glint on top-left crown corner
        if detail.showSparklesAndEmbers {
            drawStarSparkle(in: ctx, center: CGPoint(x: -0.48 * r, y: 0.46 * r), radius: r * 0.24)
        }

        ctx.restoreGState()
    }

    // MARK: - Layer 3A: Authentic Oslo Albet Fireboy (True Two-Pass Seamless Flash Silhouette & Living Flame Head)

    private static func drawHeroicFireboy(
        in ctx: CGContext,
        pivot: CGPoint,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        ctx.saveGState()
        ctx.translateBy(x: pivot.x, y: pivot.y)
        ctx.scaleBy(x: scale, y: scale)
        // Slight heroic forward-right leap tilt
        ctx.rotate(by: -0.070)

        let darkInk = srgb(0.22, 0.03, 0.00, 0.98)
        let contourW = 7.2 * detail.contourBoost

        // Construct all Fireboy anatomical paths up front for True Two-Pass Flash Rendering (ZERO joint seams!)
        let backLegPath = makeTaperedLimbPath(
            hip: CGPoint(x: -18, y: -94),
            control: CGPoint(x: -44, y: -134),
            tip: CGPoint(x: -64, y: -168),
            startRadius: 15.0,
            endRadius: 11.5
        )
        let frontThighPath = makeTaperedLimbPath(
            hip: CGPoint(x: 18, y: -92),
            control: CGPoint(x: 38, y: -108),
            tip: CGPoint(x: 50, y: -124),
            startRadius: 15.5,
            endRadius: 13.0
        )
        let frontShinPath = makeTaperedLimbPath(
            hip: CGPoint(x: 50, y: -124),
            control: CGPoint(x: 42, y: -146),
            tip: CGPoint(x: 30, y: -166),
            startRadius: 13.0,
            endRadius: 11.2
        )
        let frontFootPath = CGPath(
            ellipseIn: CGRect(x: 18.0, y: -176.5, width: 29.0, height: 19.0),
            transform: nil
        )
        let outerArmPath = makeTaperedLimbPath(
            hip: CGPoint(x: -36, y: -44),
            control: CGPoint(x: -74, y: -60),
            tip: CGPoint(x: -96, y: -92),
            startRadius: 13.5,
            endRadius: 11.2
        )
        let innerArmPath = makeTaperedLimbPath(
            hip: CGPoint(x: 34, y: -42),
            control: CGPoint(x: 76, y: -22),
            tip: CGPoint(x: 104, y: 18),
            startRadius: 14.0,
            endRadius: 12.0
        )

        let torsoPath = CGMutablePath()
        torsoPath.move(to: CGPoint(x: -38, y: -30))
        torsoPath.addCurve(
            to: CGPoint(x: -30, y: -108),
            control1: CGPoint(x: -46, y: -62),
            control2: CGPoint(x: -42, y: -94)
        )
        torsoPath.addQuadCurve(to: CGPoint(x: 32, y: -108), control: CGPoint(x: 1, y: -120))
        torsoPath.addCurve(
            to: CGPoint(x: 40, y: -30),
            control1: CGPoint(x: 44, y: -92),
            control2: CGPoint(x: 48, y: -60)
        )
        torsoPath.closeSubpath()

        let outerFlameHead = makeFireboyHeadPath(inset: 0.0)
        let midFlameHead = makeFireboyHeadPath(inset: 10.5)
        let innerCoreFlame = makeFireboyInnerCorePath()

        let allBodyPaths: [CGPath] = [
            backLegPath, frontThighPath, frontShinPath, frontFootPath,
            outerArmPath, torsoPath, innerArmPath, outerFlameHead
        ]

        // Pass 0: Silhouette-Hugging Warm Amber Elemental Aura
        let fbDv = ctx.convertToDeviceSpace(CGSize(width: 1.0, height: 0.0))
        let fbDevUnit = max(0.05, hypot(fbDv.width, fbDv.height))
        ctx.saveGState()
        ctx.setShadow(
            offset: .zero,
            blur: max(1.2, 26.0 * fbDevUnit),
            color: srgb(1.0, 0.48, 0.06, 0.80)
        )
        for p in allBodyPaths {
            ctx.addPath(p)
        }
        ctx.setFillColor(srgb(1.0, 0.30, 0.02, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Pass 1: Unified Exterior Dark Flash Ink Contour Around Entire Silhouette (ZERO interior joint rings!)
        ctx.saveGState()
        ctx.setStrokeColor(darkInk)
        ctx.setLineWidth(contourW * 1.66)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        for p in allBodyPaths {
            ctx.addPath(p)
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Pass 2: Seamless Elemental Interior Fills & Golden Core Highlights
        let limbBaseFill = srgb(0.96, 0.26, 0.02, 1.0)
        let limbFrontFill = srgb(1.0, 0.38, 0.04, 1.0)
        for p in [backLegPath, outerArmPath] {
            ctx.addPath(p)
            ctx.setFillColor(limbBaseFill)
            ctx.fillPath()
        }
        for p in [frontThighPath, frontShinPath, frontFootPath, innerArmPath] {
            ctx.addPath(p)
            ctx.setFillColor(limbFrontFill)
            ctx.fillPath()
        }

        // Seamless Flame Torso Gradient
        ctx.saveGState()
        ctx.addPath(torsoPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 0.66, 0.10, 1.0),
                srgb(0.98, 0.32, 0.03, 1.0),
                srgb(0.86, 0.16, 0.01, 1.0)
            ],
            locations: [0.0, 0.56, 1.0],
            start: CGPoint(x: 4, y: -26),
            end: CGPoint(x: 0, y: -116)
        )
        ctx.restoreGState()

        // Fiery Sunny-Gold Inner Limb & Chest Core Glows (merges arms/legs/torso into living fire!)
        ctx.saveGState()
        ctx.setStrokeColor(srgb(1.0, 0.84, 0.20, 0.72))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(9.5)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -18, y: -94))
        ctx.addQuadCurve(to: CGPoint(x: -62, y: -164), control: CGPoint(x: -44, y: -134))
        ctx.move(to: CGPoint(x: 18, y: -92))
        ctx.addLine(to: CGPoint(x: 50, y: -124))
        ctx.addLine(to: CGPoint(x: 31, y: -164))
        ctx.move(to: CGPoint(x: -36, y: -44))
        ctx.addQuadCurve(to: CGPoint(x: -94, y: -90), control: CGPoint(x: -74, y: -60))
        ctx.move(to: CGPoint(x: 34, y: -42))
        ctx.addQuadCurve(to: CGPoint(x: 101, y: 16), control: CGPoint(x: 76, y: -22))
        ctx.strokePath()
        ctx.setFillColor(srgb(1.0, 0.88, 0.24, 0.88))
        ctx.fillEllipse(in: CGRect(x: -20, y: -88, width: 42, height: 50))
        ctx.restoreGState()

        // Outer blazing vivid vermilion-red flame head (`#FF3312` -> `#E61C08` per Oslo Albet palette)
        ctx.saveGState()
        ctx.addPath(outerFlameHead)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 0.29, 0.08, 1.0),  // Vivid fiery vermilion-orange tips (#FF4A14)
                srgb(0.95, 0.15, 0.05, 1.0), // Classic Oslo Albet vermilion-red (#F2260D)
                srgb(0.84, 0.10, 0.03, 1.0)  // Deep scarlet jaw rim (#D61A08)
            ],
            locations: [0.0, 0.56, 1.0],
            start: CGPoint(x: -6, y: 244),
            end: CGPoint(x: 0, y: -46)
        )
        ctx.restoreGState()

        // Mid vibrant orange-tangerine volumetric sculpt
        ctx.saveGState()
        ctx.addPath(midFlameHead)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 0.74, 0.14, 1.0), // Bright golden flame licks (#FFBD24)
                srgb(1.0, 0.42, 0.06, 1.0), // Vibrant fiery orange (#FF6B0F)
                srgb(0.96, 0.24, 0.04, 1.0) // Rich vermilion-orange chin (#F53D0A)
            ],
            locations: [0.0, 0.54, 1.0],
            start: CGPoint(x: -4, y: 222),
            end: CGPoint(x: 0, y: -36)
        )
        ctx.restoreGState()

        // Luminous warm golden-amber inner flame core (balanced so vermilion-red frame shines vividly!)
        ctx.saveGState()
        ctx.addPath(innerCoreFlame)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 0.95, 0.48, 0.96), // Bright gold inner flame tip (#FFF27A)
                srgb(1.0, 0.78, 0.18, 0.94), // Warm golden-orange face heart (#FFC72E)
                srgb(1.0, 0.54, 0.08, 0.90)  // Fiery tangerine lower cheek (#FF8A14)
            ],
            locations: [0.0, 0.54, 1.0],
            start: CGPoint(x: 0, y: 184),
            end: CGPoint(x: 4, y: -28)
        )
        ctx.restoreGState()

        // Subtle warm crimson chin definition curve (preserves big-head volume without a black collar)
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.64, 0.10, 0.01, 0.52))
        ctx.setLineWidth(3.6)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -34, y: -40))
        ctx.addQuadCurve(to: CGPoint(x: 40, y: -40), control: CGPoint(x: 4, y: -48))
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Authentic Oslo Albet Expressive Fireboy Eyes (Cute Energetic V-Brow Eyes & Parallel Gaze!)
        let leftEyeCenter = CGPoint(x: -24, y: 28)
        let rightEyeCenter = CGPoint(x: 42, y: 28)

        drawFireboyVBrowEye(
            in: ctx,
            center: leftEyeCenter,
            width: 56,
            height: 66,
            isLeftEye: true,
            pupilOffset: CGPoint(x: 6.5, y: -2.0),
            pupilSize: CGSize(width: 22, height: 30),
            rimColor: darkInk,
            contourBoost: detail.contourBoost
        )
        drawFireboyVBrowEye(
            in: ctx,
            center: rightEyeCenter,
            width: 54,
            height: 64,
            isLeftEye: false,
            pupilOffset: CGPoint(x: 6.5, y: -2.0),
            pupilSize: CGSize(width: 22, height: 30),
            rimColor: darkInk,
            contourBoost: detail.contourBoost
        )

        // Spirited confident smile (`ref_M4_official_icon_uptodown.png`)
        if detail.targetPixelSize >= 32 {
            ctx.setStrokeColor(darkInk)
            ctx.setLineWidth(6.0 * detail.contourBoost)
            ctx.setLineCap(.round)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -10, y: -15))
            ctx.addQuadCurve(to: CGPoint(x: 36, y: -11), control: CGPoint(x: 14, y: -31))
            ctx.strokePath()
        }

        // 4. Detached Rising Flame Embers & Sparks (placed cleanly away from Ruby diamond & torch)
        if detail.showSparklesAndEmbers {
            let embers: [(CGPoint, CGFloat, CGColor)] = [
                (CGPoint(x: -76, y: 206), 10.0, srgb(1.0, 0.80, 0.18, 0.95)),
                (CGPoint(x: -36, y: 244), 11.0, srgb(1.0, 0.92, 0.36, 0.95)),
                (CGPoint(x: 42, y: 208), 9.0, srgb(1.0, 0.66, 0.12, 0.92)),
                (CGPoint(x: -84, y: -140), 8.5, srgb(1.0, 0.74, 0.16, 0.88)),
                (CGPoint(x: -36, y: -178), 7.5, srgb(1.0, 0.90, 0.34, 0.90))
            ]
            for (pt, rad, col) in embers {
                drawTeardropParticle(in: ctx, center: pt, radius: rad, angle: 0.24, color: col, highlight: true)
            }
        }

        ctx.restoreGState()
    }

    /// Single continuous closed Bézier path sculpting Fireboy's plump cheeks + lush C1 S-curve flame locks (zero sharp V-pinches!).
    private static func makeFireboyHeadPath(inset: CGFloat) -> CGPath {
        let s = max(0.55, 1.0 - inset / 128.0)
        let yShift = inset * 0.18
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x * s, y: y * s + yShift)
        }

        let path = CGMutablePath()
        // Start at bottom chin center
        path.move(to: p(4, -44))
        // Smooth rounded left jaw & plump cheek
        path.addCurve(to: p(-102, 28), control1: p(-62, -44), control2: p(-106, -14))
        // Lock 1 (outer-left flame lick with rounded tip & smooth C1 trough)
        path.addCurve(to: p(-112, 122), control1: p(-100, 62), control2: p(-124, 90))
        path.addCurve(to: p(-80, 102), control1: p(-104, 140), control2: p(-86, 114))
        // Lock 2 (tall left-back secondary flame tongue)
        path.addCurve(to: p(-74, 196), control1: p(-90, 138), control2: p(-96, 172))
        path.addCurve(to: p(-36, 148), control1: p(-60, 210), control2: p(-48, 162))
        // Lock 3 (commanding central S-curve primary flame crest!)
        path.addCurve(to: p(2, 242), control1: p(-42, 186), control2: p(-26, 224))
        path.addCurve(to: p(26, 146), control1: p(24, 214), control2: p(16, 174))
        // Lock 4 (right-upper lively flame tongue)
        path.addCurve(to: p(64, 178), control1: p(38, 168), control2: p(52, 190))
        path.addCurve(to: p(68, 112), control1: p(74, 168), control2: p(64, 134))
        // Lock 5 (right temple flame flick)
        path.addCurve(to: p(102, 110), control1: p(82, 126), control2: p(102, 132))
        path.addCurve(to: p(100, 26), control1: p(104, 82), control2: p(106, 56))
        // Smooth rounded right cheek back to chin
        path.addCurve(to: p(4, -44), control1: p(94, -14), control2: p(62, -44))
        path.closeSubpath()
        return path
    }

    private static func makeFireboyInnerCorePath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 6, y: -28))
        path.addCurve(to: CGPoint(x: -82, y: 28), control1: CGPoint(x: -48, y: -28), control2: CGPoint(x: -86, y: -2))
        path.addCurve(to: CGPoint(x: -62, y: 136), control1: CGPoint(x: -80, y: 70), control2: CGPoint(x: -80, y: 108))
        path.addCurve(to: CGPoint(x: -28, y: 106), control1: CGPoint(x: -50, y: 148), control2: CGPoint(x: -38, y: 116))
        path.addCurve(to: CGPoint(x: 0, y: 192), control1: CGPoint(x: -32, y: 142), control2: CGPoint(x: -20, y: 174))
        path.addCurve(to: CGPoint(x: 24, y: 106), control1: CGPoint(x: 16, y: 164), control2: CGPoint(x: 14, y: 132))
        path.addCurve(to: CGPoint(x: 54, y: 136), control1: CGPoint(x: 36, y: 122), control2: CGPoint(x: 48, y: 146))
        path.addCurve(to: CGPoint(x: 84, y: 26), control1: CGPoint(x: 68, y: 104), control2: CGPoint(x: 88, y: 64))
        path.addCurve(to: CGPoint(x: 6, y: -28), control1: CGPoint(x: 80, y: -6), control2: CGPoint(x: 52, y: -28))
        path.closeSubpath()
        return path
    }

    // MARK: - Layer 3B: Authentic Oslo Albet Watergirl (True Two-Pass Flash Silhouette, Smooth Cranium Dome & 3-Tendril Ponytail)

    private static func drawHeroicWatergirl(
        in ctx: CGContext,
        pivot: CGPoint,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        ctx.saveGState()
        ctx.translateBy(x: pivot.x, y: pivot.y)
        ctx.scaleBy(x: scale, y: scale)
        // Graceful inward-left leap tilt
        ctx.rotate(by: 0.070)

        let deepSapphireInk = srgb(0.02, 0.11, 0.24, 0.98)
        let contourW = 7.0 * detail.contourBoost

        // Construct all Watergirl anatomical paths up front for True Two-Pass Flash Rendering (ZERO joint seams!)
        let backLegPath = makeTaperedLimbPath(
            hip: CGPoint(x: 18, y: -94),
            control: CGPoint(x: 44, y: -134),
            tip: CGPoint(x: 64, y: -168),
            startRadius: 14.0,
            endRadius: 10.6
        )
        let frontThighPath = makeTaperedLimbPath(
            hip: CGPoint(x: -18, y: -92),
            control: CGPoint(x: -36, y: -108),
            tip: CGPoint(x: -48, y: -124),
            startRadius: 14.5,
            endRadius: 12.2
        )
        let frontShinPath = makeTaperedLimbPath(
            hip: CGPoint(x: -48, y: -124),
            control: CGPoint(x: -40, y: -146),
            tip: CGPoint(x: -28, y: -166),
            startRadius: 12.2,
            endRadius: 10.5
        )
        let frontFootPath = CGPath(
            ellipseIn: CGRect(x: -45.0, y: -176.0, width: 27.5, height: 18.0),
            transform: nil
        )
        let outerArmPath = makeTaperedLimbPath(
            hip: CGPoint(x: 34, y: -44),
            control: CGPoint(x: 72, y: -60),
            tip: CGPoint(x: 94, y: -92),
            startRadius: 12.5,
            endRadius: 10.5
        )
        let innerArmPath = makeTaperedLimbPath(
            hip: CGPoint(x: -32, y: -42),
            control: CGPoint(x: -74, y: -20),
            tip: CGPoint(x: -102, y: 20),
            startRadius: 13.0,
            endRadius: 11.0
        )

        let tunicPath = CGMutablePath()
        tunicPath.move(to: CGPoint(x: -32, y: -28))
        tunicPath.addCurve(
            to: CGPoint(x: -44, y: -108),
            control1: CGPoint(x: -36, y: -62),
            control2: CGPoint(x: -46, y: -88)
        )
        tunicPath.addQuadCurve(to: CGPoint(x: 42, y: -108), control: CGPoint(x: -1, y: -118))
        tunicPath.addCurve(
            to: CGPoint(x: 32, y: -28),
            control1: CGPoint(x: 44, y: -88),
            control2: CGPoint(x: 36, y: -62)
        )
        tunicPath.closeSubpath()

        let outerWaterHead = makeWatergirlUnifiedHeadPath(scaleInset: 1.00, biasX: 0.0, biasY: 0.0)
        let midWaterHead = makeWatergirlUnifiedHeadPath(scaleInset: 0.89, biasX: -2.0, biasY: -1.0)
        let innerIceCore = makeWatergirlInnerCorePath()

        let allBodyPaths: [CGPath] = [
            backLegPath, frontThighPath, frontShinPath, frontFootPath,
            outerArmPath, tunicPath, innerArmPath, outerWaterHead
        ]

        // Pass 0: Silhouette-Hugging Crystalline Cyan Elemental Aura
        let wgDv = ctx.convertToDeviceSpace(CGSize(width: 1.0, height: 0.0))
        let wgDevUnit = max(0.05, hypot(wgDv.width, wgDv.height))
        ctx.saveGState()
        ctx.setShadow(
            offset: .zero,
            blur: max(1.2, 26.0 * wgDevUnit),
            color: srgb(0.12, 0.82, 1.0, 0.80)
        )
        for p in allBodyPaths {
            ctx.addPath(p)
        }
        ctx.setFillColor(srgb(0.16, 0.70, 0.98, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Pass 1: Unified Exterior Deep-Sapphire Flash Ink Contour (ZERO interior shoulder/hip joint rings!)
        ctx.saveGState()
        ctx.setStrokeColor(deepSapphireInk)
        ctx.setLineWidth(contourW * 1.66)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        for p in allBodyPaths {
            ctx.addPath(p)
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Pass 2: Seamless Crystal-Water Interior Fills & Milky Ice-Cyan Core
        let limbBackBlue = srgb(0.12, 0.64, 0.96, 1.0)
        let limbFrontBlue = srgb(0.24, 0.78, 1.0, 1.0)
        for p in [backLegPath, outerArmPath] {
            ctx.addPath(p)
            ctx.setFillColor(limbBackBlue)
            ctx.fillPath()
        }
        for p in [frontThighPath, frontShinPath, frontFootPath, innerArmPath] {
            ctx.addPath(p)
            ctx.setFillColor(limbFrontBlue)
            ctx.fillPath()
        }

        // Seamless Water-Tunic Gradient
        ctx.saveGState()
        ctx.addPath(tunicPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.58, 0.94, 1.0, 1.0),
                srgb(0.20, 0.74, 0.98, 1.0),
                srgb(0.06, 0.52, 0.90, 1.0)
            ],
            locations: [0.0, 0.56, 1.0],
            start: CGPoint(x: -4, y: -26),
            end: CGPoint(x: 0, y: -116)
        )
        ctx.restoreGState()

        // Pure Ice-Cyan Inner Limb & Tunic Core Glows (merges limbs & tunic into pure translucent water!)
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.76, 0.97, 1.0, 0.72))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(8.8)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 18, y: -94))
        ctx.addQuadCurve(to: CGPoint(x: 62, y: -164), control: CGPoint(x: 44, y: -134))
        ctx.move(to: CGPoint(x: -18, y: -92))
        ctx.addLine(to: CGPoint(x: -48, y: -124))
        ctx.addLine(to: CGPoint(x: -29, y: -164))
        ctx.move(to: CGPoint(x: 34, y: -44))
        ctx.addQuadCurve(to: CGPoint(x: 92, y: -90), control: CGPoint(x: 72, y: -60))
        ctx.move(to: CGPoint(x: -32, y: -42))
        ctx.addQuadCurve(to: CGPoint(x: -99, y: 18), control: CGPoint(x: -74, y: -20))
        ctx.strokePath()
        ctx.setFillColor(srgb(0.82, 0.98, 1.0, 0.86))
        ctx.fillEllipse(in: CGRect(x: -18, y: -88, width: 36, height: 48))
        ctx.restoreGState()

        // Outer Sky-Cerulean Water Head Membrane
        ctx.saveGState()
        ctx.addPath(outerWaterHead)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.36, 0.82, 1.0, 1.0), // Vivid Oslo Albet sky-cerulean (#5CD1FF)
                srgb(0.18, 0.70, 0.98, 1.0), // Pure crystal azure (#2EB3FA)
                srgb(0.07, 0.54, 0.92, 1.0)  // Deep water rim (#128AEB)
            ],
            locations: [0.0, 0.56, 1.0],
            start: CGPoint(x: -6, y: 148),
            end: CGPoint(x: 8, y: -44)
        )
        ctx.restoreGState()

        // Mid Crystal-Aqua Layer
        ctx.saveGState()
        ctx.addPath(midWaterHead)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.58, 0.91, 1.0, 1.0),
                srgb(0.30, 0.80, 1.0, 1.0)
            ],
            locations: [0.0, 1.0],
            start: CGPoint(x: -10, y: 136),
            end: CGPoint(x: 4, y: -36)
        )
        ctx.restoreGState()

        // Signature Oslo Albet milky ice-cyan inner face & ponytail core (`#BFF5FF`)
        ctx.addPath(innerIceCore)
        ctx.setFillColor(srgb(0.76, 0.96, 1.0, 0.95))
        ctx.fillPath()

        // Graceful Sideways-Flowing Ponytail Strand Creases & Liquid Highlights (`ref_M4_official_icon_uptodown.png`)
        if detail.targetPixelSize >= 48 {
            ctx.saveGState()
            ctx.addPath(outerWaterHead)
            ctx.clip()

            // Two curved sapphire strand creases flowing naturally into the sideways right-rear ponytail valleys
            ctx.setStrokeColor(srgb(0.06, 0.42, 0.78, 0.66))
            ctx.setLineWidth(3.5)
            ctx.setLineCap(.round)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 38, y: 96))
            ctx.addQuadCurve(to: CGPoint(x: 112, y: 80), control: CGPoint(x: 80, y: 102))
            ctx.move(to: CGPoint(x: 48, y: 66))
            ctx.addQuadCurve(to: CGPoint(x: 98, y: 38), control: CGPoint(x: 80, y: 60))
            ctx.strokePath()

            // Soft glossy liquid-drop specular highlight on upper-left cranium dome & sideways ponytail arch
            ctx.saveGState()
            ctx.translateBy(x: -54, y: 78)
            ctx.rotate(by: 0.56)
            ctx.setFillColor(srgb(0.96, 1.0, 1.0, 0.74))
            ctx.fillEllipse(in: CGRect(x: -22, y: -8, width: 44, height: 16))
            ctx.restoreGState()

            ctx.saveGState()
            ctx.translateBy(x: 86, y: 108)
            ctx.rotate(by: -0.18)
            ctx.setFillColor(srgb(0.95, 1.0, 1.0, 0.66))
            ctx.fillEllipse(in: CGRect(x: -26, y: -5.5, width: 52, height: 11))
            ctx.restoreGState()

            ctx.restoreGState()
        }

        // Subtle sapphire chin shadow arc
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.04, 0.36, 0.74, 0.48))
        ctx.setLineWidth(3.4)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -32, y: -38))
        ctx.addQuadCurve(to: CGPoint(x: 28, y: -38), control: CGPoint(x: -2, y: -46))
        ctx.strokePath()
        ctx.restoreGState()

        // 4. Authentic Oslo Albet Watergirl Eyes (Parallel Gaze Toward Center/Fireboy + Sweeping Outward Curved Lashes!)
        let leftEyeCenter = CGPoint(x: -42, y: 26)
        let rightEyeCenter = CGPoint(x: 20, y: 26)

        drawExpressiveEye(
            in: ctx,
            center: leftEyeCenter,
            width: 46,
            height: 62,
            pupilOffset: CGPoint(x: -6.5, y: -3.5),
            pupilSize: CGSize(width: 21, height: 29),
            rimColor: deepSapphireInk,
            contourBoost: detail.contourBoost,
            hasEyelashes: detail.targetPixelSize >= 32,
            lashesOnLeft: true
        )
        drawExpressiveEye(
            in: ctx,
            center: rightEyeCenter,
            width: 48,
            height: 64,
            pupilOffset: CGPoint(x: -6.5, y: -3.5),
            pupilSize: CGSize(width: 22, height: 30),
            rimColor: deepSapphireInk,
            contourBoost: detail.contourBoost,
            hasEyelashes: detail.targetPixelSize >= 32,
            lashesOnLeft: false
        )

        // Delicate arched sapphire eyebrows cleanly above eyes
        ctx.setStrokeColor(deepSapphireInk)
        ctx.setLineWidth(4.4 * detail.contourBoost)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: -62, y: 69))
        ctx.addQuadCurve(to: CGPoint(x: -20, y: 67), control: CGPoint(x: -41, y: 79))
        ctx.move(to: CGPoint(x: -1, y: 67))
        ctx.addQuadCurve(to: CGPoint(x: 43, y: 69), control: CGPoint(x: 21, y: 79))
        ctx.strokePath()

        // Cheerful warm smile
        if detail.targetPixelSize >= 32 {
            ctx.setLineWidth(5.4 * detail.contourBoost)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -34, y: -13))
            ctx.addQuadCurve(to: CGPoint(x: 10, y: -15), control: CGPoint(x: -12, y: -31))
            ctx.strokePath()
        }

        // 5. Detached Sparkling Water Pearls & Splash Droplets Trailing Behind Sideways Ponytail!
        if detail.showSparklesAndEmbers {
            let droplets: [(CGPoint, CGFloat, CGColor)] = [
                (CGPoint(x: 170, y: 76), 11.0, srgb(0.68, 0.96, 1.0, 0.96)),
                (CGPoint(x: 168, y: 12), 9.5, srgb(0.38, 0.88, 1.0, 0.94)),
                (CGPoint(x: 138, y: -28), 8.0, srgb(0.80, 0.98, 1.0, 0.92)),
                (CGPoint(x: 82, y: -146), 8.5, srgb(0.44, 0.90, 1.0, 0.90)),
                (CGPoint(x: 36, y: -184), 7.0, srgb(0.76, 0.98, 1.0, 0.90))
            ]
            for (pt, rad, col) in droplets {
                drawTeardropParticle(in: ctx, center: pt, radius: rad, angle: -0.45, color: col, highlight: true)
            }
        }

        ctx.restoreGState()
    }

    /// C1-continuous closed Bézier path: smooth rounded water-drop forehead dome + right-rear sideways-flowing 3-tendril ponytail!
    private static func makeWatergirlUnifiedHeadPath(scaleInset s: CGFloat, biasX: CGFloat, biasY: CGFloat) -> CGPath {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: biasX + x * s, y: biasY + 34.0 + (y - 34.0) * s)
        }

        let path = CGMutablePath()
        // 1. Start at bottom chin
        path.move(to: p(-8, -42))
        // 2. Smooth rounded water-drop forehead & cranium dome (peaking smoothly at y=118..122, zero crown spikes!)
        path.addCurve(to: p(-96, 30), control1: p(-66, -42), control2: p(-102, -10))
        path.addCurve(to: p(0, 118), control1: p(-90, 84), control2: p(-52, 118))
        // 3. Flowing ponytail sweeping sideways & gracefully downward behind right-rear of head (+X)
        path.addCurve(to: p(156, 102), control1: p(48, 118), control2: p(104, 134))
        // 4. Water Tendril 1 (upper sideways water wave + smooth U-valley 1)
        path.addCurve(to: p(112, 80), control1: p(172, 90), control2: p(146, 76))
        // 5. Water Tendril 2 (central flowing ponytail wave + smooth U-valley 2)
        path.addCurve(to: p(154, 34), control1: p(144, 72), control2: p(172, 52))
        path.addCurve(to: p(98, 38), control1: p(138, 20), control2: p(114, 32))
        // 6. Water Tendril 3 (lower drooping water tendril tucking cleanly into right cheek)
        path.addCurve(to: p(122, -12), control1: p(124, 26), control2: p(140, 4))
        path.addCurve(to: p(74, -4), control1: p(108, -22), control2: p(90, -14))
        // 7. Smooth plump right cheek curving back to chin
        path.addCurve(to: p(-8, -42), control1: p(66, -28), control2: p(40, -42))
        path.closeSubpath()
        return path
    }

    private static func makeWatergirlInnerCorePath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -8, y: -26))
        path.addCurve(to: CGPoint(x: -76, y: 28), control1: CGPoint(x: -52, y: -26), control2: CGPoint(x: -80, y: -2))
        path.addCurve(to: CGPoint(x: -2, y: 96), control1: CGPoint(x: -72, y: 68), control2: CGPoint(x: -42, y: 96))
        path.addCurve(to: CGPoint(x: 118, y: 90), control1: CGPoint(x: 38, y: 96), control2: CGPoint(x: 82, y: 108))
        path.addCurve(to: CGPoint(x: 62, y: 10), control1: CGPoint(x: 128, y: 76), control2: CGPoint(x: 78, y: 48))
        path.addCurve(to: CGPoint(x: -8, y: -26), control1: CGPoint(x: 54, y: -16), control2: CGPoint(x: 32, y: -26))
        path.closeSubpath()
        return path
    }

    // MARK: - Shared Character Anatomy Primitives

    /// Authentic Oslo Albet Fireboy fierce-cute V-brow eye (raised, softened playful inner brow angle + huge sclera!).
    private static func drawFireboyVBrowEye(
        in ctx: CGContext,
        center: CGPoint,
        width: CGFloat,
        height: CGFloat,
        isLeftEye: Bool,
        pupilOffset: CGPoint,
        pupilSize: CGSize,
        rimColor: CGColor,
        contourBoost: CGFloat
    ) {
        let hw = width * 0.5
        let hh = height * 0.5
        let outerTopY = center.y + hh * 0.88
        let innerTopY = center.y + hh * 0.44
        let midBrowY = (outerTopY + innerTopY) * 0.5 + hh * 0.10

        let eyePath = CGMutablePath()
        if isLeftEye {
            eyePath.move(to: CGPoint(x: center.x - hw * 0.92, y: outerTopY))
            eyePath.addQuadCurve(
                to: CGPoint(x: center.x + hw * 0.94, y: innerTopY),
                control: CGPoint(x: center.x + hw * 0.06, y: midBrowY)
            )
            eyePath.addCurve(
                to: CGPoint(x: center.x - hw * 0.92, y: outerTopY),
                control1: CGPoint(x: center.x + hw * 1.06, y: center.y - hh * 1.16),
                control2: CGPoint(x: center.x - hw * 1.12, y: center.y - hh * 1.00)
            )
        } else {
            eyePath.move(to: CGPoint(x: center.x - hw * 0.94, y: innerTopY))
            eyePath.addQuadCurve(
                to: CGPoint(x: center.x + hw * 0.92, y: outerTopY),
                control: CGPoint(x: center.x - hw * 0.06, y: midBrowY)
            )
            eyePath.addCurve(
                to: CGPoint(x: center.x - hw * 0.94, y: innerTopY),
                control1: CGPoint(x: center.x + hw * 1.12, y: center.y - hh * 1.00),
                control2: CGPoint(x: center.x - hw * 1.06, y: center.y - hh * 1.16)
            )
        }
        eyePath.closeSubpath()

        ctx.saveGState()
        ctx.addPath(eyePath)
        ctx.clip()
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, 1.0))
        ctx.fill(CGRect(x: center.x - width, y: center.y - height, width: width * 2, height: height * 2))

        // Solid pure-black vertical oval pupil clipped cleanly inside eye
        let pupilRect = CGRect(
            x: center.x + pupilOffset.x - pupilSize.width * 0.5,
            y: center.y + pupilOffset.y - pupilSize.height * 0.5,
            width: pupilSize.width,
            height: pupilSize.height
        )
        ctx.setFillColor(srgb(0.03, 0.03, 0.05, 1.0))
        ctx.fillEllipse(in: pupilRect)

        // Crisp specular catchlight
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, 1.0))
        ctx.fillEllipse(in: CGRect(
            x: pupilRect.minX + pupilSize.width * 0.18,
            y: pupilRect.maxY - pupilSize.height * 0.44,
            width: pupilSize.width * 0.36,
            height: pupilSize.width * 0.36
        ))
        ctx.restoreGState()

        // Crisp eye socket contour + clean upper brow accent (flush with eye corners, zero protruding bar!)
        ctx.addPath(eyePath)
        ctx.setStrokeColor(rimColor)
        ctx.setLineWidth(4.4 * contourBoost)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.setStrokeColor(rimColor)
        ctx.setLineWidth(6.2 * contourBoost)
        ctx.setLineCap(.round)
        ctx.beginPath()
        if isLeftEye {
            ctx.move(to: CGPoint(x: center.x - hw * 0.90, y: outerTopY + 1.5))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + hw * 0.92, y: innerTopY + 0.5),
                control: CGPoint(x: center.x + hw * 0.06, y: midBrowY + 1.5)
            )
        } else {
            ctx.move(to: CGPoint(x: center.x - hw * 0.92, y: innerTopY + 0.5))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + hw * 0.90, y: outerTopY + 1.5),
                control: CGPoint(x: center.x - hw * 0.06, y: midBrowY + 1.5)
            )
        }
        ctx.strokePath()
    }

    private static func drawExpressiveEye(
        in ctx: CGContext,
        center: CGPoint,
        width: CGFloat,
        height: CGFloat,
        pupilOffset: CGPoint,
        pupilSize: CGSize,
        rimColor: CGColor,
        contourBoost: CGFloat,
        hasEyelashes: Bool,
        lashesOnLeft: Bool
    ) {
        let eyeRect = CGRect(
            x: center.x - width * 0.5,
            y: center.y - height * 0.5,
            width: width,
            height: height
        )

        // Crisp sclera white + subtle warm/cool bottom shading
        ctx.saveGState()
        ctx.addEllipse(in: eyeRect)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 1.0, 1.0, 1.0),
                srgb(0.95, 0.97, 0.99, 1.0)
            ],
            locations: [0.0, 1.0],
            start: CGPoint(x: center.x, y: eyeRect.maxY),
            end: CGPoint(x: center.x, y: eyeRect.minY)
        )
        ctx.restoreGState()

        // Eye socket outline
        ctx.setStrokeColor(rimColor)
        ctx.setLineWidth(4.2 * contourBoost)
        ctx.strokeEllipse(in: eyeRect)

        // Expressive pupil
        let pupilRect = CGRect(
            x: center.x + pupilOffset.x - pupilSize.width * 0.5,
            y: center.y + pupilOffset.y - pupilSize.height * 0.5,
            width: pupilSize.width,
            height: pupilSize.height
        )
        ctx.setFillColor(srgb(0.05, 0.07, 0.11, 1.0))
        ctx.fillEllipse(in: pupilRect)

        // Crisp primary catchlight (clean focused gaze, zero cross-eyed double-glint confusion!)
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, 1.0))
        ctx.fillEllipse(in: CGRect(
            x: pupilRect.minX + pupilSize.width * 0.16,
            y: pupilRect.maxY - pupilSize.height * 0.42,
            width: pupilSize.width * 0.36,
            height: pupilSize.width * 0.36
        ))

        // Watergirl's graceful curved outward-sweeping feminine eyelashes with 3/4 perspective foreshortening
        if hasEyelashes {
            let sideSign: CGFloat = lashesOnLeft ? -1.0 : 1.0
            let reachScale: CGFloat = lashesOnLeft ? 0.72 : 1.00
            let rx = width * 0.5
            let ry = height * 0.5
            ctx.setStrokeColor(rimColor)
            ctx.setLineWidth(4.0 * contourBoost)
            ctx.setLineCap(.round)
            ctx.beginPath()
            let lashSpecs: [(ang: CGFloat, outX: CGFloat, upY: CGFloat)] = [
                (0.56, 14.5 * reachScale, 9.0 * reachScale),
                (0.30, 15.0 * reachScale, 6.5 * reachScale),
                (0.06, 13.0 * reachScale, 4.0 * reachScale)
            ]
            for spec in lashSpecs {
                let sx = center.x + sideSign * rx * cos(spec.ang) * 0.96
                let sy = center.y + ry * sin(spec.ang) * 0.96
                let cx = sx + sideSign * spec.outX * 0.55
                let cy = sy + spec.upY * 0.18
                let ex = sx + sideSign * spec.outX
                let ey = sy + spec.upY
                ctx.move(to: CGPoint(x: sx, y: sy))
                ctx.addQuadCurve(to: CGPoint(x: ex, y: ey), control: CGPoint(x: cx, y: cy))
            }
            ctx.strokePath()
        }
    }

    private static func makeTaperedLimbPath(
        hip: CGPoint,
        control: CGPoint,
        tip: CGPoint,
        startRadius: CGFloat,
        endRadius: CGFloat
    ) -> CGPath {
        let dx = tip.x - hip.x
        let dy = tip.y - hip.y
        let len = max(1.0, hypot(dx, dy))
        let nx = -dy / len
        let ny = dx / len

        let path = CGMutablePath()
        path.move(to: CGPoint(x: hip.x + nx * startRadius, y: hip.y + ny * startRadius))
        path.addQuadCurve(
            to: CGPoint(x: tip.x + nx * endRadius, y: tip.y + ny * endRadius),
            control: CGPoint(x: control.x + nx * ((startRadius + endRadius) * 0.5), y: control.y + ny * ((startRadius + endRadius) * 0.5))
        )
        let tipAngle = atan2(ny, nx)
        path.addArc(center: tip, radius: endRadius, startAngle: tipAngle, endAngle: tipAngle - .pi, clockwise: true)
        path.addQuadCurve(
            to: CGPoint(x: hip.x - nx * startRadius, y: hip.y - ny * startRadius),
            control: CGPoint(x: control.x - nx * ((startRadius + endRadius) * 0.5), y: control.y - ny * ((startRadius + endRadius) * 0.5))
        )
        path.addArc(center: hip, radius: startRadius, startAngle: tipAngle - .pi, endAngle: tipAngle, clockwise: true)
        path.closeSubpath()
        return path
    }

    // MARK: - Layer 4: Bottom Recessed Molten Lava & Crystal Water Basins + Keystone Divider

    private static func drawElementalPoolsAndKeystone(
        in ctx: CGContext,
        bounds: CGRect,
        centerX: CGFloat,
        detail: DetailLevel
    ) {
        ctx.saveGState()
        let poolTopY = bounds.maxY - 18.0
        let dividerHalfW: CGFloat = 46.0
        let leftPoolMaxX = centerX - dividerHalfW + 8.0
        let rightPoolMinX = centerX + dividerHalfW - 8.0

        // 1. Recessed Warm Olive-Umber Carved Stone Trough Rim behind liquids
        ctx.setFillColor(srgb(0.09, 0.08, 0.04, 0.96))
        ctx.fill(CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: bounds.height + 6.0))
        ctx.setStrokeColor(srgb(0.62, 0.56, 0.32, 0.55))
        ctx.setLineWidth(3.0)
        ctx.move(to: CGPoint(x: bounds.minX, y: bounds.maxY + 4.0))
        ctx.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY + 4.0))
        ctx.strokePath()

        // 2. Left Basin: Churning Multi-Wave Molten Lava Pool
        let lavaPath = CGMutablePath()
        lavaPath.move(to: CGPoint(x: bounds.minX, y: bounds.minY))
        lavaPath.addLine(to: CGPoint(x: bounds.minX, y: poolTopY))
        lavaPath.addCurve(
            to: CGPoint(x: (bounds.minX + leftPoolMaxX) * 0.5, y: poolTopY + 8),
            control1: CGPoint(x: bounds.minX + 75, y: poolTopY + 22),
            control2: CGPoint(x: bounds.minX + 145, y: poolTopY - 14)
        )
        lavaPath.addCurve(
            to: CGPoint(x: leftPoolMaxX, y: poolTopY - 4),
            control1: CGPoint(x: leftPoolMaxX - 110, y: poolTopY + 24),
            control2: CGPoint(x: leftPoolMaxX - 45, y: poolTopY - 16)
        )
        lavaPath.addLine(to: CGPoint(x: leftPoolMaxX, y: bounds.minY))
        lavaPath.closeSubpath()

        ctx.saveGState()
        ctx.addPath(lavaPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 0.88, 0.24, 1.0), // Incandescent yellow surface (#FFE03D)
                srgb(1.0, 0.42, 0.04, 1.0), // Molten orange magma (#FF6B0A)
                srgb(0.72, 0.08, 0.01, 1.0) // Deep volcanic crimson (#B81403)
            ],
            locations: [0.0, 0.42, 1.0],
            start: CGPoint(x: bounds.minX + 150, y: poolTopY + 18),
            end: CGPoint(x: bounds.minX + 150, y: bounds.minY)
        )
        if detail.showSparklesAndEmbers {
            // Secondary deeper magma current ribbon
            ctx.setFillColor(srgb(1.0, 0.72, 0.14, 0.55))
            ctx.fillEllipse(in: CGRect(x: bounds.minX + 46, y: bounds.minY + 34, width: 128, height: 26))
            ctx.fillEllipse(in: CGRect(x: leftPoolMaxX - 156, y: bounds.minY + 20, width: 112, height: 22))
        }
        ctx.restoreGState()

        // Glowing golden-white lava meniscus crest
        ctx.setStrokeColor(srgb(1.0, 0.95, 0.54, 0.92))
        ctx.setLineWidth(6.0 * detail.contourBoost)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: bounds.minX + 6, y: poolTopY))
        ctx.addCurve(
            to: CGPoint(x: (bounds.minX + leftPoolMaxX) * 0.5, y: poolTopY + 8),
            control1: CGPoint(x: bounds.minX + 75, y: poolTopY + 22),
            control2: CGPoint(x: bounds.minX + 145, y: poolTopY - 14)
        )
        ctx.addCurve(
            to: CGPoint(x: leftPoolMaxX - 6, y: poolTopY - 4),
            control1: CGPoint(x: leftPoolMaxX - 110, y: poolTopY + 24),
            control2: CGPoint(x: leftPoolMaxX - 45, y: poolTopY - 16)
        )
        ctx.strokePath()

        // 3. Right Basin: Translucent Refracting Crystal-Aqua Water Pool
        let waterPath = CGMutablePath()
        waterPath.move(to: CGPoint(x: rightPoolMinX, y: bounds.minY))
        waterPath.addLine(to: CGPoint(x: rightPoolMinX, y: poolTopY - 4))
        waterPath.addCurve(
            to: CGPoint(x: (rightPoolMinX + bounds.maxX) * 0.5, y: poolTopY + 8),
            control1: CGPoint(x: rightPoolMinX + 45, y: poolTopY - 16),
            control2: CGPoint(x: rightPoolMinX + 110, y: poolTopY + 24)
        )
        waterPath.addCurve(
            to: CGPoint(x: bounds.maxX, y: poolTopY),
            control1: CGPoint(x: bounds.maxX - 145, y: poolTopY - 14),
            control2: CGPoint(x: bounds.maxX - 75, y: poolTopY + 22)
        )
        waterPath.addLine(to: CGPoint(x: bounds.maxX, y: bounds.minY))
        waterPath.closeSubpath()

        ctx.saveGState()
        ctx.addPath(waterPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.76, 0.98, 1.0, 1.0), // Sparkling ice-cyan crest (#C2FAFF)
                srgb(0.06, 0.72, 0.98, 1.0), // Clear temple lagoon (#0FB8FA)
                srgb(0.02, 0.28, 0.70, 1.0) // Deep sapphire basin (#0547B3)
            ],
            locations: [0.0, 0.44, 1.0],
            start: CGPoint(x: bounds.maxX - 150, y: poolTopY + 18),
            end: CGPoint(x: bounds.maxX - 150, y: bounds.minY)
        )
        if detail.showSparklesAndEmbers {
            ctx.setFillColor(srgb(0.78, 0.98, 1.0, 0.48))
            ctx.fillEllipse(in: CGRect(x: rightPoolMinX + 44, y: bounds.minY + 22, width: 112, height: 22))
            ctx.fillEllipse(in: CGRect(x: bounds.maxX - 174, y: bounds.minY + 36, width: 128, height: 24))
        }
        ctx.restoreGState()

        // Sparkling ice-white water foam crest
        ctx.setStrokeColor(srgb(0.88, 0.99, 1.0, 0.94))
        ctx.setLineWidth(6.0 * detail.contourBoost)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: rightPoolMinX + 6, y: poolTopY - 4))
        ctx.addCurve(
            to: CGPoint(x: (rightPoolMinX + bounds.maxX) * 0.5, y: poolTopY + 8),
            control1: CGPoint(x: rightPoolMinX + 45, y: poolTopY - 16),
            control2: CGPoint(x: rightPoolMinX + 110, y: poolTopY + 24)
        )
        ctx.addCurve(
            to: CGPoint(x: bounds.maxX - 6, y: poolTopY),
            control1: CGPoint(x: bounds.maxX - 145, y: poolTopY - 14),
            control2: CGPoint(x: bounds.maxX - 75, y: poolTopY + 22)
        )
        ctx.strokePath()

        // 4. Central Sculpted Warm Sand-Gold Olive Temple Keystone Plinth Separating Lava & Water
        let plinthRect = CGRect(
            x: centerX - dividerHalfW,
            y: bounds.minY,
            width: dividerHalfW * 2.0,
            height: bounds.height + 16.0
        )
        let plinthPath = makeTopChamferedPlinthPath(plinthRect, chamfer: 14.0)

        ctx.saveGState()
        ctx.addPath(plinthPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.54, 0.50, 0.30, 1.0), // Sunlit warm sand-gold olive stone (#8A804D)
                srgb(0.36, 0.33, 0.19, 1.0), // Carved Forest Temple olive (#5C5430)
                srgb(0.18, 0.17, 0.10, 1.0)  // Deep ancient olive-umber base (#2E2B1A)
            ],
            locations: [0.0, 0.52, 1.0],
            start: CGPoint(x: centerX, y: plinthRect.maxY),
            end: CGPoint(x: centerX, y: plinthRect.minY)
        )
        // Subtle sunlit stone chamfer highlight + organic moss tufts (never a flat neon-green bar!)
        ctx.setFillColor(srgb(0.76, 0.70, 0.42, 0.55))
        ctx.fill(CGRect(x: plinthRect.minX + 10, y: plinthRect.maxY - 6, width: plinthRect.width - 20, height: 6))
        if detail.showVinesAndLeaves {
            ctx.setFillColor(srgb(0.24, 0.52, 0.20, 0.88))
            ctx.fillEllipse(in: CGRect(x: centerX - 28, y: plinthRect.maxY - 9, width: 22, height: 11))
            ctx.fillEllipse(in: CGRect(x: centerX + 8, y: plinthRect.maxY - 8, width: 18, height: 10))
        }
        ctx.restoreGState()

        ctx.addPath(plinthPath)
        ctx.setStrokeColor(srgb(0.08, 0.07, 0.04, 0.90))
        ctx.setLineWidth(3.6 * detail.contourBoost)
        ctx.strokePath()

        let innerPlinthPath = makeTopChamferedPlinthPath(plinthRect.insetBy(dx: 3.5, dy: 3.5), chamfer: 11.5)
        ctx.addPath(innerPlinthPath)
        ctx.setStrokeColor(srgb(0.86, 0.75, 0.38, 0.65))
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        if detail.showArchVoussoirJoints {
            drawCarvedSpiralRune(in: ctx, center: CGPoint(x: centerX, y: bounds.midY + 4), size: 34, alpha: 0.62)
        }

        ctx.restoreGState()
    }

    // MARK: - Layer 5: Canopy Jungle Moss & Swaying Leaf Vines

    private static func drawCanopyMossAndVines(in ctx: CGContext, bounds: CGRect, detail: DetailLevel) {
        guard detail.showVinesAndLeaves else { return }
        ctx.saveGState()

        // Lush emerald moss tufts along top corners of the sanctuary arch
        let mossClusters: [(CGFloat, CGFloat, CGFloat)] = [
            (bounds.minX + 34, bounds.maxY - 6, 36),
            (bounds.minX + 86, bounds.maxY - 2, 28),
            (bounds.minX + 136, bounds.maxY - 4, 22),
            (bounds.maxX - 34, bounds.maxY - 6, 36),
            (bounds.maxX - 86, bounds.maxY - 2, 28),
            (bounds.maxX - 136, bounds.maxY - 4, 22)
        ]
        for (mx, my, mr) in mossClusters {
            ctx.setFillColor(srgb(0.11, 0.34, 0.13, 0.95))
            ctx.fillEllipse(in: CGRect(x: mx - mr, y: my - mr * 0.95, width: mr * 2, height: mr * 1.4))
            ctx.setFillColor(srgb(0.24, 0.62, 0.24, 0.92))
            ctx.fillEllipse(in: CGRect(x: mx - mr * 0.78, y: my - mr * 0.72, width: mr * 1.56, height: mr * 1.1))
        }

        // Hanging tropical temple vines framing upper-left & upper-right corners
        drawDetailedJungleVine(in: ctx, anchor: CGPoint(x: bounds.minX + 52, y: bounds.maxY - 8), length: 168, sway: 16)
        drawDetailedJungleVine(in: ctx, anchor: CGPoint(x: bounds.minX + 108, y: bounds.maxY - 6), length: 112, sway: 10)
        drawDetailedJungleVine(in: ctx, anchor: CGPoint(x: bounds.maxX - 52, y: bounds.maxY - 8), length: 168, sway: -16)
        drawDetailedJungleVine(in: ctx, anchor: CGPoint(x: bounds.maxX - 108, y: bounds.maxY - 6), length: 112, sway: -10)

        ctx.restoreGState()
    }

    private static func drawDetailedJungleVine(in ctx: CGContext, anchor: CGPoint, length: CGFloat, sway: CGFloat) {
        let stem = CGMutablePath()
        stem.move(to: anchor)
        stem.addCurve(
            to: CGPoint(x: anchor.x + sway, y: anchor.y - length),
            control1: CGPoint(x: anchor.x - sway * 0.4, y: anchor.y - length * 0.36),
            control2: CGPoint(x: anchor.x + sway * 1.2, y: anchor.y - length * 0.72)
        )

        ctx.addPath(stem)
        ctx.setStrokeColor(srgb(0.08, 0.26, 0.10, 0.95))
        ctx.setLineWidth(6.5)
        ctx.setLineCap(.round)
        ctx.strokePath()

        ctx.addPath(stem)
        ctx.setStrokeColor(srgb(0.24, 0.58, 0.22, 0.95))
        ctx.setLineWidth(3.6)
        ctx.strokePath()

        for step in 1...4 {
            let t = CGFloat(step) / 4.6
            let lx = anchor.x + sway * t * t
            let ly = anchor.y - length * t
            let side: CGFloat = (step % 2 == 0) ? 1.0 : -1.0

            let leaf = CGMutablePath()
            leaf.move(to: CGPoint(x: lx, y: ly))
            leaf.addQuadCurve(
                to: CGPoint(x: lx + side * 22, y: ly - 9),
                control: CGPoint(x: lx + side * 14, y: ly + 8)
            )
            leaf.addQuadCurve(
                to: CGPoint(x: lx, y: ly),
                control: CGPoint(x: lx + side * 10, y: ly - 15)
            )
            leaf.closeSubpath()

            ctx.addPath(leaf)
            ctx.setFillColor(srgb(0.28, 0.68, 0.26, 0.94))
            ctx.fillPath()
            ctx.addPath(leaf)
            ctx.setStrokeColor(srgb(0.07, 0.24, 0.09, 0.85))
            ctx.setLineWidth(1.8)
            ctx.strokePath()
        }
    }

    // MARK: - Low-Level Vector & Shading Helpers

    /// True continuous-curvature G2 superellipse squircle matching macOS Big Sur / Sonoma / Tahoe AppIcon geometry.
    private static func makeContinuousSquirclePath(in rect: CGRect, cornerSpanRatio: CGFloat) -> CGPath {
        let w = rect.width
        let h = rect.height
        let minSide = min(w, h)
        let d = minSide * min(0.46, max(0.20, cornerSpanRatio))
        let c1 = d * 0.67

        let minX = rect.minX
        let maxX = rect.maxX
        let minY = rect.minY
        let maxY = rect.maxY

        let path = CGMutablePath()
        path.move(to: CGPoint(x: minX + d, y: maxY))
        path.addLine(to: CGPoint(x: maxX - d, y: maxY))
        // Top-right continuous superellipse corner
        path.addCurve(
            to: CGPoint(x: maxX, y: maxY - d),
            control1: CGPoint(x: maxX - d + c1, y: maxY),
            control2: CGPoint(x: maxX, y: maxY - d + c1)
        )
        path.addLine(to: CGPoint(x: maxX, y: minY + d))
        // Bottom-right continuous superellipse corner
        path.addCurve(
            to: CGPoint(x: maxX - d, y: minY),
            control1: CGPoint(x: maxX, y: minY + d - c1),
            control2: CGPoint(x: maxX - d + c1, y: minY)
        )
        path.addLine(to: CGPoint(x: minX + d, y: minY))
        // Bottom-left continuous superellipse corner
        path.addCurve(
            to: CGPoint(x: minX, y: minY + d),
            control1: CGPoint(x: minX + d - c1, y: minY),
            control2: CGPoint(x: minX, y: minY + d - c1)
        )
        path.addLine(to: CGPoint(x: minX, y: maxY - d))
        // Top-left continuous superellipse corner
        path.addCurve(
            to: CGPoint(x: minX + d, y: maxY),
            control1: CGPoint(x: minX, y: maxY - d + c1),
            control2: CGPoint(x: minX + d - c1, y: maxY)
        )
        path.closeSubpath()
        return path
    }

    private static func makeTopChamferedPlinthPath(_ r: CGRect, chamfer: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - chamfer))
        p.addLine(to: CGPoint(x: r.minX + chamfer, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - chamfer, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - chamfer))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.closeSubpath()
        return p
    }

    private static func drawBeveledPathStroke(
        in ctx: CGContext,
        path: CGPath,
        bounds: CGRect,
        lineWidth: CGFloat,
        topColor: CGColor,
        midColor: CGColor,
        bottomColor: CGColor
    ) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setLineWidth(lineWidth)
        ctx.setLineJoin(.round)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [topColor, midColor, bottomColor],
            locations: [0.0, 0.52, 1.0],
            start: CGPoint(x: bounds.midX, y: bounds.maxY),
            end: CGPoint(x: bounds.midX, y: bounds.minY)
        )
        ctx.restoreGState()
    }

    private static func fillPolygon(in ctx: CGContext, points: [CGPoint], color: CGColor) {
        guard let first = points.first, points.count >= 3 else { return }
        let p = CGMutablePath()
        p.move(to: first)
        for pt in points.dropFirst() {
            p.addLine(to: pt)
        }
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

    private static func drawSCurveFlameLock(
        in ctx: CGContext,
        base: CGPoint,
        tip: CGPoint,
        halfWidth: CGFloat,
        bend: CGFloat,
        color: CGColor
    ) {
        let midY = (base.y + tip.y) * 0.5
        let p = CGMutablePath()
        p.move(to: CGPoint(x: base.x - halfWidth, y: base.y))
        p.addQuadCurve(to: tip, control: CGPoint(x: base.x - halfWidth * 0.7 + bend, y: midY))
        p.addQuadCurve(to: CGPoint(x: base.x + halfWidth, y: base.y), control: CGPoint(x: base.x + halfWidth * 0.7 + bend, y: midY))
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

    private static func drawTeardropParticle(
        in ctx: CGContext,
        center: CGPoint,
        radius r: CGFloat,
        angle: CGFloat,
        color: CGColor,
        highlight: Bool
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: angle)

        let p = CGMutablePath()
        p.addArc(center: CGPoint(x: 0, y: -r * 0.25), radius: r * 0.72, startAngle: .pi, endAngle: 0, clockwise: false)
        p.addQuadCurve(to: CGPoint(x: 0, y: r * 1.15), control: CGPoint(x: r * 0.68, y: r * 0.42))
        p.addQuadCurve(to: CGPoint(x: -r * 0.72, y: -r * 0.25), control: CGPoint(x: -r * 0.68, y: r * 0.42))
        p.closeSubpath()

        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()

        if highlight {
            ctx.setFillColor(srgb(1.0, 1.0, 1.0, 0.85))
            ctx.fillEllipse(in: CGRect(x: -r * 0.36, y: -r * 0.42, width: r * 0.34, height: r * 0.34))
        }
        ctx.restoreGState()
    }

    private static func drawStarSparkle(in ctx: CGContext, center: CGPoint, radius r: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        let inner = r * 0.22
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: inner, y: inner))
        p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: inner, y: -inner))
        p.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -inner, y: -inner))
        p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: -inner, y: inner))
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, 0.94))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawCarvedSpiralRune(in ctx: CGContext, center: CGPoint, size: CGFloat, alpha: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.84, 0.72, 0.34, alpha))
        ctx.setLineWidth(2.6)
        ctx.setLineCap(.square)
        let h = size * 0.5
        ctx.beginPath()
        ctx.move(to: CGPoint(x: center.x - h, y: center.y - h))
        ctx.addLine(to: CGPoint(x: center.x + h, y: center.y - h))
        ctx.addLine(to: CGPoint(x: center.x + h, y: center.y + h))
        ctx.addLine(to: CGPoint(x: center.x - h * 0.58, y: center.y + h))
        ctx.addLine(to: CGPoint(x: center.x - h * 0.58, y: center.y - h * 0.38))
        ctx.addLine(to: CGPoint(x: center.x + h * 0.38, y: center.y - h * 0.38))
        ctx.addLine(to: CGPoint(x: center.x + h * 0.38, y: center.y + h * 0.28))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawLinearGradient(
        in ctx: CGContext,
        colors: [CGColor],
        locations: [CGFloat],
        start: CGPoint,
        end: CGPoint
    ) {
        guard let grad = CGGradient(colorsSpace: sharedSRGBSpace(), colors: colors as CFArray, locations: locations) else {
            return
        }
        ctx.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func drawRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        innerColor: CGColor,
        outerColor: CGColor
    ) {
        guard outerRadius > 0.5 else { return }
        let locs: [CGFloat] = [0.0, 1.0]
        guard let grad = CGGradient(
            colorsSpace: sharedSRGBSpace(),
            colors: [innerColor, outerColor] as CFArray,
            locations: locs
        ) else {
            return
        }
        ctx.saveGState()
        ctx.clip(to: CGRect(
            x: center.x - outerRadius,
            y: center.y - outerRadius,
            width: outerRadius * 2.0,
            height: outerRadius * 2.0
        ))
        ctx.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: innerRadius,
            endCenter: center,
            endRadius: outerRadius,
            options: [.drawsBeforeStartLocation]
        )
        ctx.restoreGState()
    }

    @inline(__always)
    private static func sharedSRGBSpace() -> CGColorSpace {
        CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    @inline(__always)
    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
}
