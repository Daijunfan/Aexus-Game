import AppKit
import CoreGraphics
import CoreText
import Foundation
import HoboCore
import os

public enum HoboStreetBackdropRenderer: Sendable {
    private static let canvasWidth: CGFloat = 600.0
    private static let canvasHeight: CGFloat = 470.0
    private static let wallBaselineY: CGFloat = 268.0
    private static let curbTopY: CGFloat = 412.0
    private static let curbBottomY: CGFloat = 424.0
    private static let cacheScale: CGFloat = 2.0

    private struct BackdropCacheKey: Hashable, Sendable {
        let sectionIndex: Int
        let theme: HoboSectionTheme
        let worldLengthInt: Int
        let landmarkCount: Int
    }

    private struct SendableCGImageBox: @unchecked Sendable {
        let image: CGImage
        let stripLogicalWidth: CGFloat
    }

    private static let stripCache = OSAllocatedUnfairLock<[BackdropCacheKey: SendableCGImageBox]>(initialState: [:])

    // MARK: - Public Entry Points

    /// 绘制当前关卡滚动街景（600×470 左上原点坐标系，cameraX 为水平卷轴偏移）
    /// 采用线程安全 @2x 整关长卷 CGImage 缓存裁剪直绘，将 120Hz @2x 背景渲染耗时压缩至 <0.3ms/帧！
    public static func renderSectionBackdrop(
        in ctx: CGContext,
        section: HoboSectionBlueprint,
        cameraX: Double,
        frameTick: Int
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.clip(to: CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let camX = CGFloat(cameraX)
        if let cached = obtainCachedSectionStrip(for: section) {
            let maxCamX = max(0.0, cached.stripLogicalWidth - canvasWidth)
            let clampedCamX = min(max(0.0, camX), maxCamX)
            let viewPixelW = Int((canvasWidth * cacheScale).rounded())
            let viewPixelH = Int((canvasHeight * cacheScale).rounded())
            let maxCropX = max(0, cached.image.width - viewPixelW)
            let cropX = min(max(0, Int((clampedCamX * cacheScale).rounded())), maxCropX)
            let cropRect = CGRect(x: cropX, y: 0, width: viewPixelW, height: viewPixelH)

            if let subImage = cached.image.cropping(to: cropRect) {
                // ctx is top-left flipped (scaleY < 0); flip vertically in local rect so CGImage draws upright
                // subImage is already exact @2x (1200x940) anti-aliased BGRA, so .none triggers direct memcpy fast-path
                ctx.saveGState()
                ctx.interpolationQuality = .none
                ctx.setShouldAntialias(false)
                ctx.translateBy(x: 0, y: canvasHeight)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(subImage, in: CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))
                ctx.restoreGState()

                // Lightweight animated neon/smoke accents (2 CG primitives when visible)
                drawDynamicBackdropAccents(in: ctx, section: section, camX: clampedCamX, frameTick: frameTick)
                return
            }
        }

        renderSectionBackdropUncached(
            in: ctx,
            section: section,
            camX: camX,
            viewWidth: canvasWidth,
            frameTick: frameTick
        )
    }

