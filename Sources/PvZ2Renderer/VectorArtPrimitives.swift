import AppKit
import CoreGraphics
import Foundation
import PvZ2Core

public enum HUDHitMap {
    public static let worldMapBackRect = CGRect(x: 16, y: 14, width: 138, height: 42)
    public static let almanacButtonRect = CGRect(x: 1218, y: 18, width: 202, height: 46)
    public static let trainerTopButtonRect = CGRect(x: 1018, y: 18, width: 188, height: 46)

    public static let battleSpeedButtonRect = CGRect(x: 1126, y: 16, width: 82, height: 42)
    public static let battleTrainerButtonRect = CGRect(x: 1216, y: 16, width: 128, height: 42)
    public static let battlePauseButtonRect = CGRect(x: 1352, y: 16, width: 70, height: 42)

    public static let plantFoodBarRect = CGRect(x: 258, y: 786, width: 286, height: 74)
    public static let buyPlantFoodRect = CGRect(x: 554, y: 794, width: 118, height: 58)
    public static let shovelButtonRect = CGRect(x: 688, y: 786, width: 74, height: 74)

    public static func seedSlotRect(index: Int) -> CGRect {
        let y = 104.0 + Double(index) * 94.0
        return CGRect(x: 16, y: y, width: 144, height: 86)
    }

    public static func powerUpButtonRect(index: Int) -> CGRect {
        let x = 948.0 + Double(index) * 118.0
        return CGRect(x: x, y: 782, width: 106, height: 82)
    }

    public static func eraIslandRect(index: Int) -> CGRect {
        let positions: [CGPoint] = [
            CGPoint(x: 175, y: 260),
            CGPoint(x: 465, y: 188),
            CGPoint(x: 760, y: 268),
            CGPoint(x: 1075, y: 188),
            CGPoint(x: 895, y: 452),
            CGPoint(x: 1235, y: 436)
        ]
        let pt = positions[max(0, min(positions.count - 1, index))]
        return CGRect(x: pt.x - 114, y: pt.y - 76, width: 228, height: 152)
    }

    public static func stageNodeRect(stageNumber: Int) -> CGRect {
        let idx = max(0, min(5, stageNumber - 1))
        let x = 225.0 + Double(idx) * 195.0
        return CGRect(x: x - 76, y: 678, width: 152, height: 118)
    }

    public static func seedPickerCardRect(index: Int) -> CGRect {
        let cols = 7
        let c = index % cols
        let r = index / cols
        return CGRect(
            x: 196.0 + Double(c) * 124.0,
            y: 232.0 + Double(r) * 88.0,
            width: 114.0,
            height: 80.0
        )
    }

    public static let letsRockButtonRect = CGRect(x: 1110, y: 786, width: 282, height: 72)
    public static let seedSelectBackMapRect = CGRect(x: 196, y: 794, width: 184, height: 56)

    public static let almanacCloseRect = CGRect(x: 1258, y: 82, width: 104, height: 42)
    public static let almanacUpgradeBtnRect = CGRect(x: 1018, y: 696, width: 320, height: 64)

    public static func almanacPlantCellRect(index: Int) -> CGRect {
        let cols = 7
        let c = index % cols
        let r = index / cols
        return CGRect(
            x: 84.0 + Double(c) * 126.0,
            y: 156.0 + Double(r) * 106.0,
            width: 116.0,
            height: 94.0
        )
    }

    public static let outcomePrimaryRect = CGRect(x: 740, y: 618, width: 230, height: 64)
    public static let outcomeSecondaryRect = CGRect(x: 470, y: 618, width: 230, height: 64)
}

private struct TextStampKey: Hashable {
    let text: String
    let widthPx: Int
    let heightPx: Int
    let sizeTenths: Int
    let weightRaw: Double
    let hex: UInt32
    let alignRaw: Int
    let shadowed: Bool
}

public enum ArtPalette {
    public static let srgb = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    nonisolated(unsafe) private static var colorCache: [UInt64: CGColor] = [:]
    nonisolated(unsafe) private static var gradientCache: [UInt64: CGGradient] = [:]
    nonisolated(unsafe) private static var textStampCache: [TextStampKey: CGImage] = [:]

    public static func cachedGradient(topHex: UInt32, bottomHex: UInt32) -> CGGradient? {
        let key = (UInt64(topHex) << 32) | UInt64(bottomHex)
        if let hit = gradientCache[key] { return hit }
        guard let g = CGGradient(
            colorsSpace: srgb,
            colors: [color(topHex), color(bottomHex)] as CFArray,
            locations: [0.0, 1.0]
        ) else { return nil }
        if gradientCache.count < 512 { gradientCache[key] = g }
        return g
    }

    public static func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
        let alphaByte = UInt64(max(0, min(255, Int(round(alpha * 255.0)))))
        let key = (UInt64(hex) << 8) | alphaByte
        if let cached = colorCache[key] {
            return cached
        }
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        let created = CGColor(colorSpace: srgb, components: [r, g, b, alpha])!
        if colorCache.count < 1024 {
            colorCache[key] = created
        }
        return created
    }

    public static func nsColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    public static let inkOutline = color(0x1E140C, alpha: 0.96)
    public static let techOutline = color(0x0B1528, alpha: 0.96)

    public static func fillRoundedRect(
        _ ctx: CGContext,
        rect: CGRect,
        radius: CGFloat,
        fillHex: UInt32,
        fillAlpha: CGFloat = 1.0,
        strokeHex: UInt32? = nil,
        lineWidth: CGFloat = 2.2
    ) {
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(color(fillHex, alpha: fillAlpha))
        ctx.fillPath()
        if let strokeHex {
            ctx.addPath(path)
            ctx.setStrokeColor(color(strokeHex, alpha: 0.95))
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
    }

    /// Smooth cached CGGradient panel for large surfaces (height >= 130) + zero-clip 120Hz bevel for compact HUD/seed cards.
    public static func fillVerticalGradientRect(
        _ ctx: CGContext,
        rect: CGRect,
        radius: CGFloat,
        topHex: UInt32,
        bottomHex: UInt32,
        strokeHex: UInt32? = nil,
        lineWidth: CGFloat = 2.4
    ) {
        let basePath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        if rect.height >= 130 {
            ctx.saveGState()
            ctx.addPath(basePath)
            if radius > 0 { ctx.clip() }
            if let grad = cachedGradient(topHex: topHex, bottomHex: bottomHex) {
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: rect.midX, y: rect.minY),
                    end: CGPoint(x: rect.midX, y: rect.maxY),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            } else {
                ctx.setFillColor(color(bottomHex))
                ctx.fill(rect)
            }
            ctx.restoreGState()
        } else {
            ctx.addPath(basePath)
            ctx.setFillColor(color(bottomHex))
            ctx.fillPath()
            let topBand = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.52)
            let rTop = min(radius, topBand.height * 0.5)
            ctx.addPath(CGPath(roundedRect: topBand, cornerWidth: rTop, cornerHeight: rTop, transform: nil))
            ctx.setFillColor(color(topHex, alpha: 0.88))
            ctx.fillPath()
        }

        if let strokeHex {
            ctx.addPath(basePath)
            ctx.setStrokeColor(color(strokeHex))
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
    }

    /// Ultra-fast 120Hz vector shaded glossy sphere (zero CGGradient allocation per projectile/plant/zombie).
    public static func fillGlossyCircle(
        _ ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        lightHex: UInt32,
        darkHex: UInt32,
        strokeHex: UInt32 = 0x1E140C,
        lineWidth: CGFloat = 2.2
    ) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.setFillColor(color(darkHex))
        ctx.fillEllipse(in: rect)

        let innerR = radius * 0.84
        ctx.setFillColor(color(lightHex, alpha: 0.90))
        ctx.fillEllipse(in: CGRect(x: center.x - innerR - radius * 0.08, y: center.y - innerR - radius * 0.10, width: innerR * 2, height: innerR * 2))

        ctx.setFillColor(color(0xFFFFFF, alpha: 0.36))
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.52, y: center.y - radius * 0.62, width: radius * 0.55, height: radius * 0.32))

        if lineWidth > 0 {
            ctx.setStrokeColor(color(strokeHex))
            ctx.setLineWidth(lineWidth)
            ctx.strokeEllipse(in: rect)
        }
    }

    public static func drawCartoonEyes(
        _ ctx: CGContext,
        center: CGPoint,
        spacing: CGFloat = 11,
        radius: CGFloat = 6.2,
        pupilOffset: CGPoint = CGPoint(x: 1.5, y: 0),
        angry: Bool = false
    ) {
        for sign in [-1.0, 1.0] {
            let ex = center.x + CGFloat(sign) * spacing * 0.5
            let ey = center.y
            let eyeRect = CGRect(x: ex - radius, y: ey - radius * 1.15, width: radius * 2, height: radius * 2.3)
            ctx.setFillColor(color(0xFFFFFF))
            ctx.fillEllipse(in: eyeRect)
            ctx.setStrokeColor(inkOutline)
            ctx.setLineWidth(1.6)
            ctx.strokeEllipse(in: eyeRect)

            let pR = radius * 0.54
            let px = ex + pupilOffset.x
            let py = ey + pupilOffset.y
            ctx.setFillColor(color(0x18120E))
            ctx.fillEllipse(in: CGRect(x: px - pR, y: py - pR, width: pR * 2, height: pR * 2))

            ctx.setFillColor(color(0xFFFFFF))
            ctx.fillEllipse(in: CGRect(x: px - pR * 0.55, y: py - pR * 0.65, width: pR * 0.65, height: pR * 0.65))

            if angry {
                ctx.setStrokeColor(inkOutline)
                ctx.setLineWidth(2.4)
                ctx.move(to: CGPoint(x: ex - radius, y: ey - radius * 1.1 - CGFloat(sign < 0 ? 2 : -2)))
                ctx.addLine(to: CGPoint(x: ex + radius, y: ey - radius * 1.1 + CGFloat(sign < 0 ? 3 : -3)))
                ctx.strokePath()
            }
        }
    }

    public static func drawLeafBase(_ ctx: CGContext, center: CGPoint, width: CGFloat = 34) {
        for angle in [-0.45, 0.45, -2.65, 2.65] {
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: CGFloat(angle))
            let leafRect = CGRect(x: 0, y: -6.5, width: width * 0.58, height: 13)
            ctx.setFillColor(color(0x38B000))
            ctx.fillEllipse(in: leafRect)
            ctx.setStrokeColor(color(0x164A08))
            ctx.setLineWidth(1.5)
            ctx.strokeEllipse(in: leafRect)
            ctx.restoreGState()
        }
    }

    public static func drawGlowingPlantFoodLeaf(_ ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.setFillColor(color(0x39FF14, alpha: 0.28))
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 1.45, y: center.y - radius * 1.45, width: radius * 2.9, height: radius * 2.9))
        fillGlossyCircle(ctx, center: center, radius: radius, lightHex: 0x9EFF5A, darkHex: 0x1DB900, strokeHex: 0x0B4F00, lineWidth: 2.0)

        ctx.setStrokeColor(color(0xFFFFFF, alpha: 0.9))
        ctx.setLineWidth(max(1.5, radius * 0.14))
        ctx.move(to: CGPoint(x: center.x - radius * 0.42, y: center.y + radius * 0.42))
        ctx.addQuadCurve(
            to: CGPoint(x: center.x + radius * 0.46, y: center.y - radius * 0.46),
            control: CGPoint(x: center.x - radius * 0.1, y: center.y - radius * 0.15)
        )
        ctx.strokePath()
    }

    public static func drawSunIcon(_ ctx: CGContext, center: CGPoint, radius: CGFloat, isGold: Bool = false) {
        let rayCount = 12
        let outerR = radius * 1.38
        let innerR = radius * 0.96
        ctx.beginPath()
        for i in 0..<(rayCount * 2) {
            let a = Double(i) * .pi / Double(rayCount)
            let r = (i % 2 == 0) ? outerR : innerR
            let pt = CGPoint(x: center.x + CGFloat(cos(a)) * r, y: center.y + CGFloat(sin(a)) * r)
            if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
        }
        ctx.closePath()
        ctx.setFillColor(color(isGold ? 0xFFB703 : 0xFFD60A, alpha: 0.95))
        ctx.fillPath()
        ctx.setStrokeColor(color(0x9E5800, alpha: 0.9))
        ctx.setLineWidth(max(1.4, radius * 0.1))
        ctx.strokePath()

        fillGlossyCircle(
            ctx,
            center: center,
            radius: radius * 0.84,
            lightHex: isGold ? 0xFFF8B8 : 0xFFF380,
            darkHex: isGold ? 0xFB8500 : 0xFCA311,
            strokeHex: 0x8C4A00,
            lineWidth: max(1.4, radius * 0.1)
        )
    }

    /// @2x Retina-sharp cached text stamp renderer: rasterizes each unique label once at 2x resolution and blits in <2 microseconds!
    public static func drawText(
        _ text: String,
        in rect: CGRect,
        size: CGFloat,
        weight: NSFont.Weight = .bold,
        hex: UInt32 = 0xFFFFFF,
        alpha: CGFloat = 1.0,
        align: NSTextAlignment = .left,
        shadowHex: UInt32? = 0x120B06
    ) {
        guard let ctx = NSGraphicsContext.current?.cgContext, rect.width >= 4, rect.height >= 4 else { return }

        // For giant icon text (>80pt), draw directly for arbitrary icon scaling
        if size > 80 {
            drawTextUncached(text, in: rect, size: size, weight: weight, hex: hex, alpha: alpha, align: align, shadowHex: shadowHex)
            return
        }

        let scale: Int = 2
        let wPx = max(8, Int(ceil(rect.width)) * scale)
        let hPx = max(8, Int(ceil(rect.height)) * scale)
        let key = TextStampKey(
            text: text,
            widthPx: wPx,
            heightPx: hPx,
            sizeTenths: Int(round(size * 10)),
            weightRaw: Double(weight.rawValue),
            hex: hex,
            alignRaw: align.rawValue,
            shadowed: shadowHex != nil
        )

        let stamp: CGImage
        if let existing = textStampCache[key] {
            stamp = existing
        } else {
            let bmp = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            guard let subCtx = CGContext(
                data: nil,
                width: wPx,
                height: hPx,
                bitsPerComponent: 8,
                bytesPerRow: ((wPx * 4) + 63) & ~63,
                space: srgb,
                bitmapInfo: bmp
            ) else { return }
            subCtx.translateBy(x: 0, y: CGFloat(hPx))
            subCtx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))

            let prev = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: subCtx, flipped: true)
            drawTextUncached(
                text,
                in: CGRect(x: 0, y: 0, width: CGFloat(wPx) / CGFloat(scale), height: CGFloat(hPx) / CGFloat(scale)),
                size: size,
                weight: weight,
                hex: hex,
                alpha: 1.0,
                align: align,
                shadowHex: shadowHex
            )
            NSGraphicsContext.current = prev

            guard let built = subCtx.makeImage() else { return }
            if textStampCache.count > 1200 {
                textStampCache.removeAll(keepingCapacity: true)
            }
            textStampCache[key] = built
            stamp = built
        }

        let drawW = CGFloat(wPx) / CGFloat(scale)
        let drawH = CGFloat(hPx) / CGFloat(scale)
        ctx.saveGState()
        if alpha < 0.999 { ctx.setAlpha(alpha) }
        ctx.translateBy(x: rect.minX, y: rect.minY + drawH)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(stamp, in: CGRect(x: 0, y: 0, width: drawW, height: drawH))
        ctx.restoreGState()
    }

    private static func drawTextUncached(
        _ text: String,
        in rect: CGRect,
        size: CGFloat,
        weight: NSFont.Weight,
        hex: UInt32,
        alpha: CGFloat,
        align: NSTextAlignment,
        shadowHex: UInt32?
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = (rect.height >= size * 1.85 || text.contains("\n")) ? .byWordWrapping : .byTruncatingTail

        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let nsStr = text as NSString
        if let shadowHex {
            let shadowAttrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: nsColor(shadowHex, alpha: 0.88 * alpha),
                .paragraphStyle: style
            ]
            nsStr.draw(in: rect.offsetBy(dx: 0, dy: 1.5), withAttributes: shadowAttrs)
        }
        let fgAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: nsColor(hex, alpha: alpha),
            .paragraphStyle: style
        ]
        nsStr.draw(in: rect, withAttributes: fgAttrs)
    }

    public static func tierBadgeInfo(tier: Int) -> (String, UInt32, UInt32) {
        switch tier {
        case 1: return ("1阶", 0x8D6E63, 0x4E342E)
        case 2: return ("2阶", 0x90CAF9, 0x1E3A8A)
        case 3: return ("3阶", 0xFFD54F, 0x8C5300)
        case 4: return ("4阶", 0xCE93D8, 0x4A148C)
        default: return ("5阶", 0x00F5D4, 0x004B57)
        }
    }
}