    private static func obtainCachedSectionStrip(for section: HoboSectionBlueprint) -> SendableCGImageBox? {
        let worldLen = max(CGFloat(section.worldLength), 2400.0)
        let key = BackdropCacheKey(
            sectionIndex: section.index,
            theme: section.theme,
            worldLengthInt: Int(worldLen.rounded()),
            landmarkCount: section.landmarks.count
        )
        if let hit = stripCache.withLock({ $0[key] }) {
            return hit
        }

        let stripLogicalWidth = worldLen + canvasWidth
        let pixelW = max(1, Int((stripLogicalWidth * cacheScale).rounded()))
        let pixelH = max(1, Int((canvasHeight * cacheScale).rounded()))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageByteOrderInfo.order32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let stripCtx = CGContext(
            data: nil,
            width: pixelW,
            height: pixelH,
            bitsPerComponent: 8,
            bytesPerRow: pixelW * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        stripCtx.interpolationQuality = .high
        stripCtx.setAllowsAntialiasing(true)
        stripCtx.setShouldAntialias(true)
        stripCtx.translateBy(x: 0, y: CGFloat(pixelH))
        stripCtx.scaleBy(x: cacheScale, y: -cacheScale)

        renderSectionBackdropUncached(
            in: stripCtx,
            section: section,
            camX: 0.0,
            viewWidth: stripLogicalWidth,
            frameTick: 48
        )

        guard let cgImage = stripCtx.makeImage() else {
            return nil
        }
        let box = SendableCGImageBox(image: cgImage, stripLogicalWidth: stripLogicalWidth)
        stripCache.withLock { dict in
            if dict.count >= 8 {
                dict.removeAll(keepingCapacity: true)
            }
            dict[key] = box
        }
        return box
    }

    private static func drawDynamicBackdropAccents(
        in ctx: CGContext,
        section: HoboSectionBlueprint,
        camX: CGFloat,
        frameTick: Int
    ) {
        let landmarks = section.landmarks.isEmpty ? fallbackLandmarks(for: section.theme) : section.landmarks
        for spec in landmarks {
            let sx = CGFloat(spec.x) - camX
            if sx < -220 || sx > canvasWidth + 220 { continue }
            if spec.kind == .nightclubFacade {
                let s = CGFloat(max(0.65, min(1.6, spec.scale)))
                let pulse = CGFloat(0.18 + 0.16 * sin(Double(frameTick) * 0.14))
                fillOval(
                    ctx,
                    CGRect(x: sx - 125 * s, y: wallBaselineY + 2 - 172 * s, width: 250 * s, height: 54 * s),
                    color: rgba(0xFF2E93, pulse)
                )
            }
        }
    }

    private static func renderSectionBackdropUncached(
        in ctx: CGContext,
        section: HoboSectionBlueprint,
        camX: CGFloat,
        viewWidth: CGFloat,
        frameTick: Int
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.clip(to: CGRect(x: 0, y: 0, width: viewWidth, height: canvasHeight))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let worldLen = max(CGFloat(section.worldLength), 2400.0)

        switch section.theme {
        case .landfillToAlley:
            drawLandfillToAlleyBase(in: ctx, camX: camX, viewWidth: viewWidth, worldLen: worldLen, frameTick: frameTick)
        case .coffeeStreetToPark:
            drawCoffeeStreetToParkBase(in: ctx, camX: camX, viewWidth: viewWidth, worldLen: worldLen, frameTick: frameTick)
        case .parkExitToNightclub:
            drawParkExitToNightclubBase(in: ctx, camX: camX, viewWidth: viewWidth, worldLen: worldLen, frameTick: frameTick)
        case .truckYardShowdown:
            drawTruckYardShowdownBase(in: ctx, camX: camX, viewWidth: viewWidth, worldLen: worldLen, frameTick: frameTick)
        }

        let activeLandmarks = section.landmarks.isEmpty
            ? fallbackLandmarks(for: section.theme)
            : section.landmarks

        for spec in activeLandmarks {
            let sx = CGFloat(spec.x) - camX
            if sx < -440 || sx > viewWidth + 440 {
                continue
            }
            drawLandmark(
                in: ctx,
                spec: spec,
                screenX: sx,
                frameTick: frameTick
            )
        }
    }

    /// 绘制结局灰色监狱牢房背景（含 "HOME SWEET HOME" 正字涂鸦、铁窗、牢床与 "MIKKO IS MY MONKEY!"）
    public static func renderPrisonCellBackdrop(
        in ctx: CGContext,
        frameTick: Int
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.clip(to: CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let wallFloorSplitY: CGFloat = 314.0

        // 1. Weathered gray concrete cell wall (#757575 exact Ending_3 sample)
        fillRect(ctx, CGRect(x: 0, y: 0, width: canvasWidth, height: wallFloorSplitY), hex: 0x757575)

        // Subtle concrete block courses & grime patches
        let mortarColor = rgba(0x5E5E5E, 0.55)
        ctx.setStrokeColor(mortarColor)
        ctx.setLineWidth(1.3)
        var rowIdx = 0
        var cy: CGFloat = 34.0
        while cy < wallFloorSplitY {
            strokeLine(ctx, from: CGPoint(x: 0, y: cy), to: CGPoint(x: canvasWidth, y: cy))
            let offset: CGFloat = (rowIdx % 2 == 0) ? 0.0 : 48.0
            var cx = offset
            while cx < canvasWidth {
                strokeLine(ctx, from: CGPoint(x: cx, y: cy - 34.0), to: CGPoint(x: cx, y: cy))
                cx += 96.0
            }
            cy += 34.0
            rowIdx += 1
        }

        // Damp wall stains & plaster cracks
        fillOval(ctx, CGRect(x: 42, y: 18, width: 112, height: 48), color: rgba(0x5C5C5C, 0.35))
        fillOval(ctx, CGRect(x: 245, y: 152, width: 130, height: 52), color: rgba(0x636363, 0.36))
        drawWallCrack(ctx, origin: CGPoint(x: 168, y: 38), scale: 0.95)
        drawWallCrack(ctx, origin: CGPoint(x: 538, y: 256), scale: 0.85)

        // 2. Cell concrete floor (#7A7A7A exact Ending_3 sample) & dark baseboard
        fillRect(ctx, CGRect(x: 0, y: wallFloorSplitY, width: canvasWidth, height: canvasHeight - wallFloorSplitY), hex: 0x7A7A7A)
        fillRect(ctx, CGRect(x: 0, y: wallFloorSplitY - 5, width: canvasWidth, height: 7), hex: 0x4A4A4A)
        strokeHorizontalInk(ctx, y: wallFloorSplitY - 5, x0: 0, x1: canvasWidth, width: 2.6)
        strokeHorizontalInk(ctx, y: wallFloorSplitY + 2, x0: 0, x1: canvasWidth, width: 2.4)

        // Floor perspective slab seams
        ctx.setStrokeColor(rgba(0x5A5A5A, 0.55))
        ctx.setLineWidth(1.6)
        for i in 0...5 {
            let topX = CGFloat(i) * 120.0
            let botX = (CGFloat(i) - 2.5) * 155.0 + 300.0
            strokeLine(ctx, from: CGPoint(x: topX, y: wallFloorSplitY + 3), to: CGPoint(x: botX, y: canvasHeight))
        }

        // 3. High Barred Prison Window (upper-right x=430..554, y=30..140)
        let winRect = CGRect(x: 430, y: 30, width: 124, height: 110)
        fillStrokedRoundedRect(ctx, winRect.insetBy(dx: -6, dy: -6), radius: 4, fillHex: 0x595959, lineWidth: 2.6)
        drawVerticalGradient(
            in: ctx,
            rect: winRect,
            topHex: 0x355988,
            bottomHex: 0x6B93BE
        )
        // Crescent moon & stars
        fillOval(ctx, CGRect(x: 516, y: 44, width: 20, height: 20), color: rgba(0xFFF3B8, 0.92))
        fillOval(ctx, CGRect(x: 523, y: 41, width: 18, height: 18), color: rgb(0x3E6596))
        let twinkleAlpha = CGFloat(0.55 + 0.35 * sin(Double(frameTick) * 0.08))
        fillOval(ctx, CGRect(x: 450, y: 50, width: 4, height: 4), color: rgba(0xFFFFFF, twinkleAlpha))
        fillOval(ctx, CGRect(x: 486, y: 66, width: 3.5, height: 3.5), color: rgba(0xFFFFFF, 0.75))

        // Iron bars inside window
        let barXs: [CGFloat] = [454, 479, 504, 529]
        for bx in barXs {
            let barR = CGRect(x: bx - 3.5, y: winRect.minY, width: 7.0, height: winRect.height)
            fillStrokedRect(ctx, barR, fillHex: 0x8E8E8E, lineWidth: 2.0)
        }
        fillStrokedRect(ctx, CGRect(x: winRect.minX, y: winRect.midY - 3, width: winRect.width, height: 6), fillHex: 0x7C7C7C, lineWidth: 2.0)
        strokeRectInk(ctx, winRect, width: 2.8)
        fillStrokedRect(ctx, CGRect(x: winRect.minX - 9, y: winRect.maxY - 2, width: winRect.width + 18, height: 10), fillHex: 0x8F8F8F, lineWidth: 2.5)

        // Subtle moonlight shaft onto floor
        ctx.saveGState()
        let beam = CGMutablePath()
        beam.move(to: CGPoint(x: winRect.minX + 4, y: winRect.maxY + 8))
        beam.addLine(to: CGPoint(x: winRect.maxX - 4, y: winRect.maxY + 8))
        beam.addLine(to: CGPoint(x: 545, y: 458))
        beam.addLine(to: CGPoint(x: 385, y: 458))
        beam.closeSubpath()
        ctx.addPath(beam)
        ctx.setFillColor(rgba(0xBFD9F5, 0.10))
        ctx.fillPath()
        ctx.restoreGState()

        // 4. Chalk Graffiti on Prison Wall ("HOME SWEET HOME", tally marks, "MIKKO IS MY MONKEY!")
        // Aligned cleanly above sleeping Hobo (cotOrigin 96,244) and above lower Credits plaque (y=316..454)
        drawComicText(
            in: ctx,
            text: "HOME SWEET HOME",
            center: CGPoint(x: 282, y: 74),
            fontName: "Chalkduster",
            fontSize: 20,
            fillHex: 0xEFEFEF,
            strokeHex: 0x2F2F2F,
            strokeWidth: 2.1,
            rotationRadians: -0.035
        )
        ctx.setStrokeColor(rgba(0xEAEAEA, 0.85))
        ctx.setLineWidth(2.1)
        strokeLine(ctx, from: CGPoint(x: 190, y: 89), to: CGPoint(x: 374, y: 83))

        // Classic 5-stroke prison tally marks (||||/ groups)
        drawChalkTallyGroup(in: ctx, origin: CGPoint(x: 206, y: 104))
        drawChalkTallyGroup(in: ctx, origin: CGPoint(x: 254, y: 102))
        drawChalkTallyGroup(in: ctx, origin: CGPoint(x: 302, y: 105))
        ctx.setStrokeColor(rgba(0xF2F2F2, 0.88))
        ctx.setLineWidth(2.3)
        for i in 0..<3 {
            let tx = 350.0 + CGFloat(i) * 7.5
            strokeLine(ctx, from: CGPoint(x: tx, y: 104), to: CGPoint(x: tx - 2, y: 127))
        }

        // Scrawled "MIKKO IS MY MONKEY!" on right concrete wall (clear of both cot x<=366 and credits x<=464, y>=316)
        drawComicText(
            in: ctx,
            text: "MIKKO IS MY",
            center: CGPoint(x: 492, y: 214),
            fontName: "MarkerFelt-Wide",
            fontSize: 15.5,
            fillHex: 0xE6E6E0,
            strokeHex: 0x262626,
            strokeWidth: 2.0,
            rotationRadians: 0.04
        )
        drawComicText(
            in: ctx,
            text: "MONKEY!",
            center: CGPoint(x: 496, y: 235),
            fontName: "MarkerFelt-Wide",
            fontSize: 17.5,
            fillHex: 0xF5E699,
            strokeHex: 0x262626,
            strokeWidth: 2.2,
            rotationRadians: 0.03
        )

        // Upper-left wall torn crooked poster (seen in Ending_3 above pillow)
        drawTornCellPoster(in: ctx, rect: CGRect(x: 74, y: 74, width: 68, height: 84))

        // 5. Steel Prison Bunk / Cot aligned 1:1 with M8's drawSleepingHoboOnPrisonCot(cotOrigin: (96, 244)) -> Hobo spans x=86..322, bottom y=280..288
        fillOval(ctx, CGRect(x: 64, y: 312, width: 306, height: 16), color: rgba(0x000000, 0.28))
        // Wall mounting chains
        ctx.setStrokeColor(rgb(0x3A3A3A))
        ctx.setLineWidth(3.0)
        strokeLine(ctx, from: CGPoint(x: 84, y: 236), to: CGPoint(x: 94, y: 280))
        strokeLine(ctx, from: CGPoint(x: 356, y: 236), to: CGPoint(x: 346, y: 280))
        // Steel legs
        fillStrokedRect(ctx, CGRect(x: 78, y: 302, width: 12, height: 22), fillHex: 0x8D8D8D, lineWidth: 2.5)
        fillStrokedRect(ctx, CGRect(x: 344, y: 302, width: 12, height: 22), fillHex: 0x8D8D8D, lineWidth: 2.5)
        // Mattress pad (#B8B8B2) + steel rail (#CCCCCC)
        fillStrokedRoundedRect(ctx, CGRect(x: 70, y: 278, width: 292, height: 20), radius: 6, fillHex: 0xB8B8B2, lineWidth: 2.6)
        fillStrokedRect(ctx, CGRect(x: 66, y: 294, width: 300, height: 11), fillHex: 0xCCCCCC, lineWidth: 2.8)
        // Lumpy white prison pillow right beneath Hobo's head (x=86..142)
        fillStrokedRoundedRect(ctx, CGRect(x: 78, y: 263, width: 66, height: 20), radius: 8, fillHex: 0xF5F5F0, lineWidth: 2.4)

        // 6. Framing Foreground Cell Iron Bars at outer edges (clear of Credits plaque x=58..464)
        drawForegroundCellBar(in: ctx, x: 6, width: 22)
        drawForegroundCellBar(in: ctx, x: 572, width: 22)
    }

    // MARK: - Section 1: Landfill & Downtown Alley

    private static func drawLandfillToAlleyBase(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        worldLen: CGFloat,
        frameTick: Int
    ) {
        let dumpTransitionX: CGFloat = 690.0

        // Sky backdrop (#A7C4E1 -> #D4E3F0)
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: viewWidth, height: wallBaselineY + 8),
            topHex: 0x8FB2D6,
            bottomHex: 0xC8DCF0
        )

        // Distant smoggy city silhouettes (0.32x parallax)
        drawDistantCitySkyline(in: ctx, camX: camX * 0.32, viewWidth: viewWidth, tintHex: 0x6F849E, baseY: 215)

        // Ground base: Landfill olive-ochre dirt (#8B7C53) on left, Alley concrete sidewalk (#999999) + asphalt (#585F72) on right
        let splitScreenX = dumpTransitionX - camX
        if splitScreenX > 0 {
            let dirtW = min(viewWidth, splitScreenX + 24)
            fillRect(ctx, CGRect(x: 0, y: wallBaselineY, width: dirtW, height: canvasHeight - wallBaselineY), hex: 0x8B7C53)
            // Dirt ruts, gravel speckles & mud patches
            drawDirtTexture(in: ctx, camX: camX, viewWidth: viewWidth, startWorldX: -120, endWorldX: dumpTransitionX + 20)
        }

        if splitScreenX < viewWidth {
            let streetStartX = max(0, splitScreenX)
            let streetW = viewWidth - streetStartX
            drawUrbanSidewalkAndRoad(
                in: ctx,
                screenX: streetStartX,
                width: streetW,
                camX: camX,
                sidewalkHex: 0x999999,
                asphaltHex: 0x585F72,
                hasRoadDashes: true
            )
        }

        // Landfill background mounds, wooden fence & trash piles (worldX -80 .. 690)
        drawLandfillHorizon(in: ctx, camX: camX, viewWidth: viewWidth, transitionWorldX: dumpTransitionX, frameTick: frameTick)

        // Urban Alley buildings from worldX 690 .. worldLen + 400
        let buildingSpecs: [(w: CGFloat, topY: CGFloat, wallHex: UInt32, trimHex: UInt32, style: Int)] = [
            (250, 22, 0x8C8C8C, 0x666666, 0),
            (270, 8,  0x875B4E, 0x5E3B31, 1),
            (240, 34, 0x999999, 0x707070, 2),
            (280, 14, 0xA8966C, 0x756645, 1),
            (260, 26, 0x7D7D7D, 0x575757, 0),
            (290, 12, 0x875B4E, 0x5C3A30, 2),
            (310, 18, 0x9E8B66, 0x6E5F42, 1)
        ]
        var bx = dumpTransitionX
        var idx = 0
        while bx < worldLen + 420 {
            let spec = buildingSpecs[idx % buildingSpecs.count]
            let sx = bx - camX
            if sx + spec.w > -40 && sx < viewWidth + 40 {
                drawAlleyBuildingBlock(
                    in: ctx,
                    rect: CGRect(x: sx, y: spec.topY, width: spec.w, height: wallBaselineY - spec.topY),
                    wallHex: spec.wallHex,
                    trimHex: spec.trimHex,
                    style: spec.style,
                    seed: idx
                )
            }
            bx += spec.w
            idx += 1
        }

        // Transition brick pier between Landfill and Alley
        if splitScreenX > -60 && splitScreenX < viewWidth + 60 {
            fillStrokedRect(ctx, CGRect(x: splitScreenX - 14, y: 18, width: 28, height: wallBaselineY - 14), fillHex: 0x6E3B2B, lineWidth: 2.8)
            // Jagged dirt overlap onto sidewalk edge
            ctx.saveGState()
            let mudEdge = CGMutablePath()
            mudEdge.move(to: CGPoint(x: splitScreenX - 18, y: wallBaselineY))
            mudEdge.addLine(to: CGPoint(x: splitScreenX + 26, y: 315))
            mudEdge.addLine(to: CGPoint(x: splitScreenX - 6, y: 375))
            mudEdge.addLine(to: CGPoint(x: splitScreenX + 30, y: 432))
            mudEdge.addLine(to: CGPoint(x: splitScreenX - 12, y: canvasHeight))
            mudEdge.addLine(to: CGPoint(x: splitScreenX - 38, y: canvasHeight))
            mudEdge.closeSubpath()
            ctx.addPath(mudEdge)
            ctx.setFillColor(rgb(0x8B7C53))
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private static func drawLandfillHorizon(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        transitionWorldX: CGFloat,
        frameTick: Int
    ) {
        // Layered garbage hills & cardboard/scrap silhouettes (matching Section_1_1 / Section_1_2)
        let mounds: [(wx: CGFloat, w: CGFloat, topY: CGFloat, hex: UInt32)] = [
            (-90, 290, 48, 0x7A6A46),
            (130, 320, 26, 0x8B7C53),
            (370, 310, 42, 0x736443),
            (-40, 240, 108, 0x98875C),
            (180, 270, 92, 0x84744C),
            (410, 290, 104, 0x8E7E55)
        ]

        for m in mounds {
            let sx = m.wx - camX
            if sx + m.w < -40 || sx > viewWidth + 40 { continue }
            let path = CGMutablePath()
            path.move(to: CGPoint(x: sx, y: wallBaselineY + 8))
            path.addQuadCurve(
                to: CGPoint(x: sx + m.w * 0.5, y: m.topY),
                control: CGPoint(x: sx + m.w * 0.18, y: m.topY + 12)
            )
            path.addQuadCurve(
                to: CGPoint(x: sx + m.w, y: wallBaselineY + 8),
                control: CGPoint(x: sx + m.w * 0.82, y: m.topY + 18)
            )
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(rgb(m.hex))
            ctx.fillPath()
            ctx.addPath(path)
            ctx.setStrokeColor(rgb(0x1E1E1E))
            ctx.setLineWidth(2.6)
            ctx.strokePath()
        }

        // Ramshackle wooden dump fence & bushes along y = 175..268
        var fx: CGFloat = -60
        var plankIdx = 0
        while fx < transitionWorldX - 30 {
            let sx = fx - camX
            if sx > -50 && sx < viewWidth + 50 {
                let tilt = CGFloat((plankIdx % 3) - 1) * 2.5
                let h: CGFloat = 78.0 + CGFloat((plankIdx * 7) % 16)
                let plankRect = CGRect(x: sx, y: wallBaselineY - h, width: 22, height: h)
                ctx.saveGState()
                ctx.translateBy(x: plankRect.midX, y: plankRect.maxY)
                ctx.rotate(by: tilt * 0.015)
                fillStrokedRect(
                    ctx,
                    CGRect(x: -11, y: -h, width: 22, height: h),
                    fillHex: (plankIdx % 2 == 0) ? 0x663A1F : 0x78472A,
                    lineWidth: 2.2
                )
                ctx.restoreGState()
            }
            fx += 25
            plankIdx += 1
        }

        // Scrubby landfill weeds/bushes (#298540 exact Section_1_1 sample)
        let bushWorldXs: [CGFloat] = [30, 175, 295, 455, 595]
        for bwx in bushWorldXs {
            let sx = bwx - camX
            if sx < -90 || sx > viewWidth + 90 { continue }
            drawCartoonBush(in: ctx, centerX: sx, baseY: wallBaselineY + 4, width: 88, height: 42, fillHex: 0x298540)
        }

        // Old half-buried rubber tires & buzzing dump flies
        for twx in [CGFloat(85), CGFloat(355), CGFloat(540)] {
            let sx = twx - camX
            if sx < -50 || sx > viewWidth + 50 { continue }
            fillStrokedOval(ctx, CGRect(x: sx - 20, y: wallBaselineY - 22, width: 40, height: 26), fillHex: 0x2C2C2C, lineWidth: 2.4)
            fillStrokedOval(ctx, CGRect(x: sx - 10, y: wallBaselineY - 15, width: 20, height: 12), fillHex: 0x6E6244, lineWidth: 1.8)
            // Animated buzzing fly dot
            let t = Double(frameTick) * 0.11 + Double(twx)
            let flyX = sx + CGFloat(cos(t) * 14.0)
            let flyY = wallBaselineY - 34 + CGFloat(sin(t * 1.7) * 7.0)
            fillOval(ctx, CGRect(x: flyX - 2, y: flyY - 2, width: 4, height: 4), color: rgb(0x111111))
        }
    }

    // MARK: - Section 2: Granny's Coffee Street & Stoner Park

    private static func drawCoffeeStreetToParkBase(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        worldLen: CGFloat,
        frameTick: Int
    ) {
        let parkStartWorldX: CGFloat = 1195.0
        let splitScreenX = parkStartWorldX - camX

        // Crisp daytime sky
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: viewWidth, height: wallBaselineY + 8),
            topHex: 0x7BA6D4,
            bottomHex: 0xC4DFF6
        )
        drawDistantCitySkyline(in: ctx, camX: camX * 0.28, viewWidth: viewWidth, tintHex: 0x7993AD, baseY: 208)

        // Left half: Commercial Coffee Street sidewalk + asphalt
        if splitScreenX > 0 {
            drawUrbanSidewalkAndRoad(
                in: ctx,
                screenX: 0,
                width: min(viewWidth, splitScreenX),
                camX: camX,
                sidewalkHex: 0x999999,
                asphaltHex: 0x585F72,
                hasRoadDashes: true
            )
        }

        // Right half: Stoner Park lush lawn (#237236 / #298245 exact Section_2_5..7 sample)
        if splitScreenX < viewWidth {
            let px = max(0, splitScreenX)
            let pw = viewWidth - px
            fillRect(ctx, CGRect(x: px, y: wallBaselineY, width: pw, height: canvasHeight - wallBaselineY), hex: 0x237236)
            // Subtle sunlit lawn bands & grass tufts
            fillRect(ctx, CGRect(x: px, y: wallBaselineY, width: pw, height: 32), hex: 0x1E632F)
            fillRect(ctx, CGRect(x: px, y: 444, width: pw, height: 26), hex: 0x875B4E)
            strokeHorizontalInk(ctx, y: 444, x0: px, x1: px + pw, width: 2.4)
            drawParkGrassTufts(in: ctx, camX: camX, viewWidth: viewWidth, startWorldX: parkStartWorldX, endWorldX: worldLen + 400)
        }

        // Coffee Street buildings (worldX -60 .. 1040)
        let streetBuildings: [(w: CGFloat, topY: CGFloat, wallHex: UInt32, trimHex: UInt32, style: Int)] = [
            (260, 10, 0x8B7C53, 0x635739, 2),
            (280, 16, 0x875B4E, 0x593930, 1),
            (260, 8,  0x9C8D69, 0x6E6247, 0),
            (270, 14, 0x875B4E, 0x593930, 1)
        ]
        var bx: CGFloat = -30
        var bIdx = 0
        while bx < parkStartWorldX - 20 {
            let spec = streetBuildings[bIdx % streetBuildings.count]
            let w = min(spec.w, parkStartWorldX - bx)
            let sx = bx - camX
            if w > 35 && sx + w > -40 && sx < viewWidth + 40 {
                drawAlleyBuildingBlock(
                    in: ctx,
                    rect: CGRect(x: sx, y: spec.topY, width: w, height: wallBaselineY - spec.topY),
                    wallHex: spec.wallHex,
                    trimHex: spec.trimHex,
                    style: spec.style,
                    seed: bIdx + 10
                )
            }
            bx += spec.w
            bIdx += 1
        }

        // Stoner Park brick perimeter wall + wrought-iron spear fence + lush tree line (worldX 1040 .. worldLen + 400)
        drawStonerParkPerimeter(
            in: ctx,
            camX: camX,
            viewWidth: viewWidth,
            startWorldX: parkStartWorldX,
            endWorldX: worldLen + 420,
            frameTick: frameTick
        )
    }

    private static func drawStonerParkPerimeter(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        startWorldX: CGFloat,
        endWorldX: CGFloat,
        frameTick: Int
    ) {
        let sx0 = max(-40, startWorldX - camX)
        let sx1 = min(viewWidth + 40, endWorldX - camX)
        guard sx1 > sx0 else { return }

        // Background park tree canopy silhouette band + warm brick upper backdrop (seen in Section_2_6 #875B4E)
        fillRect(ctx, CGRect(x: sx0, y: 0, width: sx1 - sx0, height: 215), hex: 0x875B4E)
        drawBrickMortarPattern(in: ctx, rect: CGRect(x: sx0, y: 0, width: sx1 - sx0, height: 215), camX: camX)

        // Rolling green park hedge along y = 210..268
        var hx = floor(startWorldX / 90.0) * 90.0
        while hx < endWorldX {
            let hsx = hx - camX
            if hsx > -110 && hsx < viewWidth + 110 {
                drawCartoonBush(in: ctx, centerX: hsx + 45, baseY: wallBaselineY + 2, width: 106, height: 62, fillHex: 0x2B7A3D)
            }
            hx += 90.0
        }

        // Low stone curb + black wrought-iron spear fence along y = 166..268
        fillStrokedRect(ctx, CGRect(x: sx0, y: 246, width: sx1 - sx0, height: 22), fillHex: 0x7B7B7B, lineWidth: 2.5)
        fillStrokedRect(ctx, CGRect(x: sx0, y: 178, width: sx1 - sx0, height: 6), fillHex: 0x2B2B2E, lineWidth: 2.0)

        var picketX = startWorldX + 12
        var pCount = 0
        while picketX < endWorldX {
            let psx = picketX - camX
            if psx > -20 && psx < viewWidth + 20 {
                if pCount % 9 == 0 {
                    // Brick & stone fence pillar
                    fillStrokedRect(ctx, CGRect(x: psx - 10, y: 158, width: 20, height: 110), fillHex: 0x6E483E, lineWidth: 2.5)
                    fillStrokedRect(ctx, CGRect(x: psx - 13, y: 150, width: 26, height: 10), fillHex: 0x999999, lineWidth: 2.2)
                } else {
                    strokeLine(ctx, from: CGPoint(x: psx, y: 170), to: CGPoint(x: psx, y: 246), hex: 0x232326, width: 3.0)
                    // Spear finial
                    let tip = CGMutablePath()
                    tip.move(to: CGPoint(x: psx, y: 161))
                    tip.addLine(to: CGPoint(x: psx - 4, y: 172))
                    tip.addLine(to: CGPoint(x: psx + 4, y: 172))
                    tip.closeSubpath()
                    ctx.addPath(tip)
                    ctx.setFillColor(rgb(0x2B2B2E))
                    ctx.fillPath()
                }
            }
            picketX += 22.0
            pCount += 1
        }
        _ = frameTick
    }

    // MARK: - Section 3: Park Exit, Groceries, Dumpster Alley & Nightclub

    private static func drawParkExitToNightclubBase(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        worldLen: CGFloat,
        frameTick: Int
    ) {
        let parkExitWorldX: CGFloat = 185.0
        let nightclubDistrictX: CGFloat = 1680.0

        // Dusk-to-evening urban sky gradient
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: viewWidth, height: wallBaselineY + 8),
            topHex: 0x4E617D,
            bottomHex: 0x8FA3BC
        )
        drawDistantCitySkyline(in: ctx, camX: camX * 0.30, viewWidth: viewWidth, tintHex: 0x3D4C63, baseY: 212)

        let parkSplitSX = parkExitWorldX - camX
        if parkSplitSX > 0 {
            let pw = min(viewWidth, parkSplitSX)
            fillRect(ctx, CGRect(x: 0, y: wallBaselineY, width: pw, height: canvasHeight - wallBaselineY), hex: 0x237236)
            drawParkGrassTufts(in: ctx, camX: camX, viewWidth: viewWidth, startWorldX: -80, endWorldX: parkExitWorldX)
            drawStonerParkPerimeter(in: ctx, camX: camX, viewWidth: viewWidth, startWorldX: -80, endWorldX: parkExitWorldX, frameTick: frameTick)
        }

        if parkSplitSX < viewWidth {
            let sx = max(0, parkSplitSX)
            drawUrbanSidewalkAndRoad(
                in: ctx,
                screenX: sx,
                width: viewWidth - sx,
                camX: camX,
                sidewalkHex: 0x999999,
                asphaltHex: 0x585F72,
                hasRoadDashes: true
            )
        }

        // Midtown storefronts & Nightclub dark crimson brick facades (worldX 410 .. worldLen + 420)
        let midtownSpecs: [(w: CGFloat, topY: CGFloat, wallHex: UInt32, trimHex: UInt32, style: Int)] = [
            (250, 14, 0xB3B18B, 0x7A785B, 2),
            (240, 22, 0x999965, 0x6B6B44, 0),
            (280, 10, 0x9E2621, 0x661512, 1),
            (260, 16, 0x8B7C53, 0x5E5336, 2),
            (270, 8,  0x875B4E, 0x57382F, 1),
            (300, 6,  0x660000, 0x3D0000, 1),
            (290, 12, 0x7A1C1C, 0x4A0E0E, 0),
            (300, 8,  0x660000, 0x3D0000, 1)
        ]
        var bx = parkExitWorldX + 20
        var idx = 0
        while bx < worldLen + 420 {
            let spec = midtownSpecs[idx % midtownSpecs.count]
            let wallHex = (bx >= nightclubDistrictX && idx % 2 == 0) ? 0x660000 : spec.wallHex
            let trimHex = (bx >= nightclubDistrictX && idx % 2 == 0) ? 0x3B0505 : spec.trimHex
            let sx = bx - camX
            if sx + spec.w > -40 && sx < viewWidth + 40 {
                drawAlleyBuildingBlock(
                    in: ctx,
                    rect: CGRect(x: sx, y: spec.topY, width: spec.w, height: wallBaselineY - spec.topY),
                    wallHex: wallHex,
                    trimHex: trimHex,
                    style: spec.style,
                    seed: idx + 30
                )
            }
            bx += spec.w
            idx += 1
        }
    }

    // MARK: - Section 4: Truck Yard & Final Showdown

    private static func drawTruckYardShowdownBase(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        worldLen: CGFloat,
        frameTick: Int
    ) {
        let yardGateWorldX: CGFloat = 195.0
        let gateSX = yardGateWorldX - camX

        // Overcast industrial sky (#66665F -> #9DA4B0)
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: viewWidth, height: wallBaselineY + 8),
            topHex: 0x555B66,
            bottomHex: 0x8E96A3
        )
        drawDistantCitySkyline(in: ctx, camX: camX * 0.25, viewWidth: viewWidth, tintHex: 0x434852, baseY: 205)

        // Approach sidewalk before gate (worldX < 420)
        if gateSX > 0 {
            drawUrbanSidewalkAndRoad(
                in: ctx,
                screenX: 0,
                width: min(viewWidth, gateSX),
                camX: camX,
                sidewalkHex: 0x999999,
                asphaltHex: 0x585F72,
                hasRoadDashes: false
            )
        }

        // Open Heavy Truck Yard Concrete/Asphalt Arena (worldX >= 420, matching Section_4_2..6 #585F72)
        if gateSX < viewWidth {
            let yx = max(0, gateSX)
            let yw = viewWidth - yx
            fillRect(ctx, CGRect(x: yx, y: wallBaselineY - 8, width: yw, height: canvasHeight - (wallBaselineY - 8)), hex: 0x585F72)
            // Concrete rear apron strip
            fillStrokedRect(ctx, CGRect(x: yx, y: wallBaselineY - 8, width: yw, height: 22), fillHex: 0x7A7E8A, lineWidth: 2.4)

            // Yellow & black diagonal hazard bay stripes + heavy dual tire skid marks for City Dump Truck boss!
            drawTruckYardGroundMarkings(in: ctx, camX: camX, viewWidth: viewWidth, startWorldX: yardGateWorldX, endWorldX: worldLen + 420)
        }

        // Industrial corrugated warehouses & chain-link perimeter fence along y = 38..260
        var wx: CGFloat = -60
        var wIdx = 0
        while wx < worldLen + 420 {
            let blockW: CGFloat = 310
            let sx = wx - camX
            if sx + blockW > -40 && sx < viewWidth + 40 {
                if wIdx % 2 == 0 {
                    drawIndustrialWarehouse(
                        in: ctx,
                        rect: CGRect(x: sx, y: 36, width: blockW, height: wallBaselineY - 42),
                        wallHex: (wIdx % 4 == 0) ? 0x8B7C53 : 0x6D7168
                    )
                } else {
                    drawChainLinkFenceSpan(
                        in: ctx,
                        rect: CGRect(x: sx, y: 112, width: blockW, height: wallBaselineY - 118)
                    )
                }
            }
            wx += blockW
            wIdx += 1
        }
        _ = frameTick
    }

    // MARK: - 18 Iconic Landmarks (1:1 Original 2008 Hobo Brawl)

    private static func drawLandmark(
        in ctx: CGContext,
        spec: HoboLandmarkSpec,
        screenX: CGFloat,
        frameTick: Int
    ) {
        let s = CGFloat(max(0.65, min(1.6, spec.scale)))

        switch spec.kind {
        case .cardboardBed:
            let gy = min(max(CGFloat(spec.y), 292.0), 382.0)
            drawCardboardBed(in: ctx, center: CGPoint(x: screenX, y: gy), scale: s)

        case .cityDumpKeepOutSign:
            let (dumpTop, dumpBot) = splitSignLines(spec.textOverride, defaultTop: "CITY DUMP", defaultBottom: "KEEP OUT!")
            drawKeepOutSign(
                in: ctx,
                centerX: screenX,
                baseY: wallBaselineY + 4,
                scale: s,
                topLine: dumpTop,
                bottomLine: dumpBot
            )

        case .fleeingDumpTruckProp:
            let gy = min(max(CGFloat(spec.y), 266.0), 312.0)
            drawFleeingDumpTruckProp(
                in: ctx,
                centerX: screenX,
                baseY: gy,
                scale: s,
                label: spec.textOverride ?? "CITY DUMP",
                frameTick: frameTick
            )

        case .brickGraffitiChale:
            let wy = min(max(CGFloat(spec.y), 115.0), 210.0)
            drawSprayGraffiti(
                in: ctx,
                center: CGPoint(x: screenX, y: wy),
                text: spec.textOverride ?? "CHALE WAS HERE",
                fontSize: 22 * s,
                fillHex: 0xF5D442,
                outlineHex: 0x1A1A1A,
                glowHex: 0xCC2914,
                tilt: -0.07
            )

        case .brickGraffitiBuy:
            let wy = min(max(CGFloat(spec.y), 110.0), 205.0)
            drawBuyPosterAndTag(in: ctx, center: CGPoint(x: screenX, y: wy), text: spec.textOverride ?? "BUY!!", scale: s)

        case .brickGraffitiBarge:
            let wy = min(max(CGFloat(spec.y), 125.0), 215.0)
            drawSprayGraffiti(
                in: ctx,
                center: CGPoint(x: screenX, y: wy),
                text: spec.textOverride ?? "BARGE",
                fontSize: 30 * s,
                fillHex: 0x0C66C2,
                outlineHex: 0x101010,
                glowHex: 0xF2E266,
                tilt: 0.05
            )

        case .hotdogsStand:
            drawHotdogsStand(in: ctx, centerX: screenX, baseY: wallBaselineY + 6, scale: s, label: spec.textOverride ?? "HOTDOGS")

        case .grannysCoffeeShop:
            drawGrannysCoffeeShop(in: ctx, centerX: screenX, baseY: wallBaselineY + 2, scale: s, label: spec.textOverride ?? "GRANNY'S COFFEE")

        case .brickGraffitiShizzlez:
            let wy = min(max(CGFloat(spec.y), 118.0), 210.0)
            drawSprayGraffiti(
                in: ctx,
                center: CGPoint(x: screenX, y: wy),
                text: spec.textOverride ?? "SHIZZLEZ!",
                fontSize: 27 * s,
                fillHex: 0x6EEB38,
                outlineHex: 0x141414,
                glowHex: 0xD92B8A,
                tilt: -0.06
            )

        case .stonerParkArch:
            drawStonerParkArch(in: ctx, centerX: screenX, baseY: wallBaselineY + 6, scale: s, label: spec.textOverride ?? "WELCOME TO STONER PARK")

        case .parkBench:
            let by = min(max(CGFloat(spec.y), 268.0), 290.0)
            drawParkBench(in: ctx, centerX: screenX, baseY: by, scale: s)

        case .parkTreeCluster:
            let ty = min(max(CGFloat(spec.y), 258.0), 278.0)
            drawParkTreeCluster(in: ctx, centerX: screenX, baseY: ty, scale: s)

        case .stopSignCrossing:
            drawStopSignAndCrossing(in: ctx, centerX: screenX, baseY: wallBaselineY + 12, scale: s, label: spec.textOverride ?? "STOP")

        case .cityDumpsterAlley:
            drawCityDumpsterAlley(in: ctx, centerX: screenX, baseY: wallBaselineY + 4, scale: s, label: spec.textOverride ?? "CITY DUMPSTER")

        case .arusGroceriesAwning:
            drawArusGroceriesStore(in: ctx, centerX: screenX, baseY: wallBaselineY + 2, scale: s, label: spec.textOverride ?? "ARUS GROCERIES")

        case .nightclubFacade:
            drawNightclubFacade(in: ctx, centerX: screenX, baseY: wallBaselineY + 2, scale: s, label: spec.textOverride ?? "NIGHTCLUB", frameTick: frameTick)

        case .truckYardKeepOutGate:
            let (yardTop, yardBot) = splitSignLines(spec.textOverride, defaultTop: "TRUCK YARD", defaultBottom: "KEEP OUT!")
            drawTruckYardGate(
                in: ctx,
                centerX: screenX,
                baseY: wallBaselineY + 4,
                scale: s,
                topLine: yardTop,
                bottomLine: yardBot
            )

        case .shippingContainer:
            let cy = min(max(CGFloat(spec.y), 248.0), 264.0)
            drawShippingContainer(
                in: ctx,
                centerX: screenX,
                baseY: cy,
                scale: s,
                seed: Int(abs(spec.x)),
                label: spec.textOverride
            )
        }
    }

    // MARK: - Individual Landmark Vector Renderers

    private static func drawCardboardBed(in ctx: CGContext, center: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        // Ground shadow
        fillOval(ctx, CGRect(x: -78, y: -14, width: 156, height: 34), color: rgba(0x000000, 0.28))

        // Flattened corrugated cardboard sleeping mat
        let mat = CGMutablePath()
        mat.move(to: CGPoint(x: -72, y: 4))
        mat.addLine(to: CGPoint(x: -54, y: -14))
        mat.addLine(to: CGPoint(x: 58, y: -11))
        mat.addLine(to: CGPoint(x: 74, y: 9))
        mat.addLine(to: CGPoint(x: -58, y: 15))
        mat.closeSubpath()
        ctx.addPath(mat)
        ctx.setFillColor(rgb(0xB88E58))
        ctx.fillPath()
        ctx.addPath(mat)
        ctx.setStrokeColor(rgb(0x1E1E1E))
        ctx.setLineWidth(2.4)
        ctx.strokePath()

        // Stacked crushed cardboard boxes behind mat
        drawCardboardBox(in: ctx, rect: CGRect(x: -66, y: -58, width: 52, height: 42), fillHex: 0xA87C48)
        drawCardboardBox(in: ctx, rect: CGRect(x: -10, y: -48, width: 46, height: 36), fillHex: 0xBA915C)
        drawCardboardBox(in: ctx, rect: CGRect(x: -44, y: -88, width: 42, height: 32), fillHex: 0x996E3D)

        // Crushed tin can & crumpled newspaper
        fillStrokedRoundedRect(ctx, CGRect(x: 44, y: -24, width: 18, height: 11), radius: 3, fillHex: 0xB0B6BD, lineWidth: 1.8)
        ctx.restoreGState()
    }

    private static func drawCardboardBox(in ctx: CGContext, rect: CGRect, fillHex: UInt32) {
        fillStrokedRect(ctx, rect, fillHex: fillHex, lineWidth: 2.3)
        // Top flap seam & packing tape
        fillRect(ctx, CGRect(x: rect.minX + 3, y: rect.minY + 9, width: rect.width - 6, height: 5), hex: 0xD6B985)
        strokeLine(ctx, from: CGPoint(x: rect.minX, y: rect.minY + 11), to: CGPoint(x: rect.maxX, y: rect.minY + 11), hex: 0x1E1E1E, width: 1.8)
        strokeLine(ctx, from: CGPoint(x: rect.midX, y: rect.minY), to: CGPoint(x: rect.midX, y: rect.minY + 18), hex: 0x4A3319, width: 1.8)
    }

    private static func drawKeepOutSign(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        topLine: String,
        bottomLine: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Two steel/wood signposts
        fillStrokedRect(ctx, CGRect(x: -56, y: -154, width: 12, height: 154), fillHex: 0x7A7A7A, lineWidth: 2.5)
        fillStrokedRect(ctx, CGRect(x: 44, y: -154, width: 12, height: 154), fillHex: 0x7A7A7A, lineWidth: 2.5)

        // Iconic green sign board (#298540 exact Intro_4 / Section_1_1 sample) with white inner border
        let board = CGRect(x: -94, y: -168, width: 188, height: 88)
        fillStrokedRoundedRect(ctx, board, radius: 6, fillHex: 0x298540, lineWidth: 3.0)
        let inner = board.insetBy(dx: 6, dy: 6)
        ctx.setStrokeColor(rgb(0xFFFFFF))
        ctx.setLineWidth(3.0)
        ctx.stroke(inner)

        drawComicText(
            in: ctx,
            text: topLine,
            center: CGPoint(x: 0, y: -138),
            fontName: "Impact",
            fontSize: 24,
            fillHex: 0xFFFFFF,
            strokeHex: 0x143D1E,
            strokeWidth: 2.4
        )
        drawComicText(
            in: ctx,
            text: bottomLine,
            center: CGPoint(x: 0, y: -106),
            fontName: "Impact",
            fontSize: 25,
            fillHex: 0xFFF275,
            strokeHex: 0x143D1E,
            strokeWidth: 2.4
        )
        ctx.restoreGState()
    }

    private static func drawFleeingDumpTruckProp(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String,
        frameTick: Int
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Muddy dual tire skid tracks heading right toward the street
        ctx.setStrokeColor(rgba(0x3B3322, 0.55))
        ctx.setLineWidth(7.0)
        strokeLine(ctx, from: CGPoint(x: -120, y: -6), to: CGPoint(x: 85, y: -6))
        strokeLine(ctx, from: CGPoint(x: -115, y: 12), to: CGPoint(x: 90, y: 12))

        // Exhaust smoke puffs (fleeing garbage truck foreshadowing Boss 4)
        let drift = CGFloat((frameTick % 48)) * 0.45
        fillStrokedOval(ctx, CGRect(x: -96 - drift, y: -44, width: 34, height: 26), fillHex: 0x8C8C8C, lineWidth: 2.0)
        fillStrokedOval(ctx, CGRect(x: -66 - drift * 0.6, y: -36, width: 26, height: 20), fillHex: 0xA6A6A6, lineWidth: 1.8)

        // Rear half of departing green CITY DUMP TRUCK (#77A600)
        fillOval(ctx, CGRect(x: -48, y: -10, width: 158, height: 24), color: rgba(0x000000, 0.30))
        // Hopper bed
        let bed = CGRect(x: -42, y: -92, width: 112, height: 70)
        fillStrokedRoundedRect(ctx, bed, radius: 5, fillHex: 0x77A600, lineWidth: 2.8)
        // Ribbed hopper reinforcements
        for rx in [-16, 12, 40] as [CGFloat] {
            fillStrokedRect(ctx, CGRect(x: rx, y: -88, width: 8, height: 62), fillHex: 0x5E8500, lineWidth: 1.8)
        }
        // Silver cab nose peeking on right
        fillStrokedRoundedRect(ctx, CGRect(x: 68, y: -76, width: 42, height: 54), radius: 6, fillHex: 0xA9A9A9, lineWidth: 2.8)
        fillStrokedRect(ctx, CGRect(x: 82, y: -68, width: 22, height: 20), fillHex: 0x65829E, lineWidth: 2.0)
        // Chassis & heavy tires
        fillStrokedRect(ctx, CGRect(x: -46, y: -24, width: 160, height: 12), fillHex: 0x3A3A3A, lineWidth: 2.4)
        for wx in [-12, 34, 86] as [CGFloat] {
            fillStrokedOval(ctx, CGRect(x: wx - 16, y: -22, width: 32, height: 32), fillHex: 0x222222, lineWidth: 2.6)
            fillStrokedOval(ctx, CGRect(x: wx - 7, y: -13, width: 14, height: 14), fillHex: 0x9E9E9E, lineWidth: 1.8)
        }
        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 14, y: -56),
            fontName: "Impact",
            fontSize: label.count > 11 ? 11.0 : 13.0,
            fillHex: 0xFFFFFF,
            strokeHex: 0x1E2E00,
            strokeWidth: 1.8
        )
        ctx.restoreGState()
    }

    private static func drawSprayGraffiti(
        in ctx: CGContext,
        center: CGPoint,
        text: String,
        fontSize: CGFloat,
        fillHex: UInt32,
        outlineHex: UInt32,
        glowHex: UInt32,
        tilt: CGFloat
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: tilt)

        // Aerosol overspray halo & paint drips
        let haloW = max(110, CGFloat(text.count) * fontSize * 0.62)
        fillOval(ctx, CGRect(x: -haloW * 0.5, y: -fontSize * 0.85, width: haloW, height: fontSize * 1.7), color: rgba(glowHex, 0.28))

        // Paint drips hanging from letters
        ctx.setStrokeColor(rgb(fillHex))
        ctx.setLineWidth(3.2)
        strokeLine(ctx, from: CGPoint(x: -haloW * 0.26, y: 4), to: CGPoint(x: -haloW * 0.26, y: 24))
        strokeLine(ctx, from: CGPoint(x: haloW * 0.14, y: 6), to: CGPoint(x: haloW * 0.14, y: 29))
        strokeLine(ctx, from: CGPoint(x: haloW * 0.31, y: 3), to: CGPoint(x: haloW * 0.31, y: 19))

        drawComicText(
            in: ctx,
            text: text,
            center: .zero,
            fontName: "MarkerFelt-Wide",
            fontSize: fontSize,
            fillHex: fillHex,
            strokeHex: outlineHex,
            strokeWidth: 3.2
        )
        ctx.restoreGState()
    }

    private static func drawBuyPosterAndTag(in ctx: CGContext, center: CGPoint, text: String, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: -0.04)

        // Wheat-pasted crooked street flyer + bold "BUY!!" tag
        fillStrokedRect(ctx, CGRect(x: -64, y: -38, width: 128, height: 74), fillHex: 0xF0E6CC, lineWidth: 2.6)
        fillRect(ctx, CGRect(x: -58, y: -32, width: 116, height: 18), hex: 0xCC1B1B)
        drawComicText(
            in: ctx,
            text: text,
            center: CGPoint(x: 0, y: 6),
            fontName: "Impact",
            fontSize: 31,
            fillHex: 0xCC1B1B,
            strokeHex: 0x111111,
            strokeWidth: 2.8
        )
        ctx.restoreGState()
    }

    private static func drawHotdogsStand(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Ground shadow
        fillOval(ctx, CGRect(x: -115, y: -12, width: 230, height: 24), color: rgba(0x000000, 0.28))

        // Main stand kiosk body (matching Section_1_10 red/white/tan stand)
        fillStrokedRect(ctx, CGRect(x: -95, y: -148, width: 170, height: 148), fillHex: 0xF2E8D5, lineWidth: 2.8)
        // Lower red counter front
        fillStrokedRect(ctx, CGRect(x: -98, y: -66, width: 176, height: 66), fillHex: 0xB81D18, lineWidth: 2.8)
        // Counter serving window
        fillStrokedRect(ctx, CGRect(x: -82, y: -126, width: 144, height: 56), fillHex: 0x2B211E, lineWidth: 2.4)
        // Stainless counter shelf
        fillStrokedRect(ctx, CGRect(x: -102, y: -70, width: 184, height: 9), fillHex: 0xD8D8D8, lineWidth: 2.4)

        // Ketchup & Mustard squeeze bottles + hotdog warmer inside window
        fillStrokedRect(ctx, CGRect(x: -68, y: -104, width: 48, height: 32), fillHex: 0xA3ABB5, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: 16, y: -94, width: 11, height: 22), fillHex: 0xD91E18, lineWidth: 1.8)
        fillStrokedRect(ctx, CGRect(x: 32, y: -94, width: 11, height: 22), fillHex: 0xF2C922, lineWidth: 1.8)

        // Red-and-white striped awning (#CC1B1B / #FFFFFF)
        let stripeCount = 8
        let awningW: CGFloat = 192.0
        let sw = awningW / CGFloat(stripeCount)
        for i in 0..<stripeCount {
            let sx = -106.0 + CGFloat(i) * sw
            let hex: UInt32 = (i % 2 == 0) ? 0xCC1B1B : 0xFFFFFF
            fillStrokedRect(ctx, CGRect(x: sx, y: -168, width: sw, height: 34), fillHex: hex, lineWidth: 2.2)
            fillStrokedOval(ctx, CGRect(x: sx, y: -140, width: sw, height: 14), fillHex: hex, lineWidth: 2.0)
        }

        // Top rooftop signboard "HOTDOGS"
        fillStrokedRoundedRect(ctx, CGRect(x: -88, y: -206, width: 156, height: 38), radius: 5, fillHex: 0xAB1500, lineWidth: 2.8)
        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: -10, y: -187),
            fontName: "Impact",
            fontSize: 25,
            fillHex: 0xF5D969,
            strokeHex: 0x1A0500,
            strokeWidth: 2.6
        )

        // Sidewalk A-frame "MENU" chalkboard beside the stand
        let menuX: CGFloat = 102.0
        strokeLine(ctx, from: CGPoint(x: menuX, y: -58), to: CGPoint(x: menuX + 20, y: 2), hex: 0x222222, width: 3.0)
        fillStrokedRoundedRect(ctx, CGRect(x: menuX - 24, y: -62, width: 46, height: 64), radius: 4, fillHex: 0x27362B, lineWidth: 2.6)
        drawComicText(
            in: ctx,
            text: "MENU",
            center: CGPoint(x: menuX - 1, y: -46),
            fontName: "Impact",
            fontSize: 13,
            fillHex: 0xFFF099,
            strokeHex: 0x111111,
            strokeWidth: 1.6
        )
        ctx.setStrokeColor(rgba(0xFFFFFF, 0.8))
        ctx.setLineWidth(1.8)
        strokeLine(ctx, from: CGPoint(x: menuX - 16, y: -30), to: CGPoint(x: menuX + 14, y: -30))
        strokeLine(ctx, from: CGPoint(x: menuX - 16, y: -20), to: CGPoint(x: menuX + 12, y: -20))
        strokeLine(ctx, from: CGPoint(x: menuX - 16, y: -10), to: CGPoint(x: menuX + 10, y: -10))

        ctx.restoreGState()
    }

    private static func drawGrannysCoffeeShop(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Storefront plaster body (#8B7C53 exact Section_2_3 sample)
        fillStrokedRect(ctx, CGRect(x: -155, y: -242, width: 310, height: 242), fillHex: 0x8B7C53, lineWidth: 2.8)

        // Wide classic dark-green signboard (#237236 at y=36..108 in Section_2_3!)
        let signRect = CGRect(x: -146, y: -226, width: 292, height: 66)
        fillStrokedRoundedRect(ctx, signRect, radius: 5, fillHex: 0x237236, lineWidth: 3.0)
        ctx.setStrokeColor(rgb(0xE8DFC5))
        ctx.setLineWidth(2.2)
        ctx.stroke(signRect.insetBy(dx: 5, dy: 5))

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: -12, y: -193),
            fontName: "Impact",
            fontSize: 27,
            fillHex: 0xFFFDF5,
            strokeHex: 0x102E17,
            strokeWidth: 2.6
        )
        // Steaming coffee cup badge on right of sign
        fillStrokedRoundedRect(ctx, CGRect(x: 108, y: -202, width: 22, height: 18), radius: 4, fillHex: 0xFFFDF5, lineWidth: 2.0)
        ctx.setStrokeColor(rgb(0xFFFDF5))
        ctx.setLineWidth(2.0)
        strokeLine(ctx, from: CGPoint(x: 114, y: -207), to: CGPoint(x: 116, y: -216))
        strokeLine(ctx, from: CGPoint(x: 123, y: -207), to: CGPoint(x: 125, y: -216))

        // Large blue cafe display windows (#65829E exact Section_2_3 sample) + wooden entrance door
        let leftWin = CGRect(x: -140, y: -142, width: 102, height: 86)
        let midWin = CGRect(x: -26, y: -142, width: 92, height: 86)
        for wr in [leftWin, midWin] {
            fillStrokedRect(ctx, wr, fillHex: 0x65829E, lineWidth: 2.6)
            // Glass diagonal highlight
            ctx.setStrokeColor(rgba(0xDCEAF7, 0.55))
            ctx.setLineWidth(5.0)
            strokeLine(ctx, from: CGPoint(x: wr.minX + 12, y: wr.maxY - 12), to: CGPoint(x: wr.minX + 46, y: wr.minY + 12))
            // Window sill
            fillStrokedRect(ctx, CGRect(x: wr.minX - 4, y: wr.maxY, width: wr.width + 8, height: 8), fillHex: 0x6B5E3E, lineWidth: 2.0)
        }

        // Warm wooden cafe door on right
        let doorR = CGRect(x: 80, y: -136, width: 56, height: 136)
        fillStrokedRect(ctx, doorR, fillHex: 0x7A4824, lineWidth: 2.8)
        fillStrokedRect(ctx, CGRect(x: 90, y: -124, width: 36, height: 52), fillHex: 0x7E95AF, lineWidth: 2.0)
        // "OPEN" mini sign
        fillStrokedRect(ctx, CGRect(x: 94, y: -96, width: 28, height: 13), fillHex: 0xCC1B1B, lineWidth: 1.5)
        fillOval(ctx, CGRect(x: 124, y: -64, width: 6, height: 6), color: rgb(0xF2C94C))

        ctx.restoreGState()
    }

    private static func drawStonerParkArch(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Left & right heavy masonry/brick pillars
        for px in [-132.0, 102.0] as [CGFloat] {
            fillStrokedRect(ctx, CGRect(x: px, y: -186, width: 32, height: 186), fillHex: 0x6E463B, lineWidth: 2.8)
            fillStrokedRect(ctx, CGRect(x: px - 5, y: -196, width: 42, height: 12), fillHex: 0x9E9E9E, lineWidth: 2.4)
            fillStrokedRect(ctx, CGRect(x: px - 4, y: -14, width: 40, height: 14), fillHex: 0x8A8A8A, lineWidth: 2.4)
        }

        // Overhead wrought-iron scroll arch + central plaque (#232629)
        let archScroll = CGMutablePath()
        archScroll.move(to: CGPoint(x: -124, y: -188))
        archScroll.addQuadCurve(to: CGPoint(x: 126, y: -188), control: CGPoint(x: 1, y: -252))
        ctx.addPath(archScroll)
        ctx.setStrokeColor(rgb(0x1E2024))
        ctx.setLineWidth(7.0)
        ctx.strokePath()

        let plaque = CGRect(x: -128, y: -212, width: 258, height: 38)
        fillStrokedRoundedRect(ctx, plaque, radius: 7, fillHex: 0x232629, lineWidth: 3.0)
        ctx.setStrokeColor(rgba(0xF3E891, 0.55))
        ctx.setLineWidth(1.6)
        ctx.stroke(plaque.insetBy(dx: 4, dy: 4))

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 1, y: -193),
            fontName: "Impact",
            fontSize: 17.5,
            fillHex: 0xF3E891,
            strokeHex: 0x111111,
            strokeWidth: 2.0
        )
        ctx.restoreGState()
    }

    private static func drawParkBench(in ctx: CGContext, centerX: CGFloat, baseY: CGFloat, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        fillOval(ctx, CGRect(x: -58, y: -6, width: 116, height: 14), color: rgba(0x000000, 0.28))
        // Cast-iron legs
        for lx in [-44.0, 38.0] as [CGFloat] {
            fillStrokedRect(ctx, CGRect(x: lx, y: -46, width: 7, height: 46), fillHex: 0x2B2B2E, lineWidth: 2.0)
        }
        // Wooden backrest slats & seat slats
        fillStrokedRect(ctx, CGRect(x: -52, y: -44, width: 104, height: 9), fillHex: 0xAD7139, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: -52, y: -32, width: 104, height: 9), fillHex: 0x9C632E, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: -56, y: -19, width: 112, height: 10), fillHex: 0xBD7E42, lineWidth: 2.2)
        // Iron armrests
        strokeLine(ctx, from: CGPoint(x: -52, y: -28), to: CGPoint(x: -52, y: -10), hex: 0x222222, width: 3.0)
        strokeLine(ctx, from: CGPoint(x: 52, y: -28), to: CGPoint(x: 52, y: -10), hex: 0x222222, width: 3.0)

        ctx.restoreGState()
    }

    private static func drawParkTreeCluster(in ctx: CGContext, centerX: CGFloat, baseY: CGFloat, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Ground shadow
        fillOval(ctx, CGRect(x: -68, y: -8, width: 136, height: 18), color: rgba(0x000000, 0.25))

        // Gnarled cartoon tree trunk (#664020)
        let trunk = CGMutablePath()
        trunk.move(to: CGPoint(x: -18, y: 2))
        trunk.addLine(to: CGPoint(x: -11, y: -115))
        trunk.addLine(to: CGPoint(x: 13, y: -115))
        trunk.addLine(to: CGPoint(x: 20, y: 2))
        trunk.closeSubpath()
        ctx.addPath(trunk)
        ctx.setFillColor(rgb(0x694221))
        ctx.fillPath()
        ctx.addPath(trunk)
        ctx.setStrokeColor(rgb(0x1A1A1A))
        ctx.setLineWidth(2.6)
        ctx.strokePath()

        // Lush layered SeethingSwarm foliage puffs
        fillStrokedOval(ctx, CGRect(x: -74, y: -168, width: 84, height: 68), fillHex: 0x1F6B32, lineWidth: 2.6)
        fillStrokedOval(ctx, CGRect(x: -6, y: -164, width: 82, height: 66), fillHex: 0x237538, lineWidth: 2.6)
        fillStrokedOval(ctx, CGRect(x: -48, y: -206, width: 96, height: 78), fillHex: 0x2E8C44, lineWidth: 2.8)
        // Bright top highlight puff
        fillOval(ctx, CGRect(x: -26, y: -196, width: 48, height: 28), color: rgba(0x4AB05E, 0.55))

        ctx.restoreGState()
    }

    private static func drawStopSignAndCrossing(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()

        // White crosswalk zebra bars on asphalt road below curb
        for i in 0..<4 {
            let zy = curbBottomY + 6.0 + CGFloat(i) * 10.5
            let zw: CGFloat = 68.0
            fillStrokedRect(ctx, CGRect(x: centerX - 34 + CGFloat(i) * 4, y: zy, width: zw, height: 6.5), fillHex: 0xE6E6E6, lineWidth: 1.4)
        }

        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Galvanized metal pole
        fillStrokedRect(ctx, CGRect(x: -4, y: -146, width: 8, height: 146), fillHex: 0x9A9FA6, lineWidth: 2.4)

        // Red octagonal STOP sign
        let r: CGFloat = 30.0
        let cy: CGFloat = -168.0
        let oct = octagonPath(center: CGPoint(x: 0, y: cy), radius: r)
        ctx.addPath(oct)
        ctx.setFillColor(rgb(0xCC1414))
        ctx.fillPath()
        ctx.addPath(oct)
        ctx.setStrokeColor(rgb(0x141414))
        ctx.setLineWidth(2.8)
        ctx.strokePath()

        let innerOct = octagonPath(center: CGPoint(x: 0, y: cy), radius: r - 4.0)
        ctx.addPath(innerOct)
        ctx.setStrokeColor(rgb(0xFFFFFF))
        ctx.setLineWidth(2.2)
        ctx.strokePath()

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 0, y: cy),
            fontName: "Impact",
            fontSize: 19,
            fillHex: 0xFFFFFF,
            strokeHex: 0x5E0000,
            strokeWidth: 1.8
        )
        ctx.restoreGState()
    }

    private static func drawCityDumpsterAlley(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Dark recessed alley gap between brick walls
        fillStrokedRect(ctx, CGRect(x: -96, y: -235, width: 192, height: 235), fillHex: 0x26282E, lineWidth: 2.8)
        // Alley brick sidewalls in perspective
        fillStrokedRect(ctx, CGRect(x: -96, y: -235, width: 24, height: 235), fillHex: 0x63443B, lineWidth: 2.2)
        fillStrokedRect(ctx, CGRect(x: 72, y: -235, width: 24, height: 235), fillHex: 0x63443B, lineWidth: 2.2)

        // Heavy green steel roll-off dumpster (#237236)
        let body = CGRect(x: -72, y: -96, width: 144, height: 88)
        fillStrokedRect(ctx, body, fillHex: 0x237236, lineWidth: 2.8)
        // Ribbed horizontal reinforcement bars
        fillStrokedRect(ctx, CGRect(x: -74, y: -72, width: 148, height: 8), fillHex: 0x1A5729, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: -74, y: -38, width: 148, height: 8), fillHex: 0x1A5729, lineWidth: 2.0)
        // Black hinged plastic lids
        fillStrokedRoundedRect(ctx, CGRect(x: -76, y: -110, width: 74, height: 16), radius: 4, fillHex: 0x222225, lineWidth: 2.4)
        fillStrokedRoundedRect(ctx, CGRect(x: 2, y: -110, width: 74, height: 16), radius: 4, fillHex: 0x222225, lineWidth: 2.4)
        // Caster wheels
        fillStrokedOval(ctx, CGRect(x: -64, y: -10, width: 16, height: 16), fillHex: 0x333333, lineWidth: 2.0)
        fillStrokedOval(ctx, CGRect(x: 48, y: -10, width: 16, height: 16), fillHex: 0x333333, lineWidth: 2.0)

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 0, y: -54),
            fontName: "Impact",
            fontSize: 16,
            fillHex: 0xF0F0F0,
            strokeHex: 0x0E2B15,
            strokeWidth: 2.0
        )

        // Piled black plastic garbage bags beside dumpster
        fillStrokedOval(ctx, CGRect(x: 54, y: -36, width: 38, height: 34), fillHex: 0x2B2E33, lineWidth: 2.2)
        fillStrokedOval(ctx, CGRect(x: -88, y: -32, width: 34, height: 30), fillHex: 0x32363D, lineWidth: 2.2)

        ctx.restoreGState()
    }

    private static func drawArusGroceriesStore(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Crimson-brick grocery facade (#9E2621 / #875B4E exact Section_3_10 sample)
        fillStrokedRect(ctx, CGRect(x: -150, y: -236, width: 300, height: 236), fillHex: 0x8E2924, lineWidth: 2.8)

        // Storefront glass windows & entrance
        fillStrokedRect(ctx, CGRect(x: -134, y: -132, width: 112, height: 84), fillHex: 0x65829E, lineWidth: 2.5)
        fillStrokedRect(ctx, CGRect(x: 42, y: -132, width: 92, height: 84), fillHex: 0x65829E, lineWidth: 2.5)
        fillStrokedRect(ctx, CGRect(x: -14, y: -130, width: 48, height: 130), fillHex: 0x4A3525, lineWidth: 2.6)

        // Sloped Kelly-green awning (#237236) with "ARUS GROCERIES"
        let awning = CGRect(x: -146, y: -182, width: 292, height: 50)
        fillStrokedRoundedRect(ctx, awning, radius: 6, fillHex: 0x237236, lineWidth: 2.8)
        fillStrokedRect(ctx, CGRect(x: -146, y: -140, width: 292, height: 12), fillHex: 0x1B592A, lineWidth: 2.2)

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 0, y: -160),
            fontName: "Impact",
            fontSize: 25,
            fillHex: 0xFFFFFF,
            strokeHex: 0x0E3317,
            strokeWidth: 2.5
        )

        // Wooden fruit & vegetable crates out front
        for (cx, fruitHex) in [(-124.0, UInt32(0xD92B2B)), (-76.0, UInt32(0xF29922)), (56.0, UInt32(0x4CB83B))] {
            fillOval(ctx, CGRect(x: cx + 4, y: -38, width: 34, height: 18), color: rgb(fruitHex))
            fillStrokedRect(ctx, CGRect(x: cx, y: -28, width: 42, height: 28), fillHex: 0xB5834A, lineWidth: 2.2)
            strokeLine(ctx, from: CGPoint(x: cx, y: -14), to: CGPoint(x: cx + 42, y: -14), hex: 0x5C3D1E, width: 1.8)
        }

        ctx.restoreGState()
    }

    private static func drawNightclubFacade(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        label: String,
        frameTick: Int
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Deep maroon-brick nightclub building (#660000 / #875B4E exact Section_3_11 sample)
        fillStrokedRect(ctx, CGRect(x: -156, y: -246, width: 312, height: 246), fillHex: 0x6E1414, lineWidth: 3.0)
        drawBrickMortarPattern(in: ctx, rect: CGRect(x: -154, y: -244, width: 308, height: 90), camX: 0)

        // Matte black neon marquee board (y = -172 .. -112)
        let marquee = CGRect(x: -138, y: -176, width: 276, height: 62)
        fillStrokedRoundedRect(ctx, marquee, radius: 7, fillHex: 0x111116, lineWidth: 3.0)

        // Pulsing neon outer halo
        let pulse = CGFloat(0.68 + 0.30 * sin(Double(frameTick) * 0.12))
        ctx.setStrokeColor(rgba(0xFF2E93, pulse))
        ctx.setLineWidth(3.4)
        ctx.stroke(marquee.insetBy(dx: 5, dy: 5))

        // Neon glow behind letters
        fillOval(ctx, CGRect(x: -115, y: -168, width: 230, height: 46), color: rgba(0xFF1F7A, 0.24 * pulse))

        drawComicText(
            in: ctx,
            text: label,
            center: CGPoint(x: 0, y: -145),
            fontName: "Impact",
            fontSize: 34,
            fillHex: 0xFF66B5,
            strokeHex: 0xFFF0FA,
            strokeWidth: 1.8
        )

        // Double padded black soundproof club doors + brass portholes
        fillStrokedRect(ctx, CGRect(x: -54, y: -106, width: 108, height: 106), fillHex: 0x1A1A21, lineWidth: 2.8)
        strokeLine(ctx, from: CGPoint(x: 0, y: -106), to: CGPoint(x: 0, y: 0), hex: 0x050505, width: 2.6)
        fillStrokedOval(ctx, CGRect(x: -36, y: -82, width: 20, height: 20), fillHex: 0xB83280, lineWidth: 2.2)
        fillStrokedOval(ctx, CGRect(x: 16, y: -82, width: 20, height: 20), fillHex: 0xB83280, lineWidth: 2.2)
        // Brass kickplates
        fillStrokedRect(ctx, CGRect(x: -50, y: -18, width: 46, height: 14), fillHex: 0xD4AF37, lineWidth: 1.8)
        fillStrokedRect(ctx, CGRect(x: 4, y: -18, width: 46, height: 14), fillHex: 0xD4AF37, lineWidth: 1.8)

        // VIP velvet rope stanchions flanking entrance
        for sx in [-112.0, -68.0, 68.0, 112.0] as [CGFloat] {
            fillStrokedRect(ctx, CGRect(x: sx - 3, y: -42, width: 6, height: 42), fillHex: 0xE0B841, lineWidth: 1.8)
            fillStrokedOval(ctx, CGRect(x: sx - 9, y: -4, width: 18, height: 7), fillHex: 0xC49B27, lineWidth: 1.8)
        }
        ctx.setStrokeColor(rgb(0xB81428))
        ctx.setLineWidth(4.2)
        drawRopeSag(ctx, from: CGPoint(x: -112, y: -36), to: CGPoint(x: -68, y: -36))
        drawRopeSag(ctx, from: CGPoint(x: 68, y: -36), to: CGPoint(x: 112, y: -36))

        ctx.restoreGState()
    }

    private static func drawTruckYardGate(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        topLine: String,
        bottomLine: String
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        // Heavy galvanized steel gate posts + chain-link wings
        drawChainLinkFenceSpan(in: ctx, rect: CGRect(x: -150, y: -178, width: 300, height: 178))
        fillStrokedRect(ctx, CGRect(x: -152, y: -192, width: 16, height: 192), fillHex: 0x6C737D, lineWidth: 2.6)
        fillStrokedRect(ctx, CGRect(x: 136, y: -192, width: 16, height: 192), fillHex: 0x6C737D, lineWidth: 2.6)

        // Barbed wire strands across top
        ctx.setStrokeColor(rgb(0x333333))
        ctx.setLineWidth(1.8)
        strokeLine(ctx, from: CGPoint(x: -152, y: -188), to: CGPoint(x: 152, y: -188))
        strokeLine(ctx, from: CGPoint(x: -152, y: -196), to: CGPoint(x: 152, y: -196))

        // Green & white warning sign ("TRUCK YARD / KEEP OUT!" matching Section_4_2)
        let sign = CGRect(x: -102, y: -164, width: 204, height: 84)
        fillStrokedRoundedRect(ctx, sign, radius: 6, fillHex: 0x298540, lineWidth: 3.0)
        ctx.setStrokeColor(rgb(0xFFFFFF))
        ctx.setLineWidth(2.8)
        ctx.stroke(sign.insetBy(dx: 6, dy: 6))

        drawComicText(
            in: ctx,
            text: topLine,
            center: CGPoint(x: 0, y: -136),
            fontName: "Impact",
            fontSize: 24,
            fillHex: 0xFFFFFF,
            strokeHex: 0x103319,
            strokeWidth: 2.4
        )
        drawComicText(
            in: ctx,
            text: bottomLine,
            center: CGPoint(x: 0, y: -104),
            fontName: "Impact",
            fontSize: 23,
            fillHex: 0xFFE866,
            strokeHex: 0x103319,
            strokeWidth: 2.4
        )
        ctx.restoreGState()
    }

    private static func drawShippingContainer(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        scale: CGFloat,
        seed: Int,
        label: String?
    ) {
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: baseY)
        ctx.scaleBy(x: scale, y: scale)

        let palettes: [(body: UInt32, rib: UInt32)] = [
            (0x669900, 0x4A7000), // Classic Section_4_4 olive-green container
            (0x8E3528, 0x632219), // Rust oxide container
            (0x3B5F82, 0x28425C)  // Industrial steel-blue container
        ]
        let pal = palettes[abs(seed) % palettes.count]

        let rect = CGRect(x: -112, y: -116, width: 224, height: 116)
        fillOval(ctx, CGRect(x: -116, y: -8, width: 232, height: 16), color: rgba(0x000000, 0.28))
        fillStrokedRect(ctx, rect, fillHex: pal.body, lineWidth: 2.8)

        // Corrugated vertical ribs
        var rx: CGFloat = -96.0
        while rx <= 96.0 {
            fillRect(ctx, CGRect(x: rx, y: -110, width: 7, height: 104), hex: pal.rib)
            rx += 18.0
        }
        // Vertical container locking bars on right end
        strokeLine(ctx, from: CGPoint(x: 88, y: -114), to: CGPoint(x: 88, y: -2), hex: 0xCCCCCC, width: 2.4)
        strokeLine(ctx, from: CGPoint(x: 98, y: -114), to: CGPoint(x: 98, y: -2), hex: 0xCCCCCC, width: 2.4)
        strokeRectInk(ctx, rect, width: 2.8)

        if let label, !label.isEmpty {
            fillRoundedRect(ctx, CGRect(x: -90, y: -74, width: 158, height: 24), radius: 3, hex: 0x1A1E24)
            drawComicText(
                in: ctx,
                text: label,
                center: CGPoint(x: -11, y: -62),
                fontName: "Impact",
                fontSize: 13.5,
                fillHex: 0xEFEFEF,
                strokeHex: 0x101010,
                strokeWidth: 1.5
            )
        }

        ctx.restoreGState()
    }

    private static func splitSignLines(_ raw: String?, defaultTop: String, defaultBottom: String) -> (String, String) {
        guard let raw, !raw.isEmpty else {
            return (defaultTop, defaultBottom)
        }
        for sep in [" - ", " / ", "\n"] {
            if let range = raw.range(of: sep) {
                let top = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let bot = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !top.isEmpty && !bot.isEmpty {
                    return (top, bot)
                }
            }
        }
        return (raw, defaultBottom)
    }

    // MARK: - Shared Street, Building & Texture Primitives

    private static func drawUrbanSidewalkAndRoad(
        in ctx: CGContext,
        screenX: CGFloat,
        width: CGFloat,
        camX: CGFloat,
        sidewalkHex: UInt32,
        asphaltHex: UInt32,
        hasRoadDashes: Bool
    ) {
        guard width > 0 else { return }

        // Sidewalk concrete slab (#999999)
        fillRect(ctx, CGRect(x: screenX, y: wallBaselineY, width: width, height: curbTopY - wallBaselineY), hex: sidewalkHex)
        // Top shadow strip along building wall base
        fillRect(ctx, CGRect(x: screenX, y: wallBaselineY, width: width, height: 8), hex: 0x7E7E7E)
        strokeHorizontalInk(ctx, y: wallBaselineY, x0: screenX, x1: screenX + width, width: 2.6)

        // Sidewalk expansion joints (perspective slanted lines)
        ctx.setStrokeColor(rgba(0x6E6E6E, 0.72))
        ctx.setLineWidth(1.6)
        let firstWorldJoint = floor((camX + screenX - 60) / 88.0) * 88.0
        var jwx = firstWorldJoint
        while jwx < camX + screenX + width + 88.0 {
            let jx = jwx - camX
            if jx >= screenX - 30 && jx <= screenX + width + 30 {
                strokeLine(ctx, from: CGPoint(x: jx, y: wallBaselineY), to: CGPoint(x: jx - 18, y: curbTopY))
            }
            jwx += 88.0
        }
        // Horizontal mid-sidewalk seam
        let midY = (wallBaselineY + curbTopY) * 0.5
        ctx.strokeLineSegments(between: [CGPoint(x: screenX, y: midY), CGPoint(x: screenX + width, y: midY)])

        // Curb bevel (#B3B3B3 lip + #707070 vertical riser)
        fillRect(ctx, CGRect(x: screenX, y: curbTopY, width: width, height: 5), hex: 0xB5B5B5)
        fillRect(ctx, CGRect(x: screenX, y: curbTopY + 5, width: width, height: curbBottomY - (curbTopY + 5)), hex: 0x6E6E6E)
        strokeHorizontalInk(ctx, y: curbTopY, x0: screenX, x1: screenX + width, width: 2.2)
        strokeHorizontalInk(ctx, y: curbBottomY, x0: screenX, x1: screenX + width, width: 2.5)

        // Asphalt street (#585F72 exact Section_1..4 sample)
        fillRect(ctx, CGRect(x: screenX, y: curbBottomY, width: width, height: canvasHeight - curbBottomY), hex: asphaltHex)
        fillRect(ctx, CGRect(x: screenX, y: curbBottomY, width: width, height: 6), hex: 0x464C5C)

        if hasRoadDashes {
            let dashFirst = floor((camX + screenX - 80) / 140.0) * 140.0
            var dwx = dashFirst
            while dwx < camX + screenX + width + 140.0 {
                let dx = dwx - camX
                fillRoundedRect(ctx, CGRect(x: dx, y: 451, width: 64, height: 6), radius: 2, hex: 0xD9B848)
                dwx += 140.0
            }
        }
    }

    private static func drawAlleyBuildingBlock(
        in ctx: CGContext,
        rect: CGRect,
        wallHex: UInt32,
        trimHex: UInt32,
        style: Int,
        seed: Int
    ) {
        fillStrokedRect(ctx, rect, fillHex: wallHex, lineWidth: 2.8)
        // Roof cornice
        fillStrokedRect(ctx, CGRect(x: rect.minX - 3, y: rect.minY, width: rect.width + 6, height: 11), fillHex: trimHex, lineWidth: 2.4)

        if style == 1 {
            drawBrickMortarPattern(in: ctx, rect: rect.insetBy(dx: 2, dy: 12), camX: 0)
        }

        // Upper story apartment/office windows (#65829E)
        let cols = max(2, Int(rect.width / 82.0))
        let spacing = rect.width / CGFloat(cols)
        for c in 0..<cols {
            let wx = rect.minX + spacing * (CGFloat(c) + 0.5) - 20
            let wy = rect.minY + 34
            let winRect = CGRect(x: wx, y: wy, width: 40, height: 52)
            fillStrokedRect(ctx, winRect, fillHex: 0x65829E, lineWidth: 2.2)
            strokeLine(ctx, from: CGPoint(x: winRect.minX, y: winRect.midY), to: CGPoint(x: winRect.maxX, y: winRect.midY), hex: 0x1E1E1E, width: 2.0)
            strokeLine(ctx, from: CGPoint(x: winRect.midX, y: winRect.minY), to: CGPoint(x: winRect.midX, y: winRect.maxY), hex: 0x1E1E1E, width: 1.8)
            fillStrokedRect(ctx, CGRect(x: winRect.minX - 3, y: winRect.maxY, width: winRect.width + 6, height: 6), fillHex: trimHex, lineWidth: 1.8)
        }

        // Ground-floor steel back door, barred vent grate & torn alley flyer
        if seed % 2 == 0 {
            let doorX = rect.minX + 26
            fillStrokedRect(ctx, CGRect(x: doorX, y: rect.maxY - 94, width: 44, height: 94), fillHex: 0x525861, lineWidth: 2.4)
            fillOval(ctx, CGRect(x: doorX + 33, y: rect.maxY - 48, width: 5, height: 5), color: rgb(0x222222))
            // Crooked wheatpaste street poster beside door
            let flyerR = CGRect(x: doorX + 62, y: rect.maxY - 78, width: 30, height: 38)
            fillStrokedRect(ctx, flyerR, fillHex: 0xEFE4C8, lineWidth: 1.8)
            fillRect(ctx, CGRect(x: flyerR.minX + 4, y: flyerR.minY + 5, width: 22, height: 9), hex: 0xB8201A)
        } else {
            // Barred alley ventilation grate & exposed brick patch
            let ventR = CGRect(x: rect.minX + 34, y: rect.maxY - 36, width: 46, height: 22)
            fillStrokedRect(ctx, ventR, fillHex: 0x3A3E45, lineWidth: 2.0)
            for vx in stride(from: ventR.minX + 8, through: ventR.maxX - 8, by: 9) {
                strokeLine(ctx, from: CGPoint(x: vx, y: ventR.minY), to: CGPoint(x: vx, y: ventR.maxY), hex: 0x1A1A1A, width: 1.8)
            }
            drawWallCrack(ctx, origin: CGPoint(x: rect.midX + 18, y: rect.maxY - 82), scale: 0.75)
        }
        // Vertical gutter drainpipe
        let pipeX = rect.maxX - 14
        fillStrokedRect(ctx, CGRect(x: pipeX, y: rect.minY + 11, width: 7, height: rect.height - 11), fillHex: 0x686E75, lineWidth: 1.8)
    }

    private static func drawIndustrialWarehouse(in ctx: CGContext, rect: CGRect, wallHex: UInt32) {
        fillStrokedRect(ctx, rect, fillHex: wallHex, lineWidth: 2.8)
        fillStrokedRect(ctx, CGRect(x: rect.minX - 2, y: rect.minY, width: rect.width + 4, height: 10), fillHex: 0x45484F, lineWidth: 2.4)

        // Vertical corrugated siding lines
        ctx.setStrokeColor(rgba(0x2C2E2A, 0.35))
        ctx.setLineWidth(1.4)
        var x = rect.minX + 14
        while x < rect.maxX - 8 {
            strokeLine(ctx, from: CGPoint(x: x, y: rect.minY + 12), to: CGPoint(x: x, y: rect.maxY))
            x += 16
        }

        // High industrial transom windows & rolling steel bay door
        for i in 0..<3 {
            let wx = rect.minX + 28 + CGFloat(i) * 88
            fillStrokedRect(ctx, CGRect(x: wx, y: rect.minY + 24, width: 64, height: 28), fillHex: 0x65829E, lineWidth: 2.0)
        }
        let bay = CGRect(x: rect.midX - 58, y: rect.maxY - 118, width: 116, height: 118)
        fillStrokedRect(ctx, bay, fillHex: 0x7A808A, lineWidth: 2.6)
        var sy = bay.minY + 14
        while sy < bay.maxY {
            strokeLine(ctx, from: CGPoint(x: bay.minX, y: sy), to: CGPoint(x: bay.maxX, y: sy), hex: 0x4A4F57, width: 1.6)
            sy += 14
        }
    }

    private static func drawChainLinkFenceSpan(in ctx: CGContext, rect: CGRect) {
        // Translucent metallic backing
        ctx.setFillColor(rgba(0x7A828C, 0.22))
        ctx.fill(rect)

        // Diamond wire mesh clipped to span
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.setStrokeColor(rgba(0xB8C0C8, 0.58))
        ctx.setLineWidth(1.2)
        let step: CGFloat = 18.0
        var d = rect.minX - rect.height
        while d < rect.maxX + rect.height {
            strokeLine(ctx, from: CGPoint(x: d, y: rect.minY), to: CGPoint(x: d + rect.height, y: rect.maxY))
            strokeLine(ctx, from: CGPoint(x: d + rect.height, y: rect.minY), to: CGPoint(x: d, y: rect.maxY))
            d += step
        }
        ctx.restoreGState()

        // Top & bottom galvanized rails + center post
        fillStrokedRect(ctx, CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 6), fillHex: 0x8F969E, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: rect.minX, y: rect.maxY - 5, width: rect.width, height: 5), fillHex: 0x8F969E, lineWidth: 2.0)
        fillStrokedRect(ctx, CGRect(x: rect.midX - 4, y: rect.minY - 6, width: 8, height: rect.height + 6), fillHex: 0x787F87, lineWidth: 2.0)
    }

    private static func drawTruckYardGroundMarkings(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        startWorldX: CGFloat,
        endWorldX: CGFloat
    ) {
        // Heavy black rubber tire skid arcs across the boss ramming lane (y = 335..410)
        ctx.setStrokeColor(rgba(0x282C36, 0.55))
        ctx.setLineWidth(8.0)
        let sx0 = max(-40, startWorldX + 60 - camX)
        let sx1 = min(viewWidth + 40, endWorldX - camX)
        if sx1 > sx0 {
            strokeLine(ctx, from: CGPoint(x: sx0, y: 356), to: CGPoint(x: sx1, y: 356))
            strokeLine(ctx, from: CGPoint(x: sx0, y: 392), to: CGPoint(x: sx1, y: 392))
        }

        // Yellow loading-zone hazard boxes every 420pt
        var hwx = startWorldX + 140
        while hwx < endWorldX {
            let hsx = hwx - camX
            if hsx > -140 && hsx < viewWidth + 140 {
                let box = CGRect(x: hsx, y: 290, width: 110, height: 22)
                ctx.setStrokeColor(rgba(0xE0B434, 0.78))
                ctx.setLineWidth(2.6)
                ctx.stroke(box)
                fillOval(ctx, CGRect(x: hsx + 30, y: 416, width: 58, height: 22), color: rgba(0x252830, 0.45))
            }
            hwx += 420
        }
    }

    private static func drawDistantCitySkyline(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        tintHex: UInt32,
        baseY: CGFloat
    ) {
        let widths: [CGFloat] = [68, 54, 82, 62, 90, 58, 76, 64]
        let heights: [CGFloat] = [95, 130, 78, 142, 110, 86, 134, 98]
        let cycleW = widths.reduce(0, +)
        let startCycle = floor((camX - 80) / cycleW) * cycleW

        ctx.setFillColor(rgba(tintHex, 0.48))
        var cycleX = startCycle
        while cycleX < camX + viewWidth + cycleW {
            var localX = cycleX
            for i in 0..<widths.count {
                let sx = localX - camX
                let w = widths[i]
                let h = heights[i]
                if sx + w > -10 && sx < viewWidth + 10 {
                    ctx.fill(CGRect(x: sx, y: baseY - h, width: w - 2, height: h + 30))
                }
                localX += w
            }
            cycleX += cycleW
        }
    }

    private static func drawDirtTexture(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        startWorldX: CGFloat,
        endWorldX: CGFloat
    ) {
        var wx = startWorldX
        var idx = 0
        while wx < endWorldX {
            let sx = wx - camX
            if sx > -80 && sx < viewWidth + 80 {
                let py = 296.0 + CGFloat((idx * 37) % 135)
                fillOval(ctx, CGRect(x: sx, y: py, width: 54, height: 15), color: rgba(0x6E603E, 0.42))
                fillOval(ctx, CGRect(x: sx + 22, y: py + 14, width: 8, height: 5), color: rgba(0x4D432B, 0.55))
            }
            wx += 68
            idx += 1
        }
    }

    private static func drawParkGrassTufts(
        in ctx: CGContext,
        camX: CGFloat,
        viewWidth: CGFloat,
        startWorldX: CGFloat,
        endWorldX: CGFloat
    ) {
        ctx.setStrokeColor(rgba(0x164D23, 0.65))
        ctx.setLineWidth(2.0)
        var wx = floor(startWorldX / 64.0) * 64.0
        var idx = 0
        while wx < endWorldX {
            let sx = wx - camX
            if sx > -30 && sx < viewWidth + 30 {
                let gy = 294.0 + CGFloat((idx * 43) % 132)
                strokeLine(ctx, from: CGPoint(x: sx, y: gy), to: CGPoint(x: sx - 4, y: gy - 8))
                strokeLine(ctx, from: CGPoint(x: sx + 4, y: gy), to: CGPoint(x: sx + 5, y: gy - 9))
                strokeLine(ctx, from: CGPoint(x: sx + 8, y: gy), to: CGPoint(x: sx + 12, y: gy - 7))
            }
            wx += 64.0
            idx += 1
        }
    }

    private static func drawBrickMortarPattern(in ctx: CGContext, rect: CGRect, camX: CGFloat) {
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.setStrokeColor(rgba(0x3D231C, 0.36))
        ctx.setLineWidth(1.2)
        var y = rect.minY + 14
        var row = 0
        while y < rect.maxY {
            strokeLine(ctx, from: CGPoint(x: rect.minX, y: y), to: CGPoint(x: rect.maxX, y: y))
            let offset: CGFloat = ((row % 2 == 0) ? 0 : 18) - camX.truncatingRemainder(dividingBy: 36)
            var x = rect.minX + offset
            while x < rect.maxX {
                strokeLine(ctx, from: CGPoint(x: x, y: y - 14), to: CGPoint(x: x, y: y))
                x += 36
            }
            y += 14
            row += 1
        }
        ctx.restoreGState()
    }

    private static func drawCartoonBush(
        in ctx: CGContext,
        centerX: CGFloat,
        baseY: CGFloat,
        width: CGFloat,
        height: CGFloat,
        fillHex: UInt32
    ) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: centerX - width * 0.5, y: baseY))
        p.addQuadCurve(
            to: CGPoint(x: centerX - width * 0.18, y: baseY - height * 0.78),
            control: CGPoint(x: centerX - width * 0.52, y: baseY - height * 0.72)
        )
        p.addQuadCurve(
            to: CGPoint(x: centerX + width * 0.20, y: baseY - height * 0.82),
            control: CGPoint(x: centerX, y: baseY - height * 1.15)
        )
        p.addQuadCurve(
            to: CGPoint(x: centerX + width * 0.5, y: baseY),
            control: CGPoint(x: centerX + width * 0.52, y: baseY - height * 0.70)
        )
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(rgb(fillHex))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(rgb(0x142618))
        ctx.setLineWidth(2.4)
        ctx.strokePath()
    }

    private static func drawChalkTallyGroup(in ctx: CGContext, origin: CGPoint) {
        ctx.setStrokeColor(rgba(0xF0F0EB, 0.88))
        ctx.setLineWidth(2.3)
        for i in 0..<4 {
            let x = origin.x + CGFloat(i) * 7.5
            strokeLine(ctx, from: CGPoint(x: x, y: origin.y), to: CGPoint(x: x - 1.5, y: origin.y + 23))
        }
        strokeLine(
            ctx,
            from: CGPoint(x: origin.x - 4, y: origin.y + 19),
            to: CGPoint(x: origin.x + 27, y: origin.y + 4)
        )
    }

    private static func drawTornCellPoster(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.translateBy(x: rect.midX, y: rect.midY)
        ctx.rotate(by: -0.04)
        let r = CGRect(x: -rect.width * 0.5, y: -rect.height * 0.5, width: rect.width, height: rect.height)
        fillStrokedRect(ctx, r, fillHex: 0xD9CBB2, lineWidth: 2.0)
        fillOval(ctx, CGRect(x: -14, y: -24, width: 28, height: 28), color: rgb(0xE0A079))
        fillRect(ctx, CGRect(x: -18, y: 6, width: 36, height: 24), hex: 0xAB1500)
        ctx.restoreGState()
    }

    private static func drawForegroundCellBar(in ctx: CGContext, x: CGFloat, width: CGFloat) {
        let barRect = CGRect(x: x, y: 0, width: width, height: canvasHeight)
        fillRect(ctx, barRect, hex: 0x8F8F8F)
        fillRect(ctx, CGRect(x: x + 6, y: 0, width: 10, height: canvasHeight), hex: 0xB5B5B5)
        fillRect(ctx, CGRect(x: x + width - 7, y: 0, width: 7, height: canvasHeight), hex: 0x5E5E5E)
        strokeRectInk(ctx, barRect, width: 3.4)
    }

    private static func drawWallCrack(_ ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.setStrokeColor(rgba(0x363636, 0.72))
        ctx.setLineWidth(1.6)
        let p = CGMutablePath()
        p.move(to: origin)
        p.addLine(to: CGPoint(x: origin.x + 12 * scale, y: origin.y + 16 * scale))
        p.addLine(to: CGPoint(x: origin.x + 5 * scale, y: origin.y + 31 * scale))
        p.addLine(to: CGPoint(x: origin.x + 19 * scale, y: origin.y + 46 * scale))
        ctx.addPath(p)
        ctx.strokePath()
    }

    private static func drawRopeSag(_ ctx: CGContext, from a: CGPoint, to b: CGPoint) {
        let p = CGMutablePath()
        p.move(to: a)
        p.addQuadCurve(to: b, control: CGPoint(x: (a.x + b.x) * 0.5, y: a.y + 15))
        ctx.addPath(p)
        ctx.strokePath()
    }

    private static func octagonPath(center: CGPoint, radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<8 {
            let angle = (CGFloat(i) * .pi / 4.0) + (.pi / 8.0)
            let pt = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 {
                p.move(to: pt)
            } else {
                p.addLine(to: pt)
            }
        }
        p.closeSubpath()
        return p
    }

    private static func fallbackLandmarks(for theme: HoboSectionTheme) -> [HoboLandmarkSpec] {
        switch theme {
        case .landfillToAlley:
            return [
                HoboLandmarkSpec(kind: .cardboardBed, x: 95, y: 356),
                HoboLandmarkSpec(kind: .cityDumpKeepOutSign, x: 265, y: 264),
                HoboLandmarkSpec(kind: .fleeingDumpTruckProp, x: 560, y: 286),
                HoboLandmarkSpec(kind: .brickGraffitiChale, x: 860, y: 156),
                HoboLandmarkSpec(kind: .brickGraffitiBuy, x: 1260, y: 152),
                HoboLandmarkSpec(kind: .brickGraffitiBarge, x: 1640, y: 164),
                HoboLandmarkSpec(kind: .hotdogsStand, x: 2080, y: 268)
            ]
        case .coffeeStreetToPark:
            return [
                HoboLandmarkSpec(kind: .grannysCoffeeShop, x: 340, y: 268),
                HoboLandmarkSpec(kind: .brickGraffitiShizzlez, x: 760, y: 156),
                HoboLandmarkSpec(kind: .stonerParkArch, x: 1090, y: 268),
                HoboLandmarkSpec(kind: .parkTreeCluster, x: 1350, y: 268),
                HoboLandmarkSpec(kind: .parkBench, x: 1520, y: 278),
                HoboLandmarkSpec(kind: .parkTreeCluster, x: 1860, y: 268),
                HoboLandmarkSpec(kind: .parkBench, x: 2120, y: 278)
            ]
        case .parkExitToNightclub:
            return [
                HoboLandmarkSpec(kind: .parkTreeCluster, x: 210, y: 268),
                HoboLandmarkSpec(kind: .stopSignCrossing, x: 470, y: 276),
                HoboLandmarkSpec(kind: .cityDumpsterAlley, x: 890, y: 268),
                HoboLandmarkSpec(kind: .arusGroceriesAwning, x: 1390, y: 268),
                HoboLandmarkSpec(kind: .nightclubFacade, x: 2040, y: 268)
            ]
        case .truckYardShowdown:
            return [
                HoboLandmarkSpec(kind: .truckYardKeepOutGate, x: 360, y: 268),
                HoboLandmarkSpec(kind: .shippingContainer, x: 820, y: 258),
                HoboLandmarkSpec(kind: .shippingContainer, x: 1460, y: 258),
                HoboLandmarkSpec(kind: .shippingContainer, x: 1980, y: 258)
            ]
        }
    }

    // MARK: - Thread-Safe Upright Vector Glyph Text & CGContext Helpers

    /// Builds an upright CoreText glyph CGPath in top-left (0,0 -> 600,470) coordinates with zero NSGraphicsContext mutation.
    private static func drawComicText(
        in ctx: CGContext,
        text: String,
        center: CGPoint,
        fontName: String,
        fontSize: CGFloat,
        fillHex: UInt32,
        strokeHex: UInt32,
        strokeWidth: CGFloat,
        rotationRadians: CGFloat = 0
    ) {
        guard !text.isEmpty else { return }
        let nsFont = NSFont(name: fontName, size: fontSize) ?? NSFont.boldSystemFont(ofSize: fontSize)
        let ctFont = CTFontCreateWithName(nsFont.fontName as CFString, fontSize, nil)
        let attrStr = NSAttributedString(string: text, attributes: [.font: nsFont])
        let line = CTLineCreateWithAttributedString(attrStr)

        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let advance = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

        let glyphPath = CGMutablePath()
        let runArray = CTLineGetGlyphRuns(line)
        let runCount = CFArrayGetCount(runArray)
        for rIdx in 0..<runCount {
            guard let rawRun = CFArrayGetValueAtIndex(runArray, rIdx) else { continue }
            let run = unsafeBitCast(rawRun, to: CTRun.self)
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRangeMake(0, count), &glyphs)
            CTRunGetPositions(run, CFRangeMake(0, count), &positions)

            for i in 0..<count {
                if let single = CTFontCreatePathForGlyph(ctFont, glyphs[i], nil) {
                    // Flip glyph +Y (ascender) to -Y (upward in top-left canvas)
                    let transform = CGAffineTransform(
                        a: 1,
                        b: 0,
                        c: 0,
                        d: -1,
                        tx: positions[i].x - advance * 0.5,
                        ty: (ascent - descent) * 0.36
                    )
                    glyphPath.addPath(single, transform: transform)
                }
            }
        }

        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        if rotationRadians != 0 {
            ctx.rotate(by: rotationRadians)
        }
        if strokeWidth > 0 {
            ctx.addPath(glyphPath)
            ctx.setStrokeColor(rgb(strokeHex))
            ctx.setLineWidth(strokeWidth * 2.0)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        ctx.addPath(glyphPath)
        ctx.setFillColor(rgb(fillHex))
        ctx.fillPath()
        ctx.restoreGState()
    }

    @inline(__always)
    private static func rgb(_ hex: UInt32) -> CGColor {
        rgba(hex, 1.0)
    }

    @inline(__always)
    private static func rgba(_ hex: UInt32, _ alpha: CGFloat) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    private static func drawVerticalGradient(in ctx: CGContext, rect: CGRect, topHex: UInt32, bottomHex: UInt32) {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let colors = [rgb(topHex) as AnyObject, rgb(bottomHex) as AnyObject] as CFArray
        var locs: [CGFloat] = [0.0, 1.0]
        guard let grad = CGGradient(colorsSpace: space, colors: colors, locations: &locs) else {
            fillRect(ctx, rect, hex: topHex)
            return
        }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.midX, y: rect.minY),
            end: CGPoint(x: rect.midX, y: rect.maxY),
            options: []
        )
        ctx.restoreGState()
    }

    private static func fillRect(_ ctx: CGContext, _ rect: CGRect, hex: UInt32) {
        ctx.setFillColor(rgb(hex))
        ctx.fill(rect)
    }

    private static func fillStrokedRect(_ ctx: CGContext, _ rect: CGRect, fillHex: UInt32, lineWidth: CGFloat) {
        ctx.setFillColor(rgb(fillHex))
        ctx.fill(rect)
        ctx.setStrokeColor(rgb(0x181818))
        ctx.setLineWidth(lineWidth)
        ctx.stroke(rect)
    }

    private static func strokeRectInk(_ ctx: CGContext, _ rect: CGRect, width: CGFloat) {
        ctx.setStrokeColor(rgb(0x181818))
        ctx.setLineWidth(width)
        ctx.stroke(rect)
    }

    private static func fillRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, hex: UInt32) {
        let p = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(rgb(hex))
        ctx.fillPath()
    }

    private static func fillStrokedRoundedRect(
        _ ctx: CGContext,
        _ rect: CGRect,
        radius: CGFloat,
        fillHex: UInt32,
        lineWidth: CGFloat
    ) {
        let p = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(rgb(fillHex))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(rgb(0x181818))
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }

    private static func fillOval(_ ctx: CGContext, _ rect: CGRect, color: CGColor) {
        ctx.setFillColor(color)
        ctx.fillEllipse(in: rect)
    }

    private static func fillStrokedOval(_ ctx: CGContext, _ rect: CGRect, fillHex: UInt32, lineWidth: CGFloat) {
        ctx.setFillColor(rgb(fillHex))
        ctx.fillEllipse(in: rect)
        ctx.setStrokeColor(rgb(0x181818))
        ctx.setLineWidth(lineWidth)
        ctx.strokeEllipse(in: rect)
    }

    private static func strokeLine(_ ctx: CGContext, from a: CGPoint, to b: CGPoint) {
        ctx.strokeLineSegments(between: [a, b])
    }

    private static func strokeLine(_ ctx: CGContext, from a: CGPoint, to b: CGPoint, hex: UInt32, width: CGFloat) {
        ctx.setStrokeColor(rgb(hex))
        ctx.setLineWidth(width)
        ctx.strokeLineSegments(between: [a, b])
    }

    private static func strokeHorizontalInk(_ ctx: CGContext, y: CGFloat, x0: CGFloat, x1: CGFloat, width: CGFloat) {
        ctx.setStrokeColor(rgb(0x181818))
        ctx.setLineWidth(width)
        ctx.strokeLineSegments(between: [CGPoint(x: x0, y: y), CGPoint(x: x1, y: y)])
    }
}
